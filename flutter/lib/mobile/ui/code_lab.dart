part of 'code_editor.dart';

class _CodeLab extends StatefulWidget {
  const _CodeLab(this.editor, {super.key});
  final _CodeState editor;
  @override
  State<_CodeLab> createState() => _CodeLabState();
}

class _CodeLabState extends State<_CodeLab> {
  int tab = 0;
  late String event = editor.events.firstOrNull ?? 'tap';
  double x = .5, y = .5;
  final initial = TextEditingController(text: '0');
  List<String> get results => widget.editor.simulations;
  List<String>? paused;
  ControlFrame? frame;
  ControlFrame? playback;
  Timer? replayTimer;
  int played = 0;

  void stopPlayback() {
    replayTimer?.cancel();
    replayTimer = null;
  }

  void replay(ControlRecording recording) {
    final program = {
      'lua': editor.document.text,
      'steps': editor.steps ??
          [
            for (final action in editor.actions) {'command': action}
          ]
    };
    final watch = Stopwatch()..start();
    final events = recording.samples;
    var current = recording.state;
    var memory = recording.memory;
    played = 0;
    playback = null;

    void advance() {
      if (!mounted) return;
      final input = events[played++];
      final log = <String>[];
      try {
        final result = ControlFrame.evaluate(program, input.event, current,
            memory: memory,
            x: input.point.dx,
            y: input.point.dy,
            dx: input.delta.dx,
            dy: input.delta.dy,
            width: input.size.width,
            height: input.size.height,
            elapsed: input.elapsed,
            log: log.add);
        current = result.state;
        memory = result.memory;
        playback = result;
        log.addAll(result.actions.map((i) => editor.actions[i]));
        log.add('state = $current');
        if (played < events.length) {
          final wait = events[played].timeMs - watch.elapsedMilliseconds;
          replayTimer =
              Timer(Duration(milliseconds: math.max(0, wait)), advance);
        } else {
          stopPlayback();
        }
      } on FormatException catch (error) {
        stopPlayback();
        log.add(error.message);
      }
      setState(() {
        results.insert(
            0, '${input.timeMs} ms · ${input.event}\n' + log.join('\n'));
        if (results.length > 30) results.removeLast();
      });
    }

    advance();
  }

  RdCodeEditor get editor => widget.editor.widget;
  @override
  void initState() {
    super.initState();
    editor.feedback?.addListener(refresh);
  }

  void refresh() {
    if (mounted && paused == null) setState(() {});
  }

  @override
  void dispose() {
    stopPlayback();
    editor.recording?.stop();
    editor.feedback?.removeListener(refresh);
    initial.dispose();
    super.dispose();
  }

  void run() {
    final before = double.tryParse(initial.text);
    if (before == null || !before.isFinite) {
      widget.editor.message(rdText('请填写有效的初始状态'));
      return;
    }
    final log = <String>[];
    final timer = Stopwatch()..start();
    try {
      frame = ControlFrame.evaluate({
        'lua': editor.document.text,
        'steps': editor.steps ??
            [
              for (final action in editor.actions) {'command': action}
            ]
      }, event, before,
          x: x, y: y, memory: frame?.memory ?? const {}, log: log.add);
      timer.stop();
      final result = frame!;
      final commands = result.actions.map((i) => editor.actions[i]).join(' → ');
      log.add(
          '状态 $before → ${result.state} · 绘制 ${result.shapes.length} 项 · ${timer.elapsedMicroseconds} μs');
      if (commands.isNotEmpty) log.add(commands);
    } on FormatException catch (error) {
      frame = null;
      log.add(error.message);
    }
    setState(() {
      results.insert(0, '$event ($x, $y)\n' + log.join('\n'));
      if (results.length > 30) results.removeLast();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.editor;
    final recording = editor.recording;
    if (editor.events.isNotEmpty && !editor.events.contains(event))
      event = editor.events.first;
    final issues = tab == 3
        ? luaIssues(editor.document.text, editor.actions.length, editor.events)
        : const <(int, String)>[];
    final items = paused ?? [...results, ...?editor.feedback?.value];
    return Column(children: [
      SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            if (recording != null && tab == 0)
              IconButton(
                  tooltip: rdText(recording.recording ? '停止录制' : '录制手势'),
                  onPressed: () => setState(() {
                        if (recording.recording) {
                          recording.stop();
                          if (recording.samples.isNotEmpty) tab = 5;
                        } else {
                          recording.start();
                          playback = null;
                          played = 0;
                        }
                      }),
                  icon: Icon(
                      recording.recording
                          ? Icons.stop_circle_outlined
                          : Icons.fiber_manual_record_outlined,
                      color: recording.recording
                          ? Theme.of(context).colorScheme.error
                          : null,
                      size: 18)),
            if (recording != null &&
                !recording.recording &&
                recording.samples.isNotEmpty)
              TextButton(
                  onPressed: () => setState(() {
                        recording.stop();
                        tab = 5;
                      }),
                  child: Text(rdText('回放记录'))),
            for (final e
                in const ['预览', '模拟', '输出', '问题', '接口'].asMap().entries)
              TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(46, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      foregroundColor: tab == e.key
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant),
                  onPressed: () {
                    if (e.key == 4) {
                      state.reference();
                      return;
                    }
                    recording?.stop();
                    stopPlayback();
                    setState(() => tab = e.key);
                  },
                  child: Text(rdText(e.value))),
          ])),
      Expanded(
          child: switch (tab) {
        0 => RdTrialCanvas(child: editor.preview(context)),
        5 when recording != null => CustomScrollView(slivers: [
            SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                sliver: SliverList.list(children: [
                  Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                            onPressed: () {
                              if (replayTimer != null) {
                                setState(stopPlayback);
                              } else {
                                replay(recording);
                              }
                            },
                            icon: Icon(
                                replayTimer == null
                                    ? Icons.play_arrow
                                    : Icons.stop,
                                size: 18),
                            label: Text(
                                rdText(replayTimer == null ? '回放' : '停止回放'))),
                        Text('$played / ${recording.samples.length}',
                            style: RdStyle.caption),
                        IconButton(
                            tooltip: rdText('清空录制'),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () => setState(() {
                                  stopPlayback();
                                  recording.samples.clear();
                                  tab = 0;
                                })),
                      ]),
                  if (recording.samples.length == ControlRecording.capacity)
                    Text(rdText('录制已满'), style: RdStyle.hint(context)),
                  if (playback != null) _SampleFace(playback!),
                  if (played > 0 && results.isNotEmpty)
                    Text(results.first, style: RdStyle.caption),
                ])),
            SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                sliver: SliverList.builder(
                    itemCount: recording.samples.length,
                    itemBuilder: (context, index) {
                      final item = recording.samples[index];
                      return Text(
                          '${item.timeMs} ms   ${rdText(controlEvents[item.event] ?? item.event)}   '
                          '${item.point.dx.toStringAsFixed(2)}, ${item.point.dy.toStringAsFixed(2)}',
                          style: RdStyle.caption.copyWith(
                              color: index == played - 1
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant));
                    })),
          ]),
        1 => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                Row(children: [
                  Expanded(
                      child: RdSelect(
                          value: event,
                          options: {
                            for (final e in editor.events) e: controlEvents[e]!
                          },
                          onChanged: (v) => setState(() => event = v))),
                  TextButton(onPressed: run, child: Text(rdText('执行一次')))
                ]),
                if (results.isNotEmpty)
                  SelectableText(results.first, style: RdStyle.caption),
                if (frame != null) Center(child: _SampleFace(frame!)),
                TextField(
                    controller: initial,
                    keyboardType: const TextInputType.numberWithOptions(
                        signed: true, decimal: true),
                    decoration: InputDecoration(
                        labelText: rdText('初始状态'),
                        isDense: true,
                        border: OutlineInputBorder())),
                RdSlider(
                    title: 'x',
                    value: x,
                    min: 0,
                    max: 1,
                    digits: 2,
                    onChanged: (v) => setState(() => x = v)),
                RdSlider(
                    title: 'y',
                    value: y,
                    min: 0,
                    max: 1,
                    digits: 2,
                    onChanged: (v) => setState(() => y = v)),
                if (frame != null)
                  TextButton(
                      onPressed: () => initial.text = frame!.state.toString(),
                      child: Text(rdText('沿用本次状态'))),
              ]),
        2 => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                Wrap(children: [
                  TextButton(
                      onPressed: () => setState(
                          () => paused = paused == null ? items : null),
                      child: Text(rdText(paused == null ? '暂停' : '继续'))),
                  TextButton(
                      onPressed: () => setState(() {
                            results.clear();
                            editor.feedback?.value = [];
                            paused = null;
                          }),
                      child: Text(rdText('清空'))),
                  TextButton(
                      onPressed: items.isEmpty
                          ? null
                          : () => Clipboard.setData(
                              ClipboardData(text: items.join('\n'))),
                      child: Text(rdText('复制')))
                ]),
                if (items.isEmpty) Text(rdText('试用按键或执行模拟后查看输出')),
                for (final item in items)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SelectableText(item, style: RdStyle.caption))
              ]),
        _ => ListView(children: [
            if (state.error != null)
              ListTile(
                  title: Text(state.error!),
                  onTap: () => state.validate(report: true)),
            if (issues.isEmpty && state.error == null)
              ListTile(title: Text(rdText('未发现问题'))),
            for (final issue in issues)
              ListTile(
                  dense: true,
                  title: Text(issue.$2),
                  subtitle:
                      Text(rdEnglish ? 'Line ${issue.$1}' : '第 ${issue.$1} 行'),
                  onTap: () {
                    editor.document.jump(issue.$1);
                    state._revealCaret();
                    state.focus.requestFocus();
                  })
          ])
      })
    ]);
  }
}

class _SampleFace extends StatelessWidget {
  const _SampleFace(this.frame);
  final ControlFrame frame;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 100,
      child: Center(
          child: ControlFrameView(
              frame: frame,
              child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.mouse_outlined)))));
}

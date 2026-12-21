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
    editor.feedback?.removeListener(refresh);
    initial.dispose();
    super.dispose();
  }

  void run() {
    final before = double.tryParse(initial.text);
    if (before == null || !before.isFinite) {
      widget.editor.message('请填写有效的初始状态');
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
                    setState(() => tab = e.key);
                  },
                  child: Text(e.value)),
          ])),
      Expanded(
          child: switch (tab) {
        0 => RdTrialCanvas(child: editor.preview(context)),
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
                  TextButton(onPressed: run, child: const Text('执行一次'))
                ]),
                if (results.isNotEmpty)
                  SelectableText(results.first, style: RdStyle.caption),
                if (frame != null) Center(child: _SampleFace(frame!)),
                TextField(
                    controller: initial,
                    keyboardType: const TextInputType.numberWithOptions(
                        signed: true, decimal: true),
                    decoration: const InputDecoration(
                        labelText: '初始状态',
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
                      child: const Text('沿用本次状态')),
              ]),
        2 => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                Wrap(children: [
                  TextButton(
                      onPressed: () => setState(
                          () => paused = paused == null ? items : null),
                      child: Text(paused == null ? '暂停' : '继续')),
                  TextButton(
                      onPressed: () => setState(() {
                            results.clear();
                            editor.feedback?.value = [];
                            paused = null;
                          }),
                      child: const Text('清空')),
                  TextButton(
                      onPressed: items.isEmpty
                          ? null
                          : () => Clipboard.setData(
                              ClipboardData(text: items.join('\n'))),
                      child: const Text('复制'))
                ]),
                if (items.isEmpty) const Text('试用按键或执行模拟后查看输出'),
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
              const ListTile(title: Text('未发现问题')),
            for (final issue in issues)
              ListTile(
                  dense: true,
                  title: Text(issue.$2),
                  subtitle: Text('第 ${issue.$1} 行'),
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

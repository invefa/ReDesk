part of 'session_controls.dart';

const _sampleScript = '''if event == "tap" then
  action(1)
  remember(1 - state)
end
if state == 1 then
  circle(0.8, 0.2, 0.08, 0xff65daab)
  transform(0, 0, 0.90, 0)
end
animate(160, 1)''';

Future<Map?> _editProgram(BuildContext context, Map? current, String command,
    ControlPadSettings preview, int id,
    {String? screen}) async {
  final Map program = current == null
      ? {
          'steps': <dynamic>[
            if (ControlPadSettings.validCommand(command))
              {'event': 'tap', 'command': command, 'delay': 0}
          ]
        }
      : jsonDecode(jsonEncode(current));
  final List steps = program['steps'];
  String code = program['lua'] ?? _sampleScript;
  final events = <String>{
    ...((program['events'] as List?)?.cast<String>() ??
        (current?['lua'] == null ? ['tap'] : controlEvents.keys.take(6)))
  };
  final names = <String>{
    for (final key in preview.layout.allKeys)
      if (key.id != id && key.style['program']?['variable'] is String)
        key.style['program']['variable'] as String
  };
  var variableName = program['variable'] as String? ?? '';
  var nameRevision = 0;
  final document = LuaDocument(code);
  final draftKey = jsonEncode([screen ?? id, command, current]);
  List<Map> drafts() =>
      (rdEffects.option('luaDrafts') as List? ?? []).whereType<Map>().toList();
  final stored =
      drafts().where((item) => item['key'] == draftKey).firstOrNull?['program'];
  bool offerDraft = stored is Map &&
      stored['lua'] is String &&
      validProgram(stored, ControlPadSettings.validCommand);
  Timer? pendingDraft;
  void storeDraft({bool clear = false}) {
    pendingDraft?.cancel();
    final entries = drafts();
    final removed = entries.length;
    entries.removeWhere((item) => item['key'] == draftKey);
    if (!clear &&
        program.containsKey('lua') &&
        jsonEncode(program) != jsonEncode(current)) {
      entries.insert(
          0, {'key': draftKey, 'program': jsonDecode(jsonEncode(program))});
    } else if (removed == entries.length) {
      return;
    }
    rdEffects.set('luaDrafts', entries.take(5).toList());
  }

  void scheduleDraft() {
    if (offerDraft || !program.containsKey('lua')) return;
    pendingDraft?.cancel();
    pendingDraft = Timer(const Duration(milliseconds: 600), storeDraft);
  }

  final feedback = ValueNotifier<List<String>>([]);
  final recording = ControlRecording();
  void record(String message) {
    final now = DateTime.now().toString().substring(11, 19);
    feedback.value = ['$now  $message', ...feedback.value.take(29)];
  }

  document.addListener(() {
    if (code == document.text) return;
    code = document.text;
    if (program.containsKey('lua')) program['lua'] = code;
    scheduleDraft();
  });
  final trial = ValueNotifier<double>(0);
  var revision = 0;
  var trace = '点击或拖动试用 · 仅记录动作';
  return rdSheet<Map>(
      context: context,
      kind: RdSheetKind.editor,
      heightId: 'control-program',
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            final lua = program.containsKey('lua');
            void change(VoidCallback edit) => update(() {
                  edit();
                  scheduleDraft();
                  trial.value = 0;
                  revision++;
                  trace = '点击或拖动试用 · 仅记录动作';
                });
            document.readEvents = () => events.toSet();
            document.restoreEvents = (restored) {
              if (!ctx.mounted) return;
              change(() {
                events
                  ..clear()
                  ..addAll(restored);
                program['events'] = events.toList();
              });
            };
            Future<void> pick([Map? step]) async {
              final action = await _chooseAction(ctx,
                  keyboard: false,
                  grouped: true,
                  allowTargets: false,
                  programOnly: true);
              if (action == null || !ctx.mounted) return;
              change(() {
                if (step == null) {
                  steps.add({
                    'event': 'tap',
                    'command': action,
                    'delay': 0,
                    if (action == 'state:set') 'set': 1
                  });
                } else {
                  step['command'] = action;
                  if (action == 'state:set') step['set'] ??= 1;
                  if (stateActions.containsKey(action)) step['delay'] = 0;
                  if (action == 'state:toggle') step.remove('set');
                }
              });
            }

            String? check() {
              if (!lua) return null;
              for (final event in events) {
                try {
                  ControlFrame.evaluate(program, event, 0);
                } on FormatException catch (e) {
                  return rdText(controlEvents[event]!) + ' · ' + e.message;
                } on ArgumentError catch (e) {
                  return e.toString();
                }
              }
              return null;
            }

            void save() {
              final error = check();
              if (error != null) {
                record(error);
                update(() => trace = error);
                return;
              }
              Navigator.pop(ctx, program);
            }

            Future<void> moveStep(int from, int to) async {
              if (to < 0 || to >= steps.length || from == to) return;
              final order = List.generate(steps.length, (i) => i);
              order.insert(to, order.removeAt(from));
              final mapped = remapLuaActions(code,
                  List.generate(order.length, (i) => order.indexOf(i) + 1));
              bool sync = false;
              if (lua && RegExp(r'\baction\s*\(').hasMatch(luaCodeOnly(code))) {
                final choice = await showDialog<bool>(
                    context: ctx,
                    builder: (d) => AlertDialog(
                            scrollable: true,
                            title: Text(rdText('同步动作编号？')),
                            content: Text(
                                rdText('同步会更新 action(1) 这样的固定编号。动态计算的编号需要手动核对。')),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(d, false),
                                  child: Text(rdText('保留编号'))),
                              FilledButton(
                                  onPressed: () => Navigator.pop(d, true),
                                  child: Text(rdText('同步编号')))
                            ]));
                if (choice == null || !ctx.mounted) return;
                sync = choice;
              }
              if (sync && mapped.length > 8192) {
                update(() => trace = '同步后超过脚本长度限制，已取消移动');
                return;
              }
              change(() {
                steps.insert(to, steps.removeAt(from));
                if (sync) document.insert(mapped, start: 0, end: code.length);
              });
            }

            Widget stepRow(int i) {
              final Map step = steps[i];
              final local = stateActions.containsKey(step['command']);
              return RdExpandable(ObjectKey(step),
                  key: ObjectKey(step),
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                      (i + 1).toString() +
                          '  ' +
                          _controlLabel(preview.layout, step['command']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  subtitle: Text((lua
                          ? '动作编号 ' + (i + 1).toString()
                          : rdText(controlEvents[step['event']]!)) +
                      (local
                          ? ' · 仅本地'
                          : ' · 延迟 ' + step['delay'].toString() + ' ms')),
                  children: [
                    Row(children: [
                      TextButton(
                          onPressed: () => pick(step),
                          child: Text(rdText('更换动作'))),
                      const Spacer(),
                      IconButton(
                          tooltip: '上移',
                          onPressed: i == 0 ? null : () => moveStep(i, i - 1),
                          icon: const Icon(Icons.arrow_upward, size: 18)),
                      IconButton(
                          tooltip: '下移',
                          onPressed: i == steps.length - 1
                              ? null
                              : () => moveStep(i, i + 1),
                          icon: const Icon(Icons.arrow_downward, size: 18)),
                      IconButton(
                          tooltip: '删除',
                          onPressed: () => change(() => steps.removeAt(i)),
                          icon: const Icon(Icons.delete_outline, size: 18))
                    ]),
                    if (!lua && screen == null) ...[
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(rdText('触发')),
                          trailing: RdSelect(
                              value: step['event'],
                              options: controlEvents,
                              onChanged: (v) =>
                                  change(() => step['event'] = v))),
                    ],
                    for (final key in [
                      if (!lua) 'when',
                      if (step['command'] == 'state:set' || !lua && !local)
                        'set'
                    ])
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(key == 'when' ? '执行条件' : '执行后状态'),
                          trailing: RdSelect(
                              value: step[key]?.toString() ?? '-',
                              options: {
                                if (key == 'when' || !local)
                                  '-': key == 'when' ? '任意状态' : '保持原值',
                                for (int n = 0; n < 10; n++) '$n': '状态 $n'
                              },
                              onChanged: (v) =>
                                  change(() => step[key] = int.tryParse(v)))),
                    if (!local)
                      RdSlider(
                          stacked: true,
                          title: '执行前等待',
                          min: 0,
                          max: 5000,
                          unit: 'ms',
                          value: step['delay'].toDouble(),
                          onChanged: (v) =>
                              change(() => step['delay'] = v.round()))
                  ]);
            }

            final Map? indicator = program['indicator'];
            void setName(String name) => change(() {
                  variableName = name;
                  if (name.trim().isEmpty) {
                    program.remove('variable');
                    indicator?.remove('hide');
                  } else {
                    program['variable'] = name.trim();
                  }
                });
            Widget trialButton() => FittedBox(
                fit: BoxFit.scaleDown,
                child: ControlSurface(
                    key: ValueKey(revision),
                    program: program,
                    variable: trial,
                    recording: recording,
                    delay: preview.holdDelay,
                    trace: (s) {
                      if (ctx.mounted) {
                        record(s);
                        update(() => trace = s);
                      }
                    },
                    child: ValueListenableBuilder<double>(
                        valueListenable: trial,
                        builder: (_, value, __) => FloatingControlPad.preview(
                            settings: preview,
                            previewSlot: id,
                            previewIndicator: indicator?['value'] == value
                                ? indicator
                                : null))));
            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, inset),
                child: SafeArea(
                    top: false,
                    child: LayoutBuilder(
                        builder: (ctx, space) => Column(children: [
                              Row(children: [
                                TextButton(
                                    onPressed: () {
                                      if (!offerDraft) storeDraft(clear: true);
                                      Navigator.pop(ctx);
                                    },
                                    child: Text(rdText('取消'))),
                                Expanded(
                                    child: Center(
                                        child: Text(rdText('自定义行为'),
                                            style: RdStyle.panelTitle))),
                                TextButton(
                                    onPressed: validProgram(program,
                                            ControlPadSettings.validCommand)
                                        ? save
                                        : null,
                                    child: Text(rdText('完成')))
                              ]),
                              Expanded(
                                  child: _ControlPreview(
                                      height: 76,
                                      caption: trace,
                                      fields: ListView(children: [
                                        RdSection(
                                            '',
                                            [
                                              RdExpandable(
                                                'variable',
                                                tilePadding: EdgeInsets.zero,
                                                title: Text(rdText('状态联动')),
                                                subtitle: Text(
                                                    program['variable'] == null
                                                        ? '仅此按键'
                                                        : '共享 · ' +
                                                            program[
                                                                'variable']),
                                                children: [
                                                  RdInput(
                                                      key: ValueKey(
                                                          nameRevision),
                                                      initialValue:
                                                          variableName,
                                                      hint: '共享变量名，留空则独立',
                                                      maxLength: 32,
                                                      onChanged: setName),
                                                  if (names.isNotEmpty)
                                                    Wrap(spacing: 6, children: [
                                                      for (final name in names)
                                                        ActionChip(
                                                            label: Text(name),
                                                            onPressed: () {
                                                              nameRevision++;
                                                              setName(name);
                                                            })
                                                    ]),
                                                  Text(
                                                      rdText('同名按键共享当前会话的状态，初始值为 0。可在更换动作时选择「切换状态 0 / 1」。')),
                                                  RdSwitchTile(
                                                      title: Text(
                                                          rdText('根据状态改变外观')),
                                                      value: indicator != null,
                                                      onChanged: (v) =>
                                                          change(() {
                                                            if (v) {
                                                              program[
                                                                  'indicator'] = {
                                                                'value': 1,
                                                                'color':
                                                                    0xff255743
                                                              };
                                                            } else {
                                                              program.remove(
                                                                  'indicator');
                                                            }
                                                          })),
                                                  if (indicator != null) ...[
                                                    ListTile(
                                                        contentPadding:
                                                            EdgeInsets.zero,
                                                        title:
                                                            Text(rdText('生效状态')),
                                                        trailing: RdSelect(
                                                            value: indicator[
                                                                    'value']
                                                                .toString(),
                                                            options: {
                                                              for (int n = 0;
                                                                  n < 10;
                                                                  n++)
                                                                '$n': '状态 $n'
                                                            },
                                                            onChanged: (v) => change(
                                                                () => indicator[
                                                                        'value'] =
                                                                    int.parse(
                                                                        v)))),
                                                    ListTile(
                                                        contentPadding:
                                                            EdgeInsets.zero,
                                                        title: Text(rdText('底色')),
                                                        trailing: RdSelect(
                                                            value: indicator[
                                                                        'color']
                                                                    ?.toString() ??
                                                                '',
                                                            options: {
                                                              '': '原样',
                                                              for (final e
                                                                  in const {
                                                                0xff255743:
                                                                    '松绿',
                                                                0xff305885:
                                                                    '蓝色',
                                                                0xff95571c:
                                                                    '琥珀',
                                                                0xff923f4a: '暗红'
                                                              }.entries)
                                                                e.key.toString():
                                                                    e.value
                                                            },
                                                            onChanged: (v) => change(
                                                                () => indicator[
                                                                        'color'] =
                                                                    int.tryParse(
                                                                        v)))),
                                                    ListTile(
                                                        contentPadding:
                                                            EdgeInsets.zero,
                                                        title: Text(rdText('图标')),
                                                        trailing: RdSelect(
                                                            value: indicator[
                                                                    'icon'] ??
                                                                '',
                                                            icons: padIcons,
                                                            options: {
                                                              '': '原样',
                                                              for (final name
                                                                  in padIcons
                                                                      .keys)
                                                                name: name
                                                            },
                                                            onChanged: (v) => change(
                                                                () => indicator[
                                                                    'icon'] = v
                                                                        .isEmpty
                                                                    ? null
                                                                    : v))),
                                                    if (program[
                                                                'variable'] !=
                                                            null &&
                                                        preview.layout
                                                                .owner(id) ==
                                                            null)
                                                      RdSwitchTile(
                                                          title: Text(
                                                              rdText('其他状态下隐藏')),
                                                          value: indicator[
                                                                  'hide'] ==
                                                              true,
                                                          onChanged: (v) => change(
                                                              () => indicator[
                                                                  'hide'] = v)),
                                                  ]
                                                ],
                                              ),
                                              if (offerDraft)
                                                Wrap(
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      Text(rdText('有未保存的脚本')),
                                                      TextButton(
                                                          onPressed:
                                                              () => change(() {
                                                                    offerDraft =
                                                                        false;
                                                                    final restored =
                                                                        jsonDecode(jsonEncode(stored))
                                                                            as Map;
                                                                    steps
                                                                      ..clear()
                                                                      ..addAll(
                                                                          restored[
                                                                              'steps']);
                                                                    program
                                                                      ..clear()
                                                                      ..addAll(
                                                                          restored);
                                                                    program['steps'] =
                                                                        steps;
                                                                    events
                                                                      ..clear()
                                                                      ..addAll((restored['events'] as List?)?.cast<
                                                                              String>() ??
                                                                          controlEvents
                                                                              .keys);
                                                                    variableName =
                                                                        restored['variable'] ??
                                                                            '';
                                                                    nameRevision++;
                                                                    document.text =
                                                                        restored[
                                                                            'lua'];
                                                                  }),
                                                          child: Text(
                                                              rdText('恢复草稿'))),
                                                      TextButton(
                                                          onPressed: () {
                                                            storeDraft(
                                                                clear: true);
                                                            update(() =>
                                                                offerDraft =
                                                                    false);
                                                          },
                                                          child:
                                                              Text(rdText('丢弃'))),
                                                    ]),
                                              RdSegments(
                                                  options: const [
                                                    '动作序列',
                                                    'Lua 脚本'
                                                  ],
                                                  index: lua ? 1 : 0,
                                                  select: (mode) => change(() {
                                                        if (mode == 1) {
                                                          program['events'] =
                                                              events.toList();
                                                          program['lua'] = code;
                                                        } else {
                                                          program
                                                              .remove('events');
                                                          program.remove('lua');
                                                        }
                                                      })),
                                              if (lua) ...[
                                                if (screen == null)
                                                  Builder(
                                                      builder: (anchor) =>
                                                          ListTile(
                                                              title: Text(
                                                                  rdText('载入脚本示例')),
                                                              trailing:
                                                                  const Icon(Icons
                                                                      .expand_more),
                                                              onTap: () async {
                                                                final samples =
                                                                    <String,
                                                                        (
                                                                  String,
                                                                  List<String>,
                                                                  String
                                                                )>{
                                                                  if (steps
                                                                      .isNotEmpty)
                                                                    'tap': (
                                                                      '点击切换状态并执行动作 1',
                                                                      ['tap'],
                                                                      _sampleScript
                                                                    ),
                                                                  'move': (
                                                                    '拖动定位光点',
                                                                    ['move'],
                                                                    'circle(x, y, 0.09, 0xff65daab)'
                                                                  ),
                                                                  'hold': (
                                                                    '长按缩小，松开复原',
                                                                    [
                                                                      'hold',
                                                                      'release'
                                                                    ],
                                                                    'if event == "hold" then\n  transform(0, 0, 0.80, 0)\nelse\n  transform(0, 0, 1, 0)\nend\nanimate(140, 1)'
                                                                  ),
                                                                  if (steps
                                                                      .isNotEmpty)
                                                                    'double': (
                                                                      '双击执行动作',
                                                                      [
                                                                        'double'
                                                                      ],
                                                                      'if event == "double" then\n  action(1)\nend'
                                                                    ),
                                                                  'light': (
                                                                    '状态指示灯',
                                                                    ['tap'],
                                                                    'remember(1 - state)\nif state == 1 then\n  circle(0.8, 0.2, 0.1, 0xff65daab)\nend'
                                                                  ),
                                                                  'press': (
                                                                    '按压反馈',
                                                                    [
                                                                      'hold',
                                                                      'release'
                                                                    ],
                                                                    'if event == "hold" then\n  transform(0, 0, 0.9, 0.1)\nend\nanimate(160, 2)'
                                                                  ),
                                                                  'shared': (
                                                                    '共享状态切换',
                                                                    ['tap'],
                                                                    '-- 在状态联动中为多个按键填写相同的变量名\nremember(1 - state)'
                                                                  )
                                                                };
                                                                final sample =
                                                                    await rdAnchoredChoice(
                                                                        anchor,
                                                                        {
                                                                      for (final e
                                                                          in samples
                                                                              .entries)
                                                                        e.key: e
                                                                            .value
                                                                            .$1
                                                                    });
                                                                if (sample ==
                                                                        null ||
                                                                    !ctx.mounted)
                                                                  return;
                                                                if (code.isNotEmpty &&
                                                                    code !=
                                                                        _sampleScript &&
                                                                    !await _confirmLayout(
                                                                        ctx,
                                                                        '替换当前脚本？',
                                                                        '示例将替换脚本内容和触发手势，保留动作列表。'))
                                                                  return;
                                                                if (!ctx
                                                                    .mounted)
                                                                  return;
                                                                final item =
                                                                    samples[
                                                                        sample]!;
                                                                document.replaceExample(
                                                                    item.$3,
                                                                    item.$2
                                                                        .toSet());
                                                              })),
                                                if (screen != null)
                                                  Text(rdText('每次识别到画面手势时触发一次 tap 事件。'),
                                                      style: RdStyle.hint(ctx))
                                                else
                                                  Wrap(
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      children: [
                                                        for (final event
                                                            in controlEvents
                                                                .entries)
                                                          RdMultiSelect(
                                                              label: Text(
                                                                  rdText(event.value)),
                                                              selected: events
                                                                  .contains(
                                                                      event
                                                                          .key),
                                                              onSelected:
                                                                  (v) => change(
                                                                          () {
                                                                        if (v) {
                                                                          events
                                                                              .add(event.key);
                                                                        } else if (events.length >
                                                                            1) {
                                                                          events
                                                                              .remove(event.key);
                                                                        }
                                                                        program['events'] =
                                                                            events.toList();
                                                                      }))
                                                      ]),
                                                RdCodeEditor(
                                                    document: document,
                                                    steps: steps,
                                                    feedback: feedback,
                                                    recording: recording,
                                                    events: events,
                                                    actions: [
                                                      for (final step in steps)
                                                        _controlLabel(
                                                            preview.layout,
                                                            step['command'])
                                                    ],
                                                    check: check,
                                                    preview: (_) =>
                                                        Column(children: [
                                                          Expanded(
                                                              child: Center(
                                                                  child:
                                                                      trialButton())),
                                                          ValueListenableBuilder<
                                                                  List<String>>(
                                                              valueListenable:
                                                                  feedback,
                                                              builder: (_, items, __) => Text(
                                                                  items.firstOrNull ??
                                                                      '点击试用',
                                                                  style: RdStyle
                                                                      .caption,
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis))
                                                        ])),
                                                ValueListenableBuilder<
                                                        List<String>>(
                                                    valueListenable: feedback,
                                                    builder: (_, items, __) =>
                                                        RdExpandable('trace',
                                                            title: Text(
                                                                rdText('运行反馈')),
                                                            children: [
                                                              TextButton(
                                                                  onPressed: () =>
                                                                      feedback.value =
                                                                          [],
                                                                  child:
                                                                      Text(
                                                                          rdText('清空'))),
                                                              for (final item
                                                                  in items)
                                                                SelectableText(
                                                                    item,
                                                                    style: RdStyle
                                                                        .caption)
                                                            ])),
                                              ] else
                                                Text(
                                                    rdText('初始状态为 0。每次手势按列表顺序判断条件并更新状态。')),
                                            ],
                                            inset: 10),
                                        RdSection(
                                            lua ? '动作列表' : '动作序列',
                                            [
                                              if (lua)
                                                ReorderableListView.builder(
                                                    shrinkWrap: true,
                                                    physics:
                                                        const NeverScrollableScrollPhysics(),
                                                    buildDefaultDragHandles:
                                                        false,
                                                    itemCount: steps.length,
                                                    onReorder: (from, to) =>
                                                        moveStep(
                                                            from,
                                                            to > from
                                                                ? to - 1
                                                                : to),
                                                    itemBuilder:
                                                        (_, i) => Row(
                                                                key: ObjectKey(
                                                                    steps[i]),
                                                                children: [
                                                                  Expanded(
                                                                      child:
                                                                          stepRow(
                                                                              i)),
                                                                  ReorderableDragStartListener(
                                                                      index: i,
                                                                      child: const Padding(
                                                                          padding: EdgeInsets.all(
                                                                              8),
                                                                          child: Icon(
                                                                              Icons.drag_handle,
                                                                              size: 20)))
                                                                ]))
                                              else
                                                for (int i = 0;
                                                    i < steps.length;
                                                    i++)
                                                  stepRow(i),
                                              if (steps.length < 16)
                                                TextButton.icon(
                                                    onPressed: () => pick(),
                                                    icon: const Icon(Icons.add),
                                                    label: Text(rdText('添加动作'))),
                                              if (current != null)
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, <String,
                                                                dynamic>{}),
                                                    child:
                                                        Text(rdText('恢复普通手势'))),
                                              if (inset > 0 ||
                                                  space.maxHeight < 200)
                                                Text(trace),
                                            ],
                                            inset: 8)
                                      ]),
                                      child: trialButton()))
                            ]))));
          })).then((result) {
    if (result != null) {
      storeDraft(clear: true);
    } else if (pendingDraft?.isActive == true) {
      storeDraft();
    }
    return result;
  }).whenComplete(() {
    pendingDraft?.cancel();
    recording.stop();
    trial.dispose();
    document.dispose();
    feedback.dispose();
  });
}

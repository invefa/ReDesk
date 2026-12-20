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
    ControlPadSettings preview, int id) async {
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
        (current?['lua'] == null ? ['tap'] : controlEvents.keys))
  };
  final names = <String>{
    for (final key in preview.layout.allKeys)
      if (key.id != id && key.style['program']?['variable'] is String)
        key.style['program']['variable'] as String
  };
  var variableName = program['variable'] as String? ?? '';
  var nameRevision = 0;
  var codeRevision = 0;
  final trial = ValueNotifier<double>(0);
  var revision = 0;
  var trace = '点击或拖动试用 · 仅记录动作';
  return rdSheet<Map>(
      context: context,
      kind: RdSheetKind.editor,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            final lua = program.containsKey('lua');
            void change(VoidCallback edit) => update(() {
                  edit();
                  trial.value = 0;
                  revision++;
                  trace = '点击或拖动试用 · 仅记录动作';
                });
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

            void save() {
              if (lua) {
                for (final event in events) {
                  try {
                    ControlFrame.evaluate(program, event, 0);
                  } on FormatException catch (e) {
                    update(
                        () => trace = '${controlEvents[event]} · ${e.message}');
                    return;
                  } on ArgumentError catch (e) {
                    update(() => trace = e.toString());
                    return;
                  }
                }
              }
              Navigator.pop(ctx, program);
            }

            void moveStep(int from, int to) {
              if (to < 0 || to >= steps.length || from == to) return;
              final step = steps.removeAt(from);
              steps.insert(to, step);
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
                          : controlEvents[step['event']]!) +
                      (local
                          ? ' · 仅本地'
                          : ' · 延迟 ' + step['delay'].toString() + ' ms')),
                  children: [
                    Row(children: [
                      TextButton(
                          onPressed: () => pick(step),
                          child: const Text('更换动作')),
                      const Spacer(),
                      IconButton(
                          tooltip: '上移',
                          onPressed: i == 0
                              ? null
                              : () => change(() => moveStep(i, i - 1)),
                          icon: const Icon(Icons.arrow_upward, size: 18)),
                      IconButton(
                          tooltip: '下移',
                          onPressed: i == steps.length - 1
                              ? null
                              : () => change(() => moveStep(i, i + 1)),
                          icon: const Icon(Icons.arrow_downward, size: 18)),
                      IconButton(
                          tooltip: '删除',
                          onPressed: () => change(() => steps.removeAt(i)),
                          icon: const Icon(Icons.delete_outline, size: 18))
                    ]),
                    if (!lua) ...[
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('触发'),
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
            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, inset),
                child: SafeArea(
                    top: false,
                    child: LayoutBuilder(
                        builder: (ctx, space) => Column(children: [
                              Row(children: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('取消')),
                                const Expanded(
                                    child: Center(
                                        child: Text('自定义行为',
                                            style: RdStyle.panelTitle))),
                                TextButton(
                                    onPressed: validProgram(program,
                                            ControlPadSettings.validCommand)
                                        ? save
                                        : null,
                                    child: const Text('完成'))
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
                                                title: const Text('状态联动'),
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
                                                  const Text(
                                                      '同名按键共享当前会话的状态，初始值为 0。可在更换动作时选择「切换状态 0 / 1」。'),
                                                  RdSwitchTile(
                                                      title: const Text(
                                                          '根据状态改变外观'),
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
                                                            const Text('生效状态'),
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
                                                        title: const Text('底色'),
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
                                                        title: const Text('图标'),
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
                                                          title: const Text(
                                                              '其他状态下隐藏'),
                                                          value: indicator[
                                                                  'hide'] ==
                                                              true,
                                                          onChanged: (v) => change(
                                                              () => indicator[
                                                                  'hide'] = v)),
                                                  ]
                                                ],
                                              ),
                                              RdSwitchTile(
                                                  title:
                                                      const Text('使用 Lua 脚本'),
                                                  value: lua,
                                                  onChanged: (v) => change(() {
                                                        if (v) {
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
                                                Builder(
                                                    builder: (anchor) =>
                                                        ListTile(
                                                            title: const Text(
                                                                '载入脚本示例'),
                                                            trailing:
                                                                const Icon(Icons
                                                                    .expand_more),
                                                            onTap: () async {
                                                              final sample =
                                                                  await rdAnchoredChoice(
                                                                      anchor, {
                                                                if (steps
                                                                    .isNotEmpty)
                                                                  'tap':
                                                                      '点击切换状态并执行动作 1',
                                                                'move':
                                                                    '拖动定位光点',
                                                                'hold':
                                                                    '长按缩小，松开复原'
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
                                                              if (!ctx.mounted)
                                                                return;
                                                              change(() {
                                                                events
                                                                  ..clear()
                                                                  ..add(sample);
                                                                if (sample ==
                                                                    'hold')
                                                                  events.add(
                                                                      'release');
                                                                code = switch (
                                                                    sample) {
                                                                  'move' =>
                                                                    'circle(x, y, 0.09, 0xff65daab)',
                                                                  'hold' =>
                                                                    '''if event == "hold" then
  transform(0, 0, 0.80, 0)
else
  transform(0, 0, 1, 0)
end
animate(140, 1)''',
                                                                  _ =>
                                                                    _sampleScript
                                                                };
                                                                program['events'] =
                                                                    events
                                                                        .toList();
                                                                program['lua'] =
                                                                    code;
                                                                codeRevision++;
                                                              });
                                                            })),
                                                Wrap(spacing: 6, children: [
                                                  for (final event
                                                      in controlEvents.entries)
                                                    RdMultiSelect(
                                                        label:
                                                            Text(event.value),
                                                        selected:
                                                            events.contains(
                                                                event.key),
                                                        onSelected: (v) =>
                                                            change(() {
                                                              if (v) {
                                                                events.add(
                                                                    event.key);
                                                              } else if (events
                                                                      .length >
                                                                  1) {
                                                                events.remove(
                                                                    event.key);
                                                              }
                                                              program['events'] =
                                                                  events
                                                                      .toList();
                                                            }))
                                                ]),
                                                RdInput(
                                                    key: ValueKey(
                                                        'lua-$codeRevision'),
                                                    initialValue: code,
                                                    maxLines: 8,
                                                    maxLength: 8192,
                                                    type:
                                                        TextInputType.multiline,
                                                    onChanged: (v) =>
                                                        change(() {
                                                          code = v;
                                                          program['lua'] = v;
                                                        })),
                                                const RdExpandable('api',
                                                    title: Text('脚本接口'),
                                                    children: [
                                                      SelectableText(
                                                          'event 为 tap、double、hold、move、secondDrag 或 release。secondDrag 在主指长按后由另一指移动触发。x、y 是 0 到 1 的相对位置。state 初值为 0，remember(n) 保存新值。\naction(n) 调用下方第 n 项，编号从 1 开始。调整顺序后请核对编号。\ncircle(x,y,r,ARGB) · rect(x,y,w,h,圆角,ARGB)\ntransform(x,y,缩放,弧度) · animate(毫秒,曲线)\n曲线 0 线性、1 减速、2 缓入缓出。')
                                                    ])
                                              ] else
                                                const Text(
                                                    '初始状态为 0。每次手势按列表顺序判断条件并更新状态。'),
                                            ],
                                            inset: 10),
                                        RdSection(
                                            '动作序列',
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
                                                        change(() {
                                                          if (to > from) to--;
                                                          moveStep(from, to);
                                                        }),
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
                                                    label: const Text('添加动作')),
                                              if (current != null)
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, <String,
                                                                dynamic>{}),
                                                    child:
                                                        const Text('恢复普通手势')),
                                              if (inset > 0 ||
                                                  space.maxHeight < 200)
                                                Text(trace),
                                            ],
                                            inset: 8)
                                      ]),
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: ControlSurface(
                                              key: ValueKey(revision),
                                              program: program,
                                              variable: trial,
                                              delay: preview.holdDelay,
                                              trace: (s) =>
                                                  update(() => trace = s),
                                              child: ValueListenableBuilder<
                                                      double>(
                                                  valueListenable: trial,
                                                  builder: (_, value, __) =>
                                                      FloatingControlPad.preview(
                                                          settings: preview,
                                                          previewSlot: id,
                                                          previewIndicator:
                                                              indicator?['value'] ==
                                                                      value
                                                                  ? indicator
                                                                  : null))))))
                            ]))));
          })).whenComplete(trial.dispose);
}

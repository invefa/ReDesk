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
                  steps.add({'event': 'tap', 'command': action, 'delay': 0});
                } else {
                  step['command'] = action;
                }
              });
            }

            void save() {
              if (lua) {
                try {
                  ControlFrame.evaluate(program, 'tap', 0);
                } on FormatException catch (e) {
                  update(() => trace = e.message);
                  return;
                } on ArgumentError catch (e) {
                  update(() => trace = e.toString());
                  return;
                }
              }
              Navigator.pop(ctx, program);
            }

            Widget stepRow(int i) {
              final Map step = steps[i];
              return ExpansionTile(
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
                      ' · 延迟 ' +
                      step['delay'].toString() +
                      ' ms'),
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
                              : () => change(
                                  () => steps.insert(i - 1, steps.removeAt(i))),
                          icon: const Icon(Icons.arrow_upward, size: 18)),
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
                      for (final key in ['when', 'set'])
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(key == 'when' ? '执行条件' : '执行后状态'),
                            trailing: RdSelect(
                                value: step[key]?.toString() ?? '-',
                                options: {
                                  '-': key == 'when' ? '任意状态' : '保持原值',
                                  for (int n = 0; n < 10; n++) '$n': '状态 $n'
                                },
                                onChanged: (v) =>
                                    change(() => step[key] = int.tryParse(v))))
                    ],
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

            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, inset),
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
                                  child: ListView(children: [
                                RdSwitchTile(
                                    title: const Text('使用 Lua 脚本'),
                                    value: lua,
                                    onChanged: (v) => change(() {
                                          if (v) {
                                            program['events'] = events.toList();
                                            program['lua'] = code;
                                          } else {
                                            program.remove('events');
                                            program.remove('lua');
                                          }
                                        })),
                                if (lua) ...[
                                  Wrap(spacing: 6, children: [
                                    for (final event in controlEvents.entries)
                                      FilterChip(
                                          label: Text(event.value),
                                          selected: events.contains(event.key),
                                          onSelected: (v) => change(() {
                                                if (v) {
                                                  events.add(event.key);
                                                } else if (events.length > 1) {
                                                  events.remove(event.key);
                                                }
                                                program['events'] =
                                                    events.toList();
                                              }))
                                  ]),
                                  RdInput(
                                      initialValue: code,
                                      maxLines: 8,
                                      maxLength: 8192,
                                      type: TextInputType.multiline,
                                      onChanged: (v) => change(() {
                                            code = v;
                                            program['lua'] = v;
                                          })),
                                  const ExpansionTile(
                                      title: Text('脚本接口'),
                                      children: [
                                        SelectableText(
                                            'event 为 tap、double、hold、move 或 release。x、y 是 0 到 1 的相对位置。state 初值为 0，remember(n) 保存新值。\naction(n) 调用下方第 n 项，编号从 1 开始。调整顺序后请核对编号。\ncircle(x,y,r,ARGB) · rect(x,y,w,h,圆角,ARGB)\ntransform(x,y,缩放,弧度) · animate(毫秒,曲线)\n曲线 0 线性、1 减速、2 缓入缓出。')
                                      ])
                                ] else
                                  const Text('初始状态为 0。每次手势按列表顺序判断条件并更新状态。'),
                                for (int i = 0; i < steps.length; i++)
                                  stepRow(i),
                                if (steps.length < 16)
                                  TextButton.icon(
                                      onPressed: () => pick(),
                                      icon: const Icon(Icons.add),
                                      label: const Text('添加动作')),
                                if (current != null)
                                  TextButton(
                                      onPressed: () => Navigator.pop(
                                          ctx, <String, dynamic>{}),
                                      child: const Text('恢复普通手势')),
                                if (inset > 0 || space.maxHeight < 200)
                                  Text(trace),
                              ])),
                              if (inset == 0 && space.maxHeight >= 200) ...[
                                const Divider(),
                                SizedBox(
                                    height: 76,
                                    child: Center(
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: ControlSurface(
                                                key: ValueKey(revision),
                                                program: program,
                                                delay: preview.holdDelay,
                                                trace: (s) =>
                                                    update(() => trace = s),
                                                child:
                                                    FloatingControlPad.preview(
                                                        settings: preview,
                                                        previewSlot: id))))),
                                Text(trace,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.bodySmall),
                                const SizedBox(height: 8)
                              ]
                            ]))));
          }));
}

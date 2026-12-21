part of 'session_controls.dart';

class ScreenBindingsPage extends StatefulWidget {
  const ScreenBindingsPage({super.key});
  @override
  State<ScreenBindingsPage> createState() => _ScreenBindingsState();
}

class _ScreenBindingsState extends State<ScreenBindingsPage> {
  bool touch = false;
  String feedback = '在这里试用手势';
  final pad = ControlPadSettings.instance;
  Map get data => screenBindings(touch);
  void save(String key, Object? value) {
    final changed = {...data};
    if (value == null) {
      changed.remove(key);
    } else {
      changed[key] = value;
    }
    rdEffects.set(screenKey(touch), changed);
    setState(() => feedback = '在这里试用手势');
  }

  String label(String name) {
    final value = data[name];
    if (value is Map) return value.containsKey('lua') ? 'Lua 脚本' : '动作序列';
    final fallback = {
      'tap': TouchGestureSettings.instance.tapAction.name,
      'hold': TouchGestureSettings.instance.longPressAction.name,
      'double': 'repeat',
      'tapHold': 'pressLeft',
      'tapDrag': 'pressLeft',
      'holdDrag': 'continue',
      'secondDrag': 'move',
      'two': 'right'
    };
    final command = value ?? fallback[name];
    return const {
          'off': '无操作',
          'repeat': '连续点击',
          'pressLeft': '按住左键',
          'pressRight': '按住右键',
          'pressMiddle': '按住中键',
          'move': '移动鼠标',
          'continue': '延续长按'
        }[command] ??
        _controlLabel(pad.layout, command);
  }

  Future<void> choose(BuildContext anchor, String name) async {
    final options = {
      'default': '跟随默认设置',
      if (['hold', 'tapHold', 'tapDrag', 'holdDrag'].contains(name)) ...{
        'pressLeft': '按住左键',
        'pressRight': '按住右键',
        'pressMiddle': '按住中键'
      },
      if (name != 'secondDrag') ...{'action': '选择动作', 'program': '动作序列与 Lua'},
      'off': '无操作'
    };
    final choice = await rdAnchoredChoice(anchor, options,
        selected: data[name] is Map ? 'program' : data[name] ?? 'default');
    if (!mounted || choice == null) return;
    if (choice == 'action') {
      final action =
          await _chooseAction(context, keyboard: false, grouped: true);
      if (mounted && action != null) save(name, action);
    } else if (choice == 'program') {
      final preview = ControlPadSettings()
        ..layout = (ControlLayout()..addMouse());
      final current = data[name];
      final result = await _editProgram(
          context, current is Map ? current : null, 'left', preview, 0,
          screen: screenKey(touch) + name);
      if (mounted && result != null) save(name, result.isEmpty ? null : result);
    } else {
      save(name, choice == 'default' ? null : choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget slider(String key, String title, int initial, int min, int max) =>
        RdSlider(
            stacked: true,
            title: title,
            min: min.toDouble(),
            max: max.toDouble(),
            unit: key == 'slop' ? 'dp' : 'ms',
            value: (data[key] as num? ?? initial).toDouble(),
            onChanged: (v) => save(key, v.round()));
    return Scaffold(
        appBar: AppBar(title: const Text('画面手势'), actions: [
          IconButton(
              tooltip: '恢复当前模式',
              icon: const Icon(Icons.restore_rounded),
              onPressed: () async {
                if (await _confirmLayout(
                        context, '恢复画面手势？', '当前模式的自定义动作和识别设置将被清除。') &&
                    mounted) {
                  rdEffects.set(screenKey(touch), null);
                  setState(() => feedback = '在这里试用手势');
                }
              })
        ]),
        body: ListView(children: [
          Padding(
              padding: const EdgeInsets.all(16),
              child: RdSegments(
                  options: const ['鼠标模式', '触摸模式'],
                  index: touch ? 1 : 0,
                  select: (v) => setState(() {
                        touch = v == 1;
                        feedback = '在这里试用手势';
                      }))),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: RawGestureDetector(
                  key: ValueKey(touch),
                  behavior: HitTestBehavior.opaque,
                  gestures: {
                    ScreenGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                                ScreenGestureRecognizer>(
                            () => ScreenGestureRecognizer(), (r) {
                      r
                        ..settings = data
                        ..emit = (name, p, d, us) {
                          if (mounted && screenLabels.containsKey(name))
                            setState(() => feedback =
                                '${screenLabels[name]} · ${label(name)} · ${us ~/ 1000} ms');
                        };
                    })
                  },
                  child: Container(
                      height: 122,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(15)),
                      child: Text(feedback, style: RdStyle.caption)))),
          RdSection('动作', [
            for (final entry in screenLabels.entries)
              Builder(
                  builder: (anchor) => ListTile(
                      title: Text(entry.value),
                      subtitle: Text(label(entry.key)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => choose(anchor, entry.key)))
          ]),
          RdSection(
              '识别设置',
              [
                ListTile(
                    title: const Text('点击策略'),
                    trailing: RdSelect(
                        value: data['strategy'] ?? 'auto',
                        options: const {
                          'auto': '自动',
                          'instant': '即时',
                          'exclusive': '独占'
                        },
                        onChanged: (v) => save('strategy', v))),
                slider(
                    'holdMs', '长按时长', pad.holdDelay.inMilliseconds, 150, 1200),
                slider(
                    'interval',
                    '连击间隔',
                    data['double'] != null && data['double'] != 'repeat'
                        ? 250
                        : 150,
                    100,
                    500),
                slider('slop', '移动容差', 10, 2, 18)
              ],
              inset: 14)
        ]));
  }
}

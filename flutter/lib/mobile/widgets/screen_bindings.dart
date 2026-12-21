part of 'session_controls.dart';

class ScreenBindingsPage extends StatefulWidget {
  const ScreenBindingsPage({super.key});
  @override
  State<ScreenBindingsPage> createState() => _ScreenBindingsState();
}

class _ScreenBindingsState extends State<ScreenBindingsPage> {
  static const strategies = {
    'auto': '自动',
    'instant': '即时响应',
    'exclusive': '优先组合手势'
  };
  bool touch = false;
  String feedback = '在这里试用手势';
  final pad = ControlPadSettings.instance;
  Map get data => screenBindings(touch);
  void save(String key, Object? value) {
    final changed = {...data};
    if (changed.containsKey('interval')) {
      final old = changed.remove('interval');
      changed.putIfAbsent('comboMs', () => (old as num).round().clamp(40, 300));
      changed.putIfAbsent(
          'doubleMs', () => (old as num).round().clamp(100, 500));
    }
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
      'default': '使用默认动作',
      if (name != 'secondDrag') ...{
        'left': '左键',
        'middle': '中键',
        'right': '右键'
      },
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
            title: rdText(title),
            min: min.toDouble(),
            max: max.toDouble(),
            unit: key.toLowerCase().endsWith('slop') ? 'dp' : 'ms',
            value: (data[key] as num? ?? initial)
                .toDouble()
                .clamp(min.toDouble(), max.toDouble()),
            onReset: data.containsKey(key) ||
                    data.containsKey('interval') &&
                        (key == 'comboMs' || key == 'doubleMs')
                ? () => save(key, null)
                : null,
            onChanged: (v) => save(key, v.round()));
    return Scaffold(
        appBar: AppBar(title: Text(rdText('画面手势')), actions: [
          IconButton(
              tooltip: rdText('恢复当前模式'),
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
                  options: [rdText(rdText('鼠标模式')), rdText(rdText('触摸模式'))],
                  index: touch ? 1 : 0,
                  select: (v) => setState(() {
                        touch = v == 1;
                        feedback = '在这里试用手势';
                      }))),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: RdTrialCanvas(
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
                                    '${rdText(screenLabels[name]!)} · ${rdText(label(name))}\n' +
                                        (r.gap > 0
                                            ? (rdEnglish ? 'Gap ' : '间隔 ') +
                                                r.gap.toString() +
                                                ' ms'
                                            : (rdEnglish ? 'Time ' : '用时 ') +
                                                (us ~/ 1000).toString() +
                                                ' ms') +
                                        (rdEnglish ? ' · Moved ' : ' · 移动 ') +
                                        r.distance.round().toString() +
                                        ' dp');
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
                          child: Text(rdText(feedback),
                              textAlign: TextAlign.center,
                              style: RdStyle.caption))))),
          for (final multi in [false, true])
            RdSection(multi ? '多指操作' : '单指操作', [
              for (final entry in screenLabels.entries)
                if (['two', 'secondDrag'].contains(entry.key) == multi)
                  RdValueRow(
                      title: entry.value,
                      value: label(entry.key),
                      onTap: (anchor) => choose(anchor, entry.key))
            ]),
          RdSection(
              '识别设置',
              [
                RdValueRow(
                    title: '点击策略',
                    hint: switch (data['strategy']) {
                      'instant' => '抬手立即单击，后续组合手势保留首次点击',
                      'exclusive' => '始终等到组合手势判定结束',
                      _ => '按已启用的组合手势决定等待时间'
                    },
                    value: strategies[data['strategy']] ?? '自动',
                    onTap: (anchor) async {
                      final value = await rdAnchoredChoice(anchor, strategies,
                          selected: data['strategy'] ?? 'auto');
                      if (mounted && value != null) save('strategy', value);
                    }),
                RdExpandable('screenTimings',
                    title: Text(rdText('时间与距离')),
                    children: [
                      slider('comboMs', '单击后再次按下间隔', data['interval'] ?? 100,
                          40, 300),
                      slider('doubleMs', '双击间隔', data['interval'] ?? 250, 100,
                          500),
                      slider('holdMs', '长按时长', pad.holdDelay.inMilliseconds,
                          100, 1200),
                      slider(
                          'comboHoldMs',
                          '单击后长按时长',
                          data['holdMs'] ?? pad.holdDelay.inMilliseconds,
                          80,
                          1200),
                      slider('twoMs', '双指轻点最长时间', 250, 80, 500),
                      slider('twoGap', '双指按下时间差', 100, 30, 300),
                      slider('slop', '单击移动容差', 8, 2, 24),
                      slider('pairSlop', '连击位置容差', 36, 8, 96),
                      slider('dragSlop', '拖动起始距离', 6, 2, 24),
                    ])
              ],
              inset: 14)
        ]));
  }
}

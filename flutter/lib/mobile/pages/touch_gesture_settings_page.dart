import '../ui/menu.dart';
import 'mobile_keyboard_shortcuts_page.dart';
import '../ui/toolbar_actions.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import '../widgets/rd_ui.dart';
import '../widgets/session_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/gesture_labels.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/gesture_model.dart';
import 'package:flutter_hbb/models/pointer_follow_settings.dart';
import 'package:flutter_hbb/models/toolbar_settings.dart';
import 'package:settings_ui/settings_ui.dart';

class TouchGestureSettingsPage extends StatefulWidget {
  const TouchGestureSettingsPage(
      {Key? key,
      this.section,
      this.settings,
      this.toolbarSettings,
      this.controlPadSettings,
      this.pointerFollowSettings})
      : super(key: key);

  final String? section;
  final TouchGestureSettings? settings;
  final ToolbarSettings? toolbarSettings;
  final ControlPadSettings? controlPadSettings;
  final PointerFollowSettings? pointerFollowSettings;

  @override
  State<TouchGestureSettingsPage> createState() =>
      _TouchGestureSettingsPageState();
}

class _TouchGestureSettingsPageState extends State<TouchGestureSettingsPage> {
  TouchGestureSettings get _settings =>
      widget.settings ?? TouchGestureSettings.instance;
  ToolbarSettings get _toolbar =>
      widget.toolbarSettings ?? ToolbarSettings.instance;
  ControlPadSettings get _controlPad =>
      widget.controlPadSettings ?? ControlPadSettings.instance;
  PointerFollowSettings get _pointerFollow =>
      widget.pointerFollowSettings ?? PointerFollowSettings.instance;

  String _fingersLabel(int count) {
    switch (count) {
      case 0:
        return translateGesture('Off');
      case 2:
        return translateGesture('Two fingers');
      case 4:
        return translateGesture('Four fingers');
      default:
        return translateGesture('Three fingers');
    }
  }

  String _mouseLabel(GestureTapAction action) {
    switch (action) {
      case GestureTapAction.left:
        return translateGesture('Left Mouse');
      case GestureTapAction.right:
        return translateGesture('Right Mouse');
      case GestureTapAction.middle:
        return translateGesture('Middle Mouse');
    }
  }

  String _longPressLabel(GestureLongPressAction action) {
    switch (action) {
      case GestureLongPressAction.right:
        return translateGesture('Right Mouse');
      case GestureLongPressAction.middle:
        return translateGesture('Middle Mouse');
      case GestureLongPressAction.off:
        return translateGesture('Off');
    }
  }

  String _axisLabel(ScrollAxis axis) {
    switch (axis) {
      case ScrollAxis.vertical:
        return translateGesture('Vertical');
      case ScrollAxis.horizontal:
        return translateGesture('Horizontal');
      case ScrollAxis.both:
        return translateGesture('Both axes');
    }
  }

  String _speedText(double value) {
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(1)
        : value.toString();
    return '${text}x';
  }

  String _speedLabel(double value) {
    final text = _speedText(value);
    if (value == 0.5) return '$text (${translateGesture('Slow')})';
    if (value == 1.0) return '$text (${translateGesture('Normal')})';
    if (value == 2.0) return '$text (${translateGesture('Fast')})';
    return text;
  }

  Future<void> _orderToolbar(ControlPadSettings pad) async {
    final items = toolbarOrder(pad.appearance['order']);
    final save = await rdSheet<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) =>
                Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(
                      title: const Text('工具栏按钮排序'),
                      trailing: TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('保存'))),
                  Flexible(
                      child: ReorderableListView(
                          shrinkWrap: true,
                          buildDefaultDragHandles: false,
                          onReorder: (a, b) => refresh(() => items.insert(
                              b > a ? b - 1 : b, items.removeAt(a))),
                          children: [
                        for (final name in items)
                          ListTile(
                              key: ValueKey(name),
                              title: Text(toolbarActions[name]!),
                              trailing: ReorderableDragStartListener(
                                  index: items.indexOf(name),
                                  child: const Icon(Icons.drag_handle)))
                      ]))
                ])));
    if (save == true) await pad.updateStyle('order', items);
  }

  Future<void> _choose<T>({
    required String title,
    required T current,
    required List<_GestureChoice<T>> choices,
    required Future<void> Function(T value) onSelected,
  }) async {
    final selected = await showDialog<T>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return SimpleDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titleTextStyle: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
          title: Text(title),
          children: [
            for (final choice in choices)
              RdChoice<T>(Text(choice.label), choice.value, current,
                  (value) => Navigator.pop(dialogContext, value)),
          ],
        );
      },
    );
    if (selected == null) return;
    await onSelected(selected);
    if (mounted) setState(() {});
  }

  SettingsTile _choiceTile<T>(
    BuildContext context, {
    required String title,
    String? description,
    required String value,
    required VoidCallback? onPressed,
  }) {
    return SettingsTile(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          if (description != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      enabled: onPressed != null,
      onPressed: onPressed == null ? null : (_) => onPressed(),
      value: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(value),
      ),
    );
  }

  String _toolbarBackgroundLabel(String value) {
    const labels = {
      'theme': '跟随界面',
      'ink': 'Ink',
      'ocean': 'Ocean',
      'forest': 'Forest',
      'plum': 'Plum',
      'graphite': 'Graphite',
      'custom': 'Custom color',
    };
    return translateGesture(labels[value] ?? 'Theme blue');
  }

  String _toolbarIconLabel(String value) {
    const labels = {
      'white': 'White',
      'warm': 'Warm white',
      'cyan': 'Cyan',
      'gold': 'Gold',
      'dark': 'Dark',
      'custom': 'Custom color',
    };
    return translateGesture(labels[value] ?? 'White');
  }

  Future<void> _pickCustomColor({required bool background}) async {
    final toolbar = _toolbar;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ToolbarColorPage(
        toolbar: toolbar,
        background: background,
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final toolbar = _toolbar;
    final controlPad = _controlPad;
    final pointerFollow = _pointerFollow;
    final scrollEnabled = settings.scrollFingerCount != 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.section ?? translateGesture('ReDesk customization')),
      ),
      body: RdSettingsList(
        sections: [
          if (widget.section == '画面与显示')
            SettingsSection(tiles: [
              SettingsTile(
                  title: const Text('键盘避让余量'),
                  trailing: RdSlider(
                      title: '键盘避让余量',
                      unit: 'dp',
                      min: 0,
                      max: 80,
                      value: controlPad.keyboardMargin.toDouble(),
                      onChanged: (v) async {
                        await controlPad.setKeyboardMargin(v.round());
                        if (mounted) setState(() {});
                      })),
              SettingsTile(
                  title: const Text('自由平移'),
                  value: Text(const {
                    'keyboard': '键盘展开时',
                    'always': '始终开启',
                    'off': '关闭'
                  }[controlPad.freePan]!),
                  onPressed: (_) => _choose<String>(
                      title: '自由平移',
                      current: controlPad.freePan,
                      choices: const [
                        _GestureChoice('keyboard', '键盘展开时'),
                        _GestureChoice('always', '始终开启'),
                        _GestureChoice('off', '关闭')
                      ],
                      onSelected: controlPad.setFreePan))
            ]),
          if (widget.section == '工具栏')
            SettingsSection(tiles: [
              SettingsTile.switchTile(
                  title: const Text('紧凑布局'),
                  initialValue: controlPad.compact,
                  onToggle: (v) async {
                    await controlPad.setCompact(v);
                    if (mounted) setState(() {});
                  })
            ]),
          if (widget.section == '鼠标与触控')
            SettingsSection(tiles: [
              SettingsTile(
                  title: const Text('进阶手势'),
                  trailing: const Icon(Icons.chevron_right),
                  onPressed: (ctx) => Navigator.push(
                      ctx,
                      MaterialPageRoute(
                          builder: (_) =>
                              const TouchGestureSettingsPage(section: '进阶手势'))))
            ]),
          if (widget.section == null || widget.section == '鼠标与触控')
            SettingsSection(
              title: Text(translateGesture('Scrolling')),
              tiles: [
                _choiceTile<int>(
                  context,
                  title: translateGesture('Scroll gesture'),
                  description: translateGesture(
                      'Choose how many fingers swipe to send the mouse wheel. Pick a finger count your phone does not reserve for system gestures.'),
                  value: _fingersLabel(settings.scrollFingerCount),
                  onPressed: () => _choose<int>(
                    title: translateGesture('Scroll gesture'),
                    current: settings.scrollFingerCount,
                    choices: [
                      for (final count in kGestureScrollFingerChoices)
                        _GestureChoice(count, _fingersLabel(count)),
                    ],
                    onSelected: settings.setScrollFingers,
                  ),
                ),
                _choiceTile<bool>(
                  context,
                  title: translateGesture('Scroll direction'),
                  value: translateGesture(
                      settings.scrollInverted ? 'Reverse' : 'Standard'),
                  onPressed: !scrollEnabled
                      ? null
                      : () => _choose<bool>(
                            title: translateGesture('Scroll direction'),
                            current: settings.scrollInverted,
                            choices: [
                              _GestureChoice(
                                  false, translateGesture('Standard')),
                              _GestureChoice(true, translateGesture('Reverse')),
                            ],
                            onSelected: settings.setScrollInverted,
                          ),
                ),
                _choiceTile<ScrollAxis>(
                  context,
                  title: translateGesture('Scroll axis'),
                  value: _axisLabel(settings.scrollAxis),
                  onPressed: !scrollEnabled
                      ? null
                      : () => _choose<ScrollAxis>(
                            title: translateGesture('Scroll axis'),
                            current: settings.scrollAxis,
                            choices: [
                              _GestureChoice(ScrollAxis.vertical,
                                  translateGesture('Vertical')),
                              _GestureChoice(ScrollAxis.horizontal,
                                  translateGesture('Horizontal')),
                              _GestureChoice(ScrollAxis.both,
                                  translateGesture('Both axes')),
                            ],
                            onSelected: settings.setScrollAxis,
                          ),
                ),
                _choiceTile<double>(
                  context,
                  title: translateGesture('Scroll speed'),
                  value: _speedLabel(settings.scrollSensitivity),
                  onPressed: !scrollEnabled
                      ? null
                      : () => _choose<double>(
                            title: translateGesture('Scroll speed'),
                            current: settings.scrollSensitivity,
                            choices: [
                              for (final speed in kGestureScrollSpeedChoices)
                                _GestureChoice(speed, _speedLabel(speed)),
                            ],
                            onSelected: settings.setScrollSensitivity,
                          ),
                ),
              ],
            ),
          if (widget.section == null || widget.section == '鼠标与触控')
            SettingsSection(
              title: Text(translateGesture('Touch actions')),
              tiles: [
                _choiceTile<GestureTapAction>(
                  context,
                  title: translateGesture('One-Finger Tap'),
                  value: _mouseLabel(settings.tapAction),
                  onPressed: () => _choose<GestureTapAction>(
                    title: translateGesture('One-Finger Tap'),
                    current: settings.tapAction,
                    choices: [
                      for (final action in GestureTapAction.values)
                        _GestureChoice(action, _mouseLabel(action)),
                    ],
                    onSelected: settings.setTapAction,
                  ),
                ),
                _choiceTile<GestureLongPressAction>(
                  context,
                  title: translateGesture('Long press'),
                  description: translateGesture(
                      'Long press applies when controlling a desktop. Android devices keep native long-press dragging.'),
                  value: _longPressLabel(settings.longPressAction),
                  onPressed: () => _choose<GestureLongPressAction>(
                    title: translateGesture('Long press'),
                    current: settings.longPressAction,
                    choices: [
                      for (final action in GestureLongPressAction.values)
                        _GestureChoice(action, _longPressLabel(action)),
                    ],
                    onSelected: settings.setLongPressAction,
                  ),
                ),
              ],
            ),
          if (widget.section == null || widget.section == '画面与显示')
            SettingsSection(
              title: Text(translateGesture('Canvas gestures')),
              tiles: [
                SettingsTile.switchTile(
                  initialValue: settings.canvasGesturesEnabled,
                  title: Text(translateGesture('Two-finger move and zoom')),
                  description: Text(translateGesture(
                      'With two-finger scrolling selected, parallel movement scrolls while a pinch zooms the canvas.')),
                  onToggle: (value) async {
                    await settings.setCanvasGesturesEnabled(value);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          if (widget.section == null || widget.section == '工具栏')
            SettingsSection(
              title: Text(translateGesture('Remote toolbar')),
              tiles: [
                SettingsTile.switchTile(
                  initialValue: toolbar.showDisplaySettings,
                  title: Text(translateGesture('Display and quality')),
                  onToggle: (value) async {
                    await toolbar.setShowDisplaySettings(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.showKeyboard,
                  title: Text(translateGesture('Keyboard button')),
                  onToggle: (value) async {
                    await toolbar.setShowKeyboard(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.showInputMode,
                  title: Text(translateGesture('Input mode button')),
                  onToggle: (value) async {
                    await toolbar.setShowInputMode(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.showOrientation,
                  title: Text(translateGesture('Orientation button')),
                  onToggle: (value) async {
                    await toolbar.setShowOrientation(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.showChat,
                  title: Text(translateGesture('Chat button')),
                  onToggle: (value) async {
                    await toolbar.setShowChat(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.floatingToolbar,
                  title: Text(translateGesture('Floating toolbar')),
                  description: const Text('在远程画面上拖动工具栏调整位置'),
                  onToggle: (value) async {
                    await toolbar.setFloatingToolbar(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: toolbar.snapToEdge,
                  title: const Text('自动靠边'),
                  description: const Text('松手后，悬浮工具栏和工具球贴近最近的屏幕边缘'),
                  onToggle: (value) async {
                    await toolbar.setSnapToEdge(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile(
                    title: const Text('工具栏按钮排序'),
                    onPressed: (_) => _orderToolbar(controlPad)),
                if (toolbar.floatingToolbar)
                  SettingsTile(
                      title: const Text('排列方向'),
                      trailing: RdSelect(
                          value: controlPad.appearance['axis'] ?? 'horizontal',
                          options: const {
                            'horizontal': '横向',
                            'vertical': '纵向',
                            'auto': '自动'
                          },
                          onChanged: (v) async {
                            await controlPad.updateStyle('axis', v);
                            if (mounted) setState(() {});
                          })),
                for (final entry in {
                  if (toolbar.floatingToolbar)
                    'float': '悬浮工具栏边框'
                  else
                    'fixed': '固定工具栏边框',
                  'ball': '工具球边框'
                }.entries)
                  SettingsTile(
                      title: Text(entry.value),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(const {'auto': '跟随全局', 'on': '开启', 'off': '关闭'}[
                            controlPad.appearance['border'] == false &&
                                    rdEffects.mode(entry.key) == 'auto'
                                ? 'off'
                                : rdEffects.mode(entry.key)]!),
                        const Icon(Icons.expand_more, size: 18)
                      ]),
                      onPressed: (ctx) async {
                        final v = await rdAnchoredChoice(ctx,
                            const {'auto': '跟随全局', 'on': '开启', 'off': '关闭'},
                            selected: rdEffects.mode(entry.key));
                        if (v == null || !mounted) return;
                        rdEffects.set(
                            entry.key, v == 'auto' ? null : v == 'on');
                        setState(() {});
                        if (controlPad.appearance['border'] == false) {
                          for (final other in ['fixed', 'float', 'ball']) {
                            if (other != entry.key &&
                                rdEffects.mode(other) == 'auto')
                              rdEffects.set(other, false);
                          }
                          await controlPad.updateStyle('border', null);
                          if (mounted) setState(() {});
                        }
                      }),
                for (final e in const {'fade': '指针经过时淡化'}.entries)
                  SettingsTile.switchTile(
                      title: Text(e.value),
                      initialValue: controlPad.appearance[e.key] != false,
                      onToggle: (v) async {
                        await controlPad.updateStyle(e.key, v);
                        if (mounted) setState(() {});
                      }),
                for (final setting in const [
                  ('alpha', '淡化后不透明度', 10.0, 100.0, '%'),
                  ('fadeRadius', '淡化感应距离', 0.0, 64.0, 'dp')
                ])
                  SettingsTile(
                      title: Text(setting.$2),
                      trailing: RdSlider(
                          title: setting.$2,
                          min: setting.$3,
                          max: setting.$4,
                          unit: setting.$5,
                          value: setting.$1 == 'alpha'
                              ? controlPad.fadeOpacity * 100
                              : controlPad.fadeRadius,
                          onChanged: (v) async {
                            await controlPad.updateStyle(setting.$1, v.round());
                            if (mounted) setState(() {});
                          })),
                _choiceTile<String>(
                  context,
                  title: translateGesture('Toolbar background'),
                  value: _toolbarBackgroundLabel(toolbar.backgroundStyle),
                  onPressed: () => _choose<String>(
                    title: translateGesture('Toolbar background'),
                    current: toolbar.backgroundStyle,
                    choices: [
                      for (final entry in kToolbarBackgroundColors.keys)
                        _GestureChoice(entry, _toolbarBackgroundLabel(entry)),
                      _GestureChoice('custom',
                          translateGesture(_toolbarBackgroundLabel('custom'))),
                    ],
                    onSelected: (value) => value == 'custom'
                        ? _pickCustomColor(background: true)
                        : toolbar.setBackgroundStyle(value),
                  ),
                ),
                _choiceTile<String>(
                  context,
                  title: translateGesture('Icon tint'),
                  value: _toolbarIconLabel(toolbar.iconStyle),
                  onPressed: () => _choose<String>(
                    title: translateGesture('Icon tint'),
                    current: toolbar.iconStyle,
                    choices: [
                      for (final entry in kToolbarIconColors.keys)
                        _GestureChoice(entry, _toolbarIconLabel(entry)),
                      _GestureChoice('custom',
                          translateGesture(_toolbarIconLabel('custom'))),
                    ],
                    onSelected: (value) => value == 'custom'
                        ? _pickCustomColor(background: false)
                        : toolbar.setIconStyle(value),
                  ),
                ),
                SettingsTile(
                    title: Text(translateGesture('Background opacity')),
                    trailing: RdSlider(
                        title: translateGesture('Background opacity'),
                        min: 30,
                        max: 100,
                        unit: '%',
                        value: toolbar.opacity.toDouble(),
                        onChanged: (v) async {
                          await toolbar.setOpacity(v.round());
                          if (mounted) setState(() {});
                        })),
              ],
            ),
          if (widget.section == null || widget.section == '控制键')
            SettingsSection(tiles: [
              SettingsTile(
                  title: const Text('管理控制键'),
                  value: Text('共 ${controlPad.slots.length} 个绑定'),
                  onPressed: (_) => showSessionControls(context, null))
            ]),
          if (widget.section == null || widget.section == '画面与显示')
            SettingsSection(
              title: Text(translateGesture('Pointer following')),
              tiles: [
                SettingsTile(
                  title: Text(translateGesture('Pointer edge inset')),
                  description: Text(translateGesture(
                      'Move the view when the pointer crosses this inset from any edge. The pointer keeps an additional 8 dp margin.')),
                  trailing: RdSlider(
                    title: translateGesture('Pointer edge inset'),
                    unit: 'dp',
                    min: 0,
                    max: kMaxPointerFollowInset.toDouble(),
                    value: pointerFollow.insetDp.toDouble(),
                    onChanged: (value) async {
                      await pointerFollow.setInsetDp(value.round());
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ],
            ),
          if (widget.section == null || widget.section == '进阶手势')
            SettingsSection(
              title: Text(translateGesture('Advanced gesture settings')),
              tiles: [
                _choiceTile<double>(
                  context,
                  title: translateGesture('Scroll start distance'),
                  value: '${settings.scrollStartDistance.toInt()} px',
                  onPressed: () => _choose<double>(
                    title: translateGesture('Scroll start distance'),
                    current: settings.scrollStartDistance,
                    choices: [
                      for (final value in kGestureScrollDistanceChoices)
                        _GestureChoice(value, '${value.toInt()} px'),
                    ],
                    onSelected: settings.setScrollStartDistance,
                  ),
                ),
                _choiceTile<double>(
                  context,
                  title: translateGesture('Scroll mismatch tolerance'),
                  value: '${(settings.scrollTolerance * 100).round()}%',
                  description: translateGesture(
                      'Higher tolerance accepts more uneven finger movement before deciding that a pinch is zoom.'),
                  onPressed: () => _choose<double>(
                    title: translateGesture('Scroll mismatch tolerance'),
                    current: settings.scrollTolerance,
                    choices: [
                      for (final value in kGestureScrollToleranceChoices)
                        _GestureChoice(value, '${(value * 100).round()}%'),
                    ],
                    onSelected: settings.setScrollTolerance,
                  ),
                ),
                SettingsTile.switchTile(
                  initialValue: settings.velocityScrollEnabled,
                  title: Text(translateGesture('Velocity scrolling')),
                  description: Text(translateGesture(
                      'Scroll faster with quicker drags and coast briefly after release.')),
                  onToggle: (value) async {
                    await settings.setVelocityScrollEnabled(value);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          if (widget.section == null || widget.section == '恢复默认')
            SettingsSection(
              tiles: [
                SettingsTile(
                  title: Text(translateGesture('Restore defaults')),
                  leading: const Icon(Icons.restore),
                  onPressed: (_) async {
                    await settings.restoreDefaults();
                    await toolbar.restoreDefaults();
                    await controlPad.restoreDefaults();
                    await pointerFollow.restoreDefaults();
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GestureChoice<T> {
  final T value;
  final String label;

  const _GestureChoice(this.value, this.label);
}

class _ToolbarColorPage extends StatefulWidget {
  const _ToolbarColorPage({required this.toolbar, required this.background});

  final ToolbarSettings toolbar;
  final bool background;

  @override
  State<_ToolbarColorPage> createState() => _ToolbarColorPageState();
}

class _ToolbarColorPageState extends State<_ToolbarColorPage> {
  late Color color;

  @override
  void initState() {
    super.initState();
    color = widget.background
        ? (widget.toolbar.backgroundOverride ?? const Color(0xFF2196F3))
        : widget.toolbar.iconColor;
  }

  Future<void> apply(Color value) async {
    setState(() => color = value);
    if (widget.background) {
      await widget.toolbar.setCustomBackground(value);
    } else {
      await widget.toolbar.setCustomIcon(value);
    }
  }

  Widget channel(String label, int value, Color Function(int) build) {
    return Row(children: [
      SizedBox(width: 22, child: Text(label)),
      Expanded(
        child: RdSlider(
          title: label,
          min: 0,
          max: 255,
          value: value.toDouble(),
          onChanged: (next) => apply(build(next.round())),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(translateGesture(widget.background
            ? 'Customize background color'
            : 'Customize icon color')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          const SizedBox(height: 12),
          Container(
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.background
                  ? color.withOpacity(widget.toolbar.opacityFactor)
                  : (widget.toolbar.backgroundOverride ??
                          const Color(0xFF2196F3))
                      .withOpacity(widget.toolbar.opacityFactor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: widget.background
                ? null
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.mouse, color: color, size: 24),
                      const SizedBox(width: 18),
                      Icon(Icons.keyboard, color: color, size: 24),
                      const SizedBox(width: 18),
                      Icon(Icons.expand_more, color: color, size: 24),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          Text(translateGesture(
              'Changes apply to the active remote toolbar immediately.')),
          const SizedBox(height: 10),
          channel('R', color.red,
              (v) => Color.fromARGB(255, v, color.green, color.blue)),
          channel('G', color.green,
              (v) => Color.fromARGB(255, color.red, v, color.blue)),
          channel('B', color.blue,
              (v) => Color.fromARGB(255, color.red, color.green, v)),
          const SizedBox(height: 8),
          Text('RGB(${color.red}, ${color.green}, ${color.blue})',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class RemotePreferencesPage extends StatelessWidget {
  const RemotePreferencesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final pad = ControlPadSettings.instance;
    return Scaffold(
        appBar: AppBar(title: const Text('远程控制'), centerTitle: false),
        body: ListenableBuilder(
            listenable: pad,
            builder: (context, _) => ListView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    children: [
                      for (final group in const [
                        [
                          ('画面与显示', Icons.desktop_windows_outlined),
                          ('鼠标与触控', Icons.mouse_outlined),
                          ('键盘与输入', Icons.keyboard_outlined),
                          ('控制键', Icons.gamepad_outlined),
                          ('工具栏', Icons.view_week_outlined)
                        ],
                        [('进阶手势', Icons.tune), ('恢复默认', Icons.restore)]
                      ])
                        Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: Material(
                                color: Theme.of(context).colorScheme.surface,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: BorderSide(
                                        color: Theme.of(context)
                                            .dividerColor
                                            .withOpacity(.18))),
                                child: Column(children: [
                                  for (final entry in group)
                                    Builder(
                                        builder: (row) => ListTile(
                                            leading: Icon(entry.$2, size: 21),
                                            title: Text(entry.$1),
                                            trailing: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                      switch (entry.$1) {
                                                        '工具栏' => pad.compact
                                                            ? '紧凑'
                                                            : '标准',
                                                        '控制键' => pad.enabled
                                                            ? '开启'
                                                            : '关闭',
                                                        '画面与显示' =>
                                                          '留边 ${pad.keyboardMargin} dp',
                                                        _ => ''
                                                      },
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall),
                                                  const Icon(
                                                      Icons.chevron_right,
                                                      size: 18)
                                                ]),
                                            onTap: () {
                                              if (entry.$1 == '键盘与输入') {
                                                showKeyboardInputSettings(row);
                                              } else {
                                                Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                        builder: (_) =>
                                                            TouchGestureSettingsPage(
                                                                section:
                                                                    entry.$1)));
                                              }
                                            }))
                                ])))
                    ])));
  }
}

import 'mobile_keyboard_shortcuts_page.dart';
import '../widgets/rd_ui.dart';
import '../widgets/session_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/gesture_labels.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/gesture_model.dart';
import 'package:flutter_hbb/models/pointer_follow_settings.dart';
import 'package:settings_ui/settings_ui.dart';

class TouchGestureSettingsPage extends StatefulWidget {
  const TouchGestureSettingsPage(
      {Key? key,
      this.section,
      this.settings,
      this.controlPadSettings,
      this.pointerFollowSettings})
      : super(key: key);

  final String? section;
  final TouchGestureSettings? settings;
  final ControlPadSettings? controlPadSettings;
  final PointerFollowSettings? pointerFollowSettings;

  @override
  State<TouchGestureSettingsPage> createState() =>
      _TouchGestureSettingsPageState();
}

class _TouchGestureSettingsPageState extends State<TouchGestureSettingsPage> {
  TouchGestureSettings get _settings =>
      widget.settings ?? TouchGestureSettings.instance;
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

  Future<void> _choose<T>({
    required String title,
    required T current,
    required List<_GestureChoice<T>> choices,
    required Future<void> Function(T value) onSelected,
  }) async {
    final selected = await showDialog<T>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          shape:
              const RoundedRectangleBorder(borderRadius: RdStyle.dialogRadius),
          titleTextStyle: RdStyle.panelTitle,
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

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final controlPad = _controlPad;
    final pointerFollow = _pointerFollow;
    final scrollEnabled = settings.scrollFingerCount != 0;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (widget.section != '控制布局' && widget.section != '恢复默认')
            RdRecovery(
                widget.section ?? '手势',
                {
                  if (widget.section == null || widget.section == '画面与显示') ...{
                    '跟随指针': RdSettingValue(() => controlPad.focusInput,
                        (v) => controlPad.setFocusInput(v),
                        initial: true),
                    '键盘避让余量': RdSettingValue(() => controlPad.keyboardMargin,
                        (v) => controlPad.setKeyboardMargin(v),
                        initial: 12),
                    '自由平移': RdSettingValue(() => controlPad.freePan,
                        (v) => controlPad.setFreePan(v),
                        initial: 'keyboard'),
                    '双指移动和缩放': RdSettingValue(
                        () => settings.canvasGesturesEnabled,
                        (v) => settings.setCanvasGesturesEnabled(v),
                        initial: true),
                    '指针边缘内缩': RdSettingValue(() => pointerFollow.insetDp,
                        (v) => pointerFollow.setInsetDp(v),
                        initial: kDefaultPointerFollowInset),
                  },
                  if (widget.section == null || widget.section == '鼠标与触控') ...{
                    '滚动手势': RdSettingValue(() => settings.scrollFingerCount,
                        (v) => settings.setScrollFingers(v),
                        initial: 2),
                    '反向滚动': RdSettingValue(() => settings.scrollInverted,
                        (v) => settings.setScrollInverted(v),
                        initial: false),
                    '滚动方向': RdSettingValue(() => settings.scrollAxis,
                        (v) => settings.setScrollAxis(v),
                        initial: ScrollAxis.vertical),
                    '滚动灵敏度': RdSettingValue(() => settings.scrollSensitivity,
                        (v) => settings.setScrollSensitivity(v),
                        initial: 1.0),
                    '单指轻触': RdSettingValue(() => settings.tapAction,
                        (v) => settings.setTapAction(v),
                        initial: GestureTapAction.left),
                    '长按': RdSettingValue(() => settings.longPressAction,
                        (v) => settings.setLongPressAction(v),
                        initial: GestureLongPressAction.right),
                  },
                  if (widget.section == null || widget.section == '进阶手势') ...{
                    '起始距离': RdSettingValue(() => settings.scrollStartDistance,
                        (v) => settings.setScrollStartDistance(v),
                        initial: 2.0),
                    '缩放容差': RdSettingValue(() => settings.scrollTolerance,
                        (v) => settings.setScrollTolerance(v),
                        initial: .2),
                    '惯性滚动': RdSettingValue(() => settings.velocityScrollEnabled,
                        (v) => settings.setVelocityScrollEnabled(v),
                        initial: true),
                  }
                },
                sources: [controlPad, settings, pointerFollow],
                onRestored: () => setState(() {}))
        ],
        title: Text(widget.section ?? translateGesture('ReDesk customization')),
      ),
      body: RdSettingsList(
        sections: [
          if (widget.section == '画面与显示')
            SettingsSection(tiles: [
              SettingsTile.switchTile(
                  title: const Text('展开键盘时跟随指针'),
                  initialValue: controlPad.focusInput,
                  onToggle: (v) async {
                    await controlPad.setFocusInput(v);
                    if (mounted) setState(() {});
                  }),
              SettingsTile(
                  title: const Text('键盘避让余量'),
                  trailing: RdSlider(
                      title: '键盘避让余量',
                      onReset: () async {
                        await controlPad.setKeyboardMargin(12);
                        if (mounted) setState(() {});
                      },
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
                SettingsTile(
                    title: const Text('画面手势'),
                    description: const Text('分模式绑定动作、试用与调整识别时长'),
                    onPressed: (ctx) => Navigator.push(
                        ctx,
                        MaterialPageRoute(
                            builder: (_) => const ScreenBindingsPage()))),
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
          if (widget.section == null || widget.section == '控制布局')
            SettingsSection(tiles: [
              SettingsTile(
                  title: const Text('编辑控制布局'),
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
                    onReset: () async {
                      await pointerFollow.restoreDefaults();
                      if (mounted) setState(() {});
                    },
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
                    if (!await rdConfirm(context, '恢复远控默认值？',
                        '将重置当前控制布局、组件外观、画面跟随和手势设置。已保存的布局和组件预设会保留。',
                        confirm: '恢复', danger: true)) return;
                    if (!mounted) return;
                    await settings.restoreDefaults();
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
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    children: [
                      for (final group in const [
                        [
                          ('画面与显示', Icons.desktop_windows_outlined),
                          ('鼠标与触控', Icons.mouse_outlined),
                          ('键盘与输入', Icons.keyboard_outlined),
                          ('控制布局', Icons.gamepad_outlined),
                        ],
                        [('进阶手势', Icons.tune), ('恢复默认', Icons.restore)]
                      ])
                        RdSection('', [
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
                                                '画面与显示' =>
                                                  '留边 ${pad.keyboardMargin} dp',
                                                _ => ''
                                              },
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall),
                                          const Icon(Icons.chevron_right,
                                              size: 18)
                                        ]),
                                    onTap: () {
                                      if (entry.$1 == '控制布局') {
                                        showSessionControls(row, null);
                                      } else if (entry.$1 == '键盘与输入') {
                                        showKeyboardInputSettings(row);
                                      } else {
                                        Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) =>
                                                    TouchGestureSettingsPage(
                                                        section: entry.$1)));
                                      }
                                    }))
                        ])
                    ])));
  }
}

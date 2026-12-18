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
      this.settings,
      this.toolbarSettings,
      this.controlPadSettings,
      this.pointerFollowSettings})
      : super(key: key);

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
          title: Text(title),
          children: [
            for (final choice in choices)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, choice.value),
                child: Row(
                  children: [
                    Icon(
                      choice.value == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: choice.value == current
                          ? theme.colorScheme.primary
                          : theme.hintColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(choice.label)),
                  ],
                ),
              ),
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
      'theme': 'Theme blue',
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

  String _commandLabel(String value) {
    const labels = {
      'left': 'Left click',
      'right': 'Right click',
      'middle': 'Middle click',
      'doubleClick': 'Double click',
      'scrollUp': 'Scroll up',
      'scrollDown': 'Scroll down',
      'scrollLeft': 'Scroll left',
      'scrollRight': 'Scroll right',
      'dragLock': 'Hold to drag',
    };
    return translateGesture(labels[value] ?? value);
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
        title: Text(translateGesture('ReDesk customization')),
      ),
      body: SettingsList(
        sections: [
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
                            _GestureChoice(false, translateGesture('Standard')),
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
                            _GestureChoice(
                                ScrollAxis.both, translateGesture('Both axes')),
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
                description: Text(translateGesture(
                    'Show the blue remote toolbar as a floating panel over the session.')),
                onToggle: (value) async {
                  await toolbar.setFloatingToolbar(value);
                  if (mounted) setState(() {});
                },
              ),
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
              _choiceTile<int>(
                context,
                title: translateGesture('Background opacity'),
                value: '${toolbar.opacity}%',
                onPressed: () => _choose<int>(
                  title: translateGesture('Background opacity'),
                  current: toolbar.opacity,
                  choices: [
                    for (var value = 30; value <= 100; value += 5)
                      _GestureChoice(value, '$value%'),
                  ],
                  onSelected: toolbar.setOpacity,
                ),
              ),
            ],
          ),
          SettingsSection(
            title: Text(translateGesture('Control pad')),
            tiles: [
              SettingsTile.switchTile(
                initialValue: controlPad.enabled,
                title: Text(translateGesture('Floating control pad')),
                description: Text(translateGesture(
                    'Drag buttons to move them. Swipe the scroll bar to scroll or hold it to reposition. Portrait and landscape positions are saved separately.')),
                onToggle: (value) async {
                  await controlPad.setEnabled(value);
                  if (mounted) setState(() {});
                },
              ),
              if (controlPad.enabled) ...[
                for (var slot = 0; slot < 6; slot++)
                  _choiceTile<String>(
                    context,
                    title: '${translateGesture('Button action')} ${slot + 1}',
                    value: _commandLabel(controlPad.commandAt(slot)),
                    onPressed: () => _choose<String>(
                      title: '${translateGesture('Button action')} ${slot + 1}',
                      current: controlPad.commandAt(slot),
                      choices: [
                        for (final command in kPadCommands)
                          _GestureChoice(command, _commandLabel(command)),
                      ],
                      onSelected: (value) => controlPad.setCommand(slot, value),
                    ),
                  ),
                SettingsTile.switchTile(
                  initialValue: controlPad.showLeft,
                  title: Text(translateGesture('Left click button')),
                  onToggle: (value) async {
                    await controlPad.setShowLeft(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: controlPad.showRight,
                  title: Text(translateGesture('Right click button')),
                  onToggle: (value) async {
                    await controlPad.setShowRight(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: controlPad.showMiddle,
                  title: Text(translateGesture('Middle click button')),
                  onToggle: (value) async {
                    await controlPad.setShowMiddle(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: controlPad.showScroll,
                  title: Text(translateGesture('Scroll buttons')),
                  onToggle: (value) async {
                    await controlPad.setShowScroll(value);
                    if (mounted) setState(() {});
                  },
                ),
                SettingsTile.switchTile(
                  initialValue: controlPad.showDrag,
                  title: Text(translateGesture('Hold-to-drag button')),
                  onToggle: (value) async {
                    await controlPad.setShowDrag(value);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ],
          ),
          SettingsSection(
            title: Text(translateGesture('Pointer following')),
            tiles: [
              SettingsTile(
                title: Text(translateGesture('Pointer edge inset')),
                description: Text(translateGesture(
                    'Move the view when the pointer crosses this inset from any edge. The pointer keeps an additional 8 dp margin.')),
                value: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text('${pointerFollow.insetDp} dp'),
                ),
                trailing: SizedBox(
                  width: 150,
                  child: Slider(
                    min: 0,
                    max: kMaxPointerFollowInset.toDouble(),
                    divisions: kMaxPointerFollowInset,
                    value: pointerFollow.insetDp.toDouble(),
                    label: '${pointerFollow.insetDp} dp',
                    onChanged: (value) async {
                      await pointerFollow.setInsetDp(value.round());
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
            ],
          ),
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
        child: Slider(
          min: 0,
          max: 255,
          divisions: 255,
          value: value.toDouble(),
          label: '$value',
          onChanged: (next) => apply(build(next.round())),
        ),
      ),
      SizedBox(width: 32, child: Text('$value', textAlign: TextAlign.end)),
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

import 'control_surface.dart';
import '../../models/control_geometry.dart';
import 'radial_layout.dart';
import '../../models/pointer_follow_settings.dart' show nearestOverlayPosition;
import 'package:flutter_hbb/models/session_actions.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import '../ui/cursor_fade.dart';
import '../ui/pad_icons.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart'
    show DragStartBehavior, LongPressGestureRecognizer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../../common/widgets/remote_input.dart' show padMouseHeld;
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const layoutIcons = {
  'disconnect': Icons.logout_rounded,
  'display': Icons.desktop_windows_outlined,
  'controls': Icons.dashboard_customize_outlined,
  'android': Icons.build_outlined,
  'rotate': Icons.screen_rotation_outlined,
  'conversation': Icons.chat_bubble_outline_rounded,
  'more': Icons.more_horiz_rounded,
  'pan': Icons.pan_tool_outlined,
  'slider': Icons.tune,
  'touchArea': Icons.touch_app,
  'wheel': Icons.swap_vert
};
const _padMargin = ControlGeometry.edgeMargin;
const _padOrigin = Offset(_padMargin, _padMargin);
const _padColor = Color(0xFF20262E);
const _padActiveColor = Color(0xFFF4B95F);

Widget inputControlLayer(
        ControlPadSettings settings,
        EdgeInsets panel,
        Rect? floating,
        bool keyboardVisible,
        Widget Function(EdgeInsets, Rect?, bool) buildPad) =>
    LayoutBuilder(builder: (context, constraints) {
      final media = MediaQueryData.fromView(View.of(context));
      final ime = media.viewInsets.bottom;
      final gap = settings.inputGap;
      final edge = EdgeInsets.only(
          top: panel.top > 0 ? gap : 0,
          bottom: ime > 0 || panel.bottom > 0 ? gap : 0,
          left: panel.left > 0 ? gap : 0,
          right: panel.right > 0 ? gap : 0);
      final insets = panel + edge + EdgeInsets.only(bottom: ime);
      final obstacle = settings.avoidInput
          ? floating
              ?.shift(-Offset(panel.left + edge.left, panel.top + edge.top))
              .inflate(gap)
          : null;
      return Padding(
          padding: edge,
          child: Stack(fit: StackFit.expand, children: [
            buildPad(insets, obstacle, ime > 0 || keyboardVisible)
          ]));
    });

class FloatingControlPad extends StatefulWidget {
  const FloatingControlPad({
    super.key,
    required FFI ffi,
    this.settings,
    this.available,
    this.onAction,
    this.onEdit,
    this.onBounds,
    this.unread = false,
    this.collapse = false,
    this.inputInsets = EdgeInsets.zero,
    this.inputObstacle,
    this.toggle,
  })  : ffi = ffi,
        trace = null,
        previewIndicator = null,
        previewSlot = null;
  const FloatingControlPad.preview(
      {super.key,
      required ControlPadSettings settings,
      int? previewSlot,
      this.collapse = false,
      this.inputInsets = EdgeInsets.zero,
      this.inputObstacle,
      this.trace,
      this.previewIndicator,
      this.onEdit})
      : previewSlot = previewSlot,
        settings = settings,
        ffi = null,
        available = null,
        onAction = null,
        onBounds = null,
        unread = false,
        toggle = null;
  final int? previewSlot;
  final Map? previewIndicator;
  final ValueChanged<String>? trace;
  final bool Function(String)? available;
  final void Function(String, BuildContext)? onAction;
  final ValueChanged<int>? onEdit;
  final void Function(List<Rect>, Rect?)? onBounds;
  final bool unread, collapse;
  final EdgeInsets inputInsets;
  final Rect? inputObstacle;
  final ValueNotifier<int>? toggle;
  final FFI? ffi;
  final ControlPadSettings? settings;

  @override
  State<FloatingControlPad> createState() => FloatingControlPadState();
}

class FloatingControlPadState extends State<FloatingControlPad>
    with WidgetsBindingObserver {
  ControlPadSettings get _settings =>
      widget.settings ?? ControlPadSettings.instance;
  InputModel get _input => widget.ffi!.inputModel;

  final _variables = <String, ValueNotifier<double>>{};
  final _visibilityVariables = <String>{};
  void _refreshVisibility() {
    if (mounted) setState(() {});
  }

  void _clearVariables() {
    _visibilityVariables.clear();
    for (final variable in _variables.values) {
      variable.dispose();
    }
    _variables.clear();
  }

  final _positions = <int, Offset>{};
  int? _joystickPointer, _joystickSlot;
  Offset? _joystickTapOrigin;
  Offset _joystickVector = Offset.zero;
  Timer? _joystickTimer;
  void _stopJoystick({bool rebuild = true}) {
    _joystickTimer?.cancel();
    _joystickTimer = null;
    _joystickPointer = _joystickSlot = null;
    _joystickTapOrigin = null;
    _joystickVector = Offset.zero;
    if (rebuild && mounted) setState(() {});
  }

  void _startJoystick(PointerDownEvent event, int slot, BuildContext ctx) {
    if (!_settings.locked || !_input.keyboardPerm || _joystickPointer != null)
      return;
    _joystickPointer = event.pointer;
    _joystickTapOrigin = event.position;
    _joystickSlot = slot;
    _joystickVector = Offset.zero;
    _joystickTimer?.cancel();
    _joystickTimer = Timer.periodic(const Duration(milliseconds: 32), (_) {
      if (!mounted ||
          _joystickPointer == null ||
          _joystickSlot != slot ||
          _joystickVector == Offset.zero ||
          !_input.keyboardPerm) return;
      final style = _settings.styleFor(slot);
      final speed = ((style['joystickSpeed'] ?? 100) / 100).clamp(0.25, 3.0);
      final delta = _joystickVector * (speed * 14.4);
      if (_input.relativeMouseMode.value) {
        _input.sendMobileRelativeMouseMove(delta.dx, delta.dy);
      } else {
        widget.ffi!.cursorModel.updatePan(delta, Offset.zero, false);
      }
    });
    setState(() {});
  }

  void _moveJoystick(PointerMoveEvent event, int slot, Size size) {
    if (event.pointer != _joystickPointer || _joystickSlot != slot) return;
    final radius = size.shortestSide / 2;
    if (radius <= 0) return;
    final origin = _joystickTapOrigin;
    if (origin != null && (event.position - origin).distance >= 8) {
      _joystickTapOrigin = null;
    }
    final offset =
        event.localPosition - Offset(size.width / 2, size.height / 2);
    final distance = offset.distance;
    final dead = ((_settings.styleFor(slot)['joystickDeadZone'] ?? 14) / 100)
        .clamp(0.0, 0.6);
    final raw = distance / radius;
    final power = ((raw - dead) / (1 - dead)).clamp(0.0, 1.0);
    final curve = math.pow(power, 1.35).toDouble();
    final vector = curve == 0 ? Offset.zero : offset / distance * curve;
    if (vector != Offset.zero) _joystickTapOrigin = null;
    if (_joystickVector != vector) setState(() => _joystickVector = vector);
  }

  void _endJoystick(PointerEvent event, int slot, BuildContext ctx,
      Map<String, dynamic> style) {
    if (event.pointer != _joystickPointer || _joystickSlot != slot) return;
    final click = event is PointerUpEvent &&
        _joystickTapOrigin != null &&
        style['touchTap'] != false;
    _stopJoystick();
    if (click) _dispatch('left', ctx, slot);
  }

  int? _wheelPointer;
  int? _wheelSlot;
  double _wheelStart = 0;
  final _held = <int, MouseButtons>{};
  final _pressed = <int, int>{};
  final _sustained = <int>{};
  final _timers = <int, Timer>{};
  int? _moving;
  double? _guideX, _guideY;
  Offset? _dragOrigin;
  final _groupRects = <int, Rect>{};
  final _fixedGroups = <int, Rect>{};
  List<Rect> _obstacles = const [];
  Rect? _groupLanding;
  Offset? _lastDrop;
  final _directions = <Rect, Offset>{};
  Rect? _requested;
  bool _snapped = false;
  Duration? _lastSample;
  double _speed = 0;
  bool _touching = false;
  bool _wasSnapped = false;

  void _clearGuides() {
    _lastSample = null;
    _speed = 0;

    _touching = _wasSnapped = false;
    _guideX = _guideY = null;
    _dragOrigin = null;
    _groupLanding = null;
    _lastDrop = null;
    _directions.clear();
    _requested = null;
    _snapped = false;
    _obstacles = const [];
    _fixedGroups.clear();
  }

  Map<String, dynamic> get _dragStyle =>
      _settings.dragOptions(!_settings.locked);
  double _option(String name, double fallback) {
    final value = _dragStyle[name];
    return value is num ? value.toDouble().clamp(0, 32) : fallback;
  }

  double? _alignAxis(double position, double length, double edge,
      bool horizontal, double? previous) {
    final scale = _dragStyle['speedSnap'] == false
        ? 1.0
        : 1.0 - .85 * ((_speed - 100) / 800).clamp(0.0, 1.0);
    final threshold = _option('snapDistance', 6) * scale;
    final endEdge =
        (horizontal ? _viewport!.width : _viewport!.height) - length - edge;
    if (position <= edge || position >= endEdge) {
      return _dragStyle['edges'] == false ? null : position;
    }
    if (previous != null && (previous - position).abs() <= threshold + 4)
      return previous;
    final candidates = <double>{};
    if (_dragStyle['edges'] != false) candidates.addAll([edge, endEdge]);
    final intervals = <(double, double)>[];
    for (final rect in _obstacles) {
      final start = horizontal ? rect.left : rect.top;
      final end = horizontal ? rect.right : rect.bottom;
      candidates.addAll([start, end - length, (start + end - length) / 2]);
      intervals.add((start, end));
    }
    if (_dragStyle['equalSpacing'] != false) {
      intervals.sort((a, b) => a.$1.compareTo(b.$1));
      for (var i = 1; i < intervals.length; i++) {
        final a = intervals[i - 1], b = intervals[i];
        final gap = b.$1 - a.$2;
        if (gap <= 0) continue;
        candidates.addAll(
            [a.$1 - gap - length, b.$2 + gap, (a.$2 + b.$1 - length) / 2]);
      }
    }
    double? best;
    for (final candidate in candidates) {
      final distance = (candidate - position).abs();
      if (distance <= threshold &&
          (best == null || distance < (best - position).abs()))
        best = candidate;
    }
    return best;
  }

  void _sampleSpeed(DragUpdateDetails update) {
    final now = update.sourceTimeStamp;
    final last = _lastSample;
    _lastSample = now;
    if (last != null && now != null && now > last) {
      final elapsed = (now - last).inMicroseconds;
      final speed = update.delta.distance * 1000000 / elapsed;
      _speed += (speed - _speed) * (1 - math.exp(-elapsed / 35000));
    }
  }

  void _notifyDrag() {
    final rect = _requested;
    if (rect == null || _dragStyle['dragHaptics'] != true) return;
    const margin = _padMargin;
    final gap = _option('spacing', 4);
    final contact =
        _obstacles.any((other) => rect.overlaps(other.inflate(gap))) ||
            rect.left <= margin ||
            rect.top <= margin ||
            rect.right >= _viewport!.width - margin ||
            rect.bottom >= _viewport!.height - margin;
    if ((contact && !_touching) || (_snapped && !_wasSnapped && !contact)) {
      unawaited(HapticFeedback.selectionClick());
    }
    _touching = contact;
    _wasSnapped = _snapped;
  }

  Offset? _resolveDrop(Rect rect, double margin, {bool edgeSnap = false}) {
    final size = rect.size;
    final area = (Offset.zero & _viewport!).deflate(margin);
    _requested = rect;
    final threshold = _option('spacing', 4);
    _guideX = _alignAxis(rect.left, size.width, margin, true, _guideX);
    _guideY = _alignAxis(rect.top, size.height, margin, false, _guideY);
    var target = rect.topLeft;
    if (_dragStyle['magnet'] != false)
      target = Offset(_guideX ?? rect.left, _guideY ?? rect.top);
    if (edgeSnap)
      target = area.topLeft +
          _snap(target - area.topLeft,
              Offset(area.width - size.width, area.height - size.height));

    _snapped = edgeSnap ||
        (_dragStyle['magnet'] != false && (_guideX != null || _guideY != null));
    final occupied = _obstacles.map((r) => r.inflate(threshold)).toList();
    final free = stableControlDrop(target, size, area, occupied, _lastDrop);
    return _lastDrop = free ?? _dragOrigin;
  }

  void _beginMove(int id, Offset origin) {
    _clearGuides();
    _dragOrigin = origin;
    _fixedGroups.addAll(_groupRects);
    _fixedGroups.remove(id);
    _obstacles = [
      if (widget.inputObstacle != null) widget.inputObstacle!,
      for (final entry in _groupRects.entries)
        if (entry.key != id) entry.value,
      for (final entry in _positions.entries)
        if (entry.key != id)
          entry.value & Size(_width(entry.key), _height(entry.key))
    ];
  }

  void _moveGroup(int id, Offset origin, DragUpdateDetails update,
      Offset Function(Offset) limit, bool snap) {
    if (_moving != null || (_drag.isNotEmpty && !_drag.containsKey(id))) return;
    final rect = _groupRects[id];
    if (rect == null) return;
    if (!_drag.containsKey(id)) _beginMove(id, rect.topLeft);
    _sampleSpeed(update);
    final next = limit((_drag[id] ?? origin) + update.delta);
    final moved = rect.shift(next - (_drag[id] ?? origin));
    final landing =
        _resolveDrop(moved, _padMargin, edgeSnap: snap) ?? rect.topLeft;
    setState(() {
      _drag[id] = next;
      _notifyDrag();
      _groupLanding = landing & rect.size;
    });
  }

  final _holdPositions = <int, Offset>{};

  Widget _groupMovement(ControlPanel panel, Widget child,
      GestureDragUpdateCallback update, VoidCallback finish) {
    void cancel() {
      _holdPositions.remove(panel.id);
      if (_drag.containsKey(panel.id)) _endGroup(panel.id);
    }

    if (!_settings.locked || !_settings.inheritsHold(panel.axis, panel.style)) {
      return GestureDetector(
          onPanUpdate: update,
          onPanCancel: cancel,
          onPanEnd: (_) => finish(),
          child: child);
    }
    return ControlHold(
        delay: _settings.holdDelay,
        onLongPressStart: (d) => _holdPositions[panel.id] = d.globalPosition,
        onLongPressMoveUpdate: (d) {
          final previous = _holdPositions[panel.id];
          if (previous == null) return;
          _holdPositions[panel.id] = d.globalPosition;
          update(DragUpdateDetails(
              globalPosition: d.globalPosition,
              delta: d.globalPosition - previous));
        },
        onLongPressCancel: cancel,
        onLongPressEnd: (_) {
          _holdPositions.remove(panel.id);
          if (_drag.containsKey(panel.id)) finish();
        },
        child: child);
  }

  void _endGroup(int id) {
    if (!mounted) return;
    setState(() {
      _drag.remove(id);
      _clearGuides();
    });
  }

  Offset _groupDrop(int id, Offset origin) {
    final current = _drag[id] ?? origin;
    final rect = _groupRects[id];
    if (rect == null || _groupLanding == null) return current;
    return current + (_groupLanding!.topLeft - rect.topLeft);
  }

  bool get _inputActive =>
      widget.inputInsets != EdgeInsets.zero || widget.inputObstacle != null;
  Size _fullSize(Size viewport) => Size(
      viewport.width + widget.inputInsets.horizontal,
      viewport.height + widget.inputInsets.vertical);
  Offset get _inputOrigin =>
      Offset(widget.inputInsets.left, widget.inputInsets.top);
  Offset _inputPoint(int id, Offset normal, Offset extent) {
    if (widget.collapse) {
      final saved = _settings.inputPosition(id, _wide, extent);
      if (saved != null) return saved;
    }
    return normal - _inputOrigin;
  }

  void _savePoint(int id, Offset point, Offset extent) {
    if (widget.collapse && _settings.rememberInput) {
      _settings.rememberPosition(id, _wide, point, extent);
      return;
    }
    final full = extent +
        Offset(widget.inputInsets.horizontal, widget.inputInsets.vertical);
    final p = point + _inputOrigin;
    _settings.position(
        id,
        _wide,
        Offset(full.dx <= 0 ? 0 : (p.dx / full.dx).clamp(0, 1),
            full.dy <= 0 ? 0 : (p.dy / full.dy).clamp(0, 1)));
  }

  bool get _wide => MediaQuery.orientationOf(context) == Orientation.landscape;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted)
      setState(() {
        _releaseAll();
        _moving = null;
        _drag.clear();
        _clearGuides();
      });
  }

  int? _gestureOwner, _extraPointer;
  int? _gestureSlot;
  final _pendingTaps = <int, Timer>{};
  final _holds = <int, Timer>{};
  final _origins = <int, Offset>{};
  final _dragDistance = <int, double>{};
  final _dragButtons = <int, MouseButtons>{};
  static const _mouseButtons = {
    'left': MouseButtons.left,
    'right': MouseButtons.right,
    'middle': MouseButtons.wheel
  };

  void _releaseAll() {
    _holdPositions.clear();
    for (final timer in [..._pendingTaps.values, ..._holds.values]) {
      timer.cancel();
    }
    _stopJoystick(rebuild: false);
    for (final pointer in _dragButtons.keys.toList()) {
      _endMotion(pointer);
    }
    _pendingTaps.clear();
    _holds.clear();
    _origins.clear();
    _dragDistance.clear();
    _gestureOwner = null;
    _gestureSlot = null;
    _extraPointer = null;
    if (_selectingGroup != null) {
      _visibility[_selectingGroup!] = _wasExpanded;
      _selectingGroup = null;
      _highlightedKey = null;
    }
    for (final timer in _repeats.values) {
      timer.cancel();
    }
    _repeats.clear();
    _stopScrolling();
    _wheelSlot = null;
    _wheelPointer = null;
    _wheelOffset.value = null;
    _wheelPending = 0;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _pressed.clear();
    _sustained.clear();
    for (final button in _held.values.toSet()) {
      unawaited(_input.releasePadButton(button));
    }
    _held.clear();
    _dragLocked = false;
    if (widget.ffi != null) padMouseHeld[_input] = false;
  }

  void _down(int pointer, MouseButtons button, int slot) {
    if (!_input.keyboardPerm) return;
    if (!_held.containsValue(button))
      unawaited(_input.sendMouse('down', button));
    _held[pointer] = button;
    padMouseHeld[_input] = true;
    _pressFeedback(pointer, slot);
  }

  void _pressFeedback(int pointer, int slot) {
    _pressed[pointer] = slot;
    _timers[pointer] = Timer(_settings.holdDelay, () {
      if (mounted) setState(() => _sustained.add(pointer));
    });
    setState(() {});
  }

  void _up(int pointer) {
    final button = _held.remove(pointer);
    if (button == null) return;
    _endFeedback(pointer);
    if (!_held.containsValue(button) && !_dragButtons.containsValue(button))
      unawaited(_input.releasePadButton(button));
    padMouseHeld[_input] = _held.isNotEmpty;
  }

  void _endFeedback(int pointer) {
    _timers.remove(pointer)?.cancel();
    _pressed.remove(pointer);
    _sustained.remove(pointer);
    if (mounted) setState(() {});
  }

  Widget _previewFeedback(int slot, Widget child) => Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _pressFeedback(e.pointer, slot),
      onPointerUp: (e) => _endFeedback(e.pointer),
      onPointerCancel: (e) => _endFeedback(e.pointer),
      child: child);

  Widget _pressMotion(int slot, Widget child) {
    final pressed = _pressed.containsValue(slot);
    final held = _settings.appearance['holdFeedback'] != false &&
        _sustained.any((id) => _pressed[id] == slot);
    return AnimatedScale(
        scale: _settings.appearance['pressFeedback'] == false
            ? 1
            : held
                ? 1.05
                : pressed
                    ? .88
                    : 1,
        duration: rdEffects.time(110),
        child: child);
  }

  final _wheelOffset = ValueNotifier<double?>(null);
  double _wheelPending = 0;
  bool _isWheel(int slot) => isTrack(_settings.commandAt(slot));
  final _visibility = <int, bool>{};
  final _toggledWhileTyping = <int>{};
  final _anchors = <int, Offset>{};
  Map<int, int> _parents = {};
  final _regions = <int, Object>{};
  Object _region(int id) {
    while (_parents.containsKey(id)) {
      id = _parents[id]!;
    }
    return _regions.putIfAbsent(id, Object.new);
  }

  void _closeChildren(int id) {
    for (final entry in _parents.entries) {
      if (entry.value == id) {
        _visibility[entry.key] = false;
        _closeChildren(entry.key);
      }
    }
  }

  final _drag = <int, Offset>{};
  late int _generation;
  bool _open(ControlPanel panel) {
    if (widget.collapse && panel.foldable && !_parents.containsKey(panel.id)) {
      final mode = _settings.inputMode(panel);
      if (mode == 'separate') {
        return panel.style[ControlPadSettings.openKey(_wide)] ?? panel.visible;
      }
      if (mode == 'fold' && !_toggledWhileTyping.contains(panel.id))
        return false;
    }
    return _visibility[panel.id] ?? panel.visible;
  }

  @override
  void didUpdateWidget(FloatingControlPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.settings ?? ControlPadSettings.instance;
    if (previous != _settings) {
      _clearVariables();
      if (widget.ffi == null) {
        _visibility.clear();
        _anchors.clear();
        _pages.clear();
      }
      previous.removeListener(_onSettingsChanged);
      _settings.addListener(_onSettingsChanged);
      _generation = _settings.generation;
    }
    if (widget.collapse != oldWidget.collapse) {
      _releaseAll();
      _visibility.removeWhere((id, _) => _parents.containsKey(id));
      _toggledWhileTyping.clear();
    }
    if (_moving == null) _positions.clear();
  }

  void _toggle() {
    final p = _settings.layout.panels
        .where((p) => !_parents.containsKey(p.id))
        .firstOrNull;
    if (p != null) _activate('toggle:${p.id}', context);
  }

  void _activate(String command, BuildContext ctx) {
    final id = ControlLayout.target(command);
    if (id == null) {
      widget.onAction?.call(command, ctx);
      return;
    }
    final panel = _settings.layout.panel(id);
    if (panel == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    final parent = context.findRenderObject() as RenderBox?;
    if (panel.dock == 'anchor' &&
        !command.startsWith('hide:') &&
        box != null &&
        parent != null &&
        box != parent) {
      _anchors[id] =
          box.localToGlobal(box.size.center(Offset.zero), ancestor: parent);
    }
    _releaseAll();
    setState(() {
      final open = command.startsWith('show:') ||
          command.startsWith('toggle:') && !_open(panel);
      final parent = _parents[id];
      if (open && parent != null) _closeChildren(parent);
      if (!open) _closeChildren(id);
      if (widget.collapse &&
          !_parents.containsKey(id) &&
          _settings.inputMode(panel) == 'separate') {
        _settings.setInputProperty(id, ControlPadSettings.openKey(_wide), open);
        _positions.clear();
        return;
      }
      if (widget.collapse) _toggledWhileTyping.add(id);
      _visibility[id] = open;
      _positions.clear();
    });
  }

  Size _size(int slot) => ControlGeometry(_settings.styleFor(slot))
      .size(_settings.diameter(slot), wheel: _isWheel(slot));
  double _width(int slot) => _size(slot).width;
  double _height(int slot) => _size(slot).height;
  double _factor(int slot) =>
      _size(slot).shortestSide / ControlPadSettings.defaultButtonSize;
  Size? _viewport;
  List<Rect> _blockedRects = const [];
  bool _dragLocked = false;
  Timer? _scrollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _generation = _settings.generation;
    widget.toggle?.addListener(_toggle);
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.toggle?.removeListener(_toggle);
    _settings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    _releaseAll();
    _clearVariables();
    _demo?.cancel();
    _wheelOffset.dispose();
    _clearBlockedRects();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (_generation != _settings.generation) {
      _generation = _settings.generation;
      _clearVariables();
      _pages.clear();
      _visibility.clear();
      _toggledWhileTyping.clear();
      _anchors.clear();
    }
    _visibility.removeWhere((id, _) => _settings.layout.panel(id) == null);
    _anchors.removeWhere((id, _) => _settings.layout.panel(id) == null);
    _drag.clear();
    _moving = null;
    _clearGuides();
    _releaseAll();
    _clearBlockedRects();
    _positions.clear();
    if (mounted) setState(() {});
  }

  void _clearBlockedRects() {
    for (final rect in _blockedRects) {
      widget.ffi!.cursorModel.removeBlockedRect(rect);
    }
    _blockedRects = const [];
  }

  List<Rect> _controlRects(Map<int, Offset> positions, List<Rect> bounds) {
    final next = <Rect>[...bounds];
    for (final slot in positions.keys) {
      if (_slotVisible(slot)) {
        next.add(Rect.fromLTWH(positions[slot]!.dx, positions[slot]!.dy,
            _width(slot), _height(slot)));
      }
    }
    return next;
  }

  void _updateBlockedRects(List<Rect> next) {
    for (final rect in _blockedRects) {
      if (!next.contains(rect)) widget.ffi!.cursorModel.removeBlockedRect(rect);
    }
    for (final rect in next) {
      if (!_blockedRects.contains(rect))
        widget.ffi!.cursorModel.addBlockedRect(rect);
    }
    _blockedRects = next;
  }

  ValueNotifier<double> _variable(String name) =>
      _variables.putIfAbsent(name, () => ValueNotifier<double>(0));
  bool _slotVisible(int slot) {
    final command = _settings.commandAt(slot);
    if (!_settings.locked) return true;
    if (!(widget.available?.call(command) ?? true)) return false;
    final program = _settings.layout.key(slot).style['program'];
    final indicator = program?['indicator'];
    if (widget.ffi != null &&
        indicator?['hide'] == true &&
        program['variable'] != null) {
      final name = 'shared:' + program['variable'];
      final variable = _variable(name);
      if (_visibilityVariables.add(name))
        variable.addListener(_refreshVisibility);
      if (variable.value != indicator['value']) return false;
    }
    final target = ControlLayout.target(command);
    return target == null ||
        !_settings.flag(slot, 'replace', false) ||
        !_open(_settings.layout.panel(target)!);
  }

  _PadAction _actionFor(String command, BuildContext ctx, int slot) {
    final target = ControlLayout.target(command);
    if (target != null) {
      final hide = command.startsWith('hide:');
      return _PadAction(
          hide ? Icons.expand_more : Icons.widgets_outlined,
          (hide ? '收起' : '打开') + _settings.layout.panel(target)!.name,
          () => _activate(command, ctx));
    }
    if (layoutCommands.containsKey(command))
      return _PadAction(layoutIcons[command]!, layoutCommands[command]!,
          () => _activate(command, ctx));
    switch (command) {
      case 'left':
        return _PadAction(
            Icons.ads_click, 'Left click', () => _input.tap(MouseButtons.left));
      case 'right':
        return _PadAction(
            Icons.mouse, 'Right click', () => _input.tap(MouseButtons.right));
      case 'middle':
        return _PadAction(Icons.swipe_vertical, 'Middle click',
            () => _input.tap(MouseButtons.wheel));
      case 'doubleClick':
        return _PadAction(Icons.touch_app, 'Double click', () async {
          await _input.tap(MouseButtons.left);
          await Future<void>.delayed(const Duration(milliseconds: 80));
          await _input.tap(MouseButtons.left);
        });
      case 'scrollUp':
        return _PadAction(Icons.keyboard_arrow_up, 'Scroll up', null,
            scrollDirection: 1);
      case 'scrollDown':
        return _PadAction(Icons.keyboard_arrow_down, 'Scroll down', null,
            scrollDirection: -1);
      case 'scrollLeft':
        return _PadAction(Icons.keyboard_arrow_left, 'Scroll left', null,
            scrollDirection: -1, scrollHorizontal: true);
      case 'scrollRight':
        return _PadAction(Icons.keyboard_arrow_right, 'Scroll right', null,
            scrollDirection: 1, scrollHorizontal: true);
      case 'dragLock':
        return _PadAction(Icons.pan_tool_alt, 'Hold left button for dragging',
            () {
          if (_dragLocked) {
            _up(-1);
          } else {
            _down(-1, MouseButtons.left, slot);
          }
          _dragLocked = _held.containsKey(-1);
        }, command: 'dragLock');
      default:
        final sessionAction = sessionActions[command];
        if (sessionAction != null) {
          return _PadAction(sessionAction.icon, sessionAction.label,
              () => widget.ffi!.shortcutModel.onTriggered(sessionAction.id));
        }
        return _PadAction(
            Icons.keyboard, command, () => _input.sendPadKey(command));
    }
  }

  final _repeats = <int, Timer>{};

  void _stopRepeat(PointerEvent event) {
    _repeats.remove(event.pointer)?.cancel();
    if (_pressed.remove(event.pointer) != null && mounted) setState(() {});
  }

  Widget _repeatButton(int slot, Widget child, VoidCallback send,
      {bool arrow = false}) {
    if (widget.ffi == null && widget.trace == null) return child;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if ((widget.ffi != null && !_input.keyboardPerm) ||
            _pressed.containsValue(slot)) return;
        final pointer = event.pointer;
        setState(() => _pressed[pointer] = slot);
        send();
        final interval = Duration(milliseconds: arrow ? 65 : 100);
        _repeats[pointer] = Timer(arrow ? _settings.holdDelay : interval, () {
          send();
          _repeats[pointer] = Timer.periodic(interval, (_) => send());
        });
      },
      onPointerUp: _stopRepeat,
      onPointerCancel: _stopRepeat,
      child: child,
    );
  }

  void _stopScrolling() {
    _scrollTimer?.cancel();
    _scrollTimer = null;
  }

  Offset _extent(int slot, Size viewport) => Offset(
      math.max(0, viewport.width - _width(slot) - 2 * _padMargin),
      math.max(0, viewport.height - _height(slot) - 2 * _padMargin));

  Offset _limit(int slot, Size viewport, Offset p) {
    final extent = _extent(slot, viewport);
    return Offset(p.dx.clamp(_padMargin, _padMargin + extent.dx),
        p.dy.clamp(_padMargin, _padMargin + extent.dy));
  }

  final _portrait = <int, Offset>{};
  void _portraitDefaults(Size size) {
    _portrait.clear();
    if (_wide || (widget.ffi == null && !_inputActive)) return;
    final heights = <int, double>{};
    for (final p in _settings.layout.panels) {
      if (p.dock != 'free' || p.portrait != null) continue;
      heights[p.id] =
          (p.style['ballSize'] ?? _settings.groupSide(p)).toDouble();
    }
    final ids = _settings.slots
        .where((i) => _settings.savedPosition(i, false) == null)
        .toList();
    for (final id in ids.where((i) => !_isWheel(i))) heights[id] = _height(id);
    final order = heights.keys.toList();
    for (final id in ids.where(_isWheel)) {
      order.insert(order.length ~/ 2, id);
      heights[id] = _height(id);
    }
    final total = heights.values.fold<double>(0, (a, b) => a + b) +
        math.max(0, order.length - 1) * 6;
    var y = math.max(_padMargin, size.height * .43 - total / 2);
    for (final id in order) {
      final h = heights[id]!;
      _portrait[id] = Offset(
          1,
          ((y - _padMargin) / math.max(1.0, size.height - h - 2 * _padMargin))
              .clamp(0.0, 1.0));
      y += h + 6;
    }
  }

  Offset _initialPosition(int slot, Size size) {
    final normal = _normalPosition(slot, _fullSize(size));
    return _inputPoint(slot, normal - _padOrigin, _extent(slot, size)) +
        _padOrigin;
  }

  Offset _normalPosition(int slot, Size size) {
    final wide = _wide;
    final saved = _settings.savedPosition(slot, wide) ?? _portrait[slot];
    final extent = _extent(slot, size);
    if (saved != null) {
      return Offset(
          _padMargin + saved.dx * extent.dx, _padMargin + saved.dy * extent.dy);
    }
    final command = _settings.commandAt(slot);
    if (const {'left', 'right', 'middle', 'wheel'}.contains(command)) {
      final wheel = _settings.slots.where(_isWheel).firstOrNull;
      final left = _settings.slots
          .where((id) => _settings.commandAt(id) == 'left')
          .firstOrNull;
      final wheelHeight = wheel == null ? 0.0 : _height(wheel);
      final leftHeight = left == null ? 0.0 : _height(left);
      final mouseY = wide
          ? size.height * .52 - leftHeight
          : size.height * .78 - leftHeight;
      final wheelY = wide
          ? size.height * .52 - wheelHeight * .65
          : mouseY - wheelHeight - _width(slot) - 22;
      final scrollSide = command == 'middle' || command == 'wheel';
      final x = wide && scrollSide ? _padMargin : extent.dx + _padMargin;
      return Offset(
          x,
          switch (command) {
            'wheel' => wheelY,
            'middle' => wheelY + wheelHeight + 6,
            'left' => mouseY,
            _ => mouseY + leftHeight + 6
          });
    }
    if (ControlLayout.target(_settings.commandAt(slot)) != null)
      return wide
          ? Offset(extent.dx + _padMargin, extent.dy / 2)
          : Offset(extent.dx / 2, extent.dy + _padMargin);
    final index = _settings.slots.toList().indexOf(slot);
    return Offset(extent.dx + _padMargin,
        extent.dy / 2 + (index - 1) * (_width(slot) + 8));
  }

  Offset? _nearest(
      int slot, Size viewport, Offset target, Iterable<Rect> occupied) {
    final size = Size(_width(slot), _height(slot));
    if (size.height > viewport.height || size.width > viewport.width)
      return null;
    final extent = _extent(slot, viewport);
    return nearestOverlayPosition(
        target,
        size,
        Rect.fromLTWH(_padMargin, _padMargin, extent.dx + size.width,
            extent.dy + size.height),
        occupied);
  }

  void _layout(Size viewport, List<Rect> bounds) {
    final occupied = <Rect>[...bounds];
    final slots = _settings.slots.where(_slotVisible).toList();
    final targets = {
      for (final id in slots) id: _initialPosition(id, viewport)
    };
    final ordered = [
      ...slots.where((id) => !_settings.movable(id)),
      ...slots.where(_settings.movable)
    ];
    final displaced = <int>[];
    if (_inputActive && _settings.appearance['keepOrder'] != false) {
      for (final id in ordered) {
        final p = targets[id]!;
        final rect = p & _size(id);
        if ((_limit(id, viewport, p) - p).distance > .01 ||
            occupied.any(rect.overlaps)) {
          displaced.add(id);
        } else {
          _positions[id] = p;
          occupied.add(rect);
        }
      }
      final edges = widget.inputInsets;
      double distance(int id) {
        final p = targets[id]!;
        if (edges.horizontal > edges.vertical) {
          return edges.left > edges.right ? p.dx : -p.dx - _width(id);
        }
        return edges.top > edges.bottom ? p.dy : -p.dy - _height(id);
      }

      displaced.sort((a, b) => distance(a).compareTo(distance(b)));
    } else {
      displaced.addAll(ordered);
    }
    for (final slot in displaced) {
      final point = _nearest(
          slot, viewport, _limit(slot, viewport, targets[slot]!), occupied);
      if (point == null) continue;
      _positions[slot] = point;
      occupied.add(point & Size(_width(slot), _height(slot)));
    }
  }

  void _move(int slot, Size viewport, DragUpdateDetails update) {
    if (_viewport != viewport ||
        !_positions.containsKey(slot) ||
        _drag.isNotEmpty ||
        (_moving != null && _moving != slot)) return;
    if (_moving == null) _beginMove(slot, _positions[slot]!);
    setState(() {
      _moving = slot;
      _sampleSpeed(update);
      _positions[slot] =
          _limit(slot, viewport, _positions[slot]! + update.delta);
      _landing(slot, viewport);
      _notifyDrag();
    });
  }

  Offset? _landing(int slot, Size viewport) => _resolveDrop(
      _positions[slot]! & Size(_width(slot), _height(slot)), _padMargin,
      edgeSnap: _settings.flag(slot, 'snap', false));

  void _finishButtonDrag(int slot, Size viewport) {
    if (_viewport != viewport || _moving != slot) return;
    final p = _lastDrop ?? _landing(slot, viewport);
    setState(() {
      _clearGuides();
      _moving = null;
      if (p == null) {
        _positions.clear();
      } else {
        _positions[slot] = p;
      }
    });
    if (p == null) return;
    final extent = _extent(slot, viewport);
    _savePoint(slot, p - _padOrigin, extent);
  }

  void _cancelMove() {
    if (mounted)
      setState(() {
        _positions.clear();
        _clearGuides();
        _moving = null;
      });
  }

  Widget _editable(int slot, Size viewport, Widget child) {
    if (_settings.locked) {
      final style = _settings.styleFor(slot);
      final conflict = movementConflict(_settings.commandAt(slot), style);
      final movable =
          style['movable'] ?? (conflict == null && _settings.defaultMovable);
      final face =
          Opacity(opacity: _settings.opacityFor(slot) / 100, child: child);
      if (movesOnHold(style) ||
          !movable ||
          _settings.inheritsHold(_settings.commandAt(slot), style)) return face;
      if (conflict == null) {
        return GestureDetector(
            onPanUpdate: (d) => _move(slot, viewport, d),
            onPanEnd: (_) => _finishButtonDrag(slot, viewport),
            onPanCancel: _cancelMove,
            child: face);
      }
      return Stack(children: [
        face,
        Positioned(
            top: 0,
            right: 0,
            child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => _move(slot, viewport, d),
                onPanEnd: (_) => _finishButtonDrag(slot, viewport),
                onPanCancel: _cancelMove,
                child: const SizedBox.square(
                    dimension: 17,
                    child: Icon(Icons.drag_indicator,
                        size: 14, color: Colors.white))))
      ]);
    }
    return GestureDetector(
        onTap: () => widget.onEdit?.call(slot),
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) => _move(slot, viewport, d),
        onPanEnd: (_) => _finishButtonDrag(slot, viewport),
        onPanCancel: () {
          if (mounted)
            setState(() {
              _positions.clear();
              _clearGuides();
              _moving = null;
            });
        },
        child: AbsorbPointer(child: child));
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.previewSlot;
    if (slot != null) {
      final grouped = _settings.layout.owner(slot) != null;
      final interactive = widget.trace != null;
      final face = _isWheel(slot)
          ? _wheel(slot)
          : interactive
              ? _buildButton(slot, context, grouped: grouped)
              : _buttonFace(slot, context, grouped,
                  indicator: widget.previewIndicator);
      final preview = Opacity(
          opacity: _settings.opacityFor(slot) / 100,
          child: ColoredBox(
              color: grouped
                  ? Color(_settings.styleFor(slot)['color'] ?? _padColor.value)
                  : Colors.transparent,
              child: face));
      // The script editor owns its ControlSurface and supplies the indicator.
      return interactive
          ? preview
          : _previewFeedback(slot, IgnorePointer(child: preview));
    }
    return Positioned.fill(
        child: LayoutBuilder(builder: (context, constraints) {
      final viewport = constraints.biggest;
      if (_viewport != viewport) {
        _anchors.clear();
        _visibility.removeWhere((id, _) => _parents.containsKey(id));
        _drag.clear();
        _releaseAll();
        _moving = null;
        _clearGuides();
        _viewport = viewport;
        _positions.clear();
      }

      _parents = _settings.layout.childParents;
      _portraitDefaults(_fullSize(viewport));
      _groupRects.clear();
      final panels = <int, Widget>{};
      final bounds = <Rect>[
        if (widget.inputObstacle != null) widget.inputObstacle!
      ];
      final reserved = <Rect>[];
      if (_inputActive &&
          _settings.appearance['keepOrder'] != false &&
          _drag.isEmpty &&
          _moving == null) {
        for (final id in _settings.slots.where(_slotVisible)) {
          final point = _initialPosition(id, viewport);
          final area = point & _size(id);
          if ((_limit(id, viewport, point) - point).distance < .01 &&
              !bounds.any(area.overlaps)) reserved.add(area);
        }
        bounds.addAll(reserved);
      }
      final children = <ControlPanel>[];
      void place(ControlPanel panel, List<Rect> occupied) {
        final first = occupied.length;
        panels[panel.id] = KeyedSubtree(
            key: ValueKey('group-${panel.id}'),
            child: _panel(panel, viewport, occupied));
        if (occupied.length > first) {
          _groupRects[panel.id] =
              occupied.skip(first).reduce((a, b) => a.expandToInclude(b));
        }
      }

      for (final panel in _settings.layout.panels) {
        if (widget.collapse && _settings.inputMode(panel) == 'hide') continue;
        if (_parents.containsKey(panel.id)) {
          if (_settings.locked && _open(panel)) children.add(panel);
        } else if (panel.foldable || _open(panel) || !_settings.locked) {
          place(panel, bounds);
        }
      }
      if (reserved.isNotEmpty) {
        final first = widget.inputObstacle == null ? 0 : 1;
        bounds.removeRange(first, first + reserved.length);
      }
      if (_moving == null && _drag.isEmpty) {
        _positions.clear();
        _layout(viewport, bounds);
      }
      // A temporary submenu must never displace a permanent control.
      if (children.isNotEmpty) {
        final occupied = _controlRects(_positions, bounds);
        final first = occupied.length;
        for (final child in children) {
          place(child, occupied);
        }
        bounds.addAll(occupied.skip(first));
      }
      if (widget.inputObstacle != null) bounds.removeAt(0);
      if (!_settings.locked && widget.ffi != null) {
        _settings.editBounds
          ..clear()
          ..addAll(_groupRects)
          ..addAll({
            for (final id in _positions.keys)
              id: _positions[id]! & Size(_width(id), _height(id))
          });
      }
      final controls = _controlRects(_positions, bounds);
      widget.onBounds?.call(controls, bounds.firstOrNull);
      if (widget.ffi != null) _updateBlockedRects(controls);
      final moving = _moving;
      if (!_settings.locked && widget.ffi != null) {
        final active = moving ?? _drag.keys.firstOrNull;
        final movingRect = active == null ? null : _settings.editBounds[active];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _settings.editDrag.value = movingRect;
        });
      }
      final landing = moving == null ? null : _lastDrop;
      return Stack(key: ValueKey(_wide), children: [
        if (!_settings.locked)
          Positioned.fill(
              child: IgnorePointer(
                  child: ColoredBox(
                      color: Colors.black.withOpacity(
                          ((_settings.appearance['editShade'] ?? 15) as num)
                                  .clamp(0, 60) /
                              100)))),
        for (final entry in panels.entries)
          if (!_drag.containsKey(entry.key) && !_parents.containsKey(entry.key))
            entry.value,
        for (final slot in [
          ..._positions.keys.where((id) => id != moving),
          if (moving != null && _positions.containsKey(moving)) moving
        ])
          Positioned(
              key: ValueKey(slot),
              left: _positions[slot]!.dx,
              top: _positions[slot]!.dy,
              child: _fade(
                  slot,
                  _editable(
                      slot,
                      viewport,
                      _isWheel(slot)
                          ? _wheel(slot)
                          : Builder(
                              builder: (ctx) => _buildButton(slot, ctx))))),
        for (final entry in panels.entries)
          if (_drag.containsKey(entry.key) || _parents.containsKey(entry.key))
            entry.value,
        if (!_settings.locked)
          for (final entry in {
            ..._groupRects,
            for (final id in _positions.keys)
              id: _positions[id]! & Size(_width(id), _height(id))
          }.entries)
            if (_fixed(entry.key))
              Positioned(
                  top: entry.value.top,
                  right: viewport.width - entry.value.right,
                  child: const IgnorePointer(
                      child: Icon(Icons.lock_rounded,
                          size: 13, color: Colors.white70))),
        if (_gestureSlot != null &&
            _settings.styleFor(_gestureSlot!)['secondDrag'] != null)
          Positioned.fill(
              child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _extraPointer ??= e.pointer,
                  onPointerMove: (e) {
                    if (_gestureSlot != null)
                      _bindMove(e, _gestureSlot!, context, extra: true);
                  },
                  onPointerUp: (e) => _endMotion(e.pointer),
                  onPointerCancel: (e) => _endMotion(e.pointer))),
        Positioned.fill(
            child: IgnorePointer(
                child: _feedback(
                    moving == null || landing == null
                        ? _groupLanding
                        : landing & Size(_width(moving), _height(moving)),
                    _padMargin))),
      ]);
    }));
  }

  bool _fixed(int id) {
    final panel = _settings.layout.panel(id);
    final style = panel?.style ?? _settings.styleFor(id);
    final action = panel?.axis ?? _settings.commandAt(id);
    if (panel == null && movesOnHold(style)) return false;
    return (panel != null && panel.dock != 'free') ||
        !(style['movable'] ??
            (movementConflict(action, style) == null &&
                _settings.defaultMovable));
  }

  Widget _feedback(Rect? landing, double margin) {
    final edit = !_settings.locked;
    final shapeRects = <Rect>{
      for (final entry in _groupRects.entries)
        if (_settings.layout.panel(entry.key)?.axis == 'stack') entry.value
    };
    final isDeck = _drag.isNotEmpty &&
        _settings.layout.panel(_drag.keys.first)?.axis == 'stack';
    final moving = _moving ?? _drag.keys.firstOrNull;
    double radiusFor(int id, Rect rect) {
      final group = _settings.layout.panel(id);
      return ControlGeometry(group?.style ?? _settings.styleFor(id))
          .radius(rect.size,
              fallback: group == null
                  ? null
                  : group.axis == 'stack'
                      ? 11
                      : rect.width == rect.height
                          ? rect.width / 2
                          : 13);
    }

    final style = {
      ..._dragStyle,
      'deckRects': shapeRects,
      'isDeck': isDeck,
      if (moving != null && landing != null)
        'activeRadius': radiusFor(moving, landing),
      'radii': <Rect, double>{
        for (final entry in _groupRects.entries)
          entry.value: radiusFor(entry.key, entry.value),
        for (final entry in _positions.entries)
          entry.value & _size(entry.key):
              radiusFor(entry.key, entry.value & _size(entry.key)),
      }
    };
    final mode = style['dragOutline'] ?? (edit ? 'always' : 'contact');
    final requested = _requested;
    final primary = Theme.of(context).colorScheme.primary;
    final spacing = _option('spacing', 4);
    final contacts = [
      if (requested != null)
        for (final other in _obstacles)
          if (requested.overlaps(other.inflate(spacing))) other
    ];
    if (requested != null) {
      for (final other in contacts) {
        final direction = other.center - requested.center;
        if (direction.distance > 1) _directions[other] = direction;
      }
    }
    final edge = requested != null &&
        (requested.left <= margin + .01 ||
            requested.top <= margin + .01 ||
            requested.right >= _viewport!.width - margin - .01 ||
            requested.bottom >= _viewport!.height - margin - .01);
    final collision = contacts.isNotEmpty || edge;
    final outline = mode != 'off' &&
        (collision || mode == 'always' || (mode == 'snap' && _snapped));
    final tint = style['outlineColor'] is int
        ? Color(style['outlineColor'])
        : collision
            ? _padActiveColor
            : primary;
    final alpha = (style['outlineAlpha'] ?? 65) / 100;
    final guides =
        style['guides'] == true && (_guideX != null || _guideY != null);
    final duration = rdEffects.time(120);
    return AnimatedSwitcher(
        duration: Duration.zero,
        reverseDuration: duration,
        child: landing == null || requested == null
            ? const SizedBox.shrink()
            : Stack(key: const ValueKey('drag-feedback'), children: [
                ControlLanding(
                    landing, requested, contacts.isNotEmpty, style, edit),
                if (guides)
                  CustomPaint(
                      size: Size.infinite,
                      painter: _GuidePainter(
                          _guideX,
                          _guideY,
                          primary.withOpacity(
                              (edit ? .6 : .3) * (_snapped ? 1 : .65)),
                          style['showGaps'] != false &&
                                  style['equalSpacing'] != false
                              ? _obstacles
                              : const [],
                          landing)),
                AnimatedSwitcher(
                    duration: Duration.zero,
                    reverseDuration: duration,
                    child: !outline
                        ? const SizedBox.shrink()
                        : CustomPaint(
                            key: const ValueKey('drag-outline'),
                            size: Size.infinite,
                            painter: ControlOutlinePainter(
                                landing,
                                requested,
                                contacts,
                                tint.withOpacity(alpha),
                                _option('outlineWidth', 1.5),
                                margin,
                                mode == 'always',
                                style,
                                Map.of(_directions)))),
              ]));
  }

  Offset _snap(Offset point, Offset extent) {
    final distances = [
      point.dx,
      extent.dx - point.dx,
      point.dy,
      extent.dy - point.dy
    ];
    return switch (distances.indexOf(distances.reduce(math.min))) {
      0 => Offset(0, point.dy),
      1 => Offset(extent.dx, point.dy),
      2 => Offset(point.dx, 0),
      _ => Offset(point.dx, extent.dy)
    };
  }

  int? _selectingGroup;
  int? _highlightedKey;
  bool _wasExpanded = false;

  final _pages = <int, int>{};
  Widget? _radialGroup(ControlPanel group, List<ControlKey> keys, Size viewport,
      List<Rect> bounds, double side, bool expanded) {
    final gap =
        (group.gap + 6.0) * (group.style['groupScale'] as int? ?? 100) / 100;
    final saved =
        (_wide ? group.landscape : group.portrait ?? _portrait[group.id]) ??
            (_wide ? const Offset(1, .5) : const Offset(.5, 1));
    final available = Offset(viewport.width - side - 2 * _padMargin,
        viewport.height - side - 2 * _padMargin);
    if (available.dx < 0 || available.dy < 0) return null;
    final anchor = _anchors[group.id];
    final fraction = switch (group.dock) {
      'anchor' when anchor != null => Offset(
          ((anchor.dx - side / 2 - _padMargin) / math.max(1.0, available.dx))
              .clamp(0.0, 1.0),
          ((anchor.dy - side / 2 - _padMargin) / math.max(1.0, available.dy))
              .clamp(0.0, 1.0)),
      'left' => const Offset(0, .5),
      'right' => const Offset(1, .5),
      'top' => const Offset(.5, 0),
      'bottom' => const Offset(.5, 1),
      _ => saved
    };
    final full = _fullSize(viewport);
    final desired = group.dock == 'free'
        ? _inputPoint(
            group.id,
            Offset(fraction.dx * (full.width - side - 2 * _padMargin),
                fraction.dy * (full.height - side - 2 * _padMargin)),
            available)
        : Offset(fraction.dx * available.dx, fraction.dy * available.dy);
    final style = group.style;
    final heading = style['heading'] as int? ?? -1;
    final headingOrigin = widget.collapse &&
            group.dock == 'free' &&
            _settings.inputPosition(group.id, _wide, available) != null
        ? Offset((desired.dx / math.max(1, available.dx)).clamp(0, 1),
            (desired.dy / math.max(1, available.dy)).clamp(0, 1))
        : fraction;
    final angle = group.axis == 'ring'
        ? 270
        : heading >= 0
            ? heading
            : expansionDirection(headingOrigin, style['directions'] ?? 255);
    final corner = (headingOrigin.dx == 0 || headingOrigin.dx == 1) &&
        (headingOrigin.dy == 0 || headingOrigin.dy == 1);
    final arc = group.axis == 'ring'
        ? 360
        : style['autoArc'] == true
            ? (corner ? 90 : 180)
            : style['arc'] as int? ?? 180;
    final layout = RadialLayout.fit(
        count: keys.length,
        side: side,
        gap: gap,
        viewport: Size(
            viewport.width - 2 * _padMargin, viewport.height - 2 * _padMargin),
        degrees: arc,
        heading: angle,
        mode: style['distribution'] ?? 'single',
        perPage: style['perPage'] ?? 5,
        page: _pages[group.id] ?? 0,
        radius: style['radius'] ?? 0);
    if (layout == null) return null;
    final offsets = layout.offsets;
    final pages = (keys.length + layout.pageSize - 1) ~/ layout.pageSize;
    final page = (_pages[group.id] ?? 0) % pages;
    keys = keys.skip(page * layout.pageSize).take(layout.pageSize).toList();
    final footprint =
        expanded ? layout.bounds : Offset.zero & Size.square(side);
    final min = Offset(-footprint.left, -footprint.top);
    final max = Offset(viewport.width - 2 * _padMargin - footprint.right,
        viewport.height - 2 * _padMargin - footprint.bottom);
    Offset limit(Offset p) =>
        Offset(p.dx.clamp(min.dx, max.dx), p.dy.clamp(min.dy, max.dy));
    final resting = _drag[group.id] ?? desired;
    var point = limit(resting);
    if (bounds.isNotEmpty && _drag.isEmpty) {
      final origin = footprint.topLeft + _padOrigin;
      final free = nearestOverlayPosition(point + origin, footprint.size,
          (Offset.zero & viewport).deflate(_padMargin), bounds);
      if (free != null) point = limit(free - origin);
    }
    final fused = !expanded && style['fuse'] == true;
    final frozen = _fixedGroups[group.id];
    if (frozen != null) point = frozen.topLeft - footprint.topLeft - _padOrigin;
    final center = fused
        ? Offset(
            point.dx == 0
                ? 0
                : point.dx == available.dx
                    ? viewport.width - side
                    : point.dx + _padMargin,
            point.dy == 0
                ? 0
                : point.dy == available.dy
                    ? viewport.height - side
                    : point.dy + _padMargin)
        : point + _padOrigin;
    final round = Radius.circular(side / 2);
    final handleRadius = BorderRadius.only(
        topLeft:
            fused && (center.dx == 0 || center.dy == 0) ? Radius.zero : round,
        topRight:
            fused && (center.dx + side == viewport.width || center.dy == 0)
                ? Radius.zero
                : round,
        bottomLeft:
            fused && (center.dx == 0 || center.dy + side == viewport.height)
                ? Radius.zero
                : round,
        bottomRight: fused &&
                (center.dx + side == viewport.width ||
                    center.dy + side == viewport.height)
            ? Radius.zero
            : round);
    final color = Color(style['color'] ?? _padColor.value);
    Widget surface(Widget child, {bool highlighted = false}) => Material(
        animationDuration: rdEffects.time(170),
        shape: RoundedRectangleBorder(
            borderRadius: handleRadius,
            side: (style['border'] ?? rdEffects.frame('pad'))
                ? const BorderSide(color: Colors.white24)
                : BorderSide.none),
        clipBehavior: Clip.antiAlias,
        color: highlighted ? const Color(0xff32699e) : color,
        child: child);
    final firstBound = bounds.length;
    final children = <Widget>[];
    final hasHandle = group.foldable || !_settings.locked || pages > 1;
    if (hasHandle) {
      bounds.add(center & Size.square(side));
      Widget handle = surface(Semantics(
          label: (expanded ? '收起' : '展开') + group.name,
          child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(expanded ? Icons.expand_more : Icons.widgets_outlined,
                  color: Colors.white, size: side * .53),
              onPressed: () {
                if (group.foldable) {
                  _activate('toggle:' + group.id.toString(), context);
                } else if (pages > 1) {
                  setState(() => _pages[group.id] = (page + 1) % pages);
                }
              })));
      if (pages > 1 && expanded) {
        handle = GestureDetector(
            onHorizontalDragEnd: (d) {
              final step = (d.primaryVelocity ?? 0) > 0 ? -1 : 1;
              setState(() => _pages[group.id] = (page + step) % pages);
            },
            child: Stack(fit: StackFit.expand, children: [
              handle,
              IgnorePointer(
                  child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Text('${page + 1}/$pages',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 9))))
            ]));
      }
      if (_settings.locked && widget.ffi != null && style['slide'] != false) {
        void finishSelection(bool commit) {
          if (_selectingGroup != group.id) return;
          final selected =
              keys.where((k) => k.id == _highlightedKey).firstOrNull;
          setState(() {
            _selectingGroup = null;
            _highlightedKey = null;
            _visibility[group.id] = _wasExpanded;
          });
          if (!commit ||
              selected == null ||
              !(widget.available?.call(selected.command) ?? true)) return;
          final child = _settings.layout.childOf(selected);
          if (child != null) {
            _visibility[group.id] = true;
            _anchors[child.id] = center +
                offsets[keys.indexOf(selected)] +
                Offset(side / 2, side / 2);
            _activate(selected.command, context);
            return;
          }
          final action = _actionFor(selected.command, context, selected.id);
          final scroll = action.scrollDirection;
          if (scroll == null) {
            action.onTap?.call();
          } else if (action.scrollHorizontal) {
            _input.scroll(0, x: scroll);
          } else {
            _input.scroll(scroll);
          }
        }

        handle = ControlHold(
            delay: _settings.holdDelay,
            onLongPressStart: (_) {
              if (_selectingGroup != null) return;
              setState(() {
                _selectingGroup = group.id;
                _wasExpanded = expanded;
                _visibility[group.id] = true;
              });
            },
            onLongPressMoveUpdate: (details) {
              if (_selectingGroup != group.id) return;
              if (details.offsetFromOrigin.distance < side * .4) {
                if (_highlightedKey != null)
                  setState(() => _highlightedKey = null);
                return;
              }
              final box = context.findRenderObject() as RenderBox;
              final vector = box.globalToLocal(details.globalPosition) -
                  center -
                  Offset(side / 2, side / 2);
              int? selected;
              double best = side * .62;
              for (final e in offsets.asMap().entries) {
                final distance = (vector - e.value).distance;
                if (distance < best) {
                  best = distance;
                  selected = keys[e.key].id;
                }
              }
              if (selected != _highlightedKey)
                setState(() => _highlightedKey = selected);
            },
            onLongPressEnd: (_) => finishSelection(true),
            onLongPressCancel: () => finishSelection(false),
            child: handle);
      }
      if (group.dock == 'free' &&
          (!_settings.locked ||
              (style['movable'] ??
                  (pages == 1 &&
                      style['slide'] == false &&
                      _settings.defaultMovable))))
        handle = _groupMovement(group, handle,
            (d) => _moveGroup(group.id, point, d, limit, group.snap), () {
          final dest = limit(_groupDrop(group.id, point));
          _endGroup(group.id);
          _savePoint(group.id, dest, available);
        });
      children.add(AnimatedPositioned.fromRect(
          key: ValueKey('handle-' + group.id.toString()),
          duration: _inputActive ||
                  _drag.containsKey(group.id) ||
                  _selectingGroup == group.id
              ? Duration.zero
              : rdEffects.time(170),
          curve: Curves.easeOutCubic,
          rect: center & Size.square(side),
          child: Opacity(
              opacity: _settings.opacityFor(group.id) / 100, child: handle)));
    }
    for (final entry in keys.asMap().entries) {
      final key = entry.value;
      final rect = (center + offsets[entry.key]) & Size.square(side);
      if (expanded) bounds.add(rect);
      final selecting = _selectingGroup == group.id;
      children.add(TweenAnimationBuilder<double>(
          key: ValueKey(key.id),
          tween: Tween<double>(end: expanded ? 1 : 0),
          duration:
              selecting ? Duration.zero : rdEffects.time(expanded ? 170 : 130),
          curve: Curves.easeOutCubic,
          builder: (context, progress, child) {
            if (progress == 0) return const SizedBox.shrink();
            final offset = center + offsets[entry.key] * progress;
            return Positioned.fromRect(
                rect: offset & Size.square(side),
                child: AbsorbPointer(
                    absorbing: selecting || progress < 1 || !expanded,
                    child: Opacity(
                        opacity: progress * _settings.opacityFor(key.id) / 100,
                        child: child)));
          },
          child: Builder(
              builder: (ctx) => surface(
                  highlighted: _highlightedKey == key.id,
                  GestureDetector(
                      onTap: _settings.locked
                          ? null
                          : () => widget.onEdit?.call(key.id),
                      child: AbsorbPointer(
                          absorbing: !_settings.locked,
                          child: Center(
                              child: _buildButton(key.id, ctx,
                                  grouped: true))))))));
    }
    // Keep the handle above keys passing through it during a quick reversal.
    if (hasHandle) children.add(children.removeAt(0));
    return Positioned.fill(
        key: ValueKey('radial-' + group.id.toString()),
        child: _fade(group.id, Stack(children: children),
            group: group, regions: bounds.sublist(firstBound)));
  }

  final _deckSelection = <int, int>{};
  final _previewDeck = GlobalKey<_ControlDeckState>();
  Timer? _demo;
  void playPreview() {
    if (widget.ffi != null) return;
    _demo?.cancel();
    final deck = _previewDeck.currentState;
    if (deck != null) {
      deck.demonstrate();
      return;
    }
    final group = _settings.layout.panels.firstOrNull;
    if (widget.previewSlot == null && group != null && group.foldable) {
      final wasOpen = _open(group);
      setState(() => _visibility[group.id] = !wasOpen);
      _demo = Timer(rdEffects.time(650), () {
        if (mounted) setState(() => _visibility.remove(group.id));
      });
      return;
    }
    final slot = widget.previewSlot ?? group?.keys.firstOrNull?.id;
    if (slot == null) return;
    if (_isWheel(slot)) {
      _wheelSlot = slot;
      _wheelOffset.value = -30;
      _demo = Timer(rdEffects.time(480), () {
        _wheelSlot = null;
        _wheelOffset.value = null;
      });
    } else {
      _endFeedback(-1);
      _pressFeedback(-1, slot);
      _demo = Timer(
          _settings.holdDelay + rdEffects.time(320), () => _endFeedback(-1));
    }
  }

  void _stackAction(ControlKey key, BuildContext ctx) {
    if (widget.ffi == null || !_settings.locked) {
      widget.trace?.call(key.command);
      widget.onEdit?.call(key.id);
      return;
    }
    _dispatch(key.command, ctx, key.id);
  }

  void screenAction(String command) {
    final target = ControlLayout.target(command);
    if (target != null && _settings.layout.panel(target) == null) return;
    if (widget.available?.call(command) ?? true)
      _dispatch(command, context, -2);
  }

  void interruptInput() => _releaseAll();

  void _dispatch(String command, BuildContext ctx, int slot) {
    if (widget.ffi == null || !mounted || !_settings.locked) return;
    final action = _actionFor(command, ctx, slot);
    final scroll = action.scrollDirection;
    if (scroll == null) {
      action.onTap?.call();
    } else if (action.scrollHorizontal) {
      _input.scroll(0, x: scroll);
    } else {
      _input.scroll(scroll);
    }
  }

  Widget _panel(ControlPanel panel, Size viewport, List<Rect> bounds) {
    final expanded = _open(panel) || (!_settings.locked && !widget.collapse);
    final keys = panel.keys
        .where((key) =>
            !_settings.locked || (widget.available?.call(key.command) ?? true))
        .toList();

    final deck = panel.axis == 'stack' && keys.length > 1
        ? List<ControlKey>.of(keys)
        : null;
    if (deck != null) keys.removeRange(1, keys.length);
    final count = keys.length + (panel.foldable ? 1 : 0);
    if (count == 0 || viewport.shortestSide < 32)
      return const SizedBox.shrink();
    final bar = panel.foldable &&
        const {'auto', 'horizontal', 'vertical'}.contains(panel.axis);
    final saved =
        (_wide ? panel.landscape : panel.portrait ?? _portrait[panel.id]) ??
            (_wide ? const Offset(1, .5) : const Offset(.5, 1));
    final dock = switch (panel.dock) {
      'left' => const Offset(0, .5),
      'right' => const Offset(1, .5),
      'top' => const Offset(.5, 0),
      'bottom' => const Offset(.5, 1),
      _ => saved
    };
    final mask = panel.style['barMask'] as int? ??
        (panel.name == '工具栏' && panel.axis == 'auto' ? 17 : null) ??
        (panel.axis == 'vertical'
            ? 68
            : panel.axis == 'horizontal'
                ? 17
                : 85);
    final remembered =
        widget.collapse && panel.dock == 'free' && _settings.rememberInput
            ? panel.style[ControlPadSettings.inputKey(_wide)]
            : null;
    final direction = bar
        ? expansionDirection(
            remembered == null
                ? dock
                : Offset(remembered[0] ? 1 : 0, remembered[1] ? 1 : 0),
            mask)
        : 0;
    final reverse = direction == 180 || direction == 270;
    final vertical = bar
        ? direction == 90 || direction == 270
        : panel.axis == 'vertical' || panel.axis == 'auto' && _wide;
    final segmented = panel.axis == 'segments';
    final scale = (panel.style['groupScale'] as int? ?? 100) / 100.0;
    final gap = segmented ? 0.0 : panel.gap * scale;
    final side = _settings.groupSide(panel);
    // Toolbar cells already include icon padding. An extra frame would
    // move the handle when the toolbar opens against an edge.
    final inset = bar
        ? 0.0
        : math.min(3.0 * side / ControlPadSettings.defaultButtonSize,
            (viewport.shortestSide - 2 * _padMargin) / 2);
    const margin = _padMargin;
    final usable =
        Size(viewport.width - 2 * margin, viewport.height - 2 * margin);
    if ((panel.axis == 'ring' || panel.axis == 'fan') && keys.isNotEmpty) {
      final radial =
          _radialGroup(panel, keys, viewport, bounds, side, expanded);
      if (radial != null) return radial;
    }
    final cross = panel.axis == 'cross' &&
        keys.length == 5 &&
        !panel.foldable &&
        usable.width >= side * 3 + gap * 2 + 2 * inset;
    final columns = cross
        ? 3
        : panel.axis == 'grid'
            ? math.min(
                count,
                math.min(
                    4,
                    math.max(
                        1,
                        ((usable.width - 2 * inset + gap) / (side + gap))
                            .floor())))
            : vertical
                ? 1
                : count;
    final rows = cross ? 3 : (count / columns).ceil();
    final width =
        math.min(usable.width, columns * (side + gap) - gap + 2 * inset);
    final height =
        math.min(usable.height, rows * (side + gap) - gap + 2 * inset);
    final ball = (panel.style['ballSize'] ?? side)
        .toDouble()
        .clamp(0.0, viewport.shortestSide - 2 * _padMargin)
        .toDouble();
    final displaySize = expanded ? Size(width, height) : Size.square(ball);
    final extent = Offset(
        usable.width - displaySize.width, usable.height - displaySize.height);
    final trigger = _settings.layout.keys
        .where((k) => ControlLayout.target(k.command) == panel.id)
        .firstOrNull;
    final anchor = panel.dock == 'anchor'
        ? _anchors[panel.id] ??
            (trigger == null
                ? null
                : _initialPosition(trigger.id, viewport) +
                    Offset(_width(trigger.id) / 2, _width(trigger.id) / 2))
        : null;
    Offset limit(Offset p) =>
        Offset(p.dx.clamp(0, extent.dx), p.dy.clamp(0, extent.dy));
    final start = switch (panel.dock) {
      'top' => Offset(extent.dx / 2, 0),
      'bottom' => Offset(extent.dx / 2, extent.dy),
      'left' => Offset(0, extent.dy / 2),
      'right' => Offset(extent.dx, extent.dy / 2),
      _ => anchor == null
          ? ((_wide ? panel.landscape : panel.portrait) == null
              ? Offset((usable.width - width) * saved.dx,
                  (usable.height - height) * saved.dy)
              : Offset(extent.dx * saved.dx, extent.dy * saved.dy))
          : anchor - Offset(width / 2 + margin, height / 2 + margin)
    };
    final handleExtent = Offset(
        math.max(0, viewport.width - ball - 2 * _padMargin),
        math.max(0, viewport.height - ball - 2 * _padMargin));
    final handleOrigin =
        Offset(handleExtent.dx * dock.dx, handleExtent.dy * dock.dy);
    final shift = reverse && expanded ? handleExtent - extent : Offset.zero;
    final range = bar ? handleExtent : extent;
    final normal = Offset(dock.dx * (range.dx + widget.inputInsets.horizontal),
        dock.dy * (range.dy + widget.inputInsets.vertical));
    final target = panel.dock == 'free' && _inputActive
        ? _inputPoint(panel.id, normal, range) - shift
        : bar && anchor == null
            ? handleOrigin - shift
            : start;
    final point = limit(_drag[panel.id] ?? target);
    var rect = (point + _padOrigin) & displaySize;
    if (_inputActive && _drag.isEmpty) {
      final free = nearestOverlayPosition(rect.topLeft, rect.size,
          (Offset.zero & viewport).deflate(margin), bounds);
      if (free != null) rect = free & rect.size;
    } else if (bounds.any(rect.overlaps) && _drag.isEmpty) {
      final options = [
        for (final other in bounds) ...[
          Offset(rect.left, other.top - height - 6),
          Offset(rect.left, other.bottom + 6),
          Offset(other.left - width - 6, rect.top),
          Offset(other.right + 6, rect.top)
        ]
      ];
      for (final option in options) {
        final candidate = option & rect.size;
        if (candidate.left >= margin &&
            candidate.top >= margin &&
            candidate.right <= viewport.width - margin &&
            candidate.bottom <= viewport.height - margin &&
            !bounds.any(candidate.overlaps)) {
          rect = candidate;
          break;
        }
      }
    }
    if (!expanded) keys.clear();
    final dragOrigin = rect.topLeft - _padOrigin;

    rect = _fixedGroups[panel.id] ?? rect;
    bounds.add(rect);
    final style = panel.style;
    final movable = panel.dock == 'free' &&
        (!_settings.locked ||
            (style['movable'] ??
                (movementConflict(panel.axis, style) == null &&
                    _settings.defaultMovable)));
    // Composite the group once so overlapping cards, borders and icons
    // do not build up alpha. A brighter member may override its parent.
    final groupOpacity = _settings.opacityFor(panel.id);
    final layerOpacity = (expanded ? deck ?? keys : keys).fold<int>(
        groupOpacity,
        (maximum, key) =>
            math.max(maximum, key.style['opacity'] as int? ?? groupOpacity));
    final chrome = groupOpacity / layerOpacity;
    final borderColor =
        Colors.white24.withAlpha((Colors.white24.alpha * chrome).round());
    final color = Color(style['color'] ?? _padColor.value).withOpacity(chrome);
    final radius = BorderRadius.circular(ControlGeometry(style)
        .radius(rect.size, fallback: expanded ? 13 * scale : side));
    final looseDeck = deck != null && expanded && !panel.foldable;
    Widget body = Material(
        color: looseDeck ? Colors.transparent : color,
        borderRadius: radius,
        clipBehavior: deck != null ? Clip.none : Clip.antiAlias,
        child: Container(
            foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border:
                    !looseDeck && (style['border'] ?? rdEffects.frame('pad'))
                        ? Border.all(color: borderColor)
                        : null),
            child: SingleChildScrollView(
                clipBehavior: deck != null ? Clip.none : Clip.hardEdge,
                reverse: reverse,
                scrollDirection: cross || vertical || panel.axis == 'grid'
                    ? Axis.vertical
                    : Axis.horizontal,
                child: SizedBox(
                    width: expanded
                        ? columns * (side + gap) - gap + 2 * inset
                        : rect.width,
                    child: Padding(
                        padding: EdgeInsets.all(expanded ? inset : 0),
                        child: Wrap(
                            textDirection: reverse && !vertical
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            verticalDirection: reverse && vertical
                                ? VerticalDirection.up
                                : VerticalDirection.down,
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              if (panel.foldable)
                                SizedBox.square(
                                    dimension: expanded ? side : ball,
                                    child: IconButton(
                                        padding: EdgeInsets.zero,
                                        tooltip: _settings
                                                    .appearance['holdLabels'] !=
                                                true
                                            ? null
                                            : (expanded ? '收起' : '展开') +
                                                panel.name,
                                        icon: Icon(
                                            expanded
                                                ? Icons.expand_more
                                                : Icons.widgets_outlined,
                                            size: expanded
                                                ? side * .53
                                                : ball *
                                                    (style['ballIcon'] ?? 52) /
                                                    100,
                                            color: Colors.white
                                                .withOpacity(chrome)),
                                        onPressed: () => _activate(
                                            'toggle:${panel.id}', context))),
                              for (final k in keys) ...[
                                if (cross &&
                                    (k == keys.first || k == keys.last))
                                  SizedBox.square(dimension: side),
                                SizedBox.square(
                                    key: ValueKey(k.id),
                                    dimension: side,
                                    child: DecoratedBox(
                                        decoration: BoxDecoration(
                                            border: segmented &&
                                                    (panel.foldable ||
                                                        k != keys.first)
                                                ? Border(
                                                    left: BorderSide(
                                                        width: .5,
                                                        color: borderColor))
                                                : null),
                                        child: Center(
                                            child: Builder(builder: (ctx) {
                                          if (deck != null)
                                            return _ControlDeck(
                                                delay: _settings.holdDelay,
                                                initialIndex:
                                                    (_deckSelection[panel.id] ?? 0) %
                                                        deck.length,
                                                onSelected: (i) {
                                                  _deckSelection[panel.id] = i;
                                                  widget.trace?.call('选中 · ' +
                                                      deck[i].command);
                                                },
                                                key: widget.ffi == null &&
                                                        widget.onEdit != null &&
                                                        _settings.layout.panels
                                                                .first.id ==
                                                            panel.id
                                                    ? _previewDeck
                                                    : ValueKey(panel.id),
                                                cards: deck,
                                                groupOpacity: groupOpacity,
                                                layerOpacity: layerOpacity,
                                                style: style,
                                                side: side,
                                                enabled: _settings.locked,
                                                pressFeedback:
                                                    _settings.appearance['pressFeedback'] !=
                                                        false,
                                                corner: Offset(
                                                    rect.center.dx < viewport.width / 2
                                                        ? 1
                                                        : -1,
                                                    rect.center.dy < viewport.height / 2
                                                        ? 1
                                                        : -1),
                                                face: (key) =>
                                                    _buildButton(key.id, ctx, grouped: true),
                                                activate: (key) => _stackAction(key, ctx));
                                          final button = _buildButton(k.id, ctx,
                                              grouped: true);
                                          return GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: _settings.locked
                                                  ? null
                                                  : () =>
                                                      widget.onEdit?.call(k.id),
                                              child: AbsorbPointer(
                                                  absorbing: !_settings.locked,
                                                  child: Opacity(
                                                      opacity:
                                                          _settings.opacityFor(
                                                                  k.id) /
                                                              layerOpacity,
                                                      child: button)));
                                        })))),
                                if (cross && k == keys.first)
                                  SizedBox.square(dimension: side)
                              ]
                            ]))))));
    if (movable)
      body = _groupMovement(panel, body,
          (e) => _moveGroup(panel.id, dragOrigin, e, limit, panel.snap), () {
        final current = limit(_groupDrop(panel.id, dragOrigin));
        final range = bar ? handleExtent : extent;
        final handle = current + shift;
        final dest = Offset(
            handle.dx.clamp(0.0, range.dx), handle.dy.clamp(0.0, range.dy));
        _endGroup(panel.id);
        _savePoint(panel.id, dest, range);
      });
    if (expanded &&
        _settings.locked &&
        (panel.dismiss || _parents.containsValue(panel.id))) {
      body = _groupRegion(panel, body);
    }
    return AnimatedPositioned.fromRect(
        key: ValueKey('panel-' + panel.id.toString()),
        rect: rect,
        duration: _drag.containsKey(panel.id) || _inputActive
            ? Duration.zero
            : rdEffects.time(165),
        curve: Curves.easeOutCubic,
        child: _fade(
            panel.id, Opacity(opacity: layerOpacity / 100, child: body),
            group: panel));
  }

  Widget _fade(int slot, Widget child,
      {ControlPanel? group, List<Rect>? regions}) {
    if (widget.ffi == null ||
        !(group == null
            ? _settings.flag(slot, 'fade', _settings.overlayBehavior == 'fade')
            : group.style['fade'] ?? _settings.overlayBehavior == 'fade') ||
        !_settings.locked) return child;
    final cursor = widget.ffi!.cursorModel;
    final canvas = widget.ffi!.canvasModel;
    return Builder(
        builder: (viewportContext) => CursorFade(
            regions: regions,
            changes: Listenable.merge([cursor, canvas]),
            opacity: _settings.fadeOpacity,
            radius: _settings.fadeRadius,
            position: () => CursorViewport.global(
                viewportContext,
                cursor.getCursorViewportPosition(
                    canvas.x, canvas.y + canvas.getAdjustY())),
            child: child));
  }

  void _resetWheel(PointerEvent event) {
    if (event.pointer != _wheelPointer) return;
    _wheelPointer = null;
    _wheelSlot = null;
    _stopScrolling();
    _wheelOffset.value = null;
    _wheelPending = 0;
  }

  void _driveWheel(PointerMoveEvent e) {
    if (e.pointer != _wheelPointer) return;
    final slot = _wheelSlot!;
    final style = _settings.styleFor(slot);
    final horizontal = style['horizontal'] == true;
    // The track listener is inside RotatedBox and can also be scaled by FittedBox.
    final pos = widget.ffi == null
        ? e.localPosition.dy
        : horizontal
            ? e.position.dx
            : e.position.dy;
    final travel = ((pos - _wheelStart) / _factor(slot)).clamp(-40.0, 40.0);
    if (travel.sign != _wheelOffset.value?.sign) _wheelPending = 0;
    _wheelOffset.value = travel;
    if (widget.ffi == null) {
      final direction =
          horizontal ? (travel < 0 ? '向左' : '向右') : (travel < 0 ? '向上' : '向下');
      final dead = style['trackDeadZone'] ?? 3;
      final binding = style[travel < 0 ? 'negativeAction' : 'positiveAction'];
      widget.trace?.call(travel.abs() <= dead
          ? '滚轮 · 停止'
          : (binding ?? direction).toString() +
              ' · ' +
              (travel.abs() * 2.5).round().toString() +
              '%');
      return;
    }
    final int deadZone = style['trackDeadZone'] ?? 3;
    final int speed = style['trackSpeed'] ?? 25;
    if (travel.abs() <= deadZone) {
      _stopScrolling();
      _wheelPending = 0;
      return;
    }
    if (_scrollTimer != null) return;
    var last = 0;
    _scrollTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      final now = timer.tick * 16000;
      final seconds = ((now - last) / 1000000).clamp(0.0, 0.05);
      last = now;
      final offset = _wheelOffset.value!;
      final fraction = (offset.abs() - deadZone) / (40 - deadZone);
      final binding = style[offset < 0 ? 'negativeAction' : 'positiveAction'];
      final precise = binding == null && widget.ffi!.ffiModel.isPeerWindows;
      _wheelPending -= offset.sign *
          (0.6 + (speed - .6) * fraction * fraction) *
          seconds *
          (precise ? 120 : 1);
      final steps = _wheelPending.truncate();
      _wheelPending -= steps;
      if (steps == 0) return;
      if (binding != null) {
        _dispatch(binding, context, slot);
      } else if (horizontal) {
        if (precise) {
          _input.scrollTrackpadDelta(0, x: -steps);
        } else {
          _input.scroll(0, x: -steps);
        }
      } else if (precise) {
        _input.scrollTrackpadDelta(steps);
      } else {
        _input.scroll(steps);
      }
    });
  }

  Widget _wheelThumb(int slot) {
    final factor = _factor(slot);
    return RepaintBoundary(
      child: ValueListenableBuilder<double?>(
        valueListenable: _wheelOffset,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var line = 0; line < 3; line++)
            Container(
              margin: EdgeInsets.only(top: line == 0 ? 0 : 2 * factor),
              height: 1.4 * factor,
              width: 8 * factor,
              color: _padColor,
            ),
        ]),
        builder: (_, offset, grip) {
          final active = _wheelSlot == slot;
          return Transform.translate(
            offset: Offset(
                0,
                active
                    ? (offset ?? 0) /
                        40 *
                        math.max(
                            0.0,
                            _size(slot).longestSide / 2 -
                                (_settings.flag(slot, 'ends', true) ? 45 : 16) *
                                    factor)
                    : 0),
            child: Container(
              width: 16 * factor,
              height: 30 * factor,
              decoration: BoxDecoration(
                color: active ? _padActiveColor : const Color(0xff98caff),
                borderRadius: BorderRadius.circular(8 * factor),
              ),
              child: grip,
            ),
          );
        },
      ),
    );
  }

  Widget _wheel(int slot) {
    final style = _settings.styleFor(slot);
    final horizontal = style['horizontal'] == true;
    final factor = _factor(slot);
    final ends = style['ends'] != false;
    final size = _size(slot);
    Widget end(bool first) {
      final command = style[first ? 'startAction' : 'endAction'] ??
          (horizontal
              ? (first ? 'scrollLeft' : 'scrollRight')
              : (first ? 'scrollUp' : 'scrollDown'));
      final icon = _actionFor(command, context, slot).icon;
      return _repeatButton(
          slot,
          SizedBox(
              height: 30 * factor,
              width: size.shortestSide,
              child: RotatedBox(
                  quarterTurns: horizontal ? 1 : 0,
                  child: Icon(icon, color: Colors.white, size: 28 * factor))),
          () => widget.ffi == null
              ? widget.trace?.call(const {
                    'scrollLeft': '向左滚动',
                    'scrollRight': '向右滚动',
                    'scrollUp': '向上滚动',
                    'scrollDown': '向下滚动'
                  }[command] ??
                  command)
              : _dispatch(command, context, slot));
    }

    return Semantics(
        label: 'Scroll',
        child: Container(
            width: size.width,
            height: size.height,
            decoration: BoxDecoration(
                color: Color(style['color'] ?? _padColor.value),
                borderRadius:
                    BorderRadius.circular(ControlGeometry(style).radius(size)),
                border: Border.all(
                    color:
                        _settings.flag(slot, 'border', rdEffects.frame('pad'))
                            ? Colors.white24
                            : Colors.transparent)),
            child: RotatedBox(
                quarterTurns: horizontal ? -1 : 0,
                child: Column(children: [
                  if (ends) end(true),
                  Expanded(
                      child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) {
                            if (_wheelPointer != null ||
                                (widget.ffi == null && widget.trace == null))
                              return;
                            _wheelSlot = slot;
                            _wheelPointer = e.pointer;
                            _wheelStart = widget.ffi == null
                                ? e.localPosition.dy
                                : horizontal
                                    ? e.position.dx
                                    : e.position.dy;
                            _wheelOffset.value = 0;
                          },
                          onPointerMove: _driveWheel,
                          onPointerUp: _resetWheel,
                          onPointerCancel: _resetWheel,
                          child: Center(child: _wheelThumb(slot)))),
                  if (ends) end(false),
                ]))));
  }

  void _bindStart(PointerDownEvent event, int slot, BuildContext ctx,
      Map<String, dynamic> style) {
    if (_gestureOwner != null || !_settings.locked) return;
    final pointer = event.pointer;
    _origins[pointer] = event.position;
    if (!const ['hold', 'drag', 'secondDrag', 'release'].any(style.containsKey))
      return;
    _holds[pointer] = Timer(_settings.holdDelay, () {
      if (!mounted ||
          !ctx.mounted ||
          _gestureOwner != null ||
          !_origins.containsKey(pointer)) return;
      _pendingTaps.remove(slot)?.cancel();
      _gestureOwner = pointer;
      _gestureSlot = slot;
      final command = style['hold'];
      final button = _mouseButtons[command];
      if (button != null) {
        _down(pointer, button, slot);
      } else if (command != null && command != moveControl) {
        _dispatch(command, ctx, slot);
      }
      if (mounted)
        setState(() {
          _pressed[pointer] = slot;
          _sustained.add(pointer);
        });
    });
  }

  void _bindMove(PointerMoveEvent event, int slot, BuildContext ctx,
      {bool extra = false}) {
    final pointer = event.pointer;
    if (extra ? pointer != _extraPointer : pointer != _gestureOwner) {
      final start = _origins[pointer];
      if (start != null && (start - event.position).distance > 12) {
        _origins.remove(pointer);
        _holds.remove(pointer)?.cancel();
      }
      return;
    }
    final style = _settings.styleFor(slot);
    if (movesOnHold(style) ||
        _settings.inheritsHold(_settings.commandAt(slot), style)) {
      if (!extra && _viewport != null) {
        _move(
            slot,
            _viewport!,
            DragUpdateDetails(
                sourceTimeStamp: event.timeStamp,
                globalPosition: event.position,
                delta: event.delta));
      }
      return;
    }
    final command = style[extra ? 'secondDrag' : 'drag'];
    if (command == null) return;
    final button = _mouseButtons[command];
    if (button != null) {
      if (!_held.containsValue(button) && !_dragButtons.containsValue(button))
        unawaited(_input.sendMouse('down', button));
      _dragButtons[pointer] = button;
      padMouseHeld[_input] = true;
      widget.ffi!.cursorModel.updatePan(event.delta, event.position, false);
    } else {
      final amount = (_dragDistance[pointer] ?? 0) + event.delta.distance;
      if (amount >= 20) _dispatch(command, ctx, slot);
      _dragDistance[pointer] = amount % 20;
    }
  }

  void _endMotion(int pointer) {
    _dragDistance.remove(pointer);
    final button = _dragButtons.remove(pointer);
    if (button != null &&
        !_held.containsValue(button) &&
        !_dragButtons.containsValue(button))
      unawaited(_input.releasePadButton(button));
    padMouseHeld[_input] = _held.isNotEmpty || _dragButtons.isNotEmpty;
    if (pointer == _extraPointer) _extraPointer = null;
  }

  void _bindEnd(PointerEvent event, int slot, BuildContext ctx,
      Map<String, dynamic> style, String command) {
    final pointer = event.pointer;
    _holds.remove(pointer)?.cancel();
    if (_origins.remove(pointer) == null) return;
    if (_gestureOwner == pointer) {
      _endMotion(pointer);
      if (_extraPointer != null) _endMotion(_extraPointer!);
      _up(pointer);
      setState(() {
        _gestureOwner = null;
        _gestureSlot = null;
        _pressed.remove(pointer);
        _sustained.remove(pointer);
      });
      if (movesOnHold(style)) {
        if (_moving == slot) {
          if (event is PointerUpEvent) {
            _finishButtonDrag(slot, _viewport!);
          } else {
            _cancelMove();
          }
        }
        return;
      }
      if (event is PointerUpEvent && style['release'] != null)
        _dispatch(style['release'], ctx, slot);
      return;
    }
    if (event is! PointerUpEvent || _gestureOwner != null) return;
    if (style['doubleTap'] == null) {
      _dispatch(command, ctx, slot);
      return;
    }
    final pending = _pendingTaps.remove(slot);
    if (pending != null) {
      pending.cancel();
      _dispatch(style['doubleTap'], ctx, slot);
      return;
    }
    _pendingTaps[slot] = Timer(const Duration(milliseconds: 240), () {
      _pendingTaps.remove(slot);
      if (mounted && ctx.mounted) _dispatch(command, ctx, slot);
    });
  }

  Widget _groupRegion(ControlPanel panel, Widget child) {
    return TapRegion(
      groupId: _region(panel.id),
      onTapOutside: !panel.dismiss
          ? null
          : (_) {
              if (!mounted || !_open(panel)) return;
              setState(() {
                _closeChildren(panel.id);
                if (widget.collapse &&
                    _settings.inputMode(panel) == 'separate') {
                  _settings.setInputProperty(
                      panel.id, ControlPadSettings.openKey(_wide), false);
                } else {
                  _visibility[panel.id] = false;
                }
                _positions.clear();
              });
            },
      child: child,
    );
  }

  Widget _buildButton(int slot, BuildContext ctx, {bool grouped = false}) {
    final program = _settings.layout.key(slot).style['program'];
    if (program == null ||
        !_settings.locked ||
        (widget.ffi == null && widget.trace == null)) {
      return _buttonFace(slot, ctx, grouped);
    }
    final String? name = program['variable'];
    final variable = _variable(name == null ? 'key:$slot' : 'shared:$name');
    return ValueListenableBuilder<double>(
        valueListenable: variable,
        builder: (_, value, __) {
          final Map? indicator = program['indicator'];
          final active = indicator?['value'] == value;
          return _buttonFace(slot, ctx, grouped,
              variable: variable, indicator: active ? indicator : null);
        });
  }

  Widget _buttonFace(int slot, BuildContext ctx, bool grouped,
      {ValueNotifier<double>? variable, Map? indicator}) {
    final command = _settings.commandAt(slot);
    final action = _actionFor(command, ctx, slot);
    final pressed = _pressed.containsValue(slot);
    final sustained = _settings.appearance['holdFeedback'] != false &&
        _sustained.any((id) => _pressed[id] == slot);
    final active = pressed || (action.command == 'dragLock' && _dragLocked);
    final originalStyle = _settings.styleFor(slot);
    final style = !grouped && _settings.inheritsHold(command, originalStyle)
        ? {...originalStyle, 'hold': moveControl}
        : originalStyle;
    final icon = padIcons[indicator?['icon'] ?? style['icon']];
    final label = style['label'];
    final content = Container(
      width: _width(slot),
      height: _height(slot),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: sustained
            ? const Color(0xff95571c)
            : active
                ? const Color(0xff525e6c)
                : indicator?['color'] != null
                    ? Color(indicator!['color'])
                    : grouped
                        ? Colors.transparent
                        : Color(style['color'] ?? _padColor.value),
        borderRadius:
            BorderRadius.circular(ControlGeometry(style).radius(_size(slot))),
        border: Border.all(
          color: grouped
              ? _settings.layout.key(slot).style['border'] == true
                  ? Colors.white24
                  : Colors.transparent
              : !_settings.flag(slot, 'border', rdEffects.frame('pad'))
                  ? Colors.transparent
                  : active
                      ? _padActiveColor
                      : Colors.white24,
          width: sustained ? 3 : 1,
        ),
      ),
      child: icon != null
          ? Icon(icon, size: 21 * _factor(slot), color: Colors.white)
          : label is String && label.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(5),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          style: const TextStyle(color: Colors.white))))
              : const ['left', 'middle', 'right'].contains(command)
                  ? CustomPaint(
                      key: ValueKey('mouse-$command'),
                      size: Size(22 * _factor(slot), 24 * _factor(slot)),
                      painter: _MouseButtonIcon(command,
                          active ? _padActiveColor : const Color(0xff98caff)))
                  : action.icon == Icons.keyboard
                      ? Padding(
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                              child: Text(command,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 13))))
                      : Icon(
                          action.icon,
                          color: active ? _padColor : Colors.white,
                          size: 21 * _factor(slot),
                        ),
    );
    if (widget.ffi == null) {
      if (widget.trace != null &&
          command == 'touchArea' &&
          style['touchMode'] != 'joystick') {
        return _previewFeedback(
            slot,
            GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: style['touchTap'] == false
                    ? null
                    : () => widget.trace?.call('左键'),
                dragStartBehavior: DragStartBehavior.down,
                onPanUpdate: (d) {
                  final delta = d.delta * ((style['touchSpeed'] ?? 100) / 100);
                  widget.trace?.call('触控板 · ' + delta.toString());
                },
                child: content));
      }
      if (widget.trace != null &&
          command == 'touchArea' &&
          style['touchMode'] == 'joystick') {
        void stop(PointerEvent e) {
          if (e.pointer != _joystickPointer) return;
          if (e is PointerUpEvent &&
              _joystickTapOrigin != null &&
              style['touchTap'] != false) {
            widget.trace?.call('左键');
          }
          _stopJoystick();
        }

        return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (_joystickPointer != null) return;
              _joystickTapOrigin = e.position;
              _joystickPointer = e.pointer;
              setState(() => _joystickSlot = slot);
            },
            onPointerMove: (e) {
              if (e.pointer != _joystickPointer) return;
              final side = _size(slot).shortestSide.clamp(48.0, 240.0);
              _moveJoystick(e, slot, Size.square(side));
              widget.trace?.call('摇杆 · ' + _joystickVector.toString());
            },
            onPointerUp: stop,
            onPointerCancel: stop,
            child: _JoystickPad(
                offset: _joystickSlot == slot ? _joystickVector : Offset.zero,
                pressed: _joystickSlot == slot,
                diameter: _size(slot).shortestSide));
      }
      final face = _pressMotion(slot, content);
      // The behavior editor already wraps the button in a ControlSurface.
      if (widget.previewSlot != null && widget.trace == null) return face;
      if (widget.trace != null && style['program'] != null) {
        return _previewFeedback(
            slot,
            ControlSurface(
                key: ValueKey(slot),
                program: style['program'],
                variable: variable,
                delay: _settings.holdDelay,
                trace: widget.trace,
                child: face));
      }
      return _previewFeedback(
          slot,
          GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (widget.trace != null) {
                  widget.trace!(command);
                } else {
                  widget.onEdit?.call(slot);
                }
              },
              child: face));
    }
    Widget child = content;
    final mouse = const {
      'left': MouseButtons.left,
      'right': MouseButtons.right,
      'middle': MouseButtons.wheel
    }[command];
    if (style['program'] is Map && _settings.locked) {
      child = ControlSurface(
          key: ValueKey(slot),
          program: style['program'],
          variable: variable,
          delay: _settings.holdDelay,
          dispatch: (value) {
            if (ctx.mounted && (widget.available?.call(value) ?? true))
              _dispatch(value, ctx, slot);
          },
          child: content);
    } else if (command == 'touchArea' && style['touchMode'] == 'joystick') {
      child = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _startJoystick(e, slot, ctx),
          onPointerMove: (e) => _moveJoystick(e, slot, _size(slot)),
          onPointerUp: (e) => _endJoystick(e, slot, ctx, style),
          onPointerCancel: (e) => _endJoystick(e, slot, ctx, style),
          child: _JoystickPad(
              offset: _joystickSlot == slot ? _joystickVector : Offset.zero,
              pressed: _joystickSlot == slot,
              diameter: _size(slot).shortestSide));
    } else if (command == 'touchArea') {
      child = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: style['touchTap'] == false
              ? null
              : () => _dispatch('left', ctx, slot),
          dragStartBehavior: DragStartBehavior.down,
          onPanUpdate: (event) {
            if (_settings.locked && _input.keyboardPerm) {
              widget.ffi!.cursorModel.updatePan(
                  event.delta * ((style['touchSpeed'] ?? 100) / 100),
                  event.globalPosition,
                  false);
            }
          },
          child: content);
    } else if (const ['doubleTap', 'hold', 'drag', 'secondDrag', 'release']
        .any(style.containsKey)) {
      child = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _bindStart(e, slot, ctx, style),
          onPointerMove: (e) => _bindMove(e, slot, ctx),
          onPointerUp: (e) => _bindEnd(e, slot, ctx, style, command),
          onPointerCancel: (e) => _bindEnd(e, slot, ctx, style, command),
          child: content);
    } else if (mouse != null) {
      child = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _down(e.pointer, mouse, slot),
          onPointerUp: (e) => _up(e.pointer),
          onPointerCancel: (e) => _up(e.pointer),
          child: _pressMotion(slot, content));
    } else if (action.scrollDirection != null) {
      final direction = action.scrollDirection!;
      child = _repeatButton(
          slot,
          content,
          () => action.scrollHorizontal
              ? _input.scroll(0, x: direction)
              : _input.scroll(direction));
    } else if (const {'Up', 'Left', 'Right', 'Down'}.contains(command) &&
        _settings.flag(slot, 'repeat', true)) {
      child = _repeatButton(slot, content, () => _input.sendPadKey(command),
          arrow: true);
    } else {
      child = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action.onTap,
        child: content,
      );
    }
    if (command == 'conversation' && widget.unread) child = Badge(child: child);
    final name =
        label is String && label.isNotEmpty ? label : action.semanticsLabel;
    final showLabel = _settings.appearance['holdLabels'] == true &&
        movementConflict(command, style) == null;
    final owner = _settings.layout.owner(slot);
    if (owner != null &&
        (owner.axis == 'fan' || owner.axis == 'ring') &&
        (_parents.containsKey(owner.id) || _parents.containsValue(owner.id))) {
      child = _groupRegion(owner, child);
    }
    return Tooltip(
        message: name,
        triggerMode: showLabel
            ? TooltipTriggerMode.longPress
            : TooltipTriggerMode.manual,
        child: Semantics(button: true, child: child));
  }
}

class _MouseButtonIcon extends CustomPainter {
  const _MouseButtonIcon(this.button, this.highlight);
  final Color highlight;
  final String button;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 22, size.height / 24);
    final stroke = Paint()
      ..color = const Color(0xffedf2fa)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round;
    final shell = RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.5, 1.3, 17, 21.4), const Radius.circular(7.5));
    final fill = Paint()..color = highlight;
    canvas.save();
    canvas.clipRRect(shell);
    if (button == 'middle') {
      canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8.6, 3.2, 4.8, 8),
              const Radius.circular(2.4)),
          fill);
    } else {
      canvas.drawRect(
          Rect.fromLTWH(button == 'left' ? 2.5 : 11.9, 1.3, 7.6, 10.4), fill);
      canvas.drawLine(const Offset(11, 1.4), const Offset(11, 11.7), stroke);
    }
    canvas.restore();
    canvas.drawLine(const Offset(2.6, 12.4), const Offset(19.4, 12.4), stroke);
    canvas.drawRRect(shell, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MouseButtonIcon oldDelegate) =>
      button != oldDelegate.button || highlight != oldDelegate.highlight;
}

class _PadAction {
  const _PadAction(this.icon, this.semanticsLabel, this.onTap,
      {this.scrollDirection, this.scrollHorizontal = false, this.command});

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback? onTap;
  final int? scrollDirection;
  final bool scrollHorizontal;
  final String? command;
}

Offset? stableControlDrop(Offset target, Size size, Rect area,
    List<Rect> occupied, Offset? previous) {
  final best = nearestOverlayPosition(target, size, area, occupied);
  if (best == null || previous == null || best == target) return best;
  final old = previous & size;
  if (!occupied.any(old.overlaps) &&
      area.intersect(old) == old &&
      (previous - target).distance <= (best - target).distance + 3 &&
      (best - previous).distance > 8) return previous;
  return best;
}

class ControlLanding extends StatelessWidget {
  const ControlLanding(
      this.landing, this.requested, this.blocked, this.style, this.edit,
      {super.key});
  final Rect landing, requested;
  final bool blocked, edit;
  final Map<String, dynamic> style;
  @override
  Widget build(BuildContext context) {
    final mode = style['landing'] ?? (edit ? 'shift' : 'off');
    final moved = (landing.topLeft - requested.topLeft).distance > 1;
    if (mode == 'off' ||
        mode == 'shift' && !moved ||
        mode == 'blocked' && (!blocked || !moved))
      return const SizedBox.shrink();
    final tint = style['landingColor'] == null
        ? Theme.of(context).colorScheme.primary
        : Color(style['landingColor']);
    return CustomPaint(
        key: const ValueKey('landing-preview'),
        size: Size.infinite,
        painter: _LandingPainter(
            landing,
            tint.withOpacity((style['landingAlpha'] ?? 55) / 100),
            (style['landingWidth'] ?? 1.5).toDouble(),
            style['dashed'] != false,
            style['isDeck'] == true,
            style['activeRadius']));
  }
}

RRect _contour(Rect box) => RRect.fromRectAndRadius(
    box,
    Radius.circular(
        box.longestSide - box.shortestSide < 2 ? box.shortestSide / 2 : 12));

class _LandingPainter extends CustomPainter {
  final bool deck;
  final double? radius;
  _LandingPainter(
      this.rect, this.color, this.width, this.dashed, this.deck, this.radius);
  final Rect rect;
  final Color color;
  final double width;
  final bool dashed;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final shape = radius != null
        ? RRect.fromRectAndRadius(
            rect.inflate(width / 2 - (deck ? 3 : 0)), Radius.circular(radius!))
        : deck
            ? RRect.fromRectAndRadius(
                rect.deflate(3 - width / 2), const Radius.circular(11))
            : _contour(rect.inflate(width / 2));
    if (!dashed) {
      canvas.drawRRect(shape, pen);
      return;
    }
    final metric = (Path()..addRRect(shape)).computeMetrics().first;
    for (double d = 0; d < metric.length; d += 8) {
      canvas.drawPath(metric.extractPath(d, d + 4), pen);
    }
  }

  @override
  bool shouldRepaint(_LandingPainter old) =>
      old.rect != rect ||
      old.color != color ||
      old.width != width ||
      old.dashed != dashed ||
      old.radius != radius ||
      old.deck != deck;
}

class ControlOutlinePainter extends CustomPainter {
  final Rect landing, requested;
  final List<Rect> contacts;
  final Color color;
  final double width, margin;
  final bool full;
  final Map<String, dynamic> style;
  final Map<Rect, Offset> directions;
  ControlOutlinePainter(this.landing, this.requested, this.contacts, this.color,
      this.width, this.margin, this.full, this.style, this.directions);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final weights = <Rect, List<double>>{};
    final contours = <Rect, RRect>{};
    void stroke(Rect rect, Offset direction, double strength) {
      pen.color = color.withOpacity(color.opacity * strength);
      final deck = style['deckRects']?.contains(rect) == true ||
          (style['isDeck'] == true && (rect == requested || rect == landing));
      final box = rect.deflate(width / 2 + (deck ? 3 : 0));
      final custom = (rect == requested || rect == landing)
          ? style['activeRadius']
          : style['radii']?[rect];
      final radius = Radius.circular(custom ??
          (deck
              ? 11
              : rect.longestSide - rect.shortestSide < 2
                  ? rect.shortestSide / 2
                  : 12));
      contours[box] = RRect.fromRectAndRadius(box, radius);
      canvas.save();
      if (direction != Offset.zero &&
          style['highlightShape'] != 'fixed' &&
          style['highlightShape'] != 'full') {
        final metric =
            (Path()..addRRect(contours[box]!)).computeMetrics().first;
        final count = (metric.length / 3).ceil();
        final step = metric.length / count;
        final values = weights.putIfAbsent(box, () => List.filled(count, 0.0));
        final center = box.center;
        final target = center + direction;
        final reach = math.min(metric.length * .45,
                box.shortestSide * math.pi * (style['arcLength'] ?? 35) / 100) *
            (.45 + .55 * strength);
        var best = double.infinity;
        var closest = 0;
        for (int i = 0; i < count; i++) {
          final p = metric.getTangentForOffset(i * step)!.position;
          final distance = (p - target).distanceSquared;
          if (distance < best) {
            best = distance;
            closest = i;
          }
        }
        for (int i = 0; i < count; i++) {
          final delta = (closest - i).abs();
          final ratio = math.min(delta, count - delta) * step / reach;
          if (ratio > 1) continue;
          final intensity = strength *
              (style['gradient'] == false
                  ? 1.0
                  : math.pow(math.cos(ratio * math.pi / 2), 2).toDouble());
          values[i] = math.max(values[i], intensity);
        }
        canvas.restore();
        return;
      }
      if (direction != Offset.zero && style['highlightShape'] != 'full') {
        final horizontal = direction.dx.abs() >= direction.dy.abs();
        final offset = horizontal
            ? Offset(direction.dx.sign * box.width / 2, 0)
            : Offset(0, direction.dy.sign * box.height / 2);
        canvas.clipRect(Rect.fromCenter(
            center: box.center + offset,
            width: horizontal ? box.shortestSide * .48 : box.width * .64,
            height: horizontal ? box.height * .64 : box.shortestSide * .48));
      }
      canvas.drawRRect(RRect.fromRectAndRadius(box, radius), pen);
      canvas.restore();
    }

    for (final other in contacts) {
      final delta = other.center - requested.center;
      final direction = directions[other] ??
          (delta == Offset.zero ? const Offset(1, 0) : delta);
      final intensity = .45 +
          .55 *
              ((requested.topLeft - landing.topLeft).distance / 20)
                  .clamp(0.0, 1.0);
      stroke(requested, direction, intensity);
      stroke(other, -direction, intensity);
    }
    final sides = [
      if (requested.left <= margin + .01) const Offset(-1, 0),
      if (requested.right >= size.width - margin - .01) const Offset(1, 0),
      if (requested.top <= margin + .01) const Offset(0, -1),
      if (requested.bottom >= size.height - margin - .01) const Offset(0, 1)
    ];
    for (final side in sides) {
      stroke(requested, side * requested.longestSide, .6);
    }
    if (full || (contacts.isEmpty && sides.isEmpty))
      stroke(landing, Offset.zero, 1);
    for (final entry in weights.entries) {
      final metric =
          (Path()..addRRect(contours[entry.key]!)).computeMetrics().first;
      final step = metric.length / entry.value.length;
      pen.strokeCap = StrokeCap.butt;
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i] <= 0) continue;
        pen.color = color.withOpacity(color.opacity * entry.value[i]);
        canvas.drawPath(
            metric.extractPath(i * step, (i + 1) * step + .15), pen);
      }
    }
  }

  @override
  bool shouldRepaint(ControlOutlinePainter old) => true;
}

class _GuidePainter extends CustomPainter {
  final double? x, y;
  final Color color;
  final List<Rect> obstacles;
  final Rect landing;
  _GuidePainter(this.x, this.y, this.color, this.obstacles, this.landing);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1;
    if (x != null) canvas.drawLine(Offset(x!, 0), Offset(x!, size.height), pen);
    if (y != null) canvas.drawLine(Offset(0, y!), Offset(size.width, y!), pen);
    for (final horizontal in [true, false]) {
      final row = [
        landing,
        ...obstacles.where((r) => horizontal
            ? (r.center.dy - landing.center.dy).abs() < 1
            : (r.center.dx - landing.center.dx).abs() < 1)
      ];
      double start(Rect r) => horizontal ? r.left : r.top;
      double end(Rect r) => horizontal ? r.right : r.bottom;
      row.sort((a, b) => start(a).compareTo(start(b)));
      for (var i = 2; i < row.length; i++) {
        final a = row[i - 2], b = row[i - 1], c = row[i];
        if (a != landing && b != landing && c != landing) continue;
        final gap = start(b) - end(a);
        if (gap <= 0 || (start(c) - end(b) - gap).abs() > .5) continue;
        final label = TextPainter(
            text: TextSpan(
                text: gap.round().toString() + ' dp',
                style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    backgroundColor: Colors.black87)),
            textDirection: TextDirection.ltr)
          ..layout();
        for (final r in [a, b]) {
          final center = end(r) + gap / 2;
          final point = horizontal
              ? Offset(center - label.width / 2, r.top - label.height - 2)
              : Offset(r.right + 2, center - label.height / 2);
          label.paint(
              canvas,
              Offset(
                  point.dx.clamp(0.0, math.max(0.0, size.width - label.width)),
                  point.dy
                      .clamp(0.0, math.max(0.0, size.height - label.height))));
        }
        label.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) => true;
}

class _ControlDeck extends StatefulWidget {
  final Duration delay;
  final int initialIndex;
  final ValueChanged<int> onSelected;
  final int groupOpacity, layerOpacity;
  const _ControlDeck(
      {required this.delay,
      required this.pressFeedback,
      required this.initialIndex,
      required this.onSelected,
      super.key,
      required this.cards,
      required this.groupOpacity,
      required this.layerOpacity,
      required this.style,
      required this.side,
      required this.corner,
      required this.face,
      required this.activate,
      required this.enabled});
  final List<ControlKey> cards;
  final bool pressFeedback;
  final Map<String, dynamic> style;
  final double side;
  final Offset corner;
  final Widget Function(ControlKey) face;
  final ValueChanged<ControlKey> activate;
  final bool enabled;
  @override
  State<_ControlDeck> createState() => _ControlDeckState();
}

class _ControlDeckState extends State<_ControlDeck>
    with TickerProviderStateMixin {
  late final AnimationController motion =
      AnimationController.unbounded(vsync: this);
  late int index = widget.initialIndex;
  int get count => widget.cards.length;
  Map<String, dynamic> get style => widget.style;
  bool? gestureAxis;
  bool pressing = false;
  bool canceled = false;
  bool get vertical =>
      gestureAxis ??
      (style['stackAxis'] == null
          ? style['stackVertical'] == true
          : style['stackAxis'] == 'y');
  bool get anyDirection => style['stackAxis'] == 'any';
  bool get draw =>
      style['stackEffect'] == null || style['stackEffect'] == 'draw';
  bool get linear => style['stackEffect'] == 'linear';
  bool get rolling => style['stackEffect'] == 'shift' || linear;
  bool get both =>
      rolling && style['stackAxis'] == null && style['stackVertical'] == null ||
      draw ||
      anyDirection ||
      style['stackAxis'] == 'both';
  late final AnimationController returning = AnimationController(vsync: this);
  late final AnimationController spreading = AnimationController(vsync: this);
  Offset inertia = Offset.zero;
  bool returningCard = false;
  List<Offset> targets = [];
  int? lastChoice;
  double stagger = 0;
  late final AnimationController reveal = AnimationController(vsync: this);
  Offset shiftOrigin = Offset.zero;
  Offset browseOrigin = Offset.zero;
  double get pitch => widget.side + 5;
  Rect usableArea(RenderBox box) {
    final padding = MediaQuery.viewPaddingOf(context);
    final ime = MediaQuery.viewInsetsOf(context);
    final inset = widget.side / 2 + 3;
    final screen = Rect.fromLTRB(
        math.max(padding.left, ime.left) + inset,
        math.max(padding.top, ime.top) + inset,
        box.size.width - math.max(padding.right, ime.right) - inset,
        box.size.height - math.max(padding.bottom, ime.bottom) - inset);
    final pad = context.findAncestorStateOfType<FloatingControlPadState>();
    if (pad == null || pad.widget.ffi != null) return screen;
    final preview = pad.context.findRenderObject() as RenderBox;
    final origin = box.globalToLocal(preview.localToGlobal(Offset.zero));
    return screen.intersect((origin & preview.size).deflate(inset));
  }

  bool closing = false;
  Offset accumulated = Offset.zero;
  int get sign => style['stackReverse'] == true ? -1 : 1;
  int? at(int step) {
    final i = index + step;
    return style['stackLoop'] == false && (i < 0 || i >= count)
        ? null
        : i % count;
  }

  double travel = 0;
  bool get passedDrawThreshold =>
      travel.abs() >= widget.side * (style['drawThreshold'] ?? 35) / 100;
  int? destination;
  OverlayEntry? browser;
  int? hover;
  Rect strip = Rect.zero;
  bool browseUp = false;
  int first = 0, capacity = 1, browseColumns = 1;
  @override
  void didUpdateWidget(_ControlDeck old) {
    super.didUpdateWidget(old);
    if (old.style['stackEffect'] != style['stackEffect'] ||
        old.side != widget.side ||
        old.enabled != widget.enabled ||
        old.cards.length != count ||
        List.generate(count, (i) => i)
            .any((i) => old.cards[i].id != widget.cards[i].id)) {
      demo?.cancel();
      releasing = false;
      dismiss();
      reveal.reset();
      returning.stop();
      returningCard = false;
      motion.stop();
      motion.value = 0;
      destination = null;
      index = widget.cards.indexWhere((k) => k.id == old.cards[index].id);
      if (index < 0) index = 0;
    }
  }

  bool disposing = false;
  void dismiss() {
    spreading.stop();
    final wasOpen = browser != null;
    browser?.remove();
    browser?.dispose();
    browser = null;
    hover = null;
    if (wasOpen && mounted && !disposing) setState(() {});
  }

  @override
  void dispose() {
    disposing = true;
    demo?.cancel();
    dismiss();
    returning.dispose();
    reveal.dispose();
    spreading.dispose();
    motion.dispose();
    super.dispose();
  }

  int tickStep = 0;
  double lastTrigger = 0;
  int capacityEachSide = 1;
  int lastTick = 0;
  bool releasing = false;

  void select(int i) {
    if (i == index) return;
    widget.onSelected(i);
    setState(() => index = i);
    if (!rolling && style['stackTick'] == true)
      unawaited(HapticFeedback.selectionClick());
  }

  Timer? demo;
  void demonstrate() {
    if (!widget.enabled || count < 2) return;
    startDrag();
    final signForStep = at(1) == null ? -1 : 1;
    final distance = -signForStep *
        sign *
        (rolling
            ? (style['stepStart'] as int? ?? 12).toDouble()
            : widget.side * .68);
    update(DragUpdateDetails(
        globalPosition: Offset.zero,
        delta: vertical ? Offset(0, distance) : Offset(distance, 0)));
    demo = Timer(rdEffects.time(480), () => settle(signForStep));
  }

  void startDrag() {
    demo?.cancel();
    if (browser != null) dismiss();
    interrupt();
    tickStep = 0;
    lastTrigger = 0;
    releasing = false;
    shiftOrigin = Offset.zero;
  }

  void prepareLine() {
    final box = Overlay.of(context).context.findRenderObject() as RenderBox;
    final source = context.findRenderObject() as RenderBox;
    final p = box
        .globalToLocal(source.localToGlobal(source.size.center(Offset.zero)));
    final area = usableArea(box);
    final start = vertical ? area.top : area.left;
    final end = vertical ? area.bottom : area.right;
    final here = vertical ? p.dy : p.dx;
    final slots = math.max(0, ((end - start) / pitch / 2).floor());
    capacityEachSide = math.min(count ~/ 2, slots);
    final reach = (!linear || style['spread'] == 'three'
            ? math.min(1, capacityEachSide)
            : capacityEachSide) *
        pitch;
    final delta = start + reach <= end - reach
        ? here.clamp(start + reach, end - reach) - here
        : (start + end) / 2 - here;
    shiftOrigin = vertical ? Offset(0, delta) : Offset(delta, 0);
    reveal.duration = rdEffects.time(linear ? 260 : 145);
    reveal.forward(from: 0);
  }

  void interrupt() {
    demo?.cancel();
    releasing = false;
    reveal.reset();
    returning.stop();
    returningCard = false;
    motion.stop();
    if (destination != null) select(destination!);
    destination = null;
    motion.value = 0;
    travel = 0;
    gestureAxis = null;
    accumulated = Offset.zero;
    inertia = Offset.zero;
  }

  void settle(int step) {
    if (browser != null || (rolling && releasing)) return;
    final next = at(step);
    destination = step == 0 ? null : next;
    if (rolling) {
      releasing = true;
      motion
          .animateTo(step.toDouble(),
              duration: rdEffects.time(105), curve: Curves.easeOutCubic)
          .then((_) {
        if (!mounted) return;
        if (reveal.value > 0) {
          reveal
              .animateBack(0,
                  duration: rdEffects.time(155), curve: Curves.easeInOut)
              .then((_) {
            if (mounted) interrupt();
          });
        } else {
          interrupt();
        }
      });
      return;
    }
    if (draw && accumulated != Offset.zero && !rdEffects.off) {
      returningCard = true;
      final extra =
          (accumulated.distance - widget.side).clamp(0.0, 140.0).round();
      returning.duration = rdEffects
          .time(destination == null ? 210 : (style['returnMs'] ?? 280) + extra);
      returning.forward(from: 0).then((_) {
        if (mounted) interrupt();
      });
      return;
    }
    final target = destination == null ? 0.0 : step.toDouble();
    final duration = rdEffects
        .time((170 * (target - motion.value).abs().clamp(.35, 1.0)).round());
    if (duration == Duration.zero) {
      interrupt();
      return;
    }
    motion
        .animateTo(target, duration: duration, curve: Curves.easeOutCubic)
        .then((_) {
      if (mounted) interrupt();
    });
  }

  void update(DragUpdateDetails d) {
    accumulated += d.delta;
    if (style['stackAxis'] == 'both' || anyDirection || rolling && both)
      gestureAxis ??= accumulated.dy.abs() > accumulated.dx.abs();
    travel = -(vertical ? accumulated.dy : accumulated.dx) * sign;
    if (rolling) {
      if (reveal.value == 0 && !reveal.isAnimating) prepareLine();
      final threshold = (style['stepStart'] ?? 12).toDouble();
      final repeat = (style['stepDistance'] ?? 32).toDouble();
      final delta = travel - lastTrigger;
      final distance = tickStep == 0 ? threshold : repeat;
      if (delta.abs() < distance) return;
      final direction = delta.sign.toInt();
      final steps = 1 + ((delta.abs() - distance) / repeat).floor();
      var next = tickStep + direction * steps;
      if (style['stackLoop'] == false)
        next = next.clamp(-index, count - index - 1);
      if (next == tickStep) return;
      lastTrigger +=
          direction * (distance + ((next - tickStep).abs() - 1) * repeat);
      tickStep = next;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (style['stackTick'] == true && now - lastTick >= 55) {
        lastTick = now;
        unawaited(HapticFeedback.selectionClick());
      }
      motion.animateTo(next.toDouble(),
          duration: rdEffects.time(style['stepMs'] ?? (linear ? 150 : 245)),
          curve: Curves.easeOutCubic);
      return;
    }
    if (anyDirection) travel = accumulated.distance;
    final progress = (travel / widget.side).clamp(-1.0, 1.0);
    motion.value =
        at(progress.sign.toInt()) == null ? progress * .12 : progress;
  }

  void finish(DragEndDetails d) {
    if (canceled) {
      settle(0);
      return;
    }
    if (rolling) {
      settle(tickStep);
      return;
    }
    final speed = -(vertical
            ? d.velocity.pixelsPerSecond.dy
            : d.velocity.pixelsPerSecond.dx) *
        sign;
    inertia = d.velocity.pixelsPerSecond * .035;
    if (inertia.distance > widget.side * .65)
      inertia = inertia / inertia.distance * (widget.side * .65);
    settle(speed.abs() > 520
        ? (anyDirection ? 1 : speed.sign.toInt())
        : passedDrawThreshold
            ? travel.sign.toInt()
            : 0);
  }

  // Preserve member order while the current card stays on the deck.
  int candidateAt(int position) => position < index ? position : position + 1;

  void browse(LongPressStartDetails d) {
    interrupt();
    final alternatives = count - 1;
    final overlay = Overlay.of(context);
    final box = overlay.context.findRenderObject() as RenderBox;
    final source = context.findRenderObject() as RenderBox;
    final p = box
        .globalToLocal(source.localToGlobal(source.size.center(Offset.zero)));
    final area = usableArea(box);
    if (area.isEmpty) return;
    browseOrigin = p;
    final shape = style['browseShape'] ?? 'auto';
    final finger = box.globalToLocal(d.globalPosition);
    // Keep the nearest card clear even when the thumb lands off centre.
    final top = math.min(p.dy - pitch, finger.dy - widget.side / 2 - 18);
    final left = math.min(p.dx - pitch, finger.dx - widget.side / 2 - 18);
    final right = math.max(p.dx + pitch, finger.dx + widget.side / 2 + 18);
    final above = top >= area.top;
    final beside = !above && (left >= area.left || right <= area.right);
    final useLeft = left - area.left >= area.right - right;
    final available = above
        ? Rect.fromLTRB(area.left, area.top, area.right, top)
        : beside
            ? (useLeft
                ? Rect.fromLTRB(area.left, area.top, left, area.bottom)
                : Rect.fromLTRB(right, area.top, area.right, area.bottom))
            : Rect.fromLTRB(area.left, math.min(area.bottom, p.dy + pitch),
                area.right, area.bottom);
    final cols = (available.width / pitch).floor() + 1;
    final rows = (available.height / pitch).floor() + 1;
    final row = shape == 'row' ||
        (shape == 'auto' &&
            !beside &&
            (alternatives > rows || area.width > area.height));
    browseColumns = shape == 'grid'
        ? math.min(3, cols)
        : row
            ? cols
            : 1;
    capacity =
        math.min(alternatives, browseColumns * (shape == 'row' ? 1 : rows));
    browseUp = above;
    first = 0;
    closing = false;
    lastChoice = null;
    if (shape == 'ring' || shape == 'fan') {
      final placement = RadialLayout.place(
          origin: p,
          area: area,
          side: widget.side,
          count: alternatives,
          ring: shape == 'ring',
          style: style);
      if (placement == null) return;
      final bounds = pointBounds(placement.points);
      final shift =
          bounds.height <= available.height && bounds.width <= available.width
              ? fitTranslation(bounds, available)
              : Offset.zero;
      final center = placement.center + shift;
      final fits = center.dx >= area.left &&
          center.dx <= area.right &&
          center.dy >= area.top &&
          center.dy <= area.bottom;
      browseOrigin = fits ? center : placement.center;
      targets = fits
          ? placement.points.map((v) => v + shift).toList()
          : placement.points;
      browseUp = false;
      capacity = targets.length;
    } else {
      if (shape == 'stair')
        capacity = math.min(alternatives, math.min(rows, cols));
      targets = List.generate(capacity, (i) {
        final dx = shape == 'stair'
            ? (i + 1) * pitch / 2 * (p.dx > area.center.dx ? -1 : 1)
            : ((i % browseColumns) -
                    (math.min(capacity, browseColumns) - 1) / 2) *
                pitch;
        return p +
            Offset(dx, (above ? -1 : 1) * (1 + i ~/ browseColumns) * pitch);
      });
      final bounds = pointBounds(targets);
      final delta = fitTranslation(bounds, available);
      targets = targets.map((v) => v + delta).toList();
    }
    strip = pointBounds(targets).inflate(pitch / 2);
    stagger =
        math.min(160.0, (style['browseGap'] ?? 30) * (capacity - 1) * 1.0);
    final order = List<int>.generate(capacity, (i) => i)
      ..sort((a, b) =>
          (targets[a] - p).distance.compareTo((targets[b] - p).distance));
    final ranks = List.filled(capacity, 0);
    for (var i = 0; i < capacity; i++) {
      ranks[order[i]] = i;
    }
    browser = OverlayEntry(
        builder: (ctx) => Positioned.fill(
            child: IgnorePointer(
                child: RepaintBoundary(
                    child: AnimatedBuilder(
                        animation: spreading,
                        builder: (_, child) {
                          final t =
                              Curves.easeOutCubic.transform(spreading.value);
                          final center = Offset.lerp(p, browseOrigin, t)!;
                          final ms =
                              math.max(1, style['browseOpen'] as int? ?? 240);
                          final layers = <Widget>[];
                          for (final i in order) {
                            final id = candidateAt(first + i);
                            final rank = ranks[i];
                            final local = ((spreading.value * (ms + stagger) -
                                        stagger *
                                            rank /
                                            math.max(1, capacity - 1)) /
                                    ms)
                                .clamp(0.0, 1.0);
                            final progress =
                                Curves.easeOutCubic.transform(local);
                            final selected = closing &&
                                id == lastChoice &&
                                style['stackBrowse'] != 'run';
                            final depth = selected
                                ? 0.0
                                : math.min(2, rank + 1) * (1 - progress);
                            final path = targets[i] - p;
                            final bend = Offset(-path.dy, path.dx) *
                                (.24 * progress * (1 - progress));
                            final point = p + path * progress + bend;
                            final tile = Positioned.fromRect(
                                key: ValueKey('browse-card-$id'),
                                rect: Rect.fromCenter(
                                    center: point,
                                    width: widget.side,
                                    height: widget.side),
                                child: Opacity(
                                    opacity:
                                        selected || rank < 2 ? 1 : progress,
                                    child: TweenAnimationBuilder<double>(
                                        duration: rdEffects.time(105),
                                        tween: Tween(
                                            end: hover == id && !closing
                                                ? 1.0
                                                : 0.0),
                                        builder: (_, value, __) =>
                                            Transform.scale(
                                                scale: 1 + .08 * value,
                                                child: card(id, depth,
                                                    content: true,
                                                    hoverAmount: value)))));
                            if (selected) {
                              layers.add(tile);
                            } else {
                              layers.insert(0, tile);
                            }
                          }
                          final front = Positioned.fromRect(
                              rect: Rect.fromCenter(
                                  center: center,
                                  width: widget.side,
                                  height: widget.side),
                              child: card(index, 0, content: true));
                          layers.insert(
                              closing &&
                                      lastChoice != null &&
                                      style['stackBrowse'] != 'run'
                                  ? layers.length - 1
                                  : layers.length,
                              front);
                          return Opacity(
                              opacity: widget.layerOpacity / 100,
                              child: Stack(children: layers));
                        })))));
    overlay.insert(browser!);
    setState(() {});
    spreading.duration =
        rdEffects.time((style['browseOpen'] ?? 240) + stagger.round());
    spreading.forward(from: 0);
  }

  void point(LongPressMoveUpdateDetails d) {
    if (browser == null || closing) return;
    final p = (Overlay.of(context).context.findRenderObject() as RenderBox)
        .globalToLocal(d.globalPosition);
    final horizontal = strip.height <= pitch + .01;
    final before = horizontal
        ? p.dx < strip.left
        : browseUp
            ? p.dy > strip.bottom
            : p.dy < strip.top;
    final after = horizontal
        ? p.dx > strip.right
        : browseUp
            ? p.dy < strip.top
            : p.dy > strip.bottom;
    if (before) first = math.max(0, first - 1);
    if (after) first = math.min(count - 1 - capacity, first + 1);
    hover = null;
    for (var i = 0; i < targets.length; i++) {
      if ((targets[i] - p).distance < pitch / 2) {
        hover = candidateAt(first + i);
        break;
      }
    }
    browser?.markNeedsBuild();
  }

  void commit(LongPressEndDetails d) {
    if (browser == null || closing) return;
    final i = hover;
    lastChoice = i;
    closing = true;
    spreading.reverseDuration =
        rdEffects.time((style['browseClose'] ?? 200) + stagger.round());
    spreading.reverse().then((_) {
      if (!mounted) return;
      dismiss();
      if (i == null) return;
      final mode = (style['stackBrowse'] ?? 'pick');
      if (mode != 'run') select(i);
      if (mode != 'pick') widget.activate(widget.cards[i]);
    });
  }

  Offset get deckCorner => switch (style['stackCorner']) {
        'tr' => const Offset(1, -1),
        'tl' => const Offset(-1, -1),
        'br' => const Offset(1, 1),
        'bl' => const Offset(-1, 1),
        _ => widget.corner
      };

  Widget card(int i, double depth,
      {bool content = false,
      double faceOpacity = 1,
      double hoverAmount = 0,
      int? blendTo,
      double mix = 0,
      double lift = 0,
      double emphasis = 0,
      Color? accent}) {
    final key = widget.cards[i];
    final target = widget.cards[blendTo ?? i];
    final baseColor = style['color'] ?? _padColor.value;
    final color = Color.lerp(Color(key.style['color'] ?? baseColor),
        Color(target.style['color'] ?? baseColor), mix)!;
    final baseOpacity = widget.groupOpacity;
    final opacity = (key.style['opacity'] ?? baseOpacity) * (1 - mix) +
        (target.style['opacity'] ?? baseOpacity) * mix;
    final border = style['border'] ?? rdEffects.frame('pad');
    final hint =
        hoverAmount > 0 ? Theme.of(context).colorScheme.primary : accent;
    final strength = hoverAmount > 0
        ? (style['browseHighlight'] != false ? hoverAmount : 0.0)
        : (style['stackHighlight'] == true ? emphasis : 0.0);
    final amount =
        (style['stackGap'] ?? 3).toDouble() * depth * widget.side / 44;
    final factor =
        math.pow((style['stackScale'] ?? 94) / 100, depth).toDouble();
    return Transform.translate(
        offset: deckCorner * amount * (1 - lift),
        child: Transform.scale(
            scale: factor *
                (1 +
                    (rolling ? emphasis : 0) * (style['stackZoom'] ?? 5) / 100),
            child: Opacity(
                opacity: (1 - depth * .23 * (1 - lift)) *
                    (opacity / widget.layerOpacity).clamp(0.0, 1.0),
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: Color.alphaBlend(
                            hoverAmount > 0
                                ? hint!.withOpacity(.22 * hoverAmount)
                                : Colors.black.withOpacity(.1 * depth * lift),
                            color),
                        borderRadius: BorderRadius.circular(
                            ControlGeometry(style).radius(
                                Size.square(widget.side),
                                fallback: 11)),
                        border: hint != null && strength > 0
                            ? Border.all(
                                color: Color.lerp(
                                    border
                                        ? Colors.white24
                                        : Colors.transparent,
                                    hint.withOpacity(
                                        hoverAmount > 0 ? .88 : .55),
                                    strength)!,
                                width:
                                    1 + (hoverAmount > 0 ? .5 : 1) * strength)
                            : border
                                ? Border.all(color: Colors.white24)
                                : null),
                    child: content
                        ? Opacity(
                            opacity: faceOpacity,
                            child: Center(child: widget.face(key)))
                        : const SizedBox.expand()))));
  }

  Widget rollingFrame() {
    final progress = motion.value;
    final axis = vertical ? const Offset(0, 1) : const Offset(1, 0);
    final normal = vertical ? const Offset(1, 0) : const Offset(0, 1);
    final layers = <Widget>[];
    final accent = Theme.of(context).colorScheme.primary;
    final phase = progress - progress.floor();
    final pulse = math.sin(phase * math.pi);
    final expansion = Curves.easeOutCubic.transform(reveal.value);
    final origin = shiftOrigin * expansion;
    if (linear) {
      // The strip is clipped at its ends. Cards never loop behind the centre.
      final spread = style['spread'];
      final extra = spread == 'all'
          ? 1.0
          : spread == 'three'
              ? 0.0
              : 1 -
                  Curves.easeInOut
                      .transform(((reveal.value - .52) / .48).clamp(0.0, 1.0));
      final reach = capacityEachSide == 0
          ? 0.0
          : 1 + (capacityEachSide - 1) * (releasing ? 0 : extra);
      final first = (progress - reach).floor();
      final last = (progress + reach).ceil();
      // Even decks need one extra slot on one side while fully spread.
      // Wrap it between steps, never on the selected step.
      final centre = progress + (count.isEven ? .5 : 0);
      final steps = [for (int n = first; n <= last; n++) n]
        ..sort((a, b) => (a - centre).abs().compareTo((b - centre).abs()));
      final used = <int>{};
      for (final n in steps) {
        final id = at(n);
        if (id == null || !used.add(id)) continue;
        final d = n - progress;
        final radius = d.abs();
        final emphasis = (1 - radius).clamp(0.0, 1.0);
        // The same member can enter at the opposite end of a short loop.
        // Let it disappear at the wrap point instead of jumping across.
        final wrapFade = style['stackLoop'] != false
            ? (count - (n - centre).abs() * 2).clamp(0.0, 1.0)
            : 1.0;
        final opacity = (reach + 1 - radius).clamp(0.0, 1.0) * wrapFade;
        if (opacity == 0) continue;
        layers.insert(
            0,
            Transform.translate(
                key: ValueKey('rolling-card-$id'),
                offset: origin + axis * (d * pitch * sign * expansion),
                child: Opacity(
                    opacity: opacity * (emphasis + (1 - emphasis) * expansion),
                    child: card(id, 0,
                        content: true,
                        lift: expansion,
                        emphasis: emphasis * expansion,
                        accent: accent))));
      }
    } else {
      // Describe the same path in either direction. Reversing mid-step
      // rewinds the cards without swapping the identities of the two sides.
      final base = progress.floor();
      final t = progress - base;
      final primary = at(base) ?? index;
      final next = at(base + 1);
      final looping = style['stackLoop'] != false;
      final spare = math.max(0, count - 3);
      final depth = math.min(count, style['stackDepth'] as int? ?? 3);
      for (int n = depth - 1; n > 0; n--) {
        final visible = n <= spare ? 1.0 : 1 - expansion;
        if (visible > 0)
          layers.add(Transform.translate(
              key: ValueKey('deck-back-$n'),
              offset: origin,
              child: Opacity(
                  opacity: visible,
                  child: card((primary + n + 1) % count, n.toDouble(),
                      blendTo: ((next ?? primary) + n + 1) % count, mix: t))));
      }
      final pitchHere = capacityEachSide > 0 ? pitch : widget.side * .46;
      void place(int? id, double dx, double lift, double focus,
          {bool pulled = false, double bend = 0}) {
        if (id == null) return;
        final height = lift * expansion;
        final face = focus + (1 - focus) * height;
        if (face <= 0) return;
        layers.add(Transform.translate(
            key: pulled
                ? const ValueKey('drawn-card')
                : ValueKey('candidate-$id'),
            offset: origin +
                axis * (dx * sign * pitchHere * expansion) +
                normal * (bend * widget.side * expansion),
            child: Opacity(
                opacity: face.clamp(0.0, 1.0),
                child: card(id, (1 - height) * (1 - focus),
                    content: true,
                    lift: height,
                    emphasis: focus * expansion,
                    accent: accent))));
      }

      if (count > 2 || !looping) {
        final left = at(base - 1), right = at(base + 2);
        if (left != null && left == right) {
          place(left, 2 * t - 1, (2 * t - 1).abs(), 0, bend: pulse * .24);
        } else {
          place(left, t - 1, 1 - t, 0, bend: pulse * .18);
          place(right, t, t, 0, bend: pulse * .18);
        }
      }
      void before() => place(primary, -t, 1, 1 - t);
      void after() => place(next, 1 - t, 1, t, pulled: t > 0);
      if (t < .5) {
        after();
        before();
      } else {
        before();
        after();
      }
    }
    if (style['stackIndicator'] != false) {
      final length = 14.0 + 6 * pulse;
      layers.add(Transform.translate(
          key: const ValueKey('deck-selection'),
          offset: origin + normal * (widget.side * .5 + 5),
          child: Center(
              child: Container(
                  width: vertical ? 3 : length,
                  height: vertical ? length : 3,
                  decoration: BoxDecoration(
                      color: accent.withOpacity(expansion),
                      borderRadius: BorderRadius.circular(2))))));
    }
    return IgnorePointer(
        child: Stack(
            clipBehavior: Clip.none, fit: StackFit.expand, children: layers));
  }

  Widget frame(BuildContext ctx, Widget? child) {
    if (browser != null) return const SizedBox.expand();
    if (rolling &&
        (motion.value != 0 ||
            motion.isAnimating ||
            reveal.value > 0 ||
            reveal.isAnimating)) {
      return rollingFrame();
    }
    final raw = motion.value;
    final phase = returningCard ? returning.value : 0.0;
    final value = rdEffects.off
        ? 0.0
        : returningCard
            ? (destination == null
                ? raw * (1 - phase)
                : raw + (raw < 0 ? -1 - raw : 1 - raw) * phase)
            : raw;
    final t = value.abs().clamp(0.0, 1.0);
    final dir = value < 0 ? -1 : 1;
    final next = at(dir);
    final effect = style['stackEffect'] ?? 'draw';
    final axis = vertical ? const Offset(0, 1) : const Offset(1, 0);
    final shift = axis * (-dir * sign * widget.side);
    final depth = math.min(count, style['stackDepth'] as int? ?? 3);
    final layers = <Widget>[];
    final drawing = draw && accumulated != Offset.zero && !rdEffects.off;
    final ahead = next == null ? 0.0 : math.min(1.0, t / .8);
    // Backing slots are silhouettes. Keep their geometry stable while the
    // front changes, including when reversing or crossing the end of a list.
    for (int i = depth - 1; i > 0; i--) {
      final slot = rolling && i == 2 ? -1 : i;
      final from = (index + slot) % count;
      final to = ((next ?? index) + slot) % count;
      final mix = drawing ? ahead : t;
      // With no spare member the displaced face itself fills the last slot.
      final covered = drawing && count == depth && i == depth - 1;
      final exposure = covered ? ahead * (1 - phase) : 0.0;
      layers.add(KeyedSubtree(
          key: ValueKey('deck-back-$i'),
          child: Opacity(
              opacity: 1 - exposure,
              child: card(from, i.toDouble(), blendTo: to, mix: mix))));
    }
    Widget front = AnimatedScale(
        scale: pressing && widget.pressFeedback && t == 0 ? .88 : 1,
        duration: rdEffects.time(110),
        child: card(index, 0, content: true));
    if (drawing) {
      var displacement = accumulated * ((style['drawGain'] ?? 100) / 100);
      final limit = (style['drawLimit'] ?? 0).toDouble();
      if (limit > 0 && displacement.distance > limit)
        displacement = displacement / displacement.distance * limit;
      final committed = destination != null;
      final curve = Curves.easeInOutCubic.transform(phase);
      final normal = displacement.distance < 1
          ? Offset.zero
          : Offset(-displacement.dy, displacement.dx) / displacement.distance;
      final bend = widget.side * (style['drawBend'] ?? 20) / 100;
      final path = displacement * (1 - curve) +
          (committed
              ? (normal * bend + inertia * (1 - phase)) *
                  math.sin(phase * math.pi)
              : Offset.zero);
      final moving = Transform.translate(
          key: const ValueKey('drawn-card'),
          offset: path,
          child: Transform.rotate(
              angle:
                  style['drawTilt'] == true ? .06 * dir * (1 - curve) * t : 0,
              child: card(index, committed ? curve * (depth - 1) : 0,
                  content: true)));
      if (next != null) {
        final selected = returningCard ? committed : passedDrawThreshold;
        final under = Opacity(
            opacity: (ahead * 4).clamp(0.0, 1.0),
            child: card(next, 1 - ahead,
                content: true,
                emphasis: selected ? 1 - curve : 0,
                accent: Theme.of(context).colorScheme.primary));
        // Hand off behind the incoming face only once it clears the deck.
        final clear = math.max(displacement.dx.abs(), displacement.dy.abs()) >=
            widget.side * 1.12;
        if (committed && clear && phase > .06) {
          layers.insert(0, Opacity(opacity: 1 - curve, child: moving));
          front = under;
        } else {
          layers.add(under);
          front = Opacity(opacity: committed ? 1 - curve : 1, child: moving);
        }
      } else {
        front = moving;
      }
    } else if (t > 0 && next != null) {
      final incoming = card(next, 0, content: true);
      switch (effect) {
        case 'flip':
          final angle = math.pi * (t < .5 ? t : t - 1) * dir * sign;
          final matrix = Matrix4.identity()..setEntry(3, 2, .001);
          if (vertical) {
            matrix.rotateX(angle);
          } else {
            matrix.rotateY(angle);
          }
          front = Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: t < .5 ? front : incoming);
          break;
        case 'fade':
          layers.add(Opacity(opacity: t, child: incoming));
          front = Opacity(opacity: 1 - t, child: front);
          break;
        case 'shift':
          front = ClipRect(
              child: Stack(fit: StackFit.expand, children: [
            Transform.translate(offset: shift * (t - 1), child: incoming),
            Transform.translate(offset: shift * t, child: front)
          ]));
          break;
        default:
          front = Opacity(opacity: 1 - t, child: front);
          layers.add(incoming);
          break;
      }
    }
    layers.add(front);
    if (style['stackMark'] == true)
      layers.add(Positioned(
          bottom: 2,
          left: 6,
          right: 6,
          height: 2,
          child: Align(
              alignment: Alignment(2 * index / (count - 1) - 1, 0),
              child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  child: const ColoredBox(
                      color: Colors.white, child: SizedBox.expand())))));
    return IgnorePointer(
        child: Stack(
            clipBehavior: Clip.none, fit: StackFit.expand, children: layers));
  }

  @override
  Widget build(BuildContext context) {
    final browseEnabled = widget.enabled &&
        const ['pick', 'run', 'both']
            .contains((style['stackBrowse'] ?? 'pick'));
    if (!widget.enabled)
      return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.activate(widget.cards[index]),
          child: frame(context, null));
    return Listener(
        onPointerDown: (_) {
          canceled = false;
          setState(() => pressing = true);
        },
        onPointerUp: (_) => setState(() => pressing = false),
        onPointerCancel: (_) {
          setState(() => pressing = false);
          canceled = true;
          if (rolling) settle(0);
        },
        child: Semantics(
            label:
                '第' + (index + 1).toString() + '个，共' + count.toString() + '个',
            onIncrease: () => settle(1),
            onDecrease: () => settle(-1),
            child: ControlHold(
                delay: widget.delay,
                onLongPressStart: browseEnabled ? browse : null,
                onLongPressMoveUpdate: point,
                onLongPressEnd: commit,
                onLongPressCancel: dismiss,
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onTap: () {
                      interrupt();
                      widget.activate(widget.cards[index]);
                    },
                    onPanStart: both ? (_) => startDrag() : null,
                    onPanUpdate: both ? update : null,
                    onPanEnd: both ? finish : null,
                    onPanCancel: both ? () => settle(0) : null,
                    onHorizontalDragStart:
                        !both && !vertical ? (_) => startDrag() : null,
                    onHorizontalDragUpdate: !both && !vertical ? update : null,
                    onHorizontalDragEnd: !both && !vertical ? finish : null,
                    onHorizontalDragCancel:
                        !both && !vertical ? () => settle(0) : null,
                    onVerticalDragStart:
                        !both && vertical ? (_) => startDrag() : null,
                    onVerticalDragUpdate: !both && vertical ? update : null,
                    onVerticalDragEnd: !both && vertical ? finish : null,
                    onVerticalDragCancel:
                        !both && vertical ? () => settle(0) : null,
                    child: AnimatedBuilder(
                        animation:
                            Listenable.merge([motion, returning, reveal]),
                        builder: frame)))));
  }
}

class _JoystickPad extends StatelessWidget {
  const _JoystickPad(
      {required this.offset, required this.pressed, required this.diameter});
  final Offset offset;
  final bool pressed;
  final double diameter;
  @override
  Widget build(BuildContext context) {
    final side = diameter.clamp(48.0, 240.0);
    final inset = side * .10;
    final thumb = side * .25;
    final travel = side / 2 - inset - thumb / 2;
    final position = offset * travel;
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
        width: side,
        height: side,
        child: Stack(alignment: Alignment.center, children: [
          Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withOpacity(.94),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withOpacity(.55)))),
          Container(
              width: side * .40,
              height: side * .40,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withOpacity(.18), width: 1))),
          AnimatedPositioned(
              duration: rdEffects.time(pressed ? 40 : 170),
              curve: Curves.easeOutCubic,
              left: side / 2 + position.dx - thumb / 2,
              top: side / 2 + position.dy - thumb / 2,
              child: Container(
                  width: thumb,
                  height: thumb,
                  decoration: BoxDecoration(
                      color: color.withOpacity(pressed ? 0.92 : 0.72),
                      shape: BoxShape.circle,
                      border: Border.all(color: color.withOpacity(.34)),
                      boxShadow: [
                        BoxShadow(
                            color: color.withOpacity(.12),
                            blurRadius: side * .08)
                      ]))),
        ]));
  }
}

class ControlHold extends StatelessWidget {
  const ControlHold(
      {super.key,
      required this.delay,
      required this.child,
      this.onLongPressStart,
      this.onLongPressMoveUpdate,
      this.onLongPressEnd,
      this.onLongPressCancel,
      this.onLongPress});
  final Duration delay;
  final Widget child;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;
  final GestureLongPressEndCallback? onLongPressEnd;
  final VoidCallback? onLongPressCancel, onLongPress;
  @override
  Widget build(BuildContext context) {
    if (onLongPressStart == null && onLongPress == null) return child;
    return RawGestureDetector(
        key: ValueKey(delay),
        behavior: HitTestBehavior.opaque,
        gestures: {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                  () => LongPressGestureRecognizer(duration: delay), (g) {
            g
              ..onLongPress = onLongPress
              ..onLongPressStart = onLongPressStart
              ..onLongPressMoveUpdate = onLongPressMoveUpdate
              ..onLongPressEnd = onLongPressEnd
              ..onLongPressCancel = onLongPressCancel;
          })
        },
        child: child);
  }
}

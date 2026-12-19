import 'package:flutter_hbb/models/session_actions.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import '../ui/cursor_fade.dart';
import '../ui/pad_icons.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../common/widgets/remote_input.dart' show padMouseHeld;
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const _padMargin = 10.0;
const _padColor = Color(0xFF20262E);
const _padActiveColor = Color(0xFFF4B95F);

class FloatingControlPad extends StatefulWidget {
  const FloatingControlPad({
    super.key,
    required this.ffi,
    this.settings,
  });

  final FFI ffi;
  final ControlPadSettings? settings;

  @override
  State<FloatingControlPad> createState() => _FloatingControlPadState();
}

class _FloatingControlPadState extends State<FloatingControlPad>
    with WidgetsBindingObserver {
  ControlPadSettings get _settings =>
      widget.settings ?? ControlPadSettings.instance;
  InputModel get _input => widget.ffi.inputModel;

  final _positions = <int, Offset>{};
  int? _wheelPointer;
  double _wheelStart = 0;
  final _held = <int, MouseButtons>{};
  final _pressed = <int, int>{};
  final _sustained = <int>{};
  final _timers = <int, Timer>{};
  int? _moving;
  Offset? _guide;
  bool get _wide => MediaQuery.orientationOf(context) == Orientation.landscape;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) setState(_releaseAll);
  }

  void _releaseAll() {
    _stopScrolling();
    _wheelPointer = null;
    _wheelOffset = _wheelPending = 0;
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
    padMouseHeld[_input] = false;
  }

  void _down(int pointer, MouseButtons button, int slot) {
    if (!_input.keyboardPerm) return;
    if (!_held.containsValue(button))
      unawaited(_input.sendMouse('down', button));
    _held[pointer] = button;
    padMouseHeld[_input] = true;
    _pressed[pointer] = slot;
    _timers[pointer] = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _sustained.add(pointer));
    });
    setState(() {});
  }

  void _up(int pointer) {
    final button = _held.remove(pointer);
    if (button == null) return;
    _timers.remove(pointer)?.cancel();
    _pressed.remove(pointer);
    _sustained.remove(pointer);
    if (!_held.containsValue(button))
      unawaited(_input.releasePadButton(button));
    padMouseHeld[_input] = _held.isNotEmpty;
    if (mounted) setState(() {});
  }

  double _wheelOffset = 0;
  double _wheelPending = 0;
  bool get _combined =>
      _settings.commandAt(3) == 'scrollUp' &&
      _settings.commandAt(4) == 'scrollDown';
  bool _isWheel(int slot) => slot == 3 && _combined;
  double _width(int slot) => _settings.diameter(slot);
  double _factor(int slot) =>
      _width(slot) / ControlPadSettings.defaultButtonSize;
  double _height(int slot) =>
      _isWheel(slot) ? 128 * _factor(slot) : _width(slot);
  Size? _viewport;
  List<Rect> _blockedRects = const [];
  bool _dragLocked = false;
  Timer? _scrollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    _releaseAll();
    _clearBlockedRects();
    super.dispose();
  }

  void _onSettingsChanged() {
    _releaseAll();
    _clearBlockedRects();
    _positions.clear();
    if (mounted) setState(() {});
  }

  void _clearBlockedRects() {
    for (final rect in _blockedRects) {
      widget.ffi.cursorModel.removeBlockedRect(rect);
    }
    _blockedRects = const [];
  }

  void _updateBlockedRects(Map<int, Offset> positions) {
    final next = <Rect>[];
    for (final slot in positions.keys) {
      if (_slotVisible(slot)) {
        next.add(Rect.fromLTWH(positions[slot]!.dx, positions[slot]!.dy,
            _width(slot), _height(slot)));
      }
    }
    for (final rect in _blockedRects) {
      if (!next.contains(rect)) widget.ffi.cursorModel.removeBlockedRect(rect);
    }
    for (final rect in next) {
      if (!_blockedRects.contains(rect))
        widget.ffi.cursorModel.addBlockedRect(rect);
    }
    _blockedRects = next;
  }

  bool _slotVisible(int slot) => switch (slot) {
        0 => _settings.showLeft,
        1 => _settings.showRight,
        2 => _settings.showMiddle,
        3 => _settings.showScroll,
        4 => _settings.showScroll && !_combined,
        5 => _settings.showDrag,
        _ => _settings.custom.containsKey(slot),
      };

  _PadAction _actionFor(String command) {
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
            _down(-1, MouseButtons.left, 5);
          }
          _dragLocked = _held.containsKey(-1);
        }, command: 'dragLock');
      default:
        final sessionAction = sessionActions[command];
        if (sessionAction != null) {
          return _PadAction(sessionAction.icon, sessionAction.label,
              () => widget.ffi.shortcutModel.onTriggered(sessionAction.id));
        }
        return _PadAction(
            Icons.keyboard, command, () => _input.sendPadKey(command));
    }
  }

  void _startScrolling(int direction, {bool horizontal = false}) {
    _stopScrolling();
    horizontal ? _input.scroll(0, x: direction) : _input.scroll(direction);
    _scrollTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => horizontal
          ? _input.scroll(0, x: direction)
          : _input.scroll(direction),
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

  Offset _initialPosition(int slot, Size size) {
    final wide = _wide;
    final saved = _settings.savedPosition(slot, wide);
    final extent = _extent(slot, size);
    if (saved != null) {
      return Offset(
          _padMargin + saved.dx * extent.dx, _padMargin + saved.dy * extent.dy);
    }
    final right = size.width - _width(slot) - _padMargin;
    final spacing = _width(slot) + 10;
    final center = (size.height - _height(slot)) / 2;
    // Keep the wheel under the opposite thumb in landscape.
    if (wide && (slot == 3 || slot == 4)) {
      return Offset(10, center + (slot == 4 ? spacing : 0));
    }
    if (slot >= 6) return Offset(10, 10 + (slot - 6) * (_width(slot) + 6));
    final row = const [0, 2, 1, 0, 1, 3][slot];
    if (wide) return Offset(right, center + (row - 1.5) * spacing);
    if (slot == 3 || slot == 4)
      return Offset(right, center - 112 * _factor(slot) + row * spacing);
    return Offset(right, center - 10 + row * spacing);
  }

  Offset? _nearest(
      int slot, Size viewport, Offset target, Iterable<Rect> occupied) {
    final size = Size(_width(slot), _height(slot));
    if (size.height > viewport.height || size.width > viewport.width)
      return null;
    final xs = {target.dx, _padMargin};
    final ys = {target.dy, _padMargin};
    for (final r in occupied) {
      xs.addAll([r.left - size.width, r.right]);
      ys.addAll([r.top - size.height, r.bottom]);
    }
    Offset? best;
    var distance = double.infinity;
    for (final x in xs) {
      for (final y in ys) {
        final point = _limit(slot, viewport, Offset(x, y));
        final score = (point - target).distanceSquared;
        if (score >= distance || occupied.any((r) => r.overlaps(point & size)))
          continue;
        best = point;
        distance = score;
        if (score == 0) return point;
      }
    }
    return best;
  }

  void _layout(Size viewport) {
    final occupied = <Rect>[];
    final slots =
        [3, 0, 2, 1, 5, 4, ..._settings.custom.keys].where(_slotVisible);
    for (final slot in [
      ...slots.where((id) => !_settings.movable(id)),
      ...slots.where(_settings.movable)
    ]) {
      final point = _nearest(slot, viewport,
          _limit(slot, viewport, _initialPosition(slot, viewport)), occupied);
      if (point == null) continue;
      _positions[slot] = point;
      occupied.add(point & Size(_width(slot), _height(slot)));
    }
  }

  void _move(int slot, Size viewport, Offset delta) {
    if (_viewport != viewport || !_positions.containsKey(slot)) return;
    setState(() {
      _moving = slot;
      final p =
          _positions[slot] = _limit(slot, viewport, _positions[slot]! + delta);
      _guide = null;
      if (!_settings.align) return;
      var x = p.dx;
      var y = p.dy;
      for (final entry in _positions.entries) {
        if (entry.key == slot) continue;
        if ((entry.value.dx - p.dx).abs() < 5) x = entry.value.dx;
        if ((entry.value.dy - p.dy).abs() < 5) y = entry.value.dy;
      }
      _guide = Offset(x, y);
    });
  }

  Offset? _landing(int slot, Size viewport) {
    final others = _positions.entries
        .where((e) => e.key != slot)
        .map((e) => e.value & Size(_width(e.key), _height(e.key)))
        .toList();
    return _nearest(slot, viewport, _guide ?? _positions[slot]!, others);
  }

  void _finishButtonDrag(int slot, Size viewport) {
    if (_viewport != viewport || _moving != slot) return;
    final p = _landing(slot, viewport);
    setState(() {
      _guide = null;
      _moving = null;
      if (p == null) {
        _positions.clear();
      } else {
        _positions[slot] = p;
      }
    });
    if (p == null) return;
    final extent = _extent(slot, viewport);
    _settings.setButtonPosition(
        slot,
        extent.dx == 0 ? 0 : (p.dx - 10) / extent.dx,
        extent.dy == 0 ? 0 : (p.dy - 10) / extent.dy,
        landscape: _wide);
  }

  Widget _editable(int slot, Size viewport, Widget child) {
    if (_settings.locked)
      return Opacity(opacity: _settings.opacityFor(slot) / 100, child: child);
    if (!_settings.movable(slot))
      return AbsorbPointer(
          child: Stack(children: [
        child,
        const Positioned(
            right: 0,
            top: 0,
            child: Icon(Icons.lock, size: 15, color: Colors.white))
      ]));
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) => _move(slot, viewport, d.delta),
        onPanEnd: (_) => _finishButtonDrag(slot, viewport),
        onPanCancel: () {
          if (mounted)
            setState(() {
              _positions.clear();
              _guide = null;
              _moving = null;
            });
        },
        child: AbsorbPointer(child: child));
  }

  @override
  Widget build(BuildContext context) {
    if (!_settings.enabled || widget.ffi.ffiModel.isPeerAndroid) {
      _clearBlockedRects();
      return const SizedBox.shrink();
    }
    return Positioned.fill(
        child: LayoutBuilder(builder: (context, constraints) {
      final viewport = constraints.biggest;
      if (_viewport != viewport) {
        _releaseAll();
        _moving = null;
        _guide = null;
        _viewport = viewport;
        _positions.clear();
      }
      if (_positions.isEmpty) _layout(viewport);
      _updateBlockedRects(_positions);
      final moving = _moving;
      final landing = moving == null ? null : _landing(moving, viewport);
      return Stack(key: ValueKey(viewport), children: [
        if (moving != null && landing != null)
          Positioned(
              left: landing.dx,
              top: landing.dy,
              width: _width(moving),
              height: _height(moving),
              child: IgnorePointer(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: _padActiveColor.withOpacity(.16),
                          borderRadius:
                              BorderRadius.circular(_width(moving) / 2),
                          border:
                              Border.all(color: _padActiveColor, width: 2))))),
        if (_guide != null) ...[
          Positioned(
              top: 0,
              bottom: 0,
              left: _guide!.dx,
              width: 1,
              child: const IgnorePointer(
                  child: ColoredBox(color: _padActiveColor))),
          Positioned(
              left: 0,
              right: 0,
              top: _guide!.dy,
              height: 1,
              child: const IgnorePointer(
                  child: ColoredBox(color: _padActiveColor)))
        ],
        for (final slot in _positions.keys)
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
                          ? _wheel(viewport)
                          : _buildButton(slot, viewport)))),
      ]);
    }));
  }

  Widget _fade(int slot, Widget child) {
    if (!_settings.flag(slot, 'fade', _settings.overlayBehavior == 'fade') ||
        !_settings.locked) return child;
    final cursor = widget.ffi.cursorModel;
    final canvas = widget.ffi.canvasModel;
    return Builder(
        builder: (viewportContext) => CursorFade(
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
    _stopScrolling();
    if (mounted) setState(() => _wheelOffset = _wheelPending = 0);
  }

  void _driveWheel(PointerMoveEvent e) {
    if (e.pointer != _wheelPointer) return;
    final travel = (e.position.dy - _wheelStart).clamp(-40.0, 40.0);
    if (travel.sign != _wheelOffset.sign) _wheelPending = 0;
    setState(() => _wheelOffset = travel);
    if (travel.abs() <= 3) {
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
      final fraction = (_wheelOffset.abs() - 3) / 37;
      final precise = widget.ffi.ffiModel.isPeerWindows;
      _wheelPending -= _wheelOffset.sign *
          (0.6 + 24.4 * fraction * fraction) *
          seconds *
          (precise ? 120 : 1);
      final steps = _wheelPending.truncate();
      _wheelPending -= steps;
      if (steps == 0) return;
      if (precise) {
        _input.scrollTrackpadDelta(steps);
      } else {
        _input.scroll(steps);
      }
    });
  }

  Widget _wheel(Size viewport) {
    return Semantics(
        label: 'Scroll',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_wheelPointer != null ||
                e.localPosition.dy < 30 * _factor(3) ||
                e.localPosition.dy > 98 * _factor(3)) return;
            _wheelPointer = e.pointer;
            _wheelStart = e.position.dy;
          },
          onPointerMove: _driveWheel,
          onPointerUp: _resetWheel,
          onPointerCancel: _resetWheel,
          child: Container(
            width: _width(3),
            height: _height(3),
            decoration: BoxDecoration(
                color: _padColor,
                borderRadius: BorderRadius.circular(_width(3) / 2),
                border: Border.all(
                    color: _settings.flag(3, 'border', rdEffects.frame('pad'))
                        ? Colors.white24
                        : Colors.transparent)),
            child: Column(children: [
              for (final direction in [1, -1]) ...[
                if (direction == -1)
                  Expanded(
                      child: Center(
                          child: Transform.translate(
                              offset:
                                  Offset(0, _wheelOffset * 0.48 * _factor(3)),
                              child: Container(
                                  width: 16 * _factor(3),
                                  height: 30 * _factor(3),
                                  decoration: BoxDecoration(
                                      color: _wheelPointer == null
                                          ? const Color(0xff98caff)
                                          : _padActiveColor,
                                      borderRadius: BorderRadius.circular(
                                          8 * _factor(3))),
                                  child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        for (final offset in [-1, 0, 1])
                                          Padding(
                                              padding: EdgeInsets.only(
                                                  top: offset == -1
                                                      ? 0
                                                      : 2 * _factor(3)),
                                              child: Container(
                                                  height: 1.4 * _factor(3),
                                                  width: 8 * _factor(3),
                                                  color: _padColor))
                                      ]))))),
                Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => _startScrolling(direction),
                    onPointerUp: (_) => _stopScrolling(),
                    onPointerCancel: (_) => _stopScrolling(),
                    child: Icon(
                        direction == 1
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 28 * _factor(3))),
              ]
            ]),
          ),
        ));
  }

  Widget _buildButton(int slot, Size viewport) {
    final command = _settings.commandAt(slot);
    final action = _actionFor(command);
    final pressed = _pressed.containsValue(slot);
    final sustained = _sustained.any((id) => _pressed[id] == slot);
    final active = pressed || (action.command == 'dragLock' && _dragLocked);
    final style = _settings.styleFor(slot);
    final icon = padIcons[style['icon']];
    final label = style['label'];
    final content = Container(
      width: _width(slot),
      height: _width(slot),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: sustained
            ? const Color(0xff95571c)
            : active
                ? const Color(0xff525e6c)
                : _padColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: !_settings.flag(slot, 'border', rdEffects.frame('pad'))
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
    Widget child = content;
    final mouse = const {
      'left': MouseButtons.left,
      'right': MouseButtons.right,
      'middle': MouseButtons.wheel
    }[command];
    if (mouse != null) {
      child = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _down(e.pointer, mouse, slot),
          onPointerUp: (e) => _up(e.pointer),
          onPointerCancel: (e) => _up(e.pointer),
          child: AnimatedScale(
              scale: sustained
                  ? 1.05
                  : pressed
                      ? 0.88
                      : 1,
              duration: rdEffects.time(110),
              child: content));
    } else if (action.scrollDirection != null) {
      child = Listener(
        onPointerDown: (_) => _startScrolling(
          action.scrollDirection!,
          horizontal: action.scrollHorizontal,
        ),
        onPointerUp: (_) => _stopScrolling(),
        onPointerCancel: (_) => _stopScrolling(),
        child: content,
      );
    } else {
      child = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action.onTap,
        child: content,
      );
    }
    return Semantics(label: action.semanticsLabel, button: true, child: child);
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

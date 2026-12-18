import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const _padButtonSize = 40.0;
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

class _FloatingControlPadState extends State<FloatingControlPad> {
  ControlPadSettings get _settings =>
      widget.settings ?? ControlPadSettings.instance;
  InputModel get _input => widget.ffi.inputModel;

  final _positions = <int, Offset>{};
  Offset _wheelDrag = Offset.zero;
  double _wheelOffset = 0;
  double _wheelPending = 0;
  bool get _combined =>
      _settings.commandAt(3) == 'scrollUp' &&
      _settings.commandAt(4) == 'scrollDown';
  bool _isWheel(int slot) => slot == 3 && _combined;
  double _height(int slot) => _isWheel(slot) ? 128 : _padButtonSize;
  Size? _viewport;
  List<Rect> _blockedRects = const [];
  bool _dragLocked = false;
  Timer? _scrollTimer;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _stopScrolling();
    _clearBlockedRects();
    if (_dragLocked) {
      unawaited(_input.sendMouse('up', MouseButtons.left));
    }
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!_settings.enabled) {
      _stopScrolling();
      if (_dragLocked) {
        _dragLocked = false;
        unawaited(_input.sendMouse('up', MouseButtons.left));
      }
      _clearBlockedRects();
    }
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
    for (var slot = 0; slot < 6; slot++) {
      if (_slotVisible(slot)) {
        next.add(Rect.fromLTWH(positions[slot]!.dx, positions[slot]!.dy,
            _padButtonSize, _height(slot)));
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
        _ => false,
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
      default:
        return _PadAction(Icons.pan_tool_alt, 'Hold left button for dragging',
            _toggleDragLock,
            command: 'dragLock');
    }
  }

  Future<void> _toggleDragLock() async {
    final locked = !_dragLocked;
    await _input.sendMouse(locked ? 'down' : 'up', MouseButtons.left);
    if (!mounted) return;
    setState(() => _dragLocked = locked);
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
      math.max(0, viewport.width - _padButtonSize - 2 * _padMargin),
      math.max(0, viewport.height - _height(slot) - 2 * _padMargin));

  Offset _limit(int slot, Size viewport, Offset p) {
    final extent = _extent(slot, viewport);
    return Offset(p.dx.clamp(_padMargin, _padMargin + extent.dx),
        p.dy.clamp(_padMargin, _padMargin + extent.dy));
  }

  Offset _initialPosition(int slot, Size size) {
    final wide = size.width > size.height;
    final saved = _settings.savedPosition(slot, wide);
    final extent = _extent(slot, size);
    if (saved != null) {
      return Offset(
          _padMargin + saved.dx * extent.dx, _padMargin + saved.dy * extent.dy);
    }
    final right = size.width - 50;
    final center = (size.height - _height(slot)) / 2;
    // Keep the wheel under the opposite thumb in landscape.
    if (wide && (slot == 3 || slot == 4)) {
      return Offset(10, center + (slot == 4 ? 50 : 0));
    }
    final row = const [0, 2, 1, 0, 1, 3][slot];
    if (wide) return Offset(right, center + (row - 1.5) * 50);
    if (slot == 3 || slot == 4) return Offset(right, center - 112 + row * 50);
    return Offset(right, center - 10 + row * 50);
  }

  void _layout(Size viewport) {
    final occupied = <Rect>[];
    // The tall scroll control needs a contiguous stretch of free space.
    for (final slot in [3, 0, 2, 1, 5, 4].where(_slotVisible)) {
      final preferred =
          _limit(slot, viewport, _initialPosition(slot, viewport));
      final size = Size(_padButtonSize, _height(slot));
      bool free(Offset p) => !occupied.any((r) => r.overlaps(p & size));
      var best = preferred;
      if (!free(best)) {
        var distance = double.infinity;
        final extent = _extent(slot, viewport);
        for (double x = 0; x <= extent.dx + 46; x += 46) {
          for (double y = 0; y <= extent.dy + 46; y += 46) {
            final point = _limit(slot, viewport, Offset(x + 10, y + 10));
            final score = (point - preferred).distanceSquared;
            if (score < distance && free(point)) {
              distance = score;
              best = point;
            }
          }
        }
      }
      _positions[slot] = best;
      occupied.add((best & size).inflate(5));
    }
  }

  void _move(int slot, Size viewport, Offset delta) {
    if (_viewport != viewport || !_positions.containsKey(slot)) return;
    setState(() =>
        _positions[slot] = _limit(slot, viewport, _positions[slot]! + delta));
  }

  void _finishButtonDrag(int slot, Size viewport) {
    final p = _positions[slot];
    if (_viewport != viewport || p == null) return;
    final extent = _extent(slot, viewport);
    _settings.setButtonPosition(
        slot,
        extent.dx == 0 ? 0 : (p.dx - _padMargin) / extent.dx,
        extent.dy == 0 ? 0 : (p.dy - _padMargin) / extent.dy,
        landscape: viewport.width > viewport.height);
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
        _stopScrolling();
        _wheelOffset = _wheelPending = 0;
        _viewport = viewport;
        _positions.clear();
      }
      if (_positions.isEmpty) _layout(viewport);
      _updateBlockedRects(_positions);
      return Stack(key: ValueKey(viewport), children: [
        for (final slot in _positions.keys)
          Positioned(
              key: ValueKey(slot),
              left: _positions[slot]!.dx,
              top: _positions[slot]!.dy,
              child: _isWheel(slot)
                  ? _wheel(viewport)
                  : _buildButton(slot, viewport)),
      ]);
    }));
  }

  void _resetWheel() {
    _stopScrolling();
    if (mounted) setState(() => _wheelOffset = _wheelPending = 0);
  }

  Widget _wheel(Size viewport) {
    return Semantics(
        label: 'Scroll',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) {
            _stopScrolling();
            _wheelDrag = Offset.zero;
          },
          onLongPressMoveUpdate: (event) {
            _move(3, viewport, event.offsetFromOrigin - _wheelDrag);
            _wheelDrag = event.offsetFromOrigin;
          },
          onLongPressEnd: (_) => _finishButtonDrag(3, viewport),
          onVerticalDragStart: (_) => _stopScrolling(),
          onVerticalDragUpdate: (event) {
            _stopScrolling();
            final dy = event.delta.dy;
            setState(
                () => _wheelOffset = (_wheelOffset + dy).clamp(-36.0, 36.0));
            final precise = widget.ffi.ffiModel.isPeerWindows;
            _wheelPending -= dy * (precise ? 120 : 1) / 14;
            final steps = _wheelPending.truncate();
            _wheelPending -= steps;
            if (steps == 0) return;
            if (precise) {
              _input.scrollTrackpadDelta(steps);
            } else {
              _input.scroll(steps);
            }
          },
          onVerticalDragEnd: (_) => _resetWheel(),
          onVerticalDragCancel: _resetWheel,
          child: Container(
            width: 40,
            height: _height(3),
            decoration: BoxDecoration(
                color: _padColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24)),
            child: Column(children: [
              for (final direction in [1, -1]) ...[
                if (direction == -1)
                  Expanded(
                      child: Center(
                          child: Transform.translate(
                              offset: Offset(0, _wheelOffset),
                              child: Container(
                                  width: 16,
                                  height: 30,
                                  decoration: BoxDecoration(
                                      color: Colors.white70,
                                      borderRadius:
                                          BorderRadius.circular(8)))))),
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
                        size: 28)),
              ]
            ]),
          ),
        ));
  }

  Widget _buildButton(int slot, Size viewport) {
    final command = _settings.commandAt(slot);
    final action = _actionFor(command);
    final active = action.command == 'dragLock' && _dragLocked;
    final content = Container(
      width: _padButtonSize,
      height: _padButtonSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? _padActiveColor : _padColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: active ? _padActiveColor : Colors.white24,
          width: 1,
        ),
      ),
      child: const ['left', 'middle', 'right'].contains(command)
          ? CustomPaint(
              key: ValueKey('mouse-$command'),
              size: const Size(22, 24),
              painter: _MouseButtonIcon(command))
          : Icon(
              action.icon,
              color: active ? _padColor : Colors.white,
              size: 21,
            ),
    );
    Widget child = content;
    if (action.scrollDirection != null) {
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (event) => _move(slot, viewport, event.delta),
      onPanEnd: (_) => _finishButtonDrag(slot, viewport),
      onPanCancel: () {
        if (mounted && _viewport == viewport) setState(_positions.clear);
      },
      child:
          Semantics(label: action.semanticsLabel, button: true, child: child),
    );
  }
}

class _MouseButtonIcon extends CustomPainter {
  const _MouseButtonIcon(this.button);
  final String button;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(2, 1, 18, 22), const Radius.circular(7)),
        outline);
    canvas.drawLine(const Offset(2, 12), const Offset(20, 12), outline);
    canvas.drawLine(const Offset(11, 1), const Offset(11, 12), outline);
    final highlight = Paint()..color = const Color(0xFFFFCE65);
    if (button == 'middle') {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(8, 3, 6, 8), const Radius.circular(3)),
          highlight);
    } else {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(button == 'left' ? 2 : 12, 1, 8, 10));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(3, 2, 16, 20), const Radius.circular(6)),
          highlight);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MouseButtonIcon oldDelegate) =>
      button != oldDelegate.button;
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

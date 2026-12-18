import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const _padButtonSize = 40.0;
const _padMargin = 10.0;
const _padColor = Color(0xEE20262E);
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

  List<Offset>? _positions;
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
    _positions = null;
    if (mounted) setState(() {});
  }

  void _clearBlockedRects() {
    for (final rect in _blockedRects) {
      widget.ffi.cursorModel.removeBlockedRect(rect);
    }
    _blockedRects = const [];
  }

  void _updateBlockedRects(List<Offset> positions) {
    final next = <Rect>[];
    for (var slot = 0; slot < 6; slot++) {
      if (_slotVisible(slot)) {
        next.add(Rect.fromLTWH(positions[slot].dx, positions[slot].dy,
            _padButtonSize, _padButtonSize));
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
        3 || 4 => _settings.showScroll,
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

  Future<void> _finishButtonDrag(
      int slot, Offset position, Size viewport) async {
    final maxX = (viewport.width - _padButtonSize - _padMargin)
        .clamp(_padMargin, double.infinity);
    final maxY = (viewport.height - _padButtonSize - _padMargin)
        .clamp(_padMargin, double.infinity);
    final x = maxX > _padMargin
        ? ((position.dx - _padMargin) / (maxX - _padMargin)).clamp(0.0, 1.0)
        : 1.0;
    final y = maxY > _padMargin
        ? ((position.dy - _padMargin) / (maxY - _padMargin)).clamp(0.0, 1.0)
        : 0.0;
    await _settings.setButtonPosition(slot, x.toDouble(), y.toDouble());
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
          _viewport = viewport;
          _positions = null;
        }
        final maxX = (viewport.width - _padButtonSize - _padMargin)
            .clamp(_padMargin, double.infinity);
        final maxY = (viewport.height - _padButtonSize - _padMargin)
            .clamp(_padMargin, double.infinity);
        _positions ??= [
          for (var slot = 0; slot < 6; slot++)
            () {
              final saved = _settings.buttonPositionAt(slot);
              return Offset(
                _padMargin + saved.dx * (maxX - _padMargin),
                _padMargin + saved.dy * (maxY - _padMargin),
              );
            }()
        ];
        final positions = _positions!;
        _updateBlockedRects(positions);
        return Stack(children: [
          for (var slot = 0; slot < 6; slot++)
            if (_slotVisible(slot))
              Positioned(
                left: positions[slot].dx,
                top: positions[slot].dy,
                child: _buildButton(slot, viewport, positions[slot]),
              ),
        ]);
      }),
    );
  }

  Widget _buildButton(int slot, Size viewport, Offset position) {
    final action = _actionFor(_settings.commandAt(slot));
    final active = action.command == 'dragLock' && _dragLocked;
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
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
        boxShadow: const [
          BoxShadow(
              color: Color(0x44000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Icon(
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
      onPanStart: (_) => setState(() => _positions![slot] = position),
      onPanUpdate: (details) {
        setState(() {
          _positions![slot] = Offset(
            (_positions![slot].dx + details.delta.dx)
                .clamp(_padMargin, maxX)
                .toDouble(),
            (_positions![slot].dy + details.delta.dy)
                .clamp(_padMargin, maxY)
                .toDouble(),
          );
        });
      },
      onPanEnd: (_) => _finishButtonDrag(slot, _positions![slot], viewport),
      child:
          Semantics(label: action.semanticsLabel, button: true, child: child),
    );
  }

  double get maxX => ((_viewport?.width ?? 0) - _padButtonSize - _padMargin)
      .clamp(_padMargin, double.infinity);
  double get maxY => ((_viewport?.height ?? 0) - _padButtonSize - _padMargin)
      .clamp(_padMargin, double.infinity);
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

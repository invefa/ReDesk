import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const _padWidth = 108.0;
const _padHeaderHeight = 34.0;
const _padButtonWidth = 40.0;
const _padButtonHeight = 40.0;
const _padGap = 8.0;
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

  Offset? _position;
  Size? _viewport;
  bool _collapsed = false;
  bool _dragLocked = false;
  Timer? _scrollTimer;
  Rect? _blockedRect;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _setBlockedRect(null);
    _settings.removeListener(_onSettingsChanged);
    _stopScrolling();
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
    }
    if (mounted) setState(() {});
  }

  void _setBlockedRect(Rect? rect) {
    if (_blockedRect == rect) return;
    final cursor = widget.ffi.cursorModel;
    if (_blockedRect != null) cursor.removeBlockedRect(_blockedRect!);
    _blockedRect = rect;
    if (rect != null) cursor.addBlockedRect(rect);
  }

  bool _slotVisible(int slot) => switch (slot) {
        0 => _settings.showLeft,
        1 => _settings.showRight,
        2 => _settings.showMiddle,
        3 || 4 => _settings.showScroll,
        5 => _settings.showDrag,
        _ => false,
      };

  List<_PadAction> _actions() {
    final actions = <_PadAction>[];
    for (var slot = 0; slot < 6; slot++) {
      if (_slotVisible(slot))
        actions.add(_actionFor(_settings.commandAt(slot)));
    }
    return actions;
  }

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

  Size _sizeFor(int actionCount) {
    if (_collapsed) return const Size(_padWidth, _padHeaderHeight);
    final rows = (actionCount + 1) ~/ 2;
    final buttonsHeight = rows == 0
        ? 0.0
        : _padGap + rows * _padButtonHeight + (rows - 1) * _padGap;
    return Size(_padWidth, _padHeaderHeight + buttonsHeight);
  }

  Offset _initialPosition(Size viewport, Size padSize) {
    final maxX = (viewport.width - padSize.width - _padMargin)
        .clamp(_padMargin, double.infinity);
    final maxY = (viewport.height - padSize.height - _padMargin)
        .clamp(_padMargin, double.infinity);
    return Offset(
      _padMargin + _settings.xFraction * (maxX - _padMargin),
      _padMargin + _settings.yFraction * (maxY - _padMargin),
    );
  }

  void _clampPosition(Size viewport, Size padSize) {
    final maxX = (viewport.width - padSize.width - _padMargin)
        .clamp(_padMargin, double.infinity);
    final maxY = (viewport.height - padSize.height - _padMargin)
        .clamp(_padMargin, double.infinity);
    final current = _position ?? _initialPosition(viewport, padSize);
    _position = Offset(
      current.dx.clamp(_padMargin, maxX),
      current.dy.clamp(_padMargin, maxY),
    );
  }

  void _finishDrag(Size viewport, Size padSize) async {
    final current = _position;
    if (current == null) return;
    final snapped = snapControlPad(
      position: current,
      padSize: padSize,
      viewport: viewport,
    );
    setState(() => _position = snapped);
    final maxX = (viewport.width - padSize.width - _padMargin)
        .clamp(_padMargin, double.infinity);
    final maxY = (viewport.height - padSize.height - _padMargin)
        .clamp(_padMargin, double.infinity);
    final x = maxX > _padMargin
        ? ((snapped.dx - _padMargin) / (maxX - _padMargin)).clamp(0.0, 1.0)
        : 1.0;
    final y = maxY > _padMargin
        ? ((snapped.dy - _padMargin) / (maxY - _padMargin)).clamp(0.0, 1.0)
        : 0.0;
    await _settings.setPosition(x.toDouble(), y.toDouble());
  }

  Future<void> _toggleDragLock() async {
    final locked = !_dragLocked;
    await _input.sendMouse(locked ? 'down' : 'up', MouseButtons.left);
    if (!mounted) return;
    setState(() => _dragLocked = locked);
  }

  void _startScrolling(int direction, {bool horizontal = false}) {
    _stopScrolling();
    if (horizontal) {
      _input.scroll(0, x: direction);
    } else {
      _input.scroll(direction);
    }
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

  @override
  Widget build(BuildContext context) {
    if (!_settings.enabled || widget.ffi.ffiModel.isPeerAndroid) {
      _setBlockedRect(null);
      return const SizedBox.shrink();
    }
    final actions = _actions();
    return Positioned.fill(
      child: LayoutBuilder(builder: (context, constraints) {
        final viewport = constraints.biggest;
        final padSize = _sizeFor(actions.length);
        if (_viewport != viewport) {
          _viewport = viewport;
          _position = null;
        }
        _clampPosition(viewport, padSize);
        final position = _position!;
        _setBlockedRect(Rect.fromLTWH(
            position.dx, position.dy, padSize.width, padSize.height));
        return Stack(
          children: [
            Positioned(
              left: position.dx,
              top: position.dy,
              width: _padWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (details) {
                      setState(() {
                        _position = _position! + details.delta;
                        _clampPosition(viewport, padSize);
                      });
                    },
                    onPanEnd: (_) => _finishDrag(viewport, padSize),
                    onPanCancel: () => _finishDrag(viewport, padSize),
                    child: Container(
                      width: _padWidth,
                      height: _padHeaderHeight,
                      decoration: BoxDecoration(
                        color: _padColor,
                        borderRadius:
                            BorderRadius.circular(_padHeaderHeight / 2),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x44000000),
                            blurRadius: 7,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 7),
                          const Icon(Icons.drag_indicator,
                              color: Colors.white54, size: 16),
                          const Expanded(
                            child: Text(
                              'ReDesk',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              setState(() {
                                _collapsed = !_collapsed;
                                _position = null;
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: Icon(
                                _collapsed
                                    ? Icons.expand_more
                                    : Icons.expand_less,
                                color: Colors.white70,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!_collapsed) ...[
                    const SizedBox(height: _padGap),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: _padGap,
                        runSpacing: _padGap,
                        children: [
                          for (final action in actions) _buildAction(action),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildAction(_PadAction action) {
    final active = action.command == 'dragLock' && _dragLocked;
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: _padButtonWidth,
      height: _padButtonHeight,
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
    return Semantics(label: action.semanticsLabel, button: true, child: child);
  }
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

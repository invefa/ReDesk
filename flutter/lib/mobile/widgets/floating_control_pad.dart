import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

const _padWidth = 108.0;
const _padHeaderHeight = 34.0;
const _padButtonWidth = 42.0;
const _padButtonHeight = 36.0;
const _padGap = 6.0;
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

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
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

  List<_PadAction> _actions() => [
        if (_settings.showLeft)
          _PadAction('L', 'Left click', () => _input.tap(MouseButtons.left)),
        if (_settings.showRight)
          _PadAction('R', 'Right click', () => _input.tap(MouseButtons.right)),
        if (_settings.showMiddle)
          _PadAction('M', 'Middle click', () => _input.tap(MouseButtons.wheel)),
        if (_settings.showScroll) ...[
          _PadAction('^', 'Scroll up', null, scrollDirection: 1),
          _PadAction('v', 'Scroll down', null, scrollDirection: -1),
        ],
        if (_settings.showDrag)
          _PadAction('D', 'Hold left button for dragging', _toggleDragLock),
      ];

  Size _sizeFor(int actionCount) {
    if (_collapsed) return const Size(_padWidth, _padHeaderHeight);
    final rows = (actionCount + 1) ~/ 2;
    final buttonsHeight =
        rows == 0 ? 0.0 : rows * _padButtonHeight + (rows - 1) * _padGap;
    return Size(_padWidth, _padHeaderHeight + buttonsHeight + 16);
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

  void _startScrolling(int direction) {
    _stopScrolling();
    _input.scroll(direction);
    _scrollTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _input.scroll(direction),
    );
  }

  void _stopScrolling() {
    _scrollTimer?.cancel();
    _scrollTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_settings.enabled || widget.ffi.ffiModel.isPeerAndroid) {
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
        return Stack(
          children: [
            Positioned(
              left: position.dx,
              top: position.dy,
              width: _padWidth,
              child: Material(
                color: _padColor,
                elevation: 7,
                borderRadius: BorderRadius.circular(9),
                clipBehavior: Clip.antiAlias,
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
                      child: SizedBox(
                        height: _padHeaderHeight,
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
                    if (!_collapsed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                        child: Wrap(
                          spacing: _padGap,
                          runSpacing: _padGap,
                          children: [
                            for (final action in actions) _buildAction(action),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildAction(_PadAction action) {
    final active = action.label == 'D' && _dragLocked;
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: _padButtonWidth,
      height: _padButtonHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? _padActiveColor : Colors.white12,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        action.label,
        style: TextStyle(
          color: active ? _padColor : Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
    Widget child = content;
    if (action.scrollDirection != null) {
      child = Listener(
        onPointerDown: (_) => _startScrolling(action.scrollDirection!),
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
  const _PadAction(this.label, this.semanticsLabel, this.onTap,
      {this.scrollDirection});

  final String label;
  final String semanticsLabel;
  final VoidCallback? onTap;
  final int? scrollDirection;
}

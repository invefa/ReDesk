import 'screen_gestures.dart';
import '../../models/control_program.dart';
import 'package:flutter/rendering.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';

import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/gesture_model.dart';

import './gestures.dart';

class RawKeyFocusScope extends StatelessWidget {
  final FocusNode? focusNode;
  final bool localAndroidBack;
  final ValueChanged<bool>? onFocusChange;
  final InputModel inputModel;
  final Widget child;

  RawKeyFocusScope({
    this.focusNode,
    this.localAndroidBack = false,
    this.onFocusChange,
    required this.inputModel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // https://github.com/flutter/flutter/issues/154053
    final useRawKeyEvents = isLinux && !isWeb;
    // FIXME: On Windows, `AltGr` will generate `Alt` and `Control` key events,
    // while `Alt` and `Control` are separated key events for en-US input method.
    return FocusScope(
        autofocus: true,
        child: Focus(
            autofocus: true,
            canRequestFocus: true,
            focusNode: focusNode,
            onFocusChange: onFocusChange,
            onKey: useRawKeyEvents
                ? (FocusNode data, RawKeyEvent event) =>
                    inputModel.handleRawKeyEvent(event)
                : null,
            onKeyEvent: useRawKeyEvents
                ? null
                : (FocusNode node, KeyEvent event) {
                    if (localAndroidBack &&
                        (event.logicalKey == LogicalKeyboardKey.goBack ||
                            event.logicalKey == LogicalKeyboardKey.browserBack))
                      return KeyEventResult.ignored;
                    return inputModel.handleKeyEvent(event);
                  },
            child: child));
  }
}

// For virtual mouse when using the mouse mode on mobile.
// Special hold-drag mode: one finger holds a button (left/right button), another finger pans.
// This flag is to override the scale gesture to a pan gesture.
bool isSpecialHoldDragActive = false;
// Cache the last focal point to calculate deltas in special hold-drag mode.
Offset _lastSpecialHoldDragFocalPoint = Offset.zero;

class RawTouchGestureDetectorRegion extends StatefulWidget {
  final Widget child;
  final FFI ffi;
  final bool isCamera;
  final TouchGestureSettings? gestureSettings;
  final ValueChanged<String>? screenAction;
  final ValueNotifier<int>? interruption;
  final VideoFrameStats? metrics;
  late final InputModel inputModel = ffi.inputModel;
  late final FfiModel ffiModel = ffi.ffiModel;

  RawTouchGestureDetectorRegion({
    required this.child,
    required this.ffi,
    this.isCamera = false,
    this.gestureSettings,
    this.screenAction,
    this.interruption,
    this.metrics,
  });

  @override
  State<RawTouchGestureDetectorRegion> createState() =>
      _RawTouchGestureDetectorRegionState();
}

/// touchMode only:
///   LongPress -> right click
///   OneFingerPan -> start/end -> left down start/end
///   onDoubleTapDown -> move to
///   onLongPressDown => move to
///
/// mouseMode only:
///   DoubleFiner -> right click
///   HoldDrag -> left drag
final padMouseHeld = Expando<bool>();

enum _TwoFingerMode { undecided, scroll, zoom }

class _RawTouchGestureDetectorRegionState
    extends State<RawTouchGestureDetectorRegion> {
  Offset _cacheLongPressPosition = Offset(0, 0);
  // Timestamp of the last long press event.
  int _cacheLongPressPositionTs = 0;
  final ScrollGestureAccumulator _scrollAccumulator =
      ScrollGestureAccumulator();
  double _scale = 1;
  _TwoFingerMode _twoFingerMode = _TwoFingerMode.undecided;

  Offset _twoFingerDelta = Offset.zero;

  Timer? _scrollFlingTimer;
  Duration? _lastScrollStamp;
  double _smoothedScrollSpeed = 0;

  // Workaround tap down event when two fingers are used to scale(mobile)
  TapDownDetails? _lastTapDownDetails;

  PointerDeviceKind? lastDeviceKind;

  // For touch mode, onDoubleTap
  // `onDoubleTap()` does not provide the position of the tap event.
  Offset _lastPosOfDoubleTapDown = Offset.zero;
  bool _touchModePanStarted = false;
  bool _holdDragPressed = false;
  Offset _doubleFinerTapPosition = Offset.zero;

  // For mouse mode, we need to block the events when the cursor is in a blocked area.
  // So we need to cache the last tap down position.
  Offset? _lastTapDownPositionForMouseMode;
  // Cache global position for onTap (which lacks position info).
  Offset? _lastTapDownGlobalPosition;

  FFI get ffi => widget.ffi;
  FfiModel get ffiModel => widget.ffiModel;
  InputModel get inputModel => widget.inputModel;
  TouchGestureSettings get gestureSettings =>
      widget.gestureSettings ?? TouchGestureSettings.instance;
  bool get handleTouch => isMobile
      ? ffiModel.touchMode
      : (isDesktop || isWebDesktop || ffiModel.touchMode);
  SessionID get sessionId => ffi.sessionId;
  bool get canvasLocked => isMobile && ffi.canvasModel.locked;

  MouseButtons get _tapButton => switch (gestureSettings.tapAction) {
        GestureTapAction.left => MouseButtons.left,
        GestureTapAction.right => MouseButtons.right,
        GestureTapAction.middle => MouseButtons.wheel,
      };

  MouseButtons? get _longPressButton =>
      switch (gestureSettings.longPressAction) {
        GestureLongPressAction.right => MouseButtons.right,
        GestureLongPressAction.middle => MouseButtons.wheel,
        GestureLongPressAction.off => null,
      };

  @override
  void initState() {
    super.initState();
    gestureSettings.addListener(_onGestureSettingsChanged);
    widget.interruption?.addListener(_abortScreen);
  }

  @override
  void didUpdateWidget(covariant RawTouchGestureDetectorRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSettings =
        oldWidget.gestureSettings ?? TouchGestureSettings.instance;
    if (oldSettings != gestureSettings) {
      oldSettings.removeListener(_onGestureSettingsChanged);
      gestureSettings.addListener(_onGestureSettingsChanged);
      _scrollAccumulator.reset();
    }
  }

  @override
  void dispose() {
    widget.interruption?.removeListener(_abortScreen);
    _abortScreen();
    gestureSettings.removeListener(_onGestureSettingsChanged);
    super.dispose();
  }

  void _onGestureSettingsChanged() {
    _stopScrollFling();
    _scrollAccumulator.reset();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return _PadDragSurface(
        input: inputModel,
        ffi: ffi,
        child: RawGestureDetector(
          child: widget.child,
          gestures: makeGestures(context),
        ));
  }

  bool isNotTouchBasedDevice() {
    return !kTouchBasedDeviceKinds.contains(lastDeviceKind);
  }

  // Mobile, mouse mode.
  // Check if should block the mouse tap event (`_lastTapDownPositionForMouseMode`).
  bool shouldBlockMouseModeEvent() {
    return _lastTapDownPositionForMouseMode != null &&
        ffi.cursorModel.shouldBlock(_lastTapDownPositionForMouseMode!.dx,
            _lastTapDownPositionForMouseMode!.dy);
  }

  onTapDown(TapDownDetails d) async {
    lastDeviceKind = d.kind;
    _lastTapDownGlobalPosition = d.globalPosition;
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      _lastPosOfDoubleTapDown = d.localPosition;
      // Desktop or mobile "Touch mode"
      _lastTapDownDetails = d;
    } else {
      _lastTapDownPositionForMouseMode = d.localPosition;
    }
  }

  onTapUp(TapUpDetails d) async {
    final TapDownDetails? lastTapDownDetails = _lastTapDownDetails;
    _lastTapDownDetails = null;
    if (isNotTouchBasedDevice()) {
      return;
    }
    // Filter duplicate touch tap events on iOS (Magic Mouse issue).
    if (inputModel.shouldIgnoreTouchTap(d.globalPosition)) {
      return;
    }
    if (handleTouch) {
      final isMoved =
          await ffi.cursorModel.move(d.localPosition.dx, d.localPosition.dy);
      if (isMoved) {
        // If pan already handled 'down', don't send it again.
        if (lastTapDownDetails != null && !_touchModePanStarted) {
          await inputModel.tapDown(_tapButton);
        }
        await inputModel.tapUp(_tapButton);
      }
    }
  }

  onTap() async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    // Filter duplicate touch tap events on iOS (Magic Mouse issue).
    final lastPos = _lastTapDownGlobalPosition;
    if (lastPos != null && inputModel.shouldIgnoreTouchTap(lastPos)) {
      return;
    }
    if (!handleTouch) {
      // Cannot use `_lastTapDownDetails` because Flutter calls `onTapUp` before `onTap`, clearing the cached details.
      // Using `_lastTapDownPositionForMouseMode` instead.
      if (shouldBlockMouseModeEvent()) {
        return;
      }
      // Mobile, "Mouse mode"
      await inputModel.tap(_tapButton);
    }
  }

  onDoubleTapDown(TapDownDetails d) async {
    lastDeviceKind = d.kind;
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      _lastPosOfDoubleTapDown = d.localPosition;
      await ffi.cursorModel.move(d.localPosition.dx, d.localPosition.dy);
    } else {
      _lastTapDownPositionForMouseMode = d.localPosition;
    }
  }

  onDoubleTap() async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (ffiModel.touchMode && ffi.cursorModel.lastIsBlocked) {
      return;
    }
    if (handleTouch &&
        !ffi.cursorModel.isInRemoteRect(_lastPosOfDoubleTapDown)) {
      return;
    }
    // Check if the position is in a blocked area when using the mouse mode.
    if (!handleTouch) {
      if (shouldBlockMouseModeEvent()) {
        return;
      }
    }
    await inputModel.tap(MouseButtons.left);
    await inputModel.tap(MouseButtons.left);
  }

  onLongPressDown(LongPressDownDetails d) async {
    lastDeviceKind = d.kind;
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      _lastPosOfDoubleTapDown = d.localPosition;
      _cacheLongPressPosition = d.localPosition;
      if (!ffi.cursorModel.isInRemoteRect(d.localPosition)) {
        return;
      }
      _cacheLongPressPositionTs = DateTime.now().millisecondsSinceEpoch;
      if (ffiModel.isPeerMobile) {
        await ffi.cursorModel
            .move(_cacheLongPressPosition.dx, _cacheLongPressPosition.dy);
        await inputModel.tapDown(MouseButtons.left);
      }
    } else {
      _lastTapDownPositionForMouseMode = d.localPosition;
    }
  }

  onLongPressUp() async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      await inputModel.tapUp(MouseButtons.left);
    }
  }

  // for mobiles
  onLongPress() async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (!ffi.ffiModel.isPeerMobile) {
      final longPressButton = _longPressButton;
      if (longPressButton == null) return;
      if (handleTouch) {
        final isMoved = await ffi.cursorModel
            .move(_cacheLongPressPosition.dx, _cacheLongPressPosition.dy);
        if (!isMoved) {
          return;
        }
      } else {
        if (shouldBlockMouseModeEvent()) {
          return;
        }
      }
      await inputModel.tap(longPressButton);
    } else {
      // It's better to send a message to tell the controlled device that the long press event is triggered.
      // We're now using a `TimerTask` in `InputService.kt` to decide whether to trigger the long press event.
      // It's not accurate and it's better to use the same detection logic in the controlling side.
    }
  }

  onLongPressMoveUpdate(LongPressMoveUpdateDetails d) async {
    if (!ffiModel.isPeerMobile || isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      if (!ffi.cursorModel.isInRemoteRect(d.localPosition)) {
        return;
      }
      await ffi.cursorModel.move(d.localPosition.dx, d.localPosition.dy);
    }
  }

  onDoubleFinerTapDown(TapDownDetails d) async {
    lastDeviceKind = d.kind;
    if (isNotTouchBasedDevice()) {
      return;
    }
    _doubleFinerTapPosition = d.localPosition;
    // ignore for desktop and mobile
  }

  onDoubleFinerTap(TapDownDetails d) async {
    lastDeviceKind = d.kind;
    if (isNotTouchBasedDevice()) {
      return;
    }

    // mobile mouse mode or desktop touch screen
    final isMobileMouseMode = isMobile && !ffiModel.touchMode;
    // We can't use `d.localPosition` here because it's always (0, 0) on desktop.
    final isDesktopInRemoteRect = (isDesktop || isWebDesktop) &&
        ffi.cursorModel.isInRemoteRect(_doubleFinerTapPosition);
    if (isMobileMouseMode || isDesktopInRemoteRect) {
      await inputModel.tap(MouseButtons.right);
    }
  }

  onHoldDragStart(DragStartDetails d) async {
    lastDeviceKind = d.kind;
    if (isNotTouchBasedDevice()) {
      return;
    }
    final mobile = isWeb ? !isWebDesktop : isMobile;
    if (mobile && !ffiModel.touchMode) {
      if (isSpecialHoldDragActive) return;
      if (!inputModel.keyboardPerm || inputModel.isViewCamera) return;
      _holdDragPressed = true;
      await inputModel.sendMouse('down', MouseButtons.left);
    }
  }

  onHoldDragUpdate(DragUpdateDetails d) async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (!handleTouch) {
      if (isSpecialHoldDragActive) return;
      await ffi.cursorModel.updatePan(d.delta, d.localPosition, handleTouch);
    }
  }

  Future<void> onHoldDragEnd([DragEndDetails? details]) async {
    // The recognizer also cancels rejected gestures that never started a drag.
    if (!_holdDragPressed) return;
    _holdDragPressed = false;
    await inputModel.sendMouse('up', MouseButtons.left);
  }

  onOneFingerPanStart(BuildContext context, DragStartDetails d) async {
    final TapDownDetails? lastTapDownDetails = _lastTapDownDetails;
    _lastTapDownDetails = null;
    lastDeviceKind = d.kind ?? lastDeviceKind;
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (handleTouch) {
      if (lastTapDownDetails != null) {
        await ffi.cursorModel.move(lastTapDownDetails.localPosition.dx,
            lastTapDownDetails.localPosition.dy);
      }
      if (ffi.cursorModel.shouldBlock(d.localPosition.dx, d.localPosition.dy)) {
        return;
      }
      if (!ffi.cursorModel.isInRemoteRect(d.localPosition)) {
        return;
      }

      _touchModePanStarted = true;
      if (isDesktop || isWebDesktop) {
        ffi.cursorModel.trySetRemoteWindowCoords();
      }

      // Workaround for the issue that the first pan event is sent a long time after the start event.
      // If the time interval between the start event and the first pan event is less than 500ms,
      // we consider to use the long press position as the start position.
      //
      // TODO: We should find a better way to send the first pan event as soon as possible.
      if (DateTime.now().millisecondsSinceEpoch - _cacheLongPressPositionTs <
          500) {
        await ffi.cursorModel
            .move(_cacheLongPressPosition.dx, _cacheLongPressPosition.dy);
      }
      // In relative mouse mode, skip mouse down - only send movement via sendMobileRelativeMouseMove
      if (!inputModel.relativeMouseMode.value) {
        await inputModel.sendMouse('down', MouseButtons.left);
      }
      await ffi.cursorModel.move(d.localPosition.dx, d.localPosition.dy);
    } else {
      final offset = ffi.cursorModel.offset;
      final cursorX = offset.dx;
      final cursorY = offset.dy;
      final visible =
          ffi.cursorModel.getVisibleRect().inflate(1); // extend edges
      final size = MediaQueryData.fromView(View.of(context)).size;
      if (!visible.contains(Offset(cursorX, cursorY))) {
        await ffi.cursorModel.move(size.width / 2, size.height / 2);
      }
    }
  }

  onOneFingerPanUpdate(DragUpdateDetails d) async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (ffi.cursorModel.shouldBlock(d.localPosition.dx, d.localPosition.dy)) {
      return;
    }
    if (handleTouch && !_touchModePanStarted) {
      return;
    }
    // In relative mouse mode, send delta directly without position tracking.
    if (inputModel.relativeMouseMode.value) {
      await inputModel.sendMobileRelativeMouseMove(d.delta.dx, d.delta.dy);
    } else {
      await ffi.cursorModel.updatePan(d.delta, d.localPosition, handleTouch);
    }
  }

  onOneFingerPanEnd(DragEndDetails d) async {
    _touchModePanStarted = false;
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (isDesktop || isWebDesktop) {
      ffi.cursorModel.clearRemoteWindowCoords();
    }
    if (handleTouch) {
      // In relative mouse mode, skip mouse up - matches the skipped mouse down in onOneFingerPanStart
      if (!inputModel.relativeMouseMode.value) {
        await inputModel.sendMouse('up', MouseButtons.left);
      }
    }
  }

  // Reset `_touchModePanStarted` if the one-finger pan gesture is cancelled
  // or rejected by the gesture arena. Without this, the flag can remain
  // stuck in the "started" state and cause issues such as the Magic Mouse
  // double-click problem on iPad with magic mouse.
  onOneFingerPanCancel() {
    _touchModePanStarted = false;
  }

  // scale + pan event
  onTwoFingerScaleStart(ScaleStartDetails d) {
    _lastTapDownDetails = null;
    _stopScrollFling();
    _lastScrollStamp = null;
    _smoothedScrollSpeed = 0;
    _scale = 1;

    _twoFingerDelta = Offset.zero;
    _twoFingerMode = _TwoFingerMode.undecided;
    _scrollAccumulator.reset();
    if (isNotTouchBasedDevice()) {
      return;
    }
    if (isSpecialHoldDragActive) {
      // Initialize the last focal point to calculate deltas manually.
      _lastSpecialHoldDragFocalPoint = d.focalPoint;
    }
  }

  onTwoFingerScaleUpdate(
      ScaleUpdateDetails d, CustomTouchGestureRecognizer recognizer) async {
    if (isNotTouchBasedDevice()) {
      return;
    }

    // If in special drag mode, perform a pan instead of a scale.
    if (isSpecialHoldDragActive) {
      // Calculate delta manually to avoid the jumpy behavior.
      final delta = d.focalPoint - _lastSpecialHoldDragFocalPoint;
      _lastSpecialHoldDragFocalPoint = d.focalPoint;
      await ffi.cursorModel.updatePan(delta * 2.0, d.focalPoint, handleTouch);
      return;
    }

    if (canvasLocked) return;

    final dualTwoFinger = isMobile &&
        !isWebDesktop &&
        gestureSettings.scrollFingerCount == 2 &&
        gestureSettings.canvasGesturesEnabled;
    if (d.scale <= 0 || !d.scale.isFinite) return;
    if (dualTwoFinger && _twoFingerMode != _TwoFingerMode.zoom) {
      final deciding = _twoFingerMode == _TwoFingerMode.undecided;
      _twoFingerDelta =
          deciding ? recognizer.parallelTravel : d.focalPointDelta;
      final pinch = deciding
          ? recognizer.pinchRatio(gestureSettings.scrollTolerance)
          : 1.0;
      if (pinch != 1) {
        _twoFingerMode = _TwoFingerMode.zoom;
        _scrollAccumulator.reset();
        ffi.canvasModel.updateScale(pinch, d.focalPoint);
        _scale = d.scale;
        ffi.canvasModel.panX(_twoFingerDelta.dx);
        ffi.canvasModel.panY(_twoFingerDelta.dy);
        return;
      }
      if (deciding &&
          (_twoFingerDelta == Offset.zero ||
              _twoFingerDelta.distance < gestureSettings.scrollStartDistance))
        return;
      final delta = _twoFingerDelta;
      _twoFingerDelta = Offset.zero;
      _twoFingerMode = _TwoFingerMode.scroll;
      if (deciding) {
        _touchModePanStarted = false;
        if (handleTouch)
          unawaited(inputModel.sendMouse('up', MouseButtons.left));
      }
      await _sendScroll(delta, _trackScrollSpeed(delta, d.sourceTimeStamp));
      return;
    }
    if (isWebDesktop || (isDesktop && !isMobile)) {
      final scale = ((d.scale - _scale) * 1000).toInt();
      _scale = d.scale;

      if (scale != 0) {
        if (widget.isCamera) return;
        await bind.sessionSendPointer(
            sessionId: sessionId,
            msg: json.encode(
                PointerEventToRust(kPointerEventKindTouch, 'scale', scale)
                    .toJson()));
      }
    } else {
      // mobile
      ffi.canvasModel.updateScale(d.scale / _scale, d.focalPoint);
      _scale = d.scale;
      ffi.canvasModel.panX(d.focalPointDelta.dx);
      ffi.canvasModel.panY(d.focalPointDelta.dy);
    }
  }

  onTwoFingerScaleEnd(ScaleEndDetails d) async {
    if (isNotTouchBasedDevice()) {
      return;
    }
    final endedScrolling = _twoFingerMode == _TwoFingerMode.scroll;
    _twoFingerMode = _TwoFingerMode.undecided;
    _twoFingerDelta = Offset.zero;

    if (endedScrolling) {
      _scale = 1;
      final velocity = d.velocity.pixelsPerSecond;
      _scrollAccumulator.reset();
      _startScrollFling(velocity);
      return;
    }
    if (isWebDesktop || (isDesktop && !isMobile)) {
      if (widget.isCamera) return;
      await bind.sessionSendPointer(
          sessionId: sessionId,
          msg: json.encode(
              PointerEventToRust(kPointerEventKindTouch, 'scale', 0).toJson()));
    } else {
      // mobile
      _scale = 1;
      // No idea why we need to set the view style to "" here.
      // bind.sessionSetViewStyle(sessionId: sessionId, value: "");
    }
    if (!isSpecialHoldDragActive) {
      await inputModel.sendMouse('up', MouseButtons.left);
    }
  }

  Future<void> _sendScroll(Offset delta, double speed) async {
    final precise = ffiModel.isPeerWindows;
    final step = _scrollAccumulator.add(
      delta,
      axis: gestureSettings.scrollAxis,
      sensitivity: _adaptiveSensitivity(speed),
      invert: gestureSettings.scrollInverted,
      unitsPerNotch: precise ? 120 : 1,
    );
    if (step == null) return;
    if (precise) {
      await inputModel.scrollTrackpadDelta(step.y, x: step.x);
    } else {
      await inputModel.scroll(step.y, x: step.x);
    }
  }

  Future<void> onScrollDragStart(DragStartDetails d) async {
    _stopScrollFling();
    _lastScrollStamp = null;
    _smoothedScrollSpeed = 0;
    _scrollAccumulator.reset();
    _scale = 1;
    _lastTapDownDetails = null;
    if (!_touchModePanStarted) return;
    _touchModePanStarted = false;
    if (!inputModel.relativeMouseMode.value) {
      await inputModel.sendMouse('up', MouseButtons.left);
    }
  }

  Future<void> onScrollDragUpdate(DragUpdateDetails d) async {
    if (ffi.ffiModel.isPeerAndroid) return;
    final speed = _trackScrollSpeed(d.delta, d.sourceTimeStamp);
    await _sendScroll(d.delta, speed);
  }

  void onScrollDragEnd(DragEndDetails d) {
    _scrollAccumulator.reset();
    _startScrollFling(d.velocity.pixelsPerSecond);
  }

  double _trackScrollSpeed(Offset delta, Duration? stamp) {
    if (stamp == null) return _smoothedScrollSpeed;
    final last = _lastScrollStamp;
    _lastScrollStamp = stamp;
    if (last == null) return _smoothedScrollSpeed;
    final seconds = (stamp - last).inMicroseconds / 1000000;
    if (seconds <= 0 || seconds > 0.2) return _smoothedScrollSpeed;
    final speed = delta.distance / seconds;
    _smoothedScrollSpeed = _smoothedScrollSpeed == 0
        ? speed
        : _smoothedScrollSpeed * 0.65 + speed * 0.35;
    return _smoothedScrollSpeed;
  }

  double _adaptiveSensitivity(double speed) {
    final base = gestureSettings.scrollSensitivity;
    if (!gestureSettings.velocityScrollEnabled) return base;
    return (base * (1 + speed / 1500)).clamp(0.5, 3.0).toDouble();
  }

  void _stopScrollFling() {
    _scrollFlingTimer?.cancel();
    _scrollFlingTimer = null;
  }

  void _startScrollFling(Offset initialVelocity) {
    _stopScrollFling();
    if (!gestureSettings.velocityScrollEnabled ||
        ffi.ffiModel.isPeerAndroid ||
        initialVelocity.distance < 180) return;
    var velocity = initialVelocity;
    _scrollFlingTimer =
        Timer.periodic(const Duration(milliseconds: 16), (timer) {
      velocity = velocity * 0.80;
      if (!mounted || velocity.distance < 110) {
        timer.cancel();
        _scrollFlingTimer = null;
        return;
      }
      unawaited(_sendScroll(velocity * 0.016, velocity.distance));
    });
  }

  ScreenGestureRecognizer? _screen;
  MouseButtons? _heldScreen;
  Future<void>? _pendingClick;
  int _epoch = 0;
  final _states = <String, double>{};
  void _abortScreen() {
    _epoch++;
    _pendingClick = null;
    _screen?.abort();
    _stopScrollFling();
    if (_touchModePanStarted) {
      _touchModePanStarted = false;
      unawaited(inputModel.sendMouse('up', MouseButtons.left));
    }
    _releaseScreen();
  }

  void _releaseScreen() {
    final button = _heldScreen;
    _heldScreen = null;
    if (button != null) unawaited(inputModel.sendMouse('up', button));
  }

  void _screenEvent(
      String event, Offset point, Offset delta, int elapsed) async {
    if (event == 'release') {
      _releaseScreen();
      return;
    }
    if (!mounted) return;
    if (event == 'down') {
      lastDeviceKind = PointerDeviceKind.touch;
      _stopScrollFling();
      onTapDown(TapDownDetails(
          kind: lastDeviceKind, localPosition: point, globalPosition: point));
      return;
    }
    final bindings = screenBindings(handleTouch);
    if (event == 'tapDrag' &&
        _heldScreen != null &&
        !bindings.containsKey(event)) return;
    final binding = bindings[event];
    if (event == 'move' || event == 'secondDrag') {
      if (event == 'secondDrag' && binding == 'off') return;
      if (_heldScreen != null || event == 'secondDrag') {
        await ffi.cursorModel
            .updatePan(delta, point, handleTouch && event != 'secondDrag');
      }
      return;
    }
    if (binding == 'off' || event == 'holdDrag' && binding == null) return;
    if (ffi.cursorModel.shouldBlock(point.dx, point.dy) ||
        inputModel.shouldIgnoreTouchTap(point)) return;
    final generation = _epoch;
    final watch = Stopwatch()..start();
    final action = binding ??
        switch (event) {
          'tap' => gestureSettings.tapAction.name,
          'hold' => gestureSettings.longPressAction.name,
          'two' => 'right',
          'tapHold' || 'tapDrag' => 'pressLeft',
          _ => 'off'
        };
    if (action == 'off') return;
    // A deferred tap and the next action can arrive in the same frame.
    // Keep each click together, including its cursor move, without delaying up.
    final previous = _pendingClick;
    final click = const ['left', 'right', 'middle'].contains(action)
        ? Completer<void>()
        : null;
    if (click != null) _pendingClick = click.future;
    try {
      if (previous != null) await previous;
      if (!mounted || generation != _epoch) return;
      if (handleTouch && !await ffi.cursorModel.move(point.dx, point.dy))
        return;
      if (!mounted || generation != _epoch) return;
      if (action is Map) {
        final size = context.size!;
        final key = action['variable'] as String? ?? event;
        try {
          final frame = ControlFrame.evaluate(action, 'tap', _states[key] ?? 0,
              x: (point.dx / size.width).clamp(0, 1),
              y: (point.dy / size.height).clamp(0, 1));
          _states[key] = frame.state;
          for (final i in frame.actions) {
            final step = action['steps'][i];
            if (step['delay'] > 0)
              await Future<void>.delayed(Duration(milliseconds: step['delay']));
            if (!mounted || generation != _epoch) return;
            widget.screenAction?.call(step['command']);
          }
        } on FormatException catch (e) {
          showToast(e.message);
        }
      } else if (action == 'pressLeft' ||
          action == 'pressRight' ||
          action == 'pressMiddle') {
        if (!inputModel.keyboardPerm ||
            inputModel.isViewCamera ||
            _screen?.held != true) return;
        final button = action == 'pressLeft'
            ? MouseButtons.left
            : action == 'pressRight'
                ? MouseButtons.right
                : MouseButtons.wheel;
        if (_heldScreen == button) return;
        _releaseScreen();
        _heldScreen = button;
        await inputModel.sendMouse('down', button);
      } else if (click != null) {
        final button = action == 'left'
            ? MouseButtons.left
            : action == 'right'
                ? MouseButtons.right
                : MouseButtons.wheel;
        if (handleTouch) {
          await inputModel.tapDown(button);
          await inputModel.tapUp(button);
        } else {
          await inputModel.tap(button);
        }
      } else {
        widget.screenAction?.call(action);
      }
      widget.metrics?.input(elapsed, watch.elapsedMicroseconds);
    } finally {
      if (click != null) {
        if (_pendingClick == click.future) _pendingClick = null;
        click.complete();
      }
    }
  }

  makeGestures(BuildContext context) {
    final direct = isMobile && !widget.isCamera && !ffiModel.isPeerMobile;
    return <Type, GestureRecognizerFactory>{
      if (direct)
        ScreenGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<ScreenGestureRecognizer>(
                () => ScreenGestureRecognizer(supportedDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.stylus
                    }), (instance) {
          _screen = instance;
          instance
            ..settings = screenBindings(handleTouch)
            ..emit = _screenEvent;
        }),
      if (!direct) ...{
        // Official
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                () => TapGestureRecognizer(), (instance) {
          instance
            ..onTapDown = onTapDown
            ..onTapUp = onTapUp
            ..onTap = onTap;
        }),
        DoubleTapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<DoubleTapGestureRecognizer>(
                () => DoubleTapGestureRecognizer(), (instance) {
          instance
            ..onDoubleTapDown = onDoubleTapDown
            ..onDoubleTap = onDoubleTap;
        }),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(), (instance) {
          instance
            ..onLongPressDown = onLongPressDown
            ..onLongPressUp = onLongPressUp
            ..onLongPress = onLongPress
            ..onLongPressMoveUpdate = onLongPressMoveUpdate;
        }),
        // Customized
        HoldTapMoveGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<HoldTapMoveGestureRecognizer>(
                () => HoldTapMoveGestureRecognizer(),
                (instance) => instance
                  ..onHoldDragStart = onHoldDragStart
                  ..onHoldDragUpdate = onHoldDragUpdate
                  ..onHoldDragCancel = onHoldDragEnd
                  ..onHoldDragEnd = onHoldDragEnd),
        DoubleFinerTapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                DoubleFinerTapGestureRecognizer>(
            () => DoubleFinerTapGestureRecognizer(), (instance) {
          instance
            ..onDoubleFinerTap = onDoubleFinerTap
            ..onDoubleFinerTapDown = onDoubleFinerTapDown;
        }),
      },
      CustomTouchGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<CustomTouchGestureRecognizer>(
              () => CustomTouchGestureRecognizer(), (instance) {
        final settings = gestureSettings;
        instance.onOneFingerPanStart =
            (DragStartDetails d) => onOneFingerPanStart(context, d);
        instance
          ..onOneFingerPanUpdate = onOneFingerPanUpdate
          ..onOneFingerPanEnd = onOneFingerPanEnd
          ..onOneFingerPanCancel = onOneFingerPanCancel
          ..onTwoFingerScaleStart = onTwoFingerScaleStart
          ..onTwoFingerScaleUpdate =
              ((d) => onTwoFingerScaleUpdate(d, instance))
          ..onTwoFingerScaleEnd = onTwoFingerScaleEnd
          ..scrollFingerCount = settings.scrollFingerCount
          ..twoFingerCanvasEnabled = settings.canvasGesturesEnabled
          ..onScrollDragStart = onScrollDragStart
          ..onScrollDragUpdate = onScrollDragUpdate
          ..onScrollDragEnd = onScrollDragEnd;
      }),
    };
  }
}

class RawPointerMouseRegion extends StatelessWidget {
  final InputModel inputModel;
  final Widget child;
  final MouseCursor? cursor;
  final PointerEnterEventListener? onEnter;
  final PointerExitEventListener? onExit;
  final PointerDownEventListener? onPointerDown;
  final PointerUpEventListener? onPointerUp;

  RawPointerMouseRegion({
    this.onEnter,
    this.onExit,
    this.cursor,
    this.onPointerDown,
    this.onPointerUp,
    required this.inputModel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerHover: inputModel.onPointHoverImage,
      onPointerDown: (evt) {
        onPointerDown?.call(evt);
        inputModel.onPointDownImage(evt);
      },
      onPointerUp: (evt) {
        onPointerUp?.call(evt);
        inputModel.onPointUpImage(evt);
      },
      onPointerMove: inputModel.onPointMoveImage,
      onPointerSignal: inputModel.onPointerSignalImage,
      onPointerPanZoomStart: inputModel.onPointerPanZoomStart,
      onPointerPanZoomUpdate: inputModel.onPointerPanZoomUpdate,
      onPointerPanZoomEnd: inputModel.onPointerPanZoomEnd,
      child: MouseRegion(
        cursor: inputModel.isViewOnly
            ? MouseCursor.defer
            : (cursor ?? MouseCursor.defer),
        onEnter: onEnter,
        onExit: onExit,
        child: child,
      ),
    );
  }
}

class CameraRawPointerMouseRegion extends StatelessWidget {
  final InputModel inputModel;
  final Widget child;
  final PointerEnterEventListener? onEnter;
  final PointerExitEventListener? onExit;
  final PointerDownEventListener? onPointerDown;
  final PointerUpEventListener? onPointerUp;

  CameraRawPointerMouseRegion({
    this.onEnter,
    this.onExit,
    this.onPointerDown,
    this.onPointerUp,
    required this.inputModel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerHover: (evt) {
        final offset = evt.position;
        double x = offset.dx;
        double y = max(0.0, offset.dy);
        inputModel.handlePointerDevicePos(
            kPointerEventKindMouse, x, y, true, kMouseEventTypeDefault);
      },
      onPointerDown: (evt) {
        onPointerDown?.call(evt);
      },
      onPointerUp: (evt) {
        onPointerUp?.call(evt);
      },
      child: MouseRegion(
        cursor: MouseCursor.defer,
        onEnter: onEnter,
        onExit: onExit,
        child: child,
      ),
    );
  }
}

// Route a canvas pointer that starts during a button hold exclusively to movement.
class _PadDragSurface extends StatelessWidget {
  const _PadDragSurface(
      {required this.input, required this.ffi, required this.child});
  final InputModel input;
  final FFI ffi;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Stack(fit: StackFit.passthrough, children: [
        child,
        Positioned.fill(
            child: _HoldHitTest(
                input: input,
                child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerMove: (e) {
                      if (input.relativeMouseMode.value) {
                        input.sendMobileRelativeMouseMove(
                            e.delta.dx, e.delta.dy);
                      } else {
                        ffi.cursorModel
                            .updatePan(e.delta, e.localPosition, false);
                      }
                    })))
      ]);
}

class _HoldHitTest extends SingleChildRenderObjectWidget {
  const _HoldHitTest({required this.input, required super.child});
  final InputModel input;
  @override
  _HoldRenderBox createRenderObject(BuildContext context) =>
      _HoldRenderBox(input);
  @override
  void updateRenderObject(BuildContext context, _HoldRenderBox box) {
    box.input = input;
  }
}

class _HoldRenderBox extends RenderProxyBox {
  _HoldRenderBox(this.input);
  InputModel input;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      padMouseHeld[input] == true && super.hitTest(result, position: position);
}

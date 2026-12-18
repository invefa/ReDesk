import 'dart:ui';

import 'package:flutter/foundation.dart';

const _kOptionGestureScrollFingers = 'gesture-scroll-fingers';
const _kOptionGestureScrollAxis = 'gesture-scroll-axis';
const _kOptionGestureScrollInvert = 'gesture-scroll-invert';
const _kOptionGestureScrollSensitivity = 'gesture-scroll-sensitivity';
const _kOptionGestureCanvasEnabled = 'gesture-canvas-enabled';
const _kOptionGestureTapAction = 'gesture-tap-action';
const _kOptionGestureLongPressAction = 'gesture-long-press-action';
const _kOptionGestureScrollDistance = 'gesture-scroll-start-distance';
const _kOptionGestureScrollTolerance = 'gesture-scroll-tolerance';
const _kOptionGestureVelocityScroll = 'gesture-velocity-scroll';

const kGestureScrollFingerChoices = <int>[0, 2, 3, 4];
const kGestureScrollSpeedChoices = <double>[
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  2.0,
  3.0,
];
const kGestureScrollDistanceChoices = <double>[2.0, 4.0, 6.0, 12.0, 18.0, 24.0];
const kGestureScrollToleranceChoices = <double>[0.10, 0.15, 0.20, 0.25, 0.30];

enum ScrollAxis { vertical, horizontal, both }

enum GestureTapAction { left, right, middle }

enum GestureLongPressAction { right, middle, off }

typedef GestureOptionReader = String Function(String key);
typedef GestureOptionWriter = Future<void> Function(String key, String value);

class ScrollStep {
  final int x;
  final int y;

  const ScrollStep({required this.x, required this.y});
}

class TouchGestureSettings extends ChangeNotifier {
  TouchGestureSettings(
      {GestureOptionReader? reader, GestureOptionWriter? writer})
      : _reader = reader,
        _writer = writer;

  static final TouchGestureSettings instance = TouchGestureSettings();

  GestureOptionReader? _reader;
  GestureOptionWriter? _writer;

  int _scrollFingers = 2;
  ScrollAxis _scrollAxis = ScrollAxis.vertical;
  bool _scrollInverted = false;
  double _scrollSensitivity = 1.0;
  bool _canvasEnabled = true;
  GestureTapAction _tapAction = GestureTapAction.left;
  GestureLongPressAction _longPressAction = GestureLongPressAction.right;
  double _scrollStartDistance = 2.0;
  double _scrollTolerance = 0.20;
  bool _velocityScrollEnabled = true;

  int get scrollFingerCount => _scrollFingers;
  ScrollAxis get scrollAxis => _scrollAxis;
  bool get scrollInverted => _scrollInverted;
  double get scrollSensitivity => _scrollSensitivity;
  bool get canvasGesturesEnabled => _canvasEnabled;
  bool get canUseTwoFingerCanvas => _canvasEnabled;
  GestureTapAction get tapAction => _tapAction;
  GestureLongPressAction get longPressAction => _longPressAction;
  double get scrollStartDistance => _scrollStartDistance;
  double get scrollTolerance => _scrollTolerance;
  bool get velocityScrollEnabled => _velocityScrollEnabled;

  void configureStorage({
    required GestureOptionReader reader,
    required GestureOptionWriter writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  static T _enumFromName<T extends Enum>(
      List<T> values, String name, T fallback) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }

  static double _validSensitivity(double value) {
    if (!value.isFinite) return 1.0;
    return value.clamp(0.5, 3.0).toDouble();
  }

  void load() {
    String read(String key) => _reader?.call(key) ?? '';

    final fingers = int.tryParse(read(_kOptionGestureScrollFingers));
    _scrollFingers =
        kGestureScrollFingerChoices.contains(fingers) ? fingers! : 2;
    _scrollAxis = _enumFromName(
      ScrollAxis.values,
      read(_kOptionGestureScrollAxis),
      ScrollAxis.vertical,
    );
    _scrollInverted = read(_kOptionGestureScrollInvert) == 'Y';
    final sensitivity =
        double.tryParse(read(_kOptionGestureScrollSensitivity)) ?? 1.0;
    _scrollSensitivity = _validSensitivity(sensitivity);
    _canvasEnabled = read(_kOptionGestureCanvasEnabled) != 'N';
    _tapAction = _enumFromName(
      GestureTapAction.values,
      read(_kOptionGestureTapAction),
      GestureTapAction.left,
    );
    _longPressAction = _enumFromName(
      GestureLongPressAction.values,
      read(_kOptionGestureLongPressAction),
      GestureLongPressAction.right,
    );
    final distance = double.tryParse(read(_kOptionGestureScrollDistance));
    _scrollStartDistance =
        kGestureScrollDistanceChoices.contains(distance) ? distance! : 2.0;
    final tolerance = double.tryParse(read(_kOptionGestureScrollTolerance));
    _scrollTolerance =
        tolerance != null && tolerance >= 0.05 && tolerance <= 0.40
            ? tolerance
            : 0.20;
    _velocityScrollEnabled = read(_kOptionGestureVelocityScroll) != 'N';
    notifyListeners();
  }

  Future<void> _apply(String key, String value, VoidCallback update) async {
    await _writer?.call(key, value);
    update();
    notifyListeners();
  }

  Future<void> setScrollFingers(int value) async {
    if (!kGestureScrollFingerChoices.contains(value)) return;
    await _apply(
      _kOptionGestureScrollFingers,
      '$value',
      () => _scrollFingers = value,
    );
  }

  Future<void> setScrollAxis(ScrollAxis value) => _apply(
        _kOptionGestureScrollAxis,
        value.name,
        () => _scrollAxis = value,
      );

  Future<void> setScrollInverted(bool value) => _apply(
        _kOptionGestureScrollInvert,
        value ? 'Y' : 'N',
        () => _scrollInverted = value,
      );

  Future<void> setScrollSensitivity(double value) => _apply(
        _kOptionGestureScrollSensitivity,
        _validSensitivity(value).toString(),
        () => _scrollSensitivity = _validSensitivity(value),
      );

  Future<void> setCanvasGesturesEnabled(bool value) => _apply(
        _kOptionGestureCanvasEnabled,
        value ? 'Y' : 'N',
        () => _canvasEnabled = value,
      );

  Future<void> setTapAction(GestureTapAction value) => _apply(
        _kOptionGestureTapAction,
        value.name,
        () => _tapAction = value,
      );

  Future<void> setLongPressAction(GestureLongPressAction value) => _apply(
        _kOptionGestureLongPressAction,
        value.name,
        () => _longPressAction = value,
      );

  Future<void> setScrollStartDistance(double value) {
    if (!kGestureScrollDistanceChoices.contains(value)) return Future.value();
    return _apply(_kOptionGestureScrollDistance, value.toString(),
        () => _scrollStartDistance = value);
  }

  Future<void> setScrollTolerance(double value) {
    if (value < 0.05 || value > 0.40) return Future.value();
    return _apply(_kOptionGestureScrollTolerance, value.toString(),
        () => _scrollTolerance = value);
  }

  Future<void> setVelocityScrollEnabled(bool value) => _apply(
        _kOptionGestureVelocityScroll,
        value ? 'Y' : 'N',
        () => _velocityScrollEnabled = value,
      );

  Future<void> restoreDefaults() async {
    await setScrollFingers(2);
    await setScrollAxis(ScrollAxis.vertical);
    await setScrollInverted(false);
    await setScrollSensitivity(1.0);
    await setCanvasGesturesEnabled(true);
    await setTapAction(GestureTapAction.left);
    await setLongPressAction(GestureLongPressAction.right);
    await setScrollStartDistance(2.0);
    await setScrollTolerance(0.20);
    await setVelocityScrollEnabled(true);
  }
}

class ScrollGestureAccumulator {
  static const _axisLockDistance = 12.0;
  // One wheel notch per 24 logical pixels keeps a moderate drag aligned with the pointer.
  static const _baseStepDistance = 24.0;

  Offset _pending = Offset.zero;
  ScrollAxis? _lockedAxis;
  double _vertical = 0;
  double _horizontal = 0;

  void reset() {
    _pending = Offset.zero;
    _lockedAxis = null;
    _vertical = 0;
    _horizontal = 0;
  }

  ScrollStep? add(
    Offset delta, {
    required ScrollAxis axis,
    required double sensitivity,
    required bool invert,
    int unitsPerNotch = 1,
  }) {
    final factor =
        sensitivity.isFinite ? sensitivity.clamp(0.5, 3.0).toDouble() : 1.0;
    final threshold = _baseStepDistance / unitsPerNotch;
    var movement = delta;
    var selectedAxis = axis;

    if (axis == ScrollAxis.both) {
      if (_lockedAxis == null) {
        _pending += delta;
        if (_pending.distance < _axisLockDistance) return null;
        _lockedAxis = _pending.dx.abs() > _pending.dy.abs()
            ? ScrollAxis.horizontal
            : ScrollAxis.vertical;
        movement = _pending;
        _pending = Offset.zero;
      }
      selectedAxis = _lockedAxis!;
    }

    if (selectedAxis == ScrollAxis.vertical) {
      return _verticalStep(movement.dy * factor, threshold, invert);
    }
    return _horizontalStep(movement.dx * factor, threshold, invert);
  }

  ScrollStep? _verticalStep(double delta, double threshold, bool invert) {
    _vertical += delta;
    if (_vertical.abs() < threshold) return null;
    final direction = _vertical.isNegative ? -1 : 1;
    final count = (_vertical.abs() / threshold).floor();
    _vertical -= direction * threshold * count;
    return ScrollStep(x: 0, y: (invert ? -direction : direction) * count);
  }

  ScrollStep? _horizontalStep(double delta, double threshold, bool invert) {
    _horizontal += delta;
    if (_horizontal.abs() < threshold) return null;
    final direction = _horizontal.isNegative ? -1 : 1;
    final count = (_horizontal.abs() / threshold).floor();
    _horizontal -= direction * threshold * count;
    return ScrollStep(x: (invert ? direction : -direction) * count, y: 0);
  }
}

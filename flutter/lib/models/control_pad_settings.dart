import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

const _kPadEnabled = 'pad-enabled';
const _kPadLeft = 'pad-show-left';
const _kPadRight = 'pad-show-right';
const _kPadMiddle = 'pad-show-middle';
const _kPadScroll = 'pad-show-scroll';
const _kPadDrag = 'pad-show-drag';
const _kPadX = 'pad-x-fraction';
const _kPadY = 'pad-y-fraction';

Offset snapControlPad({
  required Offset position,
  required Size padSize,
  required Size viewport,
}) {
  const margin = 10.0;
  final maxX =
      (viewport.width - padSize.width - margin).clamp(margin, double.infinity);
  final maxY = (viewport.height - padSize.height - margin)
      .clamp(margin, double.infinity);
  final snappedX =
      position.dx + padSize.width / 2 < viewport.width / 2 ? margin : maxX;
  return Offset(snappedX, position.dy.clamp(margin, maxY));
}

class ControlPadSettings extends ChangeNotifier {
  static final ControlPadSettings instance = ControlPadSettings();

  String Function(String key)? _reader;
  Future<void> Function(String key, String value)? _writer;

  bool _enabled = false;
  bool _showLeft = true;
  bool _showRight = true;
  bool _showMiddle = true;
  bool _showScroll = true;
  bool _showDrag = true;
  double _xFraction = 1;
  double _yFraction = 0.52;

  bool get enabled => _enabled;
  bool get showLeft => _showLeft;
  bool get showRight => _showRight;
  bool get showMiddle => _showMiddle;
  bool get showScroll => _showScroll;
  bool get showDrag => _showDrag;
  double get xFraction => _xFraction;
  double get yFraction => _yFraction;

  void configureStorage({
    required String Function(String key) reader,
    required Future<void> Function(String key, String value) writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  void load() {
    String read(String key) => _reader?.call(key) ?? '';
    _enabled = read(_kPadEnabled) == 'Y';
    _showLeft = read(_kPadLeft) != 'N';
    _showRight = read(_kPadRight) != 'N';
    _showMiddle = read(_kPadMiddle) != 'N';
    _showScroll = read(_kPadScroll) != 'N';
    _showDrag = read(_kPadDrag) != 'N';
    _xFraction = (double.tryParse(read(_kPadX)) ?? 1).clamp(0, 1);
    _yFraction = (double.tryParse(read(_kPadY)) ?? 0.52).clamp(0, 1);
  }

  Future<void> _apply(String key, String value, VoidCallback update) async {
    await _writer?.call(key, value);
    update();
    notifyListeners();
  }

  Future<void> setEnabled(bool value) =>
      _apply(_kPadEnabled, value ? 'Y' : 'N', () => _enabled = value);
  Future<void> setShowLeft(bool value) =>
      _apply(_kPadLeft, value ? 'Y' : 'N', () => _showLeft = value);
  Future<void> setShowRight(bool value) =>
      _apply(_kPadRight, value ? 'Y' : 'N', () => _showRight = value);
  Future<void> setShowMiddle(bool value) =>
      _apply(_kPadMiddle, value ? 'Y' : 'N', () => _showMiddle = value);
  Future<void> setShowScroll(bool value) =>
      _apply(_kPadScroll, value ? 'Y' : 'N', () => _showScroll = value);
  Future<void> setShowDrag(bool value) =>
      _apply(_kPadDrag, value ? 'Y' : 'N', () => _showDrag = value);

  Future<void> setPosition(double xFraction, double yFraction) async {
    final x = xFraction.clamp(0.0, 1.0).toDouble();
    final y = yFraction.clamp(0.0, 1.0).toDouble();
    await _writer?.call(_kPadX, x.toStringAsFixed(4));
    await _writer?.call(_kPadY, y.toStringAsFixed(4));
    _xFraction = x;
    _yFraction = y;
    notifyListeners();
  }

  Future<void> restoreDefaults() async {
    await setEnabled(false);
    await setShowLeft(true);
    await setShowRight(true);
    await setShowMiddle(true);
    await setShowScroll(true);
    await setShowDrag(true);
    await setPosition(1, 0.52);
  }
}

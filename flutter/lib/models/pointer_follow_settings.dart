import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

const kPointerFollowOption = 'pointer-follow-dead-zone';
const int kDefaultPointerFollowPercent = 10;
const int kMaxPointerFollowPercent = 40;

Offset clampCanvasToFollowZone({
  required Offset canvasOffset,
  required Offset cursorViewportPosition,
  required Size viewport,
  required double fraction,
  bool constrainX = true,
  bool constrainY = true,
}) {
  if (fraction <= 0) return canvasOffset;
  final left = viewport.width * fraction;
  final right = viewport.width * (1 - fraction);
  final top = viewport.height * fraction;
  final bottom = viewport.height * (1 - fraction);
  final targetX = constrainX
      ? cursorViewportPosition.dx.clamp(left, right)
      : cursorViewportPosition.dx;
  final targetY = constrainY
      ? cursorViewportPosition.dy.clamp(top, bottom)
      : cursorViewportPosition.dy;
  return canvasOffset +
      Offset(
        targetX - cursorViewportPosition.dx,
        targetY - cursorViewportPosition.dy,
      );
}

class PointerFollowSettings extends ChangeNotifier {
  static final PointerFollowSettings instance = PointerFollowSettings();

  String Function(String key)? _reader;
  Future<void> Function(String key, String value)? _writer;
  int _rangePercent = kDefaultPointerFollowPercent;

  int get rangePercent => _rangePercent;
  double get deadZoneFraction => _rangePercent / 100;

  void configureStorage({
    required String Function(String key) reader,
    required Future<void> Function(String key, String value) writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  void load() {
    final stored = int.tryParse(_reader?.call(kPointerFollowOption) ?? '');
    _rangePercent =
        stored != null && stored >= 0 && stored <= kMaxPointerFollowPercent
            ? stored
            : kDefaultPointerFollowPercent;
  }

  Future<void> setRangePercent(int value) async {
    if (value < 0 || value > kMaxPointerFollowPercent || value == _rangePercent)
      return;
    await _writer?.call(kPointerFollowOption, value.toString());
    _rangePercent = value;
    notifyListeners();
  }

  Future<void> restoreDefaults() =>
      setRangePercent(kDefaultPointerFollowPercent);
}

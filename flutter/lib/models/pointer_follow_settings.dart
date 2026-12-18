import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

const kPointerFollowOption = 'pointer-follow-inset-dp';
const int kDefaultPointerFollowInset = 60;
const int kMaxPointerFollowInset = 120;
const double kPointerEdgeMargin = 8;

Offset clampCanvasToInsetZone({
  required Offset canvasOffset,
  required Offset cursorViewportPosition,
  required Size viewport,
  required double inset,
  bool constrainX = true,
  bool constrainY = true,
}) {
  if (inset <= 0) return canvasOffset;
  final horizontal = inset.clamp(0, viewport.width / 2).toDouble();
  final vertical = inset.clamp(0, viewport.height / 2).toDouble();
  final left = horizontal;
  final right = viewport.width - horizontal;
  final top = vertical;
  final bottom = viewport.height - vertical;
  final targetX = constrainX
      ? cursorViewportPosition.dx.clamp(left, right)
      : cursorViewportPosition.dx;
  final targetY = constrainY
      ? cursorViewportPosition.dy.clamp(top, bottom)
      : cursorViewportPosition.dy;
  return canvasOffset +
      Offset(targetX - cursorViewportPosition.dx,
          targetY - cursorViewportPosition.dy);
}

Offset clampCanvasToDirectionalZone({
  required Offset canvasOffset,
  required Offset cursorViewportPosition,
  required Size viewport,
  required double left,
  required double top,
  required double right,
  required double bottom,
  bool constrainX = true,
  bool constrainY = true,
}) {
  final minX = left.clamp(0, viewport.width).toDouble();
  final maxX = (viewport.width - right).clamp(minX, viewport.width).toDouble();
  final minY = top.clamp(0, viewport.height).toDouble();
  final maxY =
      (viewport.height - bottom).clamp(minY, viewport.height).toDouble();
  final targetX = constrainX
      ? cursorViewportPosition.dx.clamp(minX, maxX)
      : cursorViewportPosition.dx;
  final targetY = constrainY
      ? cursorViewportPosition.dy.clamp(minY, maxY)
      : cursorViewportPosition.dy;
  return canvasOffset +
      Offset(targetX - cursorViewportPosition.dx,
          targetY - cursorViewportPosition.dy);
}

class PointerFollowSettings extends ChangeNotifier {
  static final PointerFollowSettings instance = PointerFollowSettings();

  String Function(String key)? _reader;
  Future<void> Function(String key, String value)? _writer;
  int _insetDp = kDefaultPointerFollowInset;

  int get insetDp => _insetDp;
  double get effectiveInset =>
      _insetDp == 0 ? 0 : _insetDp + kPointerEdgeMargin;

  void configureStorage({
    required String Function(String key) reader,
    required Future<void> Function(String key, String value) writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  void load() {
    final stored = int.tryParse(_reader?.call(kPointerFollowOption) ?? '');
    _insetDp = stored != null && stored >= 0 && stored <= kMaxPointerFollowInset
        ? stored
        : kDefaultPointerFollowInset;
  }

  Future<void> setInsetDp(int value) async {
    if (value < 0 || value > kMaxPointerFollowInset || value == _insetDp)
      return;
    await _writer?.call(kPointerFollowOption, value.toString());
    _insetDp = value;
    notifyListeners();
  }

  Future<void> restoreDefaults() => setInsetDp(kDefaultPointerFollowInset);
}

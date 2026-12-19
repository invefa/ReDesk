import 'package:flutter/painting.dart' show EdgeInsets;
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

const kPointerFollowOption = 'pointer-follow-inset-dp';
const int kDefaultPointerFollowInset = 60;
const int kMaxPointerFollowInset = 120;
const double kPointerEdgeMargin = 8;
const double kFloatingToolbarHeight = 58;

double canvasFitScale(Size viewport, Size content) {
  if (viewport.isEmpty || content.isEmpty) return 1;
  return math.min(
    viewport.width / content.width,
    viewport.height / content.height,
  );
}

double _clampCanvasAxis(double viewport, double content, double offset) {
  if (content <= viewport) return (viewport - content) / 2;
  return offset.clamp(viewport - content, 0.0);
}

Offset clampCanvasOffsetToViewport({
  required Size viewport,
  required Size scaledContent,
  required Offset offset,
  bool free = false,
  double? travel,
}) {
  if (free && !viewport.isEmpty && !scaledContent.isEmpty) {
    if (travel != null) {
      double limit(double v, double content, double p) {
        final gap = v - content;
        final extra = math.min(travel, math.min(content, v) / 2);
        return p.clamp(math.min(0.0, gap) - extra, math.max(0.0, gap) + extra);
      }

      return Offset(limit(viewport.width, scaledContent.width, offset.dx),
          limit(viewport.height, scaledContent.height, offset.dy));
    }
    return Offset(
        offset.dx.clamp(
            viewport.width / 2 - scaledContent.width, viewport.width / 2),
        offset.dy.clamp(
            viewport.height / 2 - scaledContent.height, viewport.height / 2));
  }
  if (viewport.isEmpty || scaledContent.isEmpty) return offset;
  return Offset(
    _clampCanvasAxis(viewport.width, scaledContent.width, offset.dx),
    _clampCanvasAxis(viewport.height, scaledContent.height, offset.dy),
  );
}

// The parent already subtracts docked panels. An IME may also have resized
// the scaffold, so intersect the two limits instead of adding both insets.
Size mobileChatSpace(Size paddedBounds, double screenHeight, double imeHeight,
    EdgeInsets safeArea, EdgeInsets panel) {
  final visibleHeight =
      screenHeight - imeHeight - safeArea.vertical - panel.vertical;
  return Size(
      paddedBounds.width, visibleHeight.clamp(0.0, paddedBounds.height));
}

// Candidate edges also cover diagonal gaps between separate groups.
Offset? nearestOverlayPosition(
    Offset target, Size size, Rect area, Iterable<Rect> occupied) {
  if (size.width > area.width || size.height > area.height) return null;
  final xs = {target.dx, area.left};
  final ys = {target.dy, area.top};
  for (final rect in occupied) {
    xs.addAll([rect.left - size.width, rect.right]);
    ys.addAll([rect.top - size.height, rect.bottom]);
  }
  Offset? best;
  var distance = double.infinity;
  for (final x in xs) {
    for (final y in ys) {
      final point = Offset(x.clamp(area.left, area.right - size.width),
          y.clamp(area.top, area.bottom - size.height));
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

class SessionOverlayState {
  static final SessionOverlayState instance = SessionOverlayState();
  final keyboardPanel = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
  Rect? toolbarRect;
  Rect? chatRect;
  Size screenSize = Size.zero;

  bool updateToolbar(Rect? rect, Size screen) {
    if (toolbarRect == rect && screenSize == screen) return false;
    toolbarRect = rect;
    screenSize = screen;
    return true;
  }

  int get dockEdge {
    final rect = toolbarRect;
    if (rect == null || screenSize.isEmpty) return -1;
    final gaps = [
      rect.left,
      screenSize.width - rect.right,
      rect.top,
      screenSize.height - rect.bottom,
    ];
    var edge = 0;
    for (var i = 1; i < gaps.length; i++) {
      if (gaps[i] < gaps[edge]) edge = i;
    }
    return edge;
  }

  double get dockThickness {
    final rect = toolbarRect;
    if (rect == null) return 0;
    return dockEdge <= 1 ? rect.width : rect.height;
  }
}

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

({double left, double top, double right, double bottom}) pointerViewportInsets({
  required Size viewport,
  required int customInsetDp,
  required bool floatingToolbar,
  required int dockEdge,
  required double dockThickness,
  double? keyboardMargin,
}) {
  const margin = kPointerEdgeMargin;
  if (keyboardMargin != null) {
    final edge = math.min(keyboardMargin, viewport.height / 5);
    return (left: margin, right: margin, top: edge, bottom: edge);
  }
  if (floatingToolbar && dockEdge >= 0) {
    final reserve = dockThickness + margin;
    return (
      left: dockEdge == 0 ? reserve : margin,
      right: dockEdge == 1 ? reserve : margin,
      top: dockEdge == 2 ? reserve : margin,
      bottom: dockEdge == 3 ? reserve : margin,
    );
  }
  return (
    left: margin,
    right: margin,
    top: margin,
    bottom: customInsetDp == 0 ? margin : customInsetDp + margin,
  );
}

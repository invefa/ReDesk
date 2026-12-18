import 'dart:ui';

import 'package:flutter_hbb/models/pointer_follow_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keyboard uses symmetric measured margins and bounded free travel', () {
    for (final height in [80.0, 240.0, 600.0]) {
      final size = Size(400, height);
      final insets = pointerViewportInsets(
          viewport: size,
          customInsetDp: 60,
          floatingToolbar: false,
          dockEdge: -1,
          dockThickness: 0,
          keyboardMargin: 24);
      expect(insets.top, insets.bottom);
      expect(insets.top, height == 80 ? 16 : 24);
      for (final sign in [-1, 1]) {
        final p = clampCanvasOffsetToViewport(
            viewport: size,
            scaledContent: size,
            offset: Offset(0, sign * 900.0),
            free: true,
            travel: insets.top);
        expect(p.dy, sign * insets.top);
      }
    }
  });
  test('free movement allows positive offsets and keeps content reachable', () {
    for (final height in [120.0, 600.0]) {
      Offset clamp(double y) => clampCanvasOffsetToViewport(
          viewport: const Size(400, 200),
          scaledContent: Size(400, height),
          offset: Offset(0, y),
          free: true);
      expect(clamp(65).dy, 65);
      expect(clamp(500).dy, 100);
      expect(clamp(-900).dy, 100 - height);
    }
  });
  test('fit scale keeps the complete content inside the viewport', () {
    const viewport = Size(1280, 2640);
    const content = Size(1280, 800);
    final fit = canvasFitScale(viewport, content);
    expect(fit, 1);
    expect(content.width * fit, lessThanOrEqualTo(viewport.width));
    expect(content.height * fit, lessThanOrEqualTo(viewport.height));
    expect(
      canvasFitScale(const Size(400, 800), const Size(800, 400)),
      0.5,
    );
  });

  test('smaller axis stays centered and cannot be dragged out', () {
    final offset = clampCanvasOffsetToViewport(
      viewport: const Size(400, 800),
      scaledContent: const Size(400, 200),
      offset: const Offset(-900, 2000),
    );
    expect(offset, const Offset(0, 300));
  });

  test('oversized content never exposes space beyond either edge', () {
    const viewport = Size(400, 800);
    const scaled = Size(800, 400);
    for (final candidate in const [
      Offset(-9999, -9999),
      Offset(-120, 75),
      Offset(9999, 9999),
    ]) {
      final clamped = clampCanvasOffsetToViewport(
        viewport: viewport,
        scaledContent: scaled,
        offset: candidate,
      );
      expect(clamped.dx, inInclusiveRange(-400, 0));
      expect(clamped.dy, 200);
      expect(clamped.dx + scaled.width, greaterThanOrEqualTo(viewport.width));
      expect(clamped.dy, greaterThanOrEqualTo(0));
      expect(clamped.dy + scaled.height, lessThanOrEqualTo(viewport.height));
    }
  });
}

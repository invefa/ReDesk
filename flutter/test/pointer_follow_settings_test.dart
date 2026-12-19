import 'package:flutter/painting.dart' show EdgeInsets;
import 'dart:ui';

import 'package:flutter_hbb/models/pointer_follow_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('monitor clears multiple groups and returns to its preferred corner',
      () {
    const target = Offset(188, 8);
    const size = Size(164, 110);
    const area = Rect.fromLTWH(8, 8, 344, 260);
    const controls = [
      Rect.fromLTWH(180, 8, 172, 48),
      Rect.fromLTWH(300, 60, 52, 160)
    ];
    expect(nearestOverlayPosition(target, size, area, controls),
        const Offset(136, 56));
    expect(nearestOverlayPosition(target, size, area, []), target);
    expect(nearestOverlayPosition(target, size, area, [area]), isNull);
  });

  test('chat respects docked panels with and without scaffold IME resizing',
      () {
    const safe = EdgeInsets.only(top: 24, bottom: 16);
    const dock = EdgeInsets.only(bottom: 48);
    for (final height in [712.0, 432.0]) {
      expect(mobileChatSpace(Size(360, height), 800, 280, safe, dock),
          const Size(360, 432));
    }
    expect(mobileChatSpace(const Size(360, 712), 800, 0, safe, dock),
        const Size(360, 712));
    expect(mobileChatSpace(const Size(360, 760), 800, 0, safe, EdgeInsets.zero),
        const Size(360, 760));
    expect(
        mobileChatSpace(const Size(696, 320), 360, 180, safe,
            const EdgeInsets.only(left: 64)),
        const Size(696, 140));
    expect(
        mobileChatSpace(const Size(696, 280), 360, 300, safe,
                const EdgeInsets.only(top: 40))
            .height,
        0);
  });

  test('edge inset defaults to sixty dp plus the pointer margin and restores',
      () async {
    final store = _Store();
    final settings = PointerFollowSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(settings.insetDp, 60);
    expect(settings.effectiveInset, 68);
    await settings.setInsetDp(45);
    expect(store.values[kPointerFollowOption], '45');
    await settings.restoreDefaults();
    expect(settings.insetDp, 60);
    await settings.setInsetDp(0);
    expect(settings.effectiveInset, 0);
  });

  test('invalid saved inset falls back to the default', () {
    final store = _Store()..values[kPointerFollowOption] = '999';
    final settings = PointerFollowSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(settings.insetDp, kDefaultPointerFollowInset);
  });

  test('canvas pans only enough to bring the pointer inside the dp inset', () {
    const viewport = Size(1000, 600);
    const canvas = Offset(100, 80);
    final left = clampCanvasToInsetZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(50, 300),
      viewport: viewport,
      inset: 64,
    );
    expect(left, const Offset(114, 80));
    final corner = clampCanvasToInsetZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(950, 550),
      viewport: viewport,
      inset: 64,
    );
    expect(corner, const Offset(86, 66));
    final inside = clampCanvasToInsetZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(500, 300),
      viewport: viewport,
      inset: 64,
    );
    expect(inside, canvas);
    final disabled = clampCanvasToInsetZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(50, 300),
      viewport: viewport,
      inset: 0,
    );
    expect(disabled, canvas);
  });

  test('directional inset leaves unblocked sides near the edge', () {
    final result = clampCanvasToDirectionalZone(
      canvasOffset: const Offset(10, 20),
      cursorViewportPosition: const Offset(2, 570),
      viewport: const Size(400, 600),
      left: 8,
      top: 8,
      right: 8,
      bottom: 68,
    );
    expect(result, const Offset(16, -18));
  });

  test('floating toolbar reserves only the edge where the toolbar sits', () {
    final state = SessionOverlayState()
      ..updateToolbar(
          const Rect.fromLTWH(120, 742, 160, 58), const Size(400, 800));
    expect(state.dockEdge, 3);
    final bottom = pointerViewportInsets(
      viewport: const Size(400, 800),
      customInsetDp: 60,
      floatingToolbar: true,
      dockEdge: state.dockEdge,
      dockThickness: state.dockThickness,
    );
    expect(bottom, (left: 8, right: 8, top: 8, bottom: 66));

    state.updateToolbar(
        const Rect.fromLTWH(10, 200, 120, 58), const Size(400, 800));
    expect(state.dockEdge, 0);
    final left = pointerViewportInsets(
      viewport: const Size(400, 800),
      customInsetDp: 60,
      floatingToolbar: true,
      dockEdge: state.dockEdge,
      dockThickness: state.dockThickness,
    );
    expect(left, (left: 128, right: 8, top: 8, bottom: 8));
  });
}

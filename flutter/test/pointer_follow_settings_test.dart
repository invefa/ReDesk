import 'dart:ui';

import 'package:flutter_hbb/models/pointer_follow_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('follow range defaults to twenty percent and restores cleanly',
      () async {
    final store = _Store();
    final settings = PointerFollowSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(settings.rangePercent, 20);
    expect(settings.deadZoneFraction, closeTo(0.2, 0.0001));
    await settings.setRangePercent(40);
    expect(store.values[kPointerFollowOption], '40');
    await settings.restoreDefaults();
    expect(settings.rangePercent, 20);
    await settings.setRangePercent(0);
    expect(settings.deadZoneFraction, 0);
  });

  test('invalid saved follow range falls back to the default', () {
    final store = _Store()..values[kPointerFollowOption] = '99';
    final settings = PointerFollowSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(settings.rangePercent, kDefaultPointerFollowPercent);
  });

  test('canvas pans only enough to bring the pointer back to the inner range',
      () {
    const viewport = Size(1000, 600);
    const canvas = Offset(100, 80);
    final left = clampCanvasToFollowZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(50, 300),
      viewport: viewport,
      fraction: 0.2,
    );
    expect(left, const Offset(250, 80));
    final corner = clampCanvasToFollowZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(950, 550),
      viewport: viewport,
      fraction: 0.2,
    );
    expect(corner, const Offset(-50, 10));
    final inside = clampCanvasToFollowZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(500, 300),
      viewport: viewport,
      fraction: 0.2,
    );
    expect(inside, canvas);
    final disabled = clampCanvasToFollowZone(
      canvasOffset: canvas,
      cursorViewportPosition: const Offset(50, 300),
      viewport: viewport,
      fraction: 0,
    );
    expect(disabled, canvas);
  });
}

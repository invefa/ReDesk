import 'dart:ui';

import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('control pad defaults are opt-in with all actions visible', () {
    final settings = ControlPadSettings();
    settings.load();
    expect(settings.enabled, isFalse);
    expect(settings.showLeft, isTrue);
    expect(settings.showRight, isTrue);
    expect(settings.showMiddle, isTrue);
    expect(settings.showScroll, isTrue);
    expect(settings.showDrag, isTrue);
    expect(settings.xFraction, 1);
    expect(settings.yFraction, closeTo(0.52, 0.0001));
  });

  test('control pad visibility and snapped position persist', () async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.setEnabled(true);
    await settings.setShowLeft(false);
    await settings.setShowMiddle(false);
    await settings.setPosition(0, 0.35);

    final reloaded = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(reloaded.enabled, isTrue);
    expect(reloaded.showLeft, isFalse);
    expect(reloaded.showRight, isTrue);
    expect(reloaded.showMiddle, isFalse);
    expect(reloaded.showScroll, isTrue);
    expect(reloaded.showDrag, isTrue);
    expect(reloaded.xFraction, 0);
    expect(reloaded.yFraction, closeTo(0.35, 0.0001));

    await reloaded.restoreDefaults();
    expect(reloaded.enabled, isFalse);
    expect(reloaded.showLeft, isTrue);
    expect(reloaded.showMiddle, isTrue);
    expect(reloaded.xFraction, 1);
    expect(reloaded.yFraction, closeTo(0.52, 0.0001));
  });

  test('control pad snaps to the nearest side and stays inside the viewport',
      () {
    const viewport = Size(400, 800);
    const pad = Size(108, 150);
    expect(
        snapControlPad(
                position: const Offset(80, 200),
                padSize: pad,
                viewport: viewport)
            .dx,
        10);
    expect(
        snapControlPad(
                position: const Offset(260, 200),
                padSize: pad,
                viewport: viewport)
            .dx,
        282);
    expect(
        snapControlPad(
                position: const Offset(260, 790),
                padSize: pad,
                viewport: viewport)
            .dy,
        640);
  });
}

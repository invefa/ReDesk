import 'dart:ui';

import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('per-key overrides inherit unrelated defaults independently', () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.updateStyle('0', {'size': 36, 'movable': false});
    await pad.setDefaultOpacity(70);
    await pad.setButtonSize(52);
    pad.load();
    expect(pad.opacityFor(0), 70);
    expect(pad.movable(0), false);
    expect(pad.diameter(0), 36);
    expect(pad.diameter(1), 52);
    await pad.updateStyle('0', null);
    expect(pad.movable(0), true);
    expect(pad.diameter(0), 52);
  });
  test('position undo isolates rotations, restores resets and ends at lock',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.setLocked(false);
    await pad.setButtonPosition(0, .2, .3);
    await pad.setButtonPosition(0, .7, .8, landscape: true);
    await pad.resetPositions(false);
    await pad.undoPosition(false);
    expect(pad.savedPosition(0, false), const Offset(.2, .3));
    await pad.undoPosition(true);
    expect(pad.savedPosition(0, true), isNull);
    expect(pad.canUndo(false), isTrue);
    await pad.setLocked(true);
    expect(pad.canUndo(false), isFalse);
    pad.load();
    expect(pad.savedPosition(0, false), const Offset(.2, .3));
  });
  test('overlay preference persists while canvas movement stays session local',
      () async {
    final data = <String, String>{};
    ControlPadSettings load() => ControlPadSettings()
      ..configureStorage(
          reader: (k) => data[k] ?? '',
          writer: (k, v) async {
            data[k] = v;
          })
      ..load();
    final pad = load();
    expect(pad.overlayBehavior, 'fade');
    expect(pad.fadeOpacity, .25);
    expect(pad.fadeRadius, 24);
    await pad.setOverlayBehavior('normal');
    expect(load().overlayBehavior, 'normal');
    await pad.setOverlayBehavior('avoid');
    expect(load().overlayBehavior, 'avoid');
    expect(pad.keyboardMargin, 12);
    pad.togglePan();
    await pad.setOverlayBehavior('fade');
    await pad.setKeyboardMargin(32);
    final restored = load();
    expect(restored.overlayBehavior, 'fade');
    expect(restored.panMode, isFalse);
    expect(restored.keyboardMargin, 32);
  });
  test('custom actions survive reload and reset by orientation', () async {
    final data = <String, String>{};
    ControlPadSettings load() => ControlPadSettings()
      ..configureStorage(
          reader: (k) => data[k] ?? '',
          writer: (k, v) async {
            data[k] = v;
          })
      ..load();
    final pad = load();
    await pad.editButton(null, 'Ctrl+Shift+Z');
    await pad.setButtonPosition(6, 0.3, 0.5);
    await pad.setButtonPosition(6, 0.8, 0.7, landscape: true);
    await pad.setKeys(['F3', 'Alt+Tab']);
    await pad.setLocked(false);
    final restored = load();
    expect(restored.locked, isFalse);
    expect(restored.commandAt(6), 'Ctrl+Shift+Z');
    expect(restored.keys, ['F3', 'Alt+Tab']);
    await restored.resetPositions(true);
    expect(load().savedPosition(6, true), isNull);
    expect(load().savedPosition(6, false)?.dx, 0.3);
    await restored.editButton(6, null);
    expect(load().custom, isEmpty);
  });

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

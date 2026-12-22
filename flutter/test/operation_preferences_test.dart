import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/models/operation_preferences.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';

void main() {
  test(
      'preview is read-only and restoring a backup touches just the changed keys',
      () async {
    final store = {'pad-button-size': '44', 'keyboard-margin': '12'};
    final prefs = OperationPreferences()
      ..configure((k) => store[k] ?? '', (k, v) async {
        store[k] = v;
      });
    const source =
        '{"redesk":1,"options":{"pad-button-size":"52","keyboard-margin":"12"}}';
    expect(prefs.changes(source), {'pad-button-size': '52'});
    expect(prefs.backup, isEmpty);
    await prefs.restore(source);
    final backup = prefs.backup;
    expect(prefs.changes(backup), {'pad-button-size': '44'});
    await prefs.restore(source);
    expect(prefs.backup, backup);
    store['keyboard-margin'] = '24';
    await prefs.restore(backup);
    expect(store['keyboard-margin'], '24');
    expect(store['pad-button-size'], '44');
    expect(prefs.changes(prefs.backup), {'pad-button-size': '52'});
  });

  test('failed restore rolls back changes and preserves the earlier backup',
      () async {
    final store = {'pad-button-size': '44', 'keyboard-margin': '12'};
    final prefs = OperationPreferences()
      ..configure((k) => store[k] ?? '', (k, v) async {
        if (k == 'keyboard-margin') throw StateError('write failed');
        store[k] = v;
      });
    await prefs.restore('{"redesk":1,"options":{"pad-button-size":"50"}}');
    final previous = Map.of(store);
    await expectLater(
        prefs.restore(
            '{"redesk":1,"options":{"pad-button-size":"52","keyboard-margin":"25"}}'),
        throwsStateError);
    expect(store, previous);
  });

  test('preset libraries are shared across independent devices', () async {
    final store = <String, String>{};
    final prefs = OperationPreferences()
      ..configure((key) => store[key] ?? '', (key, value) async {
        store[key] = value;
      });
    final pad = ControlPadSettings.instance;
    prefs.enter('one');
    await prefs.toggle(true);
    await pad.storePreset('work', ControlLayout.standard());
    await pad.renamePreset('work', 'copy', component: false, copy: true);
    prefs.leave();
    prefs.enter('two');
    expect(pad.layoutPresets, ['work', 'copy']);
    prefs.leave();
  });
  test('invalid coordinates fail before any setting is written', () async {
    final writes = <String>[];
    final prefs = OperationPreferences()
      ..configure((_) => '', (key, value) async {
        writes.add(key);
      });
    await expectLater(
        prefs.restore(
            '{"redesk":1,"options":{"pad-button-size":"52","pad-button-position-1":"0.2,1.5"}}'),
        throwsFormatException);
    expect(writes, isEmpty);
  });
  test('device changes stay isolated and transfer only known settings',
      () async {
    final store = <String, String>{
      'secret': 'private',
      'pad-button-size': '44'
    };
    final prefs = OperationPreferences()
      ..configure((k) => store[k] ?? '', (k, v) async {
        store[k] = v;
      });
    final pad = ControlPadSettings.instance;
    prefs.enter('one');
    await prefs.toggle(true);
    await pad.setButtonSize(52);
    prefs.leave();
    expect(pad.buttonSize, 44);
    prefs.enter('two');
    expect(pad.buttonSize, 44);
    prefs.leave();
    prefs.enter('one');
    expect(pad.buttonSize, 52);
    await prefs.toggle(false);
    expect(pad.buttonSize, 44);
    prefs.leave();
    final backup = prefs.export();
    expect(backup, isNot(contains('private')));
    await pad.setButtonSize(50);
    await prefs.restore(backup);
    expect(pad.buttonSize, 44);
    await expectLater(prefs.restore('{"redesk":1,"options":{"secret":"test"}}'),
        throwsFormatException);
    expect(store['secret'], 'private');
  });
}

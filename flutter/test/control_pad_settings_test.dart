import 'dart:ui';

import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('restoring a deleted preset persists only the selected library',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await pad.storePreset('桌面', ControlLayout.standard());
    final before = pad.presetSnapshot(component: false);
    await pad.storePreset('桌面', null);
    await pad.saveComponent('鼠标', ControlLayout()..addMouse());
    await pad.restorePresets(before, component: false);
    pad.load();
    expect(pad.layoutPresets, ['桌面']);
    expect(pad.componentPresets, ['鼠标']);
  });
  test('nested components clone, export and delete their own descendants', () {
    final layout = ControlLayout(panels: [ControlPanel(0, 'root')]);
    final child = layout.addChild(0, 'grid', 'one');
    final leaf = layout.addChild(child.id, 'stack', 'two');
    leaf.keys.add(ControlKey(layout.nextId, 'Ctrl+C'));
    final clone = layout.duplicatePanel(0);
    expect(layout.componentIds, [0, clone.id]);
    final copy = layout.copy();
    copy.removePanel(0);
    expect(copy.panels, hasLength(3));
    expect(copy.componentIds, [clone.id]);
    final restored = ControlLayout()..appendComponent(copy.component(clone.id));
    expect(restored.childParents, hasLength(2));
    expect(restored.copy().allKeys.last.command, 'Ctrl+C');
    leaf.keys
        .add(ControlKey(layout.nextId, 'toggle:0', style: {'child': true}));
    layout.panel(0)!
      ..visible = false
      ..foldable = false
      ..dock = 'anchor'
      ..dismiss = true;
    expect(layout.copy, throwsFormatException);
  });

  test('mixed component order survives a layout copy and excludes members', () {
    final layout = ControlLayout.standard(mouse: true);
    final group = layout.panels.single;
    final keys = layout.keys.map((k) => k.id).toList();
    layout.reorderComponent(0, 2);
    final copy = layout.copy();
    expect(copy.componentIds, [keys.first, group.id, ...keys.skip(1)]);
    copy.removePanel(group.id);
    expect(copy.componentIds, keys);
  });

  test('component copies remap cyclic group references and survive removal',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    final source = ControlLayout(keys: [
      ControlKey(1, 'toggle:2')
    ], panels: [
      ControlPanel(2, 'A', keys: [ControlKey(3, 'show:4')]),
      ControlPanel(4, 'B', keys: [ControlKey(5, 'hide:2')])
    ]);
    await pad.saveComponent('组合', source.component(1));
    pad.load();
    await pad.insertComponent('组合');
    await pad.insertComponent('组合');
    final current = pad.layout.copy();
    expect(current.panels.length, 5);
    expect(current.keys.length, 2);
    for (final key in current.keys) {
      final a = current.panel(ControlLayout.target(key.command)!)!;
      final b = current.panel(ControlLayout.target(a.keys.single.command)!)!;
      expect(b.keys.single.command, 'hide:' + a.id.toString());
    }
    current.removePanel(current.panels[1].id);
    expect(current.keys.length, 1);
    await pad.saveComponent('组合', null);
    pad.load();
    expect(pad.componentPresets, isEmpty);
    expect(pad.layout.keys.length, 2);
  });

  test(
      'built-in layouts are editable copies with independent orientation defaults',
      () {
    for (final preset in LayoutPreset.values) {
      final layout = preset.create().copy();
      expect(layout.panels.first.name, '工具栏');
      layout.panels.first.keys.clear();
      expect(preset.create().panels.first.keys, isNotEmpty);
    }
    expect(LayoutPreset.leftHand.create().panels.first.portrait!.dx, 0);
    expect(LayoutPreset.rightHand.create().panels.first.landscape!.dx, 1);
    expect(LayoutPreset.mouse.create().keys.single.command, 'wheel');
  });

  test('preset copies and renames check trimmed names before writing',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.storePreset('A', pad.layout);
    await pad.saveComponent('A', pad.layout);
    for (final component in [false, true]) {
      await pad.renamePreset('A', ' B ', component: component, copy: true);
      expect(
          () => pad.renamePreset('A', ' B ', component: component, copy: false),
          throwsFormatException);
    }
    pad.load();
    expect(pad.layoutPresets, ['A', 'B']);
    expect(pad.componentPresets, ['A', 'B']);
  });

  test(
      'saved layouts survive reload and remain independent of edits and deletion',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.storePreset(' 桌面 ', pad.layout);
    await pad.saveLayout(ControlLayout());
    pad.load();
    expect(pad.layoutPresets, ['桌面']);
    expect(pad.layout.panels, isEmpty);
    await pad.applyPreset('桌面');
    expect(pad.layout.panels.single.name, '工具栏');
    await pad.storePreset('桌面', null);
    pad.load();
    expect(pad.layoutPresets, isEmpty);
    expect(pad.layout.panels.single.name, '工具栏');
  });

  test('movement default survives reload and yields to explicit gestures',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.setDefaultMovement('hold');
    pad.load();
    expect(pad.inheritsHold('Ctrl+C', {}), isTrue);
    expect(pad.inheritsHold('Ctrl+C', {'movable': false}), isFalse);
    expect(pad.inheritsHold('Ctrl+C', {'movable': true}), isFalse);
    expect(pad.inheritsHold('Ctrl+C', {'release': 'Esc'}), isFalse);
    expect(pad.inheritsHold('left', {}), isFalse);
    expect(pad.inheritsHold('stack', {}), isFalse);
    expect(pad.inheritsHold('horizontal', {}), isTrue);
    for (final value in ['Y', 'N']) {
      await pad.setDefaultMovement(value);
      pad.load();
      expect(pad.defaultMovable, value == 'Y');
    }
  });

  test('per-key overrides inherit unrelated defaults independently', () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    final layout = ControlLayout()..addMouse();
    layout.key(0).style = {'size': 36, 'movable': false};
    await pad.saveLayout(layout);
    await pad.setDefaultOpacity(70);
    await pad.setButtonSize(52);
    pad.load();
    expect(pad.opacityFor(0), 70);
    expect(pad.movable(0), false);
    expect(pad.diameter(0), 36);
    expect(pad.diameter(1), 52);
    layout.key(0).style = {};
    await pad.saveLayout(layout);
    expect(pad.movable(0), true);
    expect(pad.diameter(0), 52);
  });
  test('editing and daily guides survive independent changes and copying',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    expect(pad.dragOptions(false)['guides'], false);
    expect(pad.dragOptions(true)['guides'], true);
    await pad.changeDrag(true, 'spacing', 12);
    await pad.saveDrag(false, pad.dragOptions(true));
    await pad.changeDrag(true, 'spacing', 8);
    pad.load();
    expect(pad.dragOptions(true)['spacing'], 8);
    expect(pad.dragOptions(false)['spacing'], 12);
  });
  test('layout drafts undo, redo, cancel and commit full replacements',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.saveLayout(ControlLayout.standard());
    final original = store.read('control-layout');
    await pad.setLocked(false);
    await pad.saveLayout(ControlLayout()..addMouse(), reset: true);
    expect(pad.locked, isFalse);
    expect(store.read('control-layout'), original);
    pad.rewind();
    expect(pad.layout.panels, isNotEmpty);
    pad.rewind(redo: true);
    expect(pad.layout.panels, isEmpty);
    pad.cancelEdit();
    expect(pad.layout.panels, isNotEmpty);
    await pad.setLocked(false);
    await pad.saveLayout(ControlLayout());
    await pad.setLocked(true);
    pad.load();
    expect(pad.layout.panels, isEmpty);
  });
  test('position undo isolates rotations, restores resets and ends at lock',
      () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    await pad.saveLayout(ControlLayout()..addMouse());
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
  test('empty layouts persist and deleted references are removed', () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    final layout = pad.layout.copy();
    final panel = layout.panels.single;
    panel.name = '工具';
    expect(layout.keys, isEmpty);
    expect(panel.foldable, isTrue);
    panel.keys.add(ControlKey(layout.nextId, 'hide:${panel.id}'));
    final copy = layout.duplicatePanel(panel.id);
    expect(copy.foldable, isTrue);
    expect(copy.keys.last.command, 'hide:${copy.id}');
    layout.removePanel(copy.id);
    layout.keys.add(ControlKey(layout.nextId, 'toggle:${panel.id}'));
    layout.removePanel(panel.id);
    await pad.saveLayout(layout);
    pad.load();
    expect(pad.layout.allKeys, isEmpty);
    expect(pad.layout.panels, isEmpty);
    await pad.saveLayout(ControlLayout.standard(), reset: true);
    pad.load();
    expect(pad.layout.panels.single.name, '工具栏');
  });
  test('move is exclusive to standalone button holds', () async {
    final store = _Store();
    final pad = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write)
      ..load();
    final button = ControlKey(1, 'Ctrl+C', style: {'hold': moveControl});
    final layout = ControlLayout(keys: [button]);
    await pad.saveLayout(layout);
    pad.load();
    expect(movesOnHold(pad.layout.key(1).style), isTrue);
    for (final event in holdCompanions) {
      button.style = {'hold': moveControl, event: 'left'};
      await expectLater(pad.saveLayout(layout), throwsFormatException);
    }
    button.style = {'doubleTap': moveControl};
    await expectLater(pad.saveLayout(layout), throwsFormatException);
    button.style = {'hold': moveControl};
    await expectLater(
        pad.saveLayout(ControlLayout(panels: [
          ControlPanel(2, '组', keys: [button])
        ])),
        throwsFormatException);
  });
  test('invalid targets are rejected before saving', () async {
    final pad = ControlPadSettings();
    final next = ControlLayout(keys: [ControlKey(0, 'show:4')]);
    await expectLater(pad.saveLayout(next), throwsFormatException);
    expect(pad.layout.panels, isNotEmpty);
  });
}

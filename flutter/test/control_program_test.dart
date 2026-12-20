import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/models/control_share.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/control_surface.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/models/control_program.dart';

void main() {
  final steps = [
    {'command': 'left', 'delay': 0, 'event': 'tap', 'set': 1},
    {'command': 'right', 'event': 'tap', 'delay': 150, 'when': 1}
  ];
  test('shared definitions preserve scripts and reject invalid actions', () {
    final layout = ControlLayout.standard();
    layout.keys.add(ControlKey(layout.nextId, 'left', style: {
      'program': {'steps': steps, 'lua': 'action(1)'}
    }));
    final text = ControlShare('demo', layout, component: false).encode();
    expect(ControlShare.decode(text).encode(), text);
    expect(
        () => ControlShare.decode(text.replaceAll('"left"', '"bad command"')),
        throwsFormatException);
    for (final preset in LayoutPreset.values) {
      final source =
          ControlShare(preset.title, preset.create(), component: false)
              .encode();
      expect(ControlShare.decode(source).encode(), source);
    }
  });
  test('conditional actions use ordered state', () {
    expect(ControlFrame.evaluate({'steps': steps}, 'tap', 0).actions, [0, 1]);
    expect(validProgram({'steps': steps}, (s) => s == 'left'), isFalse);
  });
  testWidgets('dismissal stops a waiting sequence', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: ControlSurface(
            program: {'steps': steps},
            delay: const Duration(milliseconds: 500),
            dispatch: log.add,
            child: const SizedBox.expand())));
    await tester.tap(find.byType(ControlSurface));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    expect(log, ['left']);
  });
  testWidgets('editor previews Lua without dispatch and saves both layers',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()..layout = (ControlLayout()..addMouse());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 0),
                    child: const Text('edit'))))));
    Future<void> tap(String title) async {
      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    await tap('自定义行为');
    await tap('使用 Lua 脚本');
    await tester.tap(find.byType(ControlSurface));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 1.0'), findsOneWidget);
    await tester.tap(find.byType(ControlSurface));
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 0.0'), findsOneWidget);
    await tap('完成');
    await tap('保存');
    expect(pad.layout.copy().key(0).style['program']['lua'],
        contains('action(1)'));
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
  test('native Lua bounds and drawing', () {
    ControlFrame run(String lua) =>
        ControlFrame.evaluate({'steps': steps, 'lua': lua}, 'tap', 0);
    final frame = run(
        'if event=="tap" then remember(state+1) action(state+1) circle(x,y,.2,0xffffffff) transform(0,0,1,0) animate(100,1) end');
    expect(frame.state, 1);
    expect(frame.actions, [1]);
    expect(frame.shapes.single[1], .5);
    expect(frame.duration, 100);
    for (final code in [
      'while true do end',
      'local t={} for i=1,10000 do t[i]={} end',
      'io.open("x")',
      'action(3)',
      'action(1) remember(0/0)',
      'for i=1,65 do action(1) end'
    ]) {
      expect(() => run(code), throwsFormatException, reason: code);
    }
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
}

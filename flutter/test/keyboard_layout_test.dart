import 'package:flutter_hbb/models/pad_keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';

void main() {
  test('punctuation chords and keypad retain their distinct mappings', () {
    expect(decodePadKey('Ctrl++').name, 'VK_PLUS');
    expect(decodePadKey('Ctrl++').modifiers, containsAll(['Ctrl', 'Shift']));
    expect(decodePadKey('Ctrl+/').name, 'VK_SLASH');
    expect(decodePadKey('NumAdd').name, 'VK_ADD');
    expect(ControlPadSettings.validCommand('Ctrl+F24'), isTrue);
    expect(ControlPadSettings.validCommand('Ctrl+F25'), isFalse);
    expect(decodePadKey('RCtrl').name, 'RControl');
    expect(ControlPadSettings.validCommand('Ctrl+/'), isTrue);
  });
  testWidgets(
      'editor migrates saved keys, saves new profiles and preserves cancelled changes',
      (tester) async {
    final store = <String, String>{'pad-keys': '["Ctrl+Z","F8"]'};
    ControlPadSettings load() => ControlPadSettings()
      ..configureStorage(
          reader: (k) => store[k] ?? '',
          writer: (k, v) async {
            store[k] = v;
          })
      ..load();
    final pad = load();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showKeyboardEditor(context, pad),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('F8'), findsOneWidget);
    expect(find.byTooltip('添加按键').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('添加按键'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('连续添加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('字符'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+'));
    await tester.pumpAndSettle();
    expect(find.text('已添加 1 个'), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.text('+'), findsOneWidget);
    await tester.tap(find.byTooltip('撤销'));
    await tester.pumpAndSettle();
    expect(find.text('+'), findsNothing);
    await tester.tap(find.byTooltip('重做'));
    await tester.pumpAndSettle();
    expect(find.text('+'), findsOneWidget);
    await tester.tap(find.byTooltip('新建布局'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(panelData(load())['profiles'].length, 6);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(panelData(load())['profiles'].length, 6);
  });
}

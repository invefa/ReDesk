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

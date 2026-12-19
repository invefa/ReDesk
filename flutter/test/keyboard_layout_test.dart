import 'package:flutter_hbb/mobile/ui/menu.dart';
import 'package:flutter_hbb/models/pad_keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';

void main() {
  testWidgets('extension key remains editable with a landscape IME',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(780, 360);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showKeyboardEditor(context, pad),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ctrl').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ctrl').first);
    await tester.pumpAndSettle();
    final field = find.byType(EditableText).last;
    await tester.tap(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 224);
    await tester.pumpAndSettle();
    await tester.enterText(field, '组合');
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(136));
    expect(find.text('保存').last.hitTestable(), findsOneWidget);
    await tester.tap(find.text('保存').last);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('组合'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(pad.layouts, isEmpty);
  });
  testWidgets('layout menu keeps the current input focused', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      TextField(focusNode: focus, autofocus: true),
      Builder(
          builder: (ctx) => TextButton(
              onPressed: () =>
                  rdAnchoredChoice(ctx, {'a': '日常', 'b': '编程'}, selected: 'a'),
              child: const Text('布局')))
    ]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('布局'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.text('编程'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(find.text('编程'), findsNothing);
  });
  test('session actions survive pad validation and share keyboard labels', () {
    expect(
        ControlPadSettings.validCommand('session:switch_display_next'), isTrue);
    expect(ControlPadSettings.validCommand('session:unknown'), isFalse);
    expect(panelKey('session:switch_display_next')['label'], '下一台显示器');
    expect(panelKey('resetCanvas')['label'], '重置画面');
  });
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
    await tester.tap(find.text('F8'));
    await tester.pumpAndSettle();
    expect(find.text('编辑按键'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, '预览键');
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(PanelKeyFace), matching: find.text('预览键')),
        findsOneWidget);
    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();
    expect(find.text('F8'), findsOneWidget);
    expect(find.text('预览键'), findsNothing);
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
  testWidgets(
      'drag keeps the selected row outside the panel and scrolls at the edge',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = <String, String>{};
    final pad = ControlPadSettings()
      ..configureStorage(
          reader: (k) => store[k] ?? '',
          writer: (k, v) async {
            store[k] = v;
          })
      ..load();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showKeyboardEditor(context, pad),
                    child: const Text('open'))))));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('open'));
    final title = tester.getTopLeft(find.text('扩展键盘布局'));
    await tap(find.text('编程'));
    expect(tester.getTopLeft(find.text('扩展键盘布局')), title);
    await tap(find.byTooltip('预览布局'));
    await tap(find.text('横屏预览'));
    await tap(find.text('关闭预览'));
    Future<TestGesture> start() async {
      final g = await tester.startGesture(tester.getCenter(find.text('Esc')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      return g;
    }

    final cancel = await start();
    await cancel.moveTo(tester.getCenter(find.text('取消拖拽')));
    await cancel.up();
    await tester.pumpAndSettle();
    final remove = await start();
    await remove.moveTo(tester.getCenter(find.text('删除按键')));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(find.text('松手删除'), findsOneWidget);
    await remove.up();
    await tester.pumpAndSettle();
    expect(find.text('Esc'), findsNothing);
    await tap(find.byTooltip('撤销'));
    final move = await start();
    final row = tester.getCenter(find.text('{'));
    await move.moveTo(row);
    await tester.pump();
    await move.moveTo(Offset(28, row.dy + 105));
    await move.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Esc')).dy,
        closeTo(tester.getCenter(find.text('{')).dy, 2));
    await tap(find.byTooltip('撤销'));
    final edge = await start();
    await edge.moveTo(Offset(345, row.dy));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await edge.up();
    await tester.pumpAndSettle();
    await tap(find.text('保存'));
    final rows = panelData(pad)['profiles'][1]['rows'];
    expect(rows[1].last['key'], 'Esc');
    expect(rows[0].first['key'], 'Tab');
  });
}

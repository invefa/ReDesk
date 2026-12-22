import 'package:flutter_hbb/mobile/widgets/control_surface.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/ui/code_editor.dart';
import 'package:flutter_hbb/mobile/ui/lua_language.dart';

void main() {
  testWidgets('preview records local inputs and replays them with edited Lua',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    final doc = LuaDocument('print(12)');
    addTearDown(doc.dispose);
    final recording = ControlRecording();
    final feedback = ValueNotifier<List<String>>([]);
    addTearDown(feedback.dispose);
    await tester.pumpWidget(MaterialApp(
        home: RdCodeEditor(
            full: true,
            document: doc,
            actions: const [],
            events: const {'tap'},
            feedback: feedback,
            recording: recording,
            check: () => null,
            preview: (_) => Center(
                    child: ControlSurface(
                        program: {
                      'lua': doc.text,
                      'steps': [],
                      'events': ['tap']
                    },
                        recording: recording,
                        trace: (s) => feedback.value = [s],
                        delay: const Duration(milliseconds: 300),
                        child: const SizedBox.square(
                            dimension: 56, child: Text('test key')))))));
    await tester.tap(find.byTooltip('试用'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('录制手势'));
    await tester.pump();
    await tester.tap(find.text('test key'));
    await tester.pumpAndSettle();
    expect(recording.samples.single.event, 'tap');
    expect(recording.samples.single.point, const Offset(.5, .5));
    await tester.tap(find.byTooltip('停止录制'));
    await tester.pumpAndSettle();
    doc.text = 'print(84)';
    await tester.pumpAndSettle();
    await tester.tap(find.text('回放').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('tap\n84\nstate ='), findsOneWidget);
    await tester.tap(find.byTooltip('清空录制'));
    await tester.pumpAndSettle();
    expect(recording.samples, isEmpty);
    await tester.pumpWidget(const SizedBox());
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));

  testWidgets('wrapped Lua line numbers stay aligned with the editable caret',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final doc = LuaDocument(
        'local x = 12345678901234567890\n-- 示例代码混排\nend\nanimate(160, 1)');
    addTearDown(doc.dispose);
    for (final width in [320.0, 390.0, 445.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(
              textTheme: const TextTheme(
                  bodyLarge: TextStyle(letterSpacing: 1.4),
                  titleMedium: TextStyle(letterSpacing: 1.4))),
          home: RdCodeEditor(
              full: true,
              document: doc,
              events: const {'tap'},
              actions: const [],
              check: () => null,
              preview: (_) => const SizedBox())));
      await tester.pumpAndSettle();
      final field = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      double top(int offset) =>
          field.getLocalRectForCaret(TextPosition(offset: offset)).top;
      final start = tester.getTopLeft(find.text('1').first).dy;
      var offset = 0;
      for (final line in doc.text.split('\n').asMap().entries) {
        final y =
            tester.getTopLeft(find.text((line.key + 1).toString()).first).dy;
        expect(y - start, closeTo(top(offset) - top(0), 1.1),
            reason: 'width $width, line ${line.key + 1}');
        offset += line.value.length + 1;
      }
    }
  });

  test('formatting preserves long strings and undoes in one step', () {
    const original =
        'if x then\nlocal s = [[a\n  b\nend]]\nelse\nprint(1)\nend';
    final doc = LuaDocument(original);
    addTearDown(doc.dispose);
    expect(doc.formatIndent(), isTrue);
    expect(doc.text,
        'if x then\n  local s = [[a\n  b\nend]]\nelse\n  print(1)\nend');
    doc.undo();
    expect(doc.text, original);
    doc.text = 'if x then\nprint("a\\\n  b")\nend';
    expect(doc.formatIndent(), isTrue);
    expect(doc.text, 'if x then\n  print("a\\\n  b")\nend');
  });
  test('examples restore gestures and diagnostics skip quoted calls', () {
    final doc = LuaDocument('action(1)');
    addTearDown(doc.dispose);
    var events = {'tap'};
    doc.readEvents = () => events.toSet();
    doc.restoreEvents = (next) => events = next;
    doc.replaceExample('action(2)', {'hold'});
    expect(events, {'hold'});
    doc.undo();
    expect((doc.text, events.single), ('action(1)', 'tap'));
    doc.undo(redo: true);
    expect((doc.text, events.single), ('action(2)', 'hold'));
    expect(
        luaIssues('-- action(8)\nlocal s="action(9)"\naction(2)\ncircle(0)', 1,
                events)
            .map((i) => i.$1),
        [3, 4]);
  });
  testWidgets(
      'simulate a local event and inspect its output with the keyboard open',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    final doc = LuaDocument('print(event, 42) action(1)');
    addTearDown(doc.dispose);
    await tester.pumpWidget(MaterialApp(
        home: RdCodeEditor(
            full: true,
            document: doc,
            actions: const ['复制'],
            events: const {'tap'},
            check: () => null,
            preview: (_) => const Text('试用中'))));
    await tester.tap(find.byTooltip('试用'));
    await tester.pumpAndSettle();
    for (final label in ['模拟', '执行一次', '输出']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(
        tester
            .widgetList<SelectableText>(find.byType(SelectableText))
            .any((t) => t.data?.contains('tap 42') == true),
        isTrue);
    tester.view.physicalSize = const Size(760, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 185);
    await tester.pumpAndSettle();
    await tester.tap(find.text('模拟'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));

  test(
      'action renumbering ignores strings, dynamic calls, comments and lookalikes',
      () {
    const code =
        'action(1) -- action(2)\nlocal s="action(2)"\n--[[ action(2) ]]\naction( 2 ) action(state) myaction(1)';
    expect(remapLuaActions(code, [2, 1]),
        'action(2) -- action(2)\nlocal s="action(2)"\n--[[ action(2) ]]\naction( 1 ) action(state) myaction(1)');
  });
  test('selection edits undo as a unit and preserve Unicode and size limits',
      () {
    final doc = LuaDocument('中文\nfoo\nbar');
    addTearDown(doc.dispose);
    doc.selection = const TextSelection(baseOffset: 3, extentOffset: 10);
    doc.lines('注释');
    expect(doc.text, '中文\n-- foo\n-- bar');
    doc.undo();
    expect(doc.text, '中文\nfoo\nbar');
    doc.undo(redo: true);
    expect(doc.text, '中文\n-- foo\n-- bar');
    expect(doc.insert('x' * 8193), isFalse);
    doc.jump(2);
    expect(doc.column, 1);
    final typing = LuaTyping(pairs: true, indent: true);
    TextEditingValue input(String value) => TextEditingValue(
        text: value, selection: TextSelection.collapsed(offset: value.length));
    expect(
        typing.formatEditUpdate(input('if x then'), input('if x then\n')).text,
        'if x then\n  ');
    expect(typing.formatEditUpdate(input('action'), input('action(')).text,
        'action()');
  });
  testWidgets(
      'Lua editor completes actions, resizes, folds and retains fullscreen changes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    final doc = LuaDocument('');
    addTearDown(doc.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      RdCodeEditor(
          document: doc,
          actions: const ['复制'],
          events: const {'tap'},
          check: () => null,
          preview: (_) => const Text('试用中'))
    ]))));
    await tester.enterText(find.byType(TextField), 'if event == Event.');
    await tester.pumpAndSettle();
    expect(find.text('Event.Hold'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    await tester.tap(find.text('Event.Tap').last);
    await tester.pumpAndSettle();
    expect(doc.text, 'if event == Event.Tap');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(find.byType(TextField), 'if event == Event.T');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event.Tap'));
    await tester.pumpAndSettle();
    expect(doc.text, 'if event == Event.Tap');
    await tester.enterText(
        find.byType(TextField), 'local enabled = param.boolean("开关", true)');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('脚本参数'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开关'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(doc.text, contains('false'));
    doc.undo();
    await tester.pumpAndSettle();
    expect(doc.text, contains('true'));
    await tester.enterText(
        find.byType(TextField), 'circle(math.min(1, 2), .5, ');
    await tester.pumpAndSettle();
    expect(find.textContaining('半径 · 0～1'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'circle(0, 1, .3, ');
    await tester.pumpAndSettle();
    expect(find.text('选择颜色'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 660);
    tester.view.padding = const FakeViewPadding(top: 44);
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.enterText(find.byType(TextField), 'animate(160, Curve.');
    await tester.pumpAndSettle();
    expect(find.textContaining('曲线 · 0～2'), findsOneWidget);
    final menu = tester.getRect(find.text('Curve.Linear'));
    expect(menu.bottom, lessThan(370));
    expect(menu.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(TextField)).bottom));
    final options = find
        .ancestor(
            of: find.text('Curve.Linear'), matching: find.byType(ListView))
        .first;
    expect(menu.top - tester.getTopLeft(options).dy, lessThan(18));
    tester.view.resetPadding();
    tester.view.resetViewInsets();
    tester.view.physicalSize = const Size(360, 760);
    await tester.enterText(find.byType(TextField), 'animate(160, ');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(doc.text, 'animate(160, Curve.EaseOut');
    await tester.enterText(find.byType(TextField), 'act');
    await tester.pumpAndSettle();
    await tester.tap(find.text('action(n)'));
    await tester.pumpAndSettle();
    expect(doc.text, 'action()');
    await tester.tap(find.text('1 · 复制'));
    await tester.pumpAndSettle();
    expect(doc.text, 'action(1)');
    doc.selection = const TextSelection.collapsed(offset: 7);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 · 复制'));
    await tester.pumpAndSettle();
    expect(doc.text, 'action(1)');
    final grip = find.byIcon(Icons.drag_handle);
    final y = tester.getCenter(grip).dy;
    await tester.drag(grip, const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(tester.getCenter(grip).dy, greaterThan(y + 30));
    await tester.tap(find.byTooltip('收起脚本'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byTooltip('展开脚本'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('全屏编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'remember(1)');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('试用'));
    await tester.pumpAndSettle();
    expect(find.text('试用中'), findsOneWidget);
    tester.view.physicalSize = const Size(760, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 185);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(doc.text, 'remember(1)');
    await tester.tap(find.byTooltip('脚本接口'));
    await tester.pumpAndSettle();
    expect(find.text('脚本接口'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'circle');
    await tester.pumpAndSettle();
    await tester.tap(find.text('circle(x, y, r, color)'));
    await tester.pumpAndSettle();
    final adjust = Platform.environment.containsKey('REDESK_CONTROL_LIB');
    final button = find.text(adjust ? '调整参数' : '插入');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    if (adjust) {
      await tester.pumpAndSettle();
      await tester.tap(find.text('插入代码'));
    }
    await tester.pumpAndSettle();
    expect(doc.text, contains('circle('));
    await tester.tap(find.byTooltip('脚本接口'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'rect');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(RegExp(r'^插入 rect\(')));
    await tester.pumpAndSettle();
    expect(doc.text, contains('rect('));
    await tester.pumpWidget(const SizedBox());
  });
}

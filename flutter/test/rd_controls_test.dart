import 'package:flutter_hbb/mobile/widgets/display_panel.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/rd_ui.dart';

void main() {
  testWidgets('selector near bottom edge keeps scaled choices actionable',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 240);
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!),
        home: Scaffold(
            body: Align(
                alignment: Alignment.bottomRight,
                child: RdSelect(
                    value: 'a',
                    options: const {'a': '默认', 'b': '跟随当前主题颜色'},
                    onChanged: (v) => picked = v)))));
    await tester.tap(find.text('默认'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('跟随当前主题颜色'));
    await tester.pumpAndSettle();
    expect(picked, 'b');
    expect(tester.takeException(), isNull);
  });
  testWidgets('display choice expands inline and closes after selection',
      (tester) async {
    String? choice;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdDisplayGroup('缩放模式', [
      for (final v in ['适应窗口', '原始尺寸'])
        TRadioMenu<String>(
            child: Text(v),
            value: v,
            groupValue: '适应窗口',
            onChanged: (v) => choice = v)
    ]))));
    expect(find.text('原始尺寸'), findsNothing);
    await tester.tap(find.text('缩放模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原始尺寸'));
    await tester.pumpAndSettle();
    expect(choice, '原始尺寸');
    expect(find.text('适应窗口'), findsNothing);
  });
  testWidgets('long display settings leave the remote desktop visible',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in [const Size(360, 780), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: RdPanel(
                  title: '画面设置',
                  status: const Text('加密直连 (TCP)'),
                  close: () {},
                  children: [
            for (var i = 0; i < 30; i++) ListTile(title: Text('选项 $i'))
          ]))));
      await tester.pumpAndSettle();
      final header = tester.getTopLeft(find.text('画面设置'));
      if (size.height > size.width) {
        expect(header.dy, greaterThanOrEqualTo(size.height * .4));
      } else {
        expect(header.dx, greaterThan(size.width * .55));
      }
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
      'display panel adapts to width and keeps checked choices actionable',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    for (final size in [const Size(360, 740), const Size(740, 360)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: RdPanel(title: '画面设置', close: () {}, children: [
        RdSection('图像质量', [
          for (final label in ['均衡', '高清'])
            RdChoice(Text(label), label, '均衡', (v) => picked = v)
        ])
      ]))));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(tester.getTopLeft(find.text('画面设置')).dx,
          size.width > size.height ? greaterThan(300) : lessThan(60));
      await tester.tap(find.text('高清'));
      expect(picked, '高清');
      picked = null;
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('landscape number entry fits above the IME', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 320);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdNumberButton(
                title: '控制按钮大小',
                min: 32,
                max: 64,
                value: 40,
                unit: 'dp',
                onChanged: (_) {}))));
    await tester.tap(find.text('40 dp'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.text('确定')).dy, lessThan(120));
    expect(tester.takeException(), isNull);
  });
  testWidgets('switch hides state text and accepts taps and drags',
      (tester) async {
    var value = false;
    await tester.pumpWidget(MaterialApp(
        theme: rdMobileTheme(ThemeData.dark()),
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, update) => RdSwitchTile(
                    title: const Text('控制按钮'),
                    value: value,
                    onChanged: (next) => update(() => value = next))))));
    expect(find.text('关'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(find.text('开'), findsNothing);
    await tester.drag(find.byType(Switch), const Offset(-45, 0));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });
  testWidgets('numeric entry validates, steps and cancels without writing',
      (tester) async {
    final writes = <double>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdSlider(
                title: '留边',
                value: 12,
                min: 0,
                max: 80,
                unit: 'dp',
                onChanged: writes.add))));
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('12 dp');
    for (final invalid in ['81', '-1', '7.5', '']) {
      await tester.enterText(find.byType(TextField), invalid);
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
    }
    await tap('取消');
    expect(writes, isEmpty);
    await tap('12 dp');
    await tester.enterText(find.byType(TextField), '16');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tap('确定');
    expect(writes, [17.0]);
  });
  testWidgets('icon menu selects an action and marks the current choice',
      (tester) async {
    String? choice;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListTile(
                title: const Text('键面'),
                trailing: RdSelect(
                    value: '',
                    options: const {'': '显示文字', 'copy': '复制'},
                    icons: const {'copy': Icons.copy},
                    onChanged: (v) => choice = v)))));
    await tester.tap(find.text('显示文字'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('复制'));
    await tester.pumpAndSettle();
    expect(choice, 'copy');
  });
}

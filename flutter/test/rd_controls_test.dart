import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/rd_ui.dart';

void main() {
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

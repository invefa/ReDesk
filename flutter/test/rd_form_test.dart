import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/ui/input.dart';

void main() {
  testWidgets('labels switch together while editing', (tester) async {
    Future<void> resize(double width, double scale) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: Center(
                      child: SizedBox(
                          width: width,
                          child: const RdForm(
                              labels: ['ID', '中继服务器'],
                              suffixWidth: 48,
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    RdFormField(label: 'ID', child: RdInput()),
                                    RdFormField(
                                        label: '中继服务器',
                                        child: RdInput(
                                            suffix: Icon(Icons.visibility)))
                                  ]))))))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    final inputs = find.byType(TextFormField);
    await resize(380, 1);
    expect(
        tester.getTopLeft(inputs.first).dx, tester.getTopLeft(inputs.last).dx);
    expect(tester.getTopLeft(inputs.first).dx,
        greaterThan(tester.getTopLeft(find.text('ID')).dx));
    await tester.enterText(inputs.first, 'example.com');
    for (final size in [(220.0, 1.0), (320.0, 1.8)]) {
      await resize(size.$1, size.$2);
      expect(find.text('example.com'), findsOneWidget);
      for (final label in ['ID', '中继服务器']) {
        final field = label == 'ID' ? inputs.first : inputs.last;
        expect(tester.getTopLeft(field).dx,
            tester.getTopLeft(find.text(label)).dx);
        expect(tester.getTopLeft(field).dy,
            greaterThan(tester.getBottomLeft(find.text(label)).dy));
      }
    }
  });
}

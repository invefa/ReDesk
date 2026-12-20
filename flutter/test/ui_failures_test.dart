import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/ui/ui_failures.dart';

void main() {
  testWidgets('failed region retries locally and saves no exception text',
      (tester) async {
    final handler = FlutterError.onError;
    final builder = ErrorWidget.builder;
    String stored = '';
    UiFailures.install('', (text) async {
      stored = text;
    });
    try {
      bool fail = true;
      await tester
          .pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (_) {
        if (fail) throw StateError('private input');
        return const Text('recovered');
      }))));
      expect(tester.takeException(), isA<StateError>());
      await tester.pumpAndSettle();
      expect(stored, contains('StateError'));
      expect(stored, isNot(contains('private input')));
      fail = false;
      await tester.tap(find.text('显示异常 · 点击重试'));
      await tester.pumpAndSettle();
      expect(find.text('recovered'), findsOneWidget);
      UiFailures.clear();
      await tester.pump();
      expect(stored, '[]');
    } finally {
      FlutterError.onError = handler;
      ErrorWidget.builder = builder;
    }
  });
}

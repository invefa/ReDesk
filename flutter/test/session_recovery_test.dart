import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/session_recovery.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';

void main() {
  testWidgets(
      'recovery pauses in background and serializes manual and automatic retries',
      (tester) async {
    int calls = 0;
    final recovery = SessionRecovery(() => calls++);
    addTearDown(recovery.dispose);
    recovery.visibility(false);
    recovery.failed('offline');
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 0);
    recovery.visibility(true);
    await tester.pump(Duration.zero);
    expect(calls, 1);
    recovery.retry(manual: true);
    expect(calls, 1);
    recovery.failed('offline');
    expect(recovery.seconds, 1);
    recovery.retry(manual: true);
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 2);
    recovery.failed('offline');
    expect(recovery.seconds, 2);
    recovery.reset();
    await tester.pump(const Duration(seconds: 4));
    expect(calls, 2);
  });
  testWidgets(
      'manual recovery stays available and settings fit a narrow viewport',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    rdEffects.set('autoRetry', false);
    addTearDown(() => rdEffects.set('autoRetry', null));
    int calls = 0;
    final recovery = SessionRecovery(() => calls++);
    addTearDown(recovery.dispose);
    recovery.failed('offline');
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: RecoveryOverlay(recovery, () {}))));
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 0);
    await tester.tap(find.text('立即重连'));
    await tester.pump();
    expect(calls, 1);
    recovery.reset();
    await tester.pump(const Duration(seconds: 21));
    expect(calls, 1);
    rdEffects.set('autoRetry', true);
    await tester.pumpWidget(const MaterialApp(home: RecoverySettings()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: ScreenBindingsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('在这里试用手势'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('单击 · 左键'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

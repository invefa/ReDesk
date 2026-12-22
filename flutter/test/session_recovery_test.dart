import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/session_recovery.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'package:flutter_hbb/mobile/ui/theme.dart';

void main() {
  for (final policy in ['pause', 'count', 'restart', 'stop']) {
    testWidgets('background retry policy: $policy', (tester) async {
      rdEffects.set('retryBackground', policy);
      addTearDown(() => rdEffects.set('retryBackground', null));
      final clock = Stopwatch();
      var calls = 0;
      final state = SessionRecovery(() => calls++, clock: clock);
      addTearDown(state.dispose);
      state.failed('lost');
      state.visibility(false);
      expect(clock.isRunning, policy == 'count');
      await tester.pump(const Duration(minutes: 2));
      expect(calls, 0);
      state.visibility(true);
      await tester.pump(Duration.zero);
      expect(calls, policy == 'stop' ? 0 : 1);
      state.reset();
      expect(clock.isRunning, isFalse);
      expect(state.automatic, isTrue);
    });
  }

  testWidgets(
      'network and foreground events coalesce without losing a pending timeout',
      (tester) async {
    final clock = Stopwatch();
    var calls = 0;
    final state = SessionRecovery(() => calls++, clock: clock);
    addTearDown(state.dispose);
    state.network(false);
    state.failed('offline');
    expect(clock.isRunning, isFalse);
    await tester.pump(const Duration(minutes: 2));
    expect(calls, 0);
    state.network(true);
    await tester.pump(Duration.zero);
    expect(calls, 1);
    state.visibility(false);
    state.network(false);
    await tester.pump(const Duration(seconds: 21));
    expect(state.busy, isFalse);
    expect(clock.isRunning, isFalse);
    state.network(true);
    state.visibility(true);
    state.network(true);
    await tester.pump(Duration.zero);
    expect(calls, 2);
    state.reset();
  });

  testWidgets(
      'retry fields align with switches and support English input and reset',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    setRdLanguage('en', 'en');
    addTearDown(() {
      tester.view.reset();
      setRdLanguage('zh', 'zh');
      rdEffects.set('retryLimit', null);
    });
    await tester.pumpWidget(MaterialApp(
        theme: rdMobileTheme(ThemeData.dark()),
        home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
            child: RecoverySettings())));
    final first = find.text('Retry window');
    expect(tester.getTopLeft(first).dx,
        tester.getTopLeft(find.text(rdText('断线自动重连'))).dx);
    expect(tester.getTopLeft(find.text('Maximum retry interval')).dx,
        tester.getTopLeft(first).dx);
    expect(tester.getTopRight(find.widgetWithText(TextButton, '60 s')).dx,
        320 - RdStyle.pageInset - RdStyle.contentInset);
    await tester.tap(find.text('60 s'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '301');
    await tester.pump();
    expect(find.textContaining('Enter a valid number'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '75');
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('75 s'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset to defaults'));
    await tester.pumpAndSettle();
    expect(find.text('60 s'), findsOneWidget);
  });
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

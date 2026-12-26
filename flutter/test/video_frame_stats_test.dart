import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'package:flutter_hbb/mobile/widgets/quality_float.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/utils/image.dart';

class _Clock extends Stopwatch {
  int micros = 0;
  @override
  int get elapsedMicroseconds => micros;
}

void main() {
  test(
      'monitor migrates legacy charts and keeps compact preferences independent',
      () {
    final legacy = MonitorConfig({'timeline': 'queue', 'mask': 3});
    expect(legacy.visible, contains(14));
    final migrated = MonitorConfig(legacy.updated('mask', 3));
    expect(migrated.visible, [0, 1]);
    final normal = MonitorConfig({
      'mask': 11,
      'graphs': 11,
      'order': [1, 0, 0, 3, 500]
    });
    expect(normal.visible, [1, 0, 3]);
    expect(normal.visible.where(normal.graph), [1, 0]);
    final compact = MonitorConfig({
      ...normal.raw,
      'compact': true,
      'independent': true,
      'compactMask': 4
    });
    expect(compact.visible, [2]);
    expect(compact.graph(2), isFalse);
    expect(compact.width, lessThan(150));
    final restored = MonitorConfig(compact.updated('compact', false));
    expect(restored.visible.where(restored.graph), [1, 0]);
    expect(restored.graph(3), isFalse);
    expect(restored.panelHeight, 149);
  });

  test('sampling preserves 120 seconds and leaves missing input samples blank',
      () {
    final clock = _Clock();
    final stats = VideoFrameStats(clock: clock)..sample();
    for (var i = 1; i <= 125; i++) {
      clock.micros = i * 1000000;
      if (i == 124) stats.input(4500, 2300);
      stats.converted(3800);
      stats.painted();
      stats.sample(
          receiveKB: VideoSample.receiveRate('1.25MB/s'), bitrate: 6000);
    }
    for (final seconds in [10, 30, 60, 120]) {
      final history = stats.recent(seconds);
      expect(history.length, seconds + 1);
      expect(history.last.receiveKB, 1280);
      expect(history.last.bitrate, 6000);
      expect(history.last.intervalMs, 1000);
      expect(history.last.convertedFps, 1);
      expect(history.last.gestureMs, isNull);
      expect(history[seconds - 1].gestureMs, 4.5);
      expect(history[seconds - 1].dispatchMs, 2.3);
    }
    expect(VideoSample.receiveRate('15.82kB/s'), 15.82);
    expect(VideoSample.receiveRate('—'), isNull);
  });

  testWidgets('per-metric menu toggles each chart and persists its scale',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    var config = MonitorConfig({'mask': 3});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: StatefulBuilder(
                    builder: (_, refresh) => MonitorEditor(config, (k, v) {
                          refresh(() =>
                              config = MonitorConfig(config.updated(k, v)));
                        }))))));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('视频帧率'));
    await tap(find.text('曲线').last);
    expect(config.graph(1), isTrue);
    expect(config.graph(0), isTrue);
    await tap(find.byTooltip('视频帧率'));
    await tap(find.text('曲线设置'));
    await tap(find.text('自动').last);
    await tap(find.text('固定').last);
    expect(config.limit(1), 120);
    expect(config.limit(0), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'dragging a metric changes the saved order without changing its visibility',
      (tester) async {
    var config = MonitorConfig({'mask': 1027});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: StatefulBuilder(
                    builder: (_, refresh) => MonitorEditor(config, (k, v) {
                          refresh(() =>
                              config = MonitorConfig(config.updated(k, v)));
                        }))))));
    final handles = find.byIcon(Icons.drag_indicator);
    final start = tester.getCenter(handles.first);
    final end = tester.getCenter(handles.at(2)) + const Offset(0, 14);
    final gesture = await tester.startGesture(start);
    for (int i = 1; i <= 12; i++) {
      await gesture.moveTo(Offset.lerp(start, end, i / 12)!);
      await tester.pump(const Duration(milliseconds: 32));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(config.visible, [10, 1, 0]);
    expect(config.graph(0), isTrue);
  });

  testWidgets('large type English monitor rows fit narrow screens',
      (tester) async {
    setRdLanguage('en', 'en');
    addTearDown(() => setRdLanguage('zh', 'zh'));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: SizedBox(
                    width: 300,
                    child: SingleChildScrollView(
                        child: MonitorEditor(
                            MonitorConfig({'mask': 32767, 'graphs': 32767}),
                            (k, v) {})))))));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'video samples split queue time and retain one minute while a graph is frozen',
      (tester) async {
    final clock = _Clock();
    final stats = VideoFrameStats(clock: clock)..sample();
    stats.converted(2200, queuedMicros: 500);
    stats.painted();
    stats.painted();
    clock.micros = 1000000;
    stats.sample(latency: 23, videoFps: 50);
    expect(stats.history.single.queueMs, .5);
    expect(stats.history.single.conversionMs, 2.2);
    expect(stats.history.single.renderFps, 1);
    Widget graph() => MaterialApp(
        home:
            Scaffold(body: SizedBox(width: 265, child: QualityHistory(stats))));
    await tester.pumpWidget(graph());
    expect(find.text('23 ms'), findsOneWidget);
    await tester.tap(find.byTooltip('暂停曲线'));
    await tester.pump();
    for (var second = 2; second <= 65; second++) {
      clock.micros = second * 1000000;
      stats.sample(latency: 40);
    }
    expect(stats.history.length, 61);
    expect(stats.history.last.queueMs, isNull);
    await tester.pumpWidget(graph());
    expect(find.text('23 ms'), findsOneWidget);
    await tester.tap(find.byTooltip('继续更新'));
    await tester.pump();
    expect(find.text('40 ms'), findsOneWidget);
    stats.reset();
    expect(stats.history, isEmpty);
  });

  test('a burst of status events cannot publish a partial video sample', () {
    final stats = VideoFrameStats()..sample();
    stats.converted(18000);
    stats.painted();
    stats.sample();
    expect(stats.convertedFps, isNull);
    expect(stats.paintedFps, isNull);
  });

  test('unchanged video geometry skips a redundant repaint', () {
    ImagePainter frame(double x) =>
        ImagePainter(image: null, x: x, y: 0, scale: 1);
    expect(frame(0).shouldRepaint(frame(0)), isFalse);
    expect(frame(1).shouldRepaint(frame(0)), isTrue);
  });
}

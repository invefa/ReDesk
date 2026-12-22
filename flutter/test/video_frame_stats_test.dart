import 'package:flutter/material.dart';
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

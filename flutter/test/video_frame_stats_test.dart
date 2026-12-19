import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/utils/image.dart';

void main() {
  test('a burst of status events cannot publish a partial video sample', () {
    final stats = VideoFrameStats()..sample();
    stats.converted(18000);
    stats.painted();
    stats.sample();
    expect(stats.convertedFps, isNull);
    expect(stats.paintedFps, isNull);
  });

  test('unchanged video geometry skips a redundant repaint', () {
    ImagePainter frame(double x) => ImagePainter(image: null, x: x, y: 0, scale: 1);
    expect(frame(0).shouldRepaint(frame(0)), isFalse);
    expect(frame(1).shouldRepaint(frame(0)), isTrue);
  });
}

import 'dart:math' as math;
import 'dart:ui';

const compass = ['右', '右下', '下', '左下', '左', '左上', '上', '右上'];

int expansionDirection(Offset position, int mask) {
  final inward = const Offset(.5, .5) - position;
  var best = -double.infinity;
  var result = 0;
  for (var i = 0; i < 8; i++) {
    if ((mask & (1 << i)) == 0) continue;
    final unit = Offset.fromDirection(i * math.pi / 4);
    final score = unit.dx * inward.dx + unit.dy * inward.dy;
    if (score > best + .00001) {
      best = score;
      result = i;
    }
  }
  return result * 45;
}

class RadialLayout {
  RadialLayout(this.offsets, this.bounds, this.pageSize);
  final List<Offset> offsets;
  final Rect bounds;
  final int pageSize;

  static RadialLayout? fit(
      {required int count,
      required double side,
      required double gap,
      required Size viewport,
      required int degrees,
      required int heading,
      required String mode,
      required int perPage,
      required int page,
      required int radius}) {
    final step = side + gap;
    final arc = degrees * math.pi / 180;
    final closed = degrees == 360;
    final axis = heading * math.pi / 180;
    final initial = mode == 'pages' ? math.min(perPage, count) : count;
    for (var capacity = initial; capacity > 0; capacity--) {
      final current = page % ((count + capacity - 1) ~/ capacity);
      final length = math.min(capacity, count - current * capacity);
      final offsets = <Offset>[];
      var distance = math.max(step, radius.toDouble());
      var bounds = Offset.zero & Size.square(side);
      var remaining = capacity;
      while (remaining > 0) {
        final spacing = 2 * math.asin(step / (2 * distance));
        final slots =
            math.max(1, (arc / spacing + 1e-8).floor() + (closed ? 0 : 1));
        final n = mode == 'layers' ? math.min(remaining, slots) : remaining;
        final delta = arc / math.max(1, closed ? n : n - 1);
        if (n > 1)
          distance = math.max(distance, step / (2 * math.sin(delta / 2)));
        final start = closed ? axis : axis - (n - 1) * delta / 2;
        for (var i = 0; i < n; i++) {
          final point = Offset.fromDirection(start + i * delta, distance);
          bounds = bounds.expandToInclude(point & Size.square(side));
          if (offsets.length < length) offsets.add(point);
        }
        remaining -= n;
        distance += step;
      }
      if (bounds.width <= viewport.width && bounds.height <= viewport.height) {
        return RadialLayout(offsets, bounds, capacity);
      }
    }
    return null;
  }
}

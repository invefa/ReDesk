import 'dart:math' as math;
import 'dart:ui';

/// Shared by rendering, placement, editing and drag feedback.
class ControlGeometry {
  const ControlGeometry(this.style);
  static const edgeMargin = 10.0;
  final Map<String, dynamic> style;
  static const shapes = {
    'auto': '跟随默认',
    'circle': '圆形',
    'square': '方形',
    'round': '圆角矩形',
    'capsule': '胶囊'
  };
  Size size(double base, {bool wheel = false}) {
    if (wheel) {
      final length = base * (style['length'] ?? 320) / 100;
      return style['horizontal'] == true
          ? Size(length, base)
          : Size(base, length);
    }
    if (style['shape'] == 'circle' || style['shape'] == 'square')
      return Size.square(base);
    return Size(base * (style['widthPct'] ?? 100) / 100,
        base * (style['heightPct'] ?? 100) / 100);
  }

  double radius(Size size, {double? fallback}) {
    final half = size.shortestSide / 2;
    return switch (style['shape']) {
      'square' => 0.0,
      'round' => math.min(half, (style['cornerRadius'] ?? 10).toDouble()),
      'capsule' || 'circle' => half,
      _ => fallback ?? half,
    };
  }
}

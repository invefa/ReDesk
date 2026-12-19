import 'dart:math' as math;
import 'package:flutter/material.dart';

class FanAngleEditor extends StatefulWidget {
  const FanAngleEditor(
      {super.key,
      required this.heading,
      required this.arc,
      required this.onChanged});
  final int heading, arc;
  final void Function(int, int) onChanged;
  @override
  State<FanAngleEditor> createState() => _FanAngleEditorState();
}

class _FanAngleEditorState extends State<FanAngleEditor> {
  late int heading, arc;
  int edge = 0;
  double delta(double angle) => (angle - heading + 540) % 360 - 180;
  double angle(Offset point) =>
      (point - const Offset(90, 90)).direction * 180 / math.pi;
  @override
  Widget build(BuildContext context) {
    heading = widget.heading;
    arc = widget.arc;
    return Center(
        child: Semantics(
            label: '拖动中心线旋转，拖动端点调整范围',
            child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) {
                  final a = delta(angle(d.localPosition));
                  edge = (a.abs() - arc / 2).abs() < 15 ? a.sign.toInt() : 0;
                },
                onPanUpdate: (d) {
                  final a = angle(d.localPosition);
                  setState(() {
                    if (edge == 0) {
                      final snap = (a / 45).round() * 45;
                      heading = ((a - snap).abs() < 4 ? snap : a.round()) % 360;
                    } else {
                      arc = (delta(a).abs() * 2).round().clamp(30, 360);
                    }
                  });
                  widget.onChanged(heading, arc);
                },
                child: CustomPaint(
                    size: const Size.square(180),
                    painter: _Sector(heading, arc,
                        Theme.of(context).colorScheme.primary)))));
  }
}

class _Sector extends CustomPainter {
  _Sector(this.heading, this.arc, this.color);
  final int heading, arc;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final axis = heading * math.pi / 180;
    final span = arc * math.pi / 180;
    final paint = Paint()..color = color.withOpacity(.12);
    canvas.drawCircle(center, 75, paint..style = PaintingStyle.stroke);
    canvas.drawArc(Rect.fromCircle(center: center, radius: 75), axis - span / 2,
        span, true, paint..style = PaintingStyle.fill);
    paint.color = color;
    canvas.drawLine(center, center + Offset.fromDirection(axis, 66),
        paint..strokeWidth = 2);
    for (final a in [axis - span / 2, axis + span / 2]) {
      canvas.drawCircle(center + Offset.fromDirection(a, 75), 7, paint);
    }
    canvas.drawCircle(center, 5, paint);
  }

  @override
  bool shouldRepaint(_Sector old) =>
      old.heading != heading || old.arc != arc || old.color != color;
}

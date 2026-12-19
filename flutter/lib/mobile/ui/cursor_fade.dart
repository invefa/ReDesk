import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter/material.dart';

class CursorFade extends StatefulWidget {
  const CursorFade(
      {super.key,
      this.radius = 24,
      this.regions,
      required this.position,
      required this.changes,
      required this.opacity,
      required this.child});
  final List<Rect>? regions;
  final double radius;
  final Offset Function() position;
  final Listenable changes;
  final double opacity;
  final Widget child;
  @override
  State<CursorFade> createState() => _CursorFadeState();
}

class _CursorFadeState extends State<CursorFade> {
  final pointers = <int>{};
  double target = 1;
  bool queued = false;
  void measure() {
    if (queued) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final point = box.globalToLocal(widget.position());
      final regions = widget.regions;
      var next = 1.0;
      for (final rect in regions ?? [Offset.zero & box.size]) {
        final value = proximityOpacity(
            point - rect.topLeft, rect.size, widget.radius, widget.opacity);
        if (value < next) next = value;
      }
      if (next != target) setState(() => target = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final active =
        pointers.isNotEmpty || ModalRoute.of(context)?.isCurrent == false;
    return Listener(
        onPointerDown: (e) => setState(() => pointers.add(e.pointer)),
        onPointerUp: (e) => setState(() => pointers.remove(e.pointer)),
        onPointerCancel: (e) => setState(() => pointers.remove(e.pointer)),
        child: AnimatedBuilder(
            animation: widget.changes,
            child: widget.child,
            builder: (context, child) {
              measure();
              return AnimatedOpacity(
                  duration: rdEffects.time(active
                      ? 0
                      : target < 1
                          ? 90
                          : 180),
                  opacity: active ? 1 : target,
                  child: child);
            }));
  }
}

double proximityOpacity(
    Offset local, Size size, double radius, double minimum) {
  final nearest =
      Offset(local.dx.clamp(0.0, size.width), local.dy.clamp(0.0, size.height));
  final distance = (local - nearest).distance;
  if (distance == 0) return minimum;
  if (distance >= radius) return 1;
  return minimum + (1 - minimum) * distance / radius;
}

/// The canvas origin includes safe areas, nested overlays and view transforms.
class CursorViewport extends StatefulWidget {
  const CursorViewport({super.key, required this.child});
  final Widget child;
  static Offset global(BuildContext context, Offset point) {
    final viewport = context.findAncestorStateOfType<_ViewportState>();
    return (viewport?.context.findRenderObject() as RenderBox?)
            ?.localToGlobal(point) ??
        point;
  }

  @override
  State<CursorViewport> createState() => _ViewportState();
}

class _ViewportState extends State<CursorViewport> {
  @override
  Widget build(BuildContext context) => widget.child;
}

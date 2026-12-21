import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/control_program.dart';
import '../ui/effects.dart';

/// The editor supplies only a trace callback. Live controls get a dispatcher.
class ControlSurface extends StatefulWidget {
  const ControlSurface(
      {super.key,
      required this.program,
      required this.child,
      required this.delay,
      this.variable,
      this.dispatch,
      this.trace});
  final Map program;
  final ValueNotifier<double>? variable;
  final Widget child;
  final Duration delay;
  final ValueChanged<String>? dispatch, trace;
  @override
  State<ControlSurface> createState() => _ControlSurfaceState();
}

class _ControlSurfaceState extends State<ControlSurface>
    with WidgetsBindingObserver {
  ControlFrame frame = ControlFrame(0);
  int? pointer;
  int? secondaryPointer;
  Timer? hold, tap;
  int generation = 0;
  bool moved = false, held = false;
  Offset origin = Offset.zero;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(ControlSurface old) {
    super.didUpdateWidget(old);
    if (old.program != widget.program) {
      cancel();
      frame = ControlFrame(0);
    }
  }

  void cancel({Offset? point, bool releaseHeld = true}) {
    final shouldRelease = releaseHeld && pointer != null && held;
    final releasePoint = point ?? origin;
    generation++;
    hold?.cancel();
    tap?.cancel();
    pointer = null;
    secondaryPointer = null;
    moved = false;
    held = false;
    if (shouldRelease && mounted) {
      send('release', releasePoint);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) cancel();
  }

  @override
  void deactivate() {
    cancel(releaseHeld: false);
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cancel(releaseHeld: false);
    super.dispose();
  }

  Future<void> send(String event, Offset point) async {
    if (!handles(event)) return;
    final size = context.size!;
    final steps = widget.program['steps'] as List;
    try {
      final next = ControlFrame.evaluate(
          widget.program, event, widget.variable?.value ?? frame.state,
          log: widget.trace,
          x: (point.dx / size.width).clamp(0.0, 1.0),
          y: (point.dy / size.height).clamp(0.0, 1.0));
      setState(() => frame = next);
      widget.variable?.value = next.state;
      if (widget.trace != null) {
        final actions =
            next.actions.map((i) => steps[i]['command']).join(' → ');
        final state = 'state = ' + next.state.toString();
        final result = actions.isEmpty ? state : '$actions · $state';
        widget.trace!('${controlEvents[event]} · $result');
      }
      if (next.actions.isEmpty || widget.dispatch == null) return;
      final run = ++generation;
      for (final index in next.actions) {
        final step = steps[index];
        final int wait = step['delay'];
        if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
        if (!mounted || generation != run) return;
        widget.dispatch!(step['command']);
      }
    } on FormatException catch (error) {
      cancel();
      widget.trace?.call(error.message);
    } on ArgumentError catch (error) {
      cancel();
      widget.trace?.call('脚本引擎加载失败 · ' + error.toString());
    }
  }

  bool handles(String event) => widget.program['lua'] != null
      ? (widget.program['events'] as List?)?.contains(event) ?? true
      : (widget.program['steps'] as List).any((step) => step['event'] == event);
  @override
  Widget build(BuildContext context) {
    return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (pointer != null) {
            if (e.pointer != pointer &&
                secondaryPointer == null &&
                handles('secondDrag')) {
              secondaryPointer = e.pointer;
            }
            return;
          }
          generation++;
          pointer = e.pointer;
          origin = e.localPosition;
          moved = held = false;
          if (handles('hold') || handles('release'))
            hold = Timer(widget.delay, () {
              held = true;
              send('hold', origin);
            });
        },
        onPointerMove: (e) {
          if (secondaryPointer == e.pointer) {
            if (held && handles('secondDrag')) {
              send('secondDrag', e.localPosition);
            }
            return;
          }
          if (pointer != e.pointer) return;
          if (!moved && (e.localPosition - origin).distance < 6) return;
          moved = true;
          hold?.cancel();
          if (handles('move')) send('move', e.localPosition);
        },
        onPointerCancel: (e) {
          if (secondaryPointer == e.pointer) {
            secondaryPointer = null;
          } else if (pointer == e.pointer) {
            cancel(point: e.localPosition);
          }
        },
        onPointerUp: (e) {
          if (secondaryPointer == e.pointer) {
            secondaryPointer = null;
            return;
          }
          if (pointer != e.pointer) return;
          pointer = null;
          secondaryPointer = null;
          hold?.cancel();
          final point = e.localPosition;
          if (moved || held) {
            generation++;
            send('release', point);
            return;
          }
          if (!handles('double')) {
            send('tap', point);
            return;
          }
          if (tap?.isActive == true) {
            tap!.cancel();
            send('double', point);
          } else {
            tap = Timer(
                const Duration(milliseconds: 250), () => send('tap', point));
          }
        },
        child: ControlFrameView(frame: frame, child: widget.child));
  }
}

class ControlFrameView extends StatelessWidget {
  const ControlFrameView({super.key, required this.frame, required this.child});
  final ControlFrame frame;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final target = Matrix4.identity()
      ..translate(frame.dx * 24, frame.dy * 24)
      ..rotateZ(frame.rotation)
      ..scale(frame.scale);
    return AnimatedContainer(
        duration: rdEffects.time(frame.duration),
        curve: [Curves.linear, Curves.easeOut, Curves.easeInOut][frame.curve],
        transform: target,
        transformAlignment: Alignment.center,
        child: ClipRect(
            child: CustomPaint(
                foregroundPainter: _ScriptPaint(frame), child: child)));
  }
}

class _ScriptPaint extends CustomPainter {
  _ScriptPaint(this.frame);
  final ControlFrame frame;
  @override
  void paint(Canvas canvas, Size size) {
    for (final shape in frame.shapes) {
      double value(int i) => shape[i].clamp(0.0, 1.0);
      final point = Offset(value(1) * size.width, value(2) * size.height);
      final circle = shape.first == 2;
      final paint = Paint()
        ..color = Color(shape[circle ? 4 : 6].clamp(0, 0xffffffff).toInt());
      if (circle) {
        canvas.drawCircle(point, value(3) * size.shortestSide, paint);
      } else {
        final rect =
            point & Size(value(3) * size.width, value(4) * size.height);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                rect, Radius.circular(value(5) * size.shortestSide)),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ScriptPaint old) => old.frame != frame;
}

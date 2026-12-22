import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/control_program.dart';
import '../ui/effects.dart';

/// A local preview captures the inputs the script actually received.
typedef ControlSample = ({
  int timeMs,
  String event,
  Offset point,
  Offset delta,
  Size size,
  double elapsed,
});

class ControlRecording {
  final samples = <ControlSample>[];
  final _clock = Stopwatch();
  double state = 0;
  Map<String, double> memory = const {};
  bool recording = false;
  static const capacity = 600;

  void start() {
    samples.clear();
    _clock.reset();
    recording = true;
  }

  void stop() {
    recording = false;
    _clock.stop();
  }

  void add(String event, Offset point, Offset delta, Size size, double elapsed,
      double initial, Map<String, double> variables) {
    if (!recording) return;
    if (samples.isEmpty) {
      state = initial;
      memory = Map.of(variables);
      _clock.start();
    }
    samples.add((
      timeMs: _clock.elapsedMilliseconds,
      event: event,
      point: point,
      delta: delta,
      size: size,
      elapsed: elapsed
    ));
    if (samples.length >= capacity) stop();
  }
}

class ControlSurface extends StatefulWidget {
  const ControlSurface(
      {super.key,
      required this.program,
      required this.child,
      required this.delay,
      this.variable,
      this.dispatch,
      this.recording,
      this.trace});
  final Map program;
  final ControlRecording? recording;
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
  Timer? hold, tap, scheduled;
  final clock = Stopwatch();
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
    scheduled?.cancel();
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

  Future<void> send(String event, Offset point,
      [Offset delta = Offset.zero]) async {
    if (!handles(event)) return;
    final size = context.size!;
    final steps = widget.program['steps'] as List;
    try {
      final initial = widget.variable?.value ?? frame.state;
      final elapsed = clock.elapsedMilliseconds.toDouble();
      final x = (point.dx / size.width).clamp(0.0, 1.0);
      final y = (point.dy / size.height).clamp(0.0, 1.0);
      widget.recording?.add(
          event, Offset(x, y), delta, size, elapsed, initial, frame.memory);
      final next = ControlFrame.evaluate(widget.program, event, initial,
          log: widget.trace,
          memory: frame.memory,
          dx: delta.dx,
          dy: delta.dy,
          elapsed: elapsed,
          width: size.width,
          height: size.height,
          x: x,
          y: y);
      setState(() => frame = next);
      widget.variable?.value = next.state;
      if (next.timerMs != null &&
          handles('timer') &&
          event != 'cancel' &&
          event != 'release') {
        scheduled?.cancel();
        scheduled = Timer(Duration(milliseconds: next.timerMs!), () {
          if (mounted && pointer != null) send('timer', point);
        });
      }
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
      ? (widget.program['events'] as List?)?.contains(event) ??
          !const {'down', 'cancel', 'timer'}.contains(event)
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
          clock
            ..reset()
            ..start();
          send('down', origin);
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
              send('secondDrag', e.localPosition, e.localDelta);
            }
            return;
          }
          if (pointer != e.pointer) return;
          if (!moved && (e.localPosition - origin).distance < 6) return;
          moved = true;
          hold?.cancel();
          if (handles('move')) send('move', e.localPosition, e.localDelta);
        },
        onPointerCancel: (e) {
          if (secondaryPointer == e.pointer) {
            secondaryPointer = null;
          } else if (pointer == e.pointer) {
            final explicit = handles('cancel');
            cancel(point: e.localPosition, releaseHeld: !explicit);
            if (explicit) send('cancel', e.localPosition);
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
          scheduled?.cancel();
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
      final side = size.shortestSide;
      if (shape.first == 9) {
        final text = TextPainter(
            textDirection: TextDirection.ltr,
            maxLines: 1,
            text: TextSpan(
                text: frame.labels[shape],
                style: TextStyle(
                    fontSize: shape[3].clamp(6.0, 64.0),
                    color: Color(shape[4].clamp(0, 0xffffffff).toInt()))))
          ..layout(maxWidth: size.width);
        text.paint(canvas, point);
        text.dispose();
        continue;
      }
      if (shape.first == 6 || shape.first == 7) {
        final stroke = Paint()
          ..color = Color(shape[6].clamp(0, 0xffffffff).toInt())
          ..strokeWidth = (value(5) * side).clamp(1.0, 64.0)
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        if (shape.first == 6) {
          canvas.drawLine(point,
              Offset(value(3) * size.width, value(4) * size.height), stroke);
        } else {
          canvas.drawArc(
              Rect.fromCircle(center: point, radius: value(3) * side),
              -1.5707963,
              value(4) * 6.2831853,
              false,
              stroke);
        }
        continue;
      }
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

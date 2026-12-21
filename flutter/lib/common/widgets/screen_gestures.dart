import 'dart:async';
import 'package:flutter/gestures.dart';
import '../../mobile/ui/effects.dart';
import '../../models/control_pad_settings.dart';

const screenLabels = {
  'tap': '单击',
  'double': '双击',
  'hold': '长按',
  'tapHold': '单击后长按',
  'tapDrag': '单击后拖动',
  'holdDrag': '长按后拖动',
  'secondDrag': '长按后副指移动',
  'two': '双指轻点'
};
String screenKey(bool touch) => touch ? 'touchBindings' : 'mouseBindings';
Map screenBindings(bool touch) =>
    rdEffects.option(screenKey(touch)) as Map? ?? const {};

/// A combined gesture consumes the first tap unless instant mode is explicit.
class ScreenGestureRecognizer extends OneSequenceGestureRecognizer {
  ScreenGestureRecognizer({super.supportedDevices});
  late Map settings;
  late void Function(String, Offset, Offset, int) emit;
  final points = <int, Offset>{};
  Timer? hold, pending;
  Offset first = Offset.zero, previous = Offset.zero;
  int? primary;
  bool second = false, held = false, moved = false, multi = false, sent = false;
  final clock = Stopwatch();
  double get slop => (settings['slop'] as num? ?? 10).toDouble();
  bool get exclusive =>
      settings['strategy'] == 'exclusive' ||
      settings['strategy'] != 'instant' &&
          (settings['tapHold'] != 'off' ||
              settings['tapDrag'] != 'off' ||
              settings.containsKey('double') && settings['double'] != 'repeat');
  int get interval =>
      settings['interval'] as int? ??
      (settings['double'] != null && settings['double'] != 'repeat'
          ? 250
          : 150);
  @override
  String get debugDescription => 'remote screen gestures';
  void fire(String name, Offset point, [Offset delta = Offset.zero]) =>
      emit(name, point, delta, clock.elapsedMicroseconds);
  void flush() {
    pending?.cancel();
    pending = null;
    if (!sent) fire('tap', previous);
    sent = true;
  }

  @override
  void addAllowedPointer(PointerDownEvent e) {
    if (points.isEmpty) emit('down', e.localPosition, Offset.zero, 0);
    startTrackingPointer(e.pointer, e.transform);
    points[e.pointer] = e.localPosition;
    if (points.length > 1) {
      if (!held && second && !sent) flush();
      multi = true;
      hold?.cancel();
      if (held) resolve(GestureDisposition.accepted);
      if (points.length > 2) moved = true;
      return;
    }
    first = e.localPosition;
    primary = e.pointer;
    second = pending != null && (first - previous).distance < 48;
    if (second) {
      pending?.cancel();
      pending = null;
    } else if (pending != null) {
      flush();
    }
    held = moved = multi = false;
    clock
      ..reset()
      ..start();
    hold = Timer(
        Duration(
            milliseconds: settings['holdMs'] as int? ??
                ControlPadSettings.instance.holdDelay.inMilliseconds),
        () => beginHold(false));
  }

  void beginHold(bool drag) {
    hold?.cancel();
    if (points.isEmpty || multi || held) return;
    resolve(GestureDisposition.accepted);
    if (points.isEmpty) return;
    held = true;
    fire(second ? (drag ? 'tapDrag' : 'tapHold') : 'hold', first);
  }

  @override
  void handleEvent(PointerEvent e) {
    final start = points[e.pointer];
    if (start == null) return;
    if (e is PointerMoveEvent) {
      if (held) {
        if (e.pointer != primary) {
          fire('secondDrag', e.localPosition, e.delta);
          return;
        }
        if (!moved && (e.localPosition - first).distance >= slop) {
          moved = true;
          fire(second ? 'tapDrag' : 'holdDrag', e.localPosition);
        }
        if (moved) fire('move', e.localPosition, e.delta);
      } else if ((e.localPosition - start).distance >= slop) {
        if (second && !multi) {
          beginHold(true);
          moved = true;
          fire('move', e.localPosition, e.delta);
        } else {
          cancel();
        }
      }
      return;
    }
    if (e is PointerCancelEvent) {
      abort();
      return;
    }
    if (e is! PointerUpEvent) return;
    hold?.cancel();
    if (held) {
      if (e.pointer == primary) {
        fire('release', e.localPosition);
        held = false;
        moved = true;
      }
    } else if (!moved) {
      resolve(GestureDisposition.accepted);
      if (points.isEmpty) return;
      if (multi) {
        if (points.length == 1 && clock.elapsedMilliseconds < 300)
          fire('two', first);
      } else if (second) {
        if (settings['double'] == null || settings['double'] == 'repeat') {
          if (!sent) flush();
          fire('tap', e.localPosition);
        } else {
          fire('double', e.localPosition);
        }
      } else {
        previous = e.localPosition;
        sent = false;
        if (!exclusive) {
          fire('tap', previous);
          sent = true;
        }
        pending = Timer(Duration(milliseconds: interval), flush);
      }
    }
    if (points.remove(e.pointer) != null) stopTrackingPointer(e.pointer);
  }

  void cancel() {
    hold?.cancel();
    if (held) {
      held = false;
      fire('release', first);
    }
    final ids = points.keys.toList();
    points.clear();
    resolve(GestureDisposition.rejected);
    for (final id in ids) {
      stopTrackingPointer(id);
    }
  }

  @override
  void rejectGesture(int pointer) {
    if (points.containsKey(pointer)) cancel();
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}
  void abort() {
    pending?.cancel();
    pending = null;
    cancel();
  }

  @override
  void dispose() {
    abort();
    super.dispose();
  }
}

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
  Timer? hold, pending, comboExpiry, doubleExpiry;
  bool comboOpen = false, doubleOpen = false, combo = false, paired = false;
  Duration downTime = Duration.zero, lastUp = Duration.zero;
  int gap = 0;
  double distance = 0;
  int number(String key, int fallback) =>
      (settings[key] as num?)?.round() ?? fallback;
  bool get hasDouble =>
      settings['double'] != null && settings['double'] != 'repeat';
  int get comboMs => number('comboMs', number('interval', 100)).clamp(40, 300);
  int get doubleMs => number('doubleMs', number('interval', 250));
  Offset first = Offset.zero, previous = Offset.zero;
  int? primary;
  bool second = false, held = false, moved = false, multi = false, sent = false;
  final clock = Stopwatch();
  double get slop => number('slop', 8).toDouble();
  bool get hasCombo =>
      settings['tapHold'] != 'off' || settings['tapDrag'] != 'off';
  bool get exclusive =>
      settings['strategy'] == 'exclusive' ||
      settings['strategy'] != 'instant' && (hasCombo || hasDouble);
  int get interval {
    final wait = hasCombo || settings['strategy'] == 'exclusive' ? comboMs : 0;
    return hasDouble && doubleMs > wait ? doubleMs : wait;
  }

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
    if (points.isEmpty) {
      downTime = e.timeStamp;
      distance = 0;
      emit('down', e.localPosition, Offset.zero, 0);
    }
    startTrackingPointer(e.pointer, e.transform);
    points[e.pointer] = e.localPosition;
    if (points.length > 1) {
      if (!held && second && !sent) flush();
      multi = true;
      hold?.cancel();
      if (held) resolve(GestureDisposition.accepted);
      if (points.length > 2 ||
          e.timeStamp - downTime >
              Duration(milliseconds: number('twoGap', 100))) moved = true;
      return;
    }
    first = e.localPosition;
    primary = e.pointer;
    final near = pending != null &&
        (first - previous).distance <= number('pairSlop', 36);
    gap = near ? (e.timeStamp - lastUp).inMilliseconds : 0;
    combo = near && comboOpen && hasCombo;
    paired = near && doubleOpen && hasDouble;
    second = combo || paired;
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
            milliseconds: combo
                ? number(
                    'comboHoldMs',
                    number('holdMs',
                        ControlPadSettings.instance.holdDelay.inMilliseconds))
                : number('holdMs',
                    ControlPadSettings.instance.holdDelay.inMilliseconds)),
        () => beginHold(false));
  }

  void beginHold(bool drag) {
    hold?.cancel();
    if (points.isEmpty || multi || held) return;
    resolve(GestureDisposition.accepted);
    if (points.isEmpty) return;
    if (second && (!combo || settings[drag ? 'tapDrag' : 'tapHold'] == 'off')) {
      if (!sent) flush();
      second = false;
    }
    held = true;
    fire(second ? (drag ? 'tapDrag' : 'tapHold') : 'hold', first);
  }

  @override
  void handleEvent(PointerEvent e) {
    final start = points[e.pointer];
    if (start == null) return;
    if (e is PointerMoveEvent) {
      distance = (e.localPosition - start).distance;
      final dragSlop = number('dragSlop', 6);
      if (held) {
        if (e.pointer != primary) {
          fire('secondDrag', e.localPosition, e.delta);
          return;
        }
        if (!moved && (e.localPosition - first).distance >= dragSlop) {
          moved = true;
          fire(second ? 'tapDrag' : 'holdDrag', e.localPosition);
        }
        if (moved) fire('move', e.localPosition, e.delta);
      } else if (distance >=
          (combo && !multi && settings['tapDrag'] != 'off' ? dragSlop : slop)) {
        if (combo && !multi && settings['tapDrag'] != 'off') {
          beginHold(true);
          moved = true;
          fire('move', e.localPosition, e.delta);
        } else {
          if (second && !sent) flush();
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
        if (points.length == 1 &&
            e.timeStamp - downTime <=
                Duration(milliseconds: number('twoMs', 250)))
          fire('two', first);
      } else if (second) {
        if (!paired) {
          if (!sent) flush();
          fire('tap', e.localPosition);
        } else {
          fire('double', e.localPosition);
        }
      } else {
        previous = e.localPosition;
        lastUp = e.timeStamp;
        comboExpiry?.cancel();
        doubleExpiry?.cancel();
        comboOpen = hasCombo;
        doubleOpen = hasDouble;
        if (hasCombo)
          comboExpiry =
              Timer(Duration(milliseconds: comboMs), () => comboOpen = false);
        if (hasDouble)
          doubleExpiry =
              Timer(Duration(milliseconds: doubleMs), () => doubleOpen = false);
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
    comboExpiry?.cancel();
    doubleExpiry?.cancel();
    cancel();
  }

  @override
  void dispose() {
    abort();
    super.dispose();
  }
}

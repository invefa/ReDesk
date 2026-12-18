import 'package:flutter_hbb/models/gesture_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};

  String read(String key) => values[key] ?? '';

  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  group('TouchGestureSettings', () {
    test('uses the existing gestures when no options are saved', () {
      final settings = TouchGestureSettings();
      settings.load();

      expect(settings.scrollFingerCount, 2);
      expect(settings.scrollAxis, ScrollAxis.vertical);
      expect(settings.scrollInverted, isFalse);
      expect(settings.scrollSensitivity, 1.0);
      expect(settings.canUseTwoFingerCanvas, isTrue);
      expect(settings.tapAction, GestureTapAction.left);
      expect(settings.longPressAction, GestureLongPressAction.right);
    });

    test('loads saved choices and persists changes', () async {
      final store = _Store()
        ..values.addAll({
          'gesture-scroll-fingers': '4',
          'gesture-scroll-axis': 'horizontal',
          'gesture-scroll-invert': 'Y',
          'gesture-scroll-sensitivity': '1.5',
          'gesture-canvas-enabled': 'N',
          'gesture-tap-action': 'middle',
          'gesture-long-press-action': 'off',
        });
      final settings =
          TouchGestureSettings(reader: store.read, writer: store.write)..load();

      expect(settings.scrollFingerCount, 4);
      expect(settings.scrollAxis, ScrollAxis.horizontal);
      expect(settings.scrollInverted, isTrue);
      expect(settings.scrollSensitivity, 1.5);
      expect(settings.canvasGesturesEnabled, isFalse);
      expect(settings.tapAction, GestureTapAction.middle);
      expect(settings.longPressAction, GestureLongPressAction.off);

      await settings.setScrollFingers(2);
      await settings.setScrollAxis(ScrollAxis.both);
      await settings.setScrollInverted(false);
      await settings.setScrollSensitivity(2.0);
      await settings.setCanvasGesturesEnabled(true);
      await settings.setTapAction(GestureTapAction.right);
      await settings.setLongPressAction(GestureLongPressAction.middle);

      expect(store.values['gesture-scroll-fingers'], '2');
      expect(store.values['gesture-scroll-axis'], 'both');
      expect(store.values['gesture-scroll-invert'], 'N');
      expect(store.values['gesture-scroll-sensitivity'], '2.0');
      expect(store.values['gesture-canvas-enabled'], 'Y');
      expect(store.values['gesture-tap-action'], 'right');
      expect(store.values['gesture-long-press-action'], 'middle');
      expect(settings.canUseTwoFingerCanvas, isTrue);
    });

    test('invalid saved values fall back safely', () {
      final store = _Store()
        ..values.addAll({
          'gesture-scroll-fingers': '5',
          'gesture-scroll-axis': 'diagonal',
          'gesture-scroll-sensitivity': '99',
          'gesture-tap-action': 'back',
          'gesture-long-press-action': 'left',
        });
      final settings =
          TouchGestureSettings(reader: store.read, writer: store.write)..load();

      expect(settings.scrollFingerCount, 2);
      expect(settings.scrollAxis, ScrollAxis.vertical);
      expect(settings.scrollSensitivity, 3.0);
      expect(settings.tapAction, GestureTapAction.left);
      expect(settings.longPressAction, GestureLongPressAction.right);
    });

    test('restoreDefaults writes every option back', () async {
      final store = _Store();
      final settings =
          TouchGestureSettings(reader: store.read, writer: store.write);
      await settings.setScrollFingers(2);
      await settings.setScrollAxis(ScrollAxis.both);
      await settings.setScrollInverted(true);
      await settings.setScrollSensitivity(3.0);
      await settings.setCanvasGesturesEnabled(false);
      await settings.setTapAction(GestureTapAction.middle);
      await settings.setLongPressAction(GestureLongPressAction.off);

      await settings.restoreDefaults();

      expect(settings.scrollFingerCount, 2);
      expect(settings.scrollAxis, ScrollAxis.vertical);
      expect(settings.scrollInverted, isFalse);
      expect(settings.scrollSensitivity, 1.0);
      expect(settings.canUseTwoFingerCanvas, isTrue);
      expect(settings.tapAction, GestureTapAction.left);
      expect(settings.longPressAction, GestureLongPressAction.right);
    });
  });

  group('ScrollGestureAccumulator', () {
    ScrollStep? add(
      ScrollGestureAccumulator accumulator,
      Offset delta, {
      ScrollAxis axis = ScrollAxis.vertical,
      double sensitivity = 1.0,
      bool invert = false,
    }) =>
        accumulator.add(
          delta,
          axis: axis,
          sensitivity: sensitivity,
          invert: invert,
        );

    test('vertical scrolling emits wheel notches in the original direction',
        () {
      final accumulator = ScrollGestureAccumulator();
      expect(add(accumulator, const Offset(0, 3)), isNull);
      expect(add(accumulator, const Offset(0, 20)), isNull);
      final down = add(accumulator, const Offset(0, 1));
      expect(down?.x, 0);
      expect(down?.y, 1);

      final up = add(accumulator, const Offset(0, -24));
      expect(up?.x, 0);
      expect(up?.y, -1);
      accumulator.reset();
      expect(add(accumulator, const Offset(0, -24))?.y, -1);
    });

    test('invert reverses the emitted wheel direction', () {
      final accumulator = ScrollGestureAccumulator();
      expect(add(accumulator, const Offset(0, 24), invert: true)?.y, -1);
      expect(add(accumulator, const Offset(0, -24), invert: true)?.y, 1);
    });

    test('horizontal scrolling uses the horizontal wheel axis', () {
      final accumulator = ScrollGestureAccumulator();
      final right = add(
        accumulator,
        const Offset(24, 30),
        axis: ScrollAxis.horizontal,
      );
      expect(right?.x, -1);
      expect(right?.y, 0);

      final left = add(
        accumulator,
        const Offset(-24, -30),
        axis: ScrollAxis.horizontal,
        invert: true,
      );
      expect(left?.x, -1);
      expect(left?.y, 0);
    });

    test('vertical and horizontal modes ignore the other axis', () {
      final accumulator = ScrollGestureAccumulator();
      expect(add(accumulator, const Offset(30, 0)), isNull);
      expect(add(accumulator, const Offset(0, 30), axis: ScrollAxis.horizontal),
          isNull);
    });

    test('both axes locks to the dominant direction for the gesture', () {
      final accumulator = ScrollGestureAccumulator();
      expect(add(accumulator, const Offset(0, 24), axis: ScrollAxis.both),
          isNotNull);
      final verticalBacklog =
          add(accumulator, const Offset(0, 24), axis: ScrollAxis.both);
      expect(verticalBacklog?.x, 0);
      expect(verticalBacklog?.y, 1);
      expect(
          add(accumulator, const Offset(0, 2), axis: ScrollAxis.both), isNull);

      accumulator.reset();
      expect(
          add(accumulator, const Offset(24, 1), axis: ScrollAxis.both)?.x, -1);
      final horizontalBacklog =
          add(accumulator, const Offset(24, 0), axis: ScrollAxis.both);
      expect(horizontalBacklog?.x, -1);
      expect(horizontalBacklog?.y, 0);
      expect(
          add(accumulator, const Offset(2, 0), axis: ScrollAxis.both), isNull);
    });

    test('sensitivity changes the distance needed for one notch', () {
      final fast = ScrollGestureAccumulator();
      expect(add(fast, const Offset(0, 4), sensitivity: 2.0), isNull);
      expect(add(fast, const Offset(0, 8), sensitivity: 2.0)?.y, 1);

      final slow = ScrollGestureAccumulator();
      for (var i = 0; i < 11; i++) {
        expect(add(slow, const Offset(0, 4), sensitivity: 0.5), isNull);
      }
      expect(add(slow, const Offset(0, 4), sensitivity: 0.5)?.y, 1);
    });

    test('a fast drag emits several wheel steps proportionally', () {
      final accumulator = ScrollGestureAccumulator();
      final step = add(accumulator, const Offset(0, 72), sensitivity: 2.0);
      expect(step?.y, 6);
      expect(add(accumulator, const Offset(0, 11), sensitivity: 2.0), isNull);
    });
  });
}

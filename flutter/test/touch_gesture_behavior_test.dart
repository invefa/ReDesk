import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/remote_input.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/gesture_model.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

final _sessionId = UuidValue('00000000-0000-4000-8000-000000000002');

class _Store {
  final values = <String, String>{};

  String read(String key) => values[key] ?? '';

  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _Binding extends Fake implements RustdeskImpl {
  final pointerEvents = <String>[];

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

  @override
  Future<void> sessionSendPointer(
      {required UuidValue sessionId, required String msg, dynamic hint}) async {
    pointerEvents.add(msg);
  }
}

class _FfiModel extends Fake implements FfiModel {
  @override
  bool get touchMode => true;

  @override
  bool get isPeerAndroid => false;

  @override
  bool isPeerWindows = false;

  @override
  bool get isPeerMobile => false;

  @override
  late VirtualMouseMode virtualMouseMode = VirtualMouseMode(this);
}

class _Canvas extends Fake implements CanvasModel {
  final scales = <double>[];
  final pans = <Offset>[];

  @override
  bool get locked => false;

  @override
  void updateScale(double v, Offset focalPoint) => scales.add(v);

  @override
  void panX(double dx) => pans.add(Offset(dx, 0));

  @override
  void panY(double dy) => pans.add(Offset(0, dy));
}

class _Input extends Fake implements InputModel {
  final scrolls = <({int x, int y})>[];
  final taps = <MouseButtons>[];
  final mouseEvents = <(String, MouseButtons)>[];

  @override
  bool get keyboardPerm => true;

  @override
  bool get isViewCamera => false;

  @override
  bool shouldIgnoreTouchTap(Offset globalPosition) => false;

  @override
  Future<void> scrollTrackpadDelta(int y, {int x = 0}) async {
    scrolls.add((x: x, y: y));
  }

  @override
  Future<void> scroll(int y, {int x = 0}) async {
    scrolls.add((x: x, y: y));
  }

  @override
  Future<void> tap(MouseButtons button) async {
    taps.add(button);
  }

  @override
  Future<void> sendMouse(String type, MouseButtons button) async {
    mouseEvents.add((type, button));
  }

  @override
  Future<void> tapDown(MouseButtons button) async {
    taps.add(button);
  }

  @override
  Future<void> tapUp(MouseButtons button) async {
    taps.add(button);
  }
}

class _Cursor extends Fake implements CursorModel {
  @override
  bool isInRemoteRect(Offset offset) => true;

  @override
  bool shouldBlock(double x, double y) => false;

  @override
  Future<bool> move(double x, double y) async => true;

  @override
  ui.Image? get image => null;
}

class _Ffi extends Fake implements FFI {
  @override
  final SessionID sessionId = _sessionId;

  @override
  final ffiModel = _FfiModel();

  @override
  final _Canvas canvasModel = _Canvas();

  final input = _Input();

  @override
  final cursorModel = _Cursor();

  @override
  InputModel get inputModel => input;
}

Future<void> _pumpRegion(
  WidgetTester tester,
  TouchGestureSettings settings,
  _Ffi ffi,
) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: RawTouchGestureDetectorRegion(
        ffi: ffi,
        gestureSettings: settings,
        child: const SizedBox.expand(
          child: ColoredBox(color: Colors.black),
        ),
      ),
    ),
  ));
  await tester.pump();
}

Future<List<TestGesture>> _putFingers(WidgetTester tester, int count) async {
  final gestures = <TestGesture>[];
  for (var i = 0; i < count; i++) {
    gestures.add(await tester.startGesture(
      Offset(200.0 + i * 70, 300),
      pointer: i + 1,
    ));
    await tester.pump(i == 0
        ? kPressTimeout + const Duration(milliseconds: 10)
        : const Duration(milliseconds: 1));
  }
  return gestures;
}

Future<void> _liftFingers(
    WidgetTester tester, List<TestGesture> gestures) async {
  for (final gesture in gestures.reversed) {
    await gesture.up();
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  late bool wasMobile;
  late _Binding binding;

  setUp(() {
    wasMobile = isMobile;
    isMobile = true;
    binding = _Binding();
    platformFFI.setBindingForTesting(binding);
  });

  tearDown(() {
    isMobile = wasMobile;
  });

  TouchGestureSettings settingsFor(_Store store) =>
      TouchGestureSettings(reader: store.read, writer: store.write)..load();

  testWidgets('default four-finger swipe avoids three-finger screenshots',
      (tester) async {
    final settings = settingsFor(_Store());
    await settings.setScrollFingers(4);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);

    var fingers = await _putFingers(tester, 3);
    await fingers.first.moveBy(const Offset(0, 240));
    await tester.pump();
    expect(ffi.input.scrolls, isEmpty);
    await _liftFingers(tester, fingers);

    fingers = await _putFingers(tester, 4);
    await fingers.first.moveBy(const Offset(0, 180));
    await tester.pump();

    expect(ffi.input.scrolls, isNotEmpty, reason: 'dual two-finger scroll');
    expect(ffi.input.scrolls.first.x, 0);
    expect(ffi.input.scrolls.first.y, greaterThan(0));
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two-finger scroll leaves system three-finger swipe alone',
      (tester) async {
    final store = _Store();
    final settings = settingsFor(store);
    await settings.setScrollFingers(2);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);

    var fingers = await _putFingers(tester, 2);
    for (var step = 0; step < 12; step++) {
      await fingers.first.moveBy(const Offset(0, 12));
      await fingers.last.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 4));
    }
    await tester.pump(const Duration(milliseconds: 40));
    expect(ffi.input.scrolls, isNotEmpty);
    expect(binding.pointerEvents, isEmpty);
    expect(ffi.canvasModel.scales, isEmpty);
    await _liftFingers(tester, fingers);

    ffi.input.scrolls.clear();
    fingers = await _putFingers(tester, 2);
    for (var step = 0; step < 6; step++) {
      await fingers.first.moveBy(const Offset(-10, 0));
      await fingers.last.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 4));
    }
    await tester.pump(const Duration(milliseconds: 40));
    expect(ffi.canvasModel.scales, isNotEmpty,
        reason: 'dual two-finger pinch zoom');
    expect(ffi.input.scrolls, isEmpty);
    await _liftFingers(tester, fingers);

    ffi.input.scrolls.clear();
    fingers = await _putFingers(tester, 3);
    await fingers.first.moveBy(const Offset(0, 180));
    await tester.pump();
    expect(ffi.input.scrolls, isEmpty);
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'four-finger scroll ignores three fingers and honors axis settings',
      (tester) async {
    final store = _Store();
    final settings = settingsFor(store);
    await settings.setScrollFingers(4);
    await settings.setScrollAxis(ScrollAxis.horizontal);
    await settings.setScrollInverted(true);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);

    var fingers = await _putFingers(tester, 3);
    await fingers.first.moveBy(const Offset(240, 0));
    await tester.pump();
    expect(ffi.input.scrolls, isEmpty);
    await _liftFingers(tester, fingers);

    fingers = await _putFingers(tester, 4);
    await fingers.first.moveBy(const Offset(240, 0));
    await tester.pump();
    expect(ffi.input.scrolls, isNotEmpty);
    expect(ffi.input.scrolls.first.x, greaterThan(0));
    expect(ffi.input.scrolls.first.y, 0);
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('instant mode sends each tap on up', (tester) async {
    rdEffects.set('touchBindings', {'strategy': 'instant'});
    addTearDown(() => rdEffects.set('touchBindings', null));
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    for (int i = 1; i <= 2; i++) {
      await tester.tapAt(const Offset(300, 300));
      await tester.pump();
      expect(ffi.input.taps, List.filled(2 * i, MouseButtons.left));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(ffi.input.taps.length, 4);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('automatic single tap waits only for the combination window',
      (tester) async {
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 99));
    expect(ffi.input.taps, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(ffi.input.taps, [MouseButtons.left, MouseButtons.left]);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'tap drag accepts the configured distance and suppresses the first tap',
      (tester) async {
    rdEffects.set(
        'touchBindings', {'comboMs': 80, 'dragSlop': 4, 'comboHoldMs': 200});
    addTearDown(() => rdEffects.set('touchBindings', null));
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    const point = Offset(300, 300);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 70));
    final drag = await tester.startGesture(point);
    await drag.moveBy(const Offset(5, 0));
    await tester.pump();
    expect(ffi.input.mouseEvents, [('down', MouseButtons.left)]);
    await drag.up();
    await tester.pumpAndSettle();
    expect(ffi.input.taps, isEmpty);
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.left));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'longer double click interval does not extend the tap hold window',
      (tester) async {
    rdEffects.set('touchBindings',
        {'comboMs': 60, 'doubleMs': 200, 'double': 'middle', 'holdMs': 120});
    addTearDown(() => rdEffects.set('touchBindings', null));
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 100));
    final hold = await tester.startGesture(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 130));
    await hold.up();
    await tester.pump();
    expect(ffi.input.mouseEvents, isEmpty);
    expect(ffi.input.taps, [
      MouseButtons.left,
      MouseButtons.left,
      MouseButtons.right,
      MouseButtons.right
    ]);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('tap then hold releases the held button once on cancel',
      (tester) async {
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    await tester.tapAt(const Offset(300, 300));
    final hold = await tester.startGesture(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(ffi.input.mouseEvents, [('down', MouseButtons.left)]);
    expect(ffi.input.taps, isEmpty);
    await hold.cancel();
    await tester.pump();
    expect(ffi.input.mouseEvents,
        [('down', MouseButtons.left), ('up', MouseButtons.left)]);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'two fingers and an exclusive double binding do not leak a left tap',
      (tester) async {
    rdEffects.set('touchBindings', {'double': 'middle'});
    addTearDown(() => rdEffects.set('touchBindings', null));
    final ffi = _Ffi();
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump();
    expect(ffi.input.taps, isEmpty);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump();
    expect(ffi.input.taps, [MouseButtons.wheel, MouseButtons.wheel]);
    ffi.input.taps.clear();
    await _liftFingers(tester, await _putFingers(tester, 2));
    expect(ffi.input.taps, [MouseButtons.right, MouseButtons.right]);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('tap and long press use configured mouse buttons',
      (tester) async {
    final store = _Store();
    final settings = settingsFor(store);
    await settings.setTapAction(GestureTapAction.right);
    await settings.setLongPressAction(GestureLongPressAction.middle);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);

    await tester.tapAt(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(ffi.input.taps, [MouseButtons.right, MouseButtons.right]);

    ffi.input.taps.clear();
    final hold = await tester.startGesture(const Offset(320, 320));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await hold.up();
    await tester.pump();
    expect(ffi.input.taps, contains(MouseButtons.wheel));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('uneven parallel two-finger drag scrolls without zooming',
      (tester) async {
    final settings = settingsFor(_Store());
    await settings.setScrollFingers(2);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);
    final fingers = await _putFingers(tester, 2);
    for (var step = 0; step < 12; step++) {
      await fingers.first.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 3));
      await fingers.last.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 3));
    }
    await tester.pump(const Duration(milliseconds: 30));
    expect(ffi.input.scrolls, isNotEmpty);
    expect(ffi.canvasModel.scales, isEmpty);
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('slow contraction with focal drift can reverse without lifting',
      (tester) async {
    final settings = settingsFor(_Store());
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);
    final fingers = await _putFingers(tester, 2);
    for (var i = 0; i < 22; i++) {
      await fingers.first.moveBy(const Offset(1, 0.5));
      await fingers.last.moveBy(const Offset(-1, 0.5));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(ffi.canvasModel.scales, contains(lessThan(1.0)));
    expect(ffi.input.scrolls, isEmpty);
    await fingers.last.moveBy(const Offset(8, 0));
    await tester.pump();
    expect(ffi.canvasModel.scales.last, greaterThan(1));
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Windows slow drags emit partial wheel units and stay locked during a pinch',
      (tester) async {
    final ffi = _Ffi();
    (ffi.ffiModel as _FfiModel).isPeerWindows = true;
    await _pumpRegion(tester, settingsFor(_Store()), ffi);
    final fingers = await _putFingers(tester, 2);
    for (final finger in fingers) {
      await finger.moveBy(const Offset(0, 2));
    }
    await tester.pump();
    expect(ffi.input.scrolls, isNotEmpty);
    ffi.input.scrolls.clear();
    for (var i = 0; i < 20; i++) {
      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, 1));
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(ffi.input.scrolls.length, greaterThanOrEqualTo(20));
    expect(ffi.input.scrolls.every((e) => e.y > 0 && e.y < 10), isTrue);
    expect(ffi.canvasModel.scales, isEmpty);
    for (var i = 0; i < 10; i++) {
      await fingers.first.moveBy(const Offset(2, 0));
      await fingers.last.moveBy(const Offset(-2, 0));
      await tester.pump();
    }
    expect(ffi.canvasModel.scales, isEmpty);
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('canvas gesture switch controls two-finger scaling',
      (tester) async {
    final settings = settingsFor(_Store());
    await settings.setScrollFingers(4);
    await settings.setCanvasGesturesEnabled(false);
    final ffi = _Ffi();
    await _pumpRegion(tester, settings, ffi);

    var fingers = await _putFingers(tester, 2);
    await fingers.first.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(binding.pointerEvents, isEmpty);
    expect(ffi.canvasModel.scales, isEmpty);
    await _liftFingers(tester, fingers);

    await settings.setCanvasGesturesEnabled(true);
    await tester.pump();
    binding.pointerEvents.clear();
    fingers = await _putFingers(tester, 2);
    await fingers.first.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(ffi.canvasModel.scales, isNotEmpty);
    expect(binding.pointerEvents, isEmpty);
    await _liftFingers(tester, fingers);
    await tester.pumpWidget(const SizedBox());
  });
}

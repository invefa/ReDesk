import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'package:flutter_hbb/mobile/widgets/floating_control_pad.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Input extends Fake implements InputModel {
  final taps = <MouseButtons>[];
  final mouseEvents = <(String, MouseButtons)>[];
  final scrolls = <int>[];

  @override
  Future<void> tap(MouseButtons button) async => taps.add(button);

  @override
  Future<void> sendMouse(String type, MouseButtons button) async =>
      mouseEvents.add((type, button));

  @override
  Future<void> scroll(int y, {int x = 0}) async => scrolls.add(y);
}

class _FfiModel extends Fake implements FfiModel {
  @override
  bool get isPeerAndroid => false;
  @override
  bool get isPeerWindows => false;
}

class _Cursor extends Fake implements CursorModel {
  final rects = <Rect>[];

  @override
  void addBlockedRect(Rect rect) => rects.add(rect);

  @override
  void removeBlockedRect(Rect rect) => rects.remove(rect);
}

class _Ffi extends Fake implements FFI {
  _Ffi() {
    inputModel = input;
  }

  final input = _Input();
  late final InputModel inputModel;
  final FfiModel ffiModel = _FfiModel();
  final CursorModel cursorModel = _Cursor();
}

void main() {
  testWidgets('control pad buttons send clicks, wheel and drag lock',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.setEnabled(true);
    await settings.restoreDefaults();
    await settings.setEnabled(true);
    final ffi = _Ffi();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body:
            Stack(children: [FloatingControlPad(ffi: ffi, settings: settings)]),
      ),
    ));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('mouse-left')));
    await tester.tap(find.byKey(const ValueKey('mouse-right')));
    await tester.tap(find.byKey(const ValueKey('mouse-middle')));
    await tester.pump();
    expect(ffi.input.taps,
        [MouseButtons.left, MouseButtons.right, MouseButtons.wheel]);

    final scrollPress = await tester
        .startGesture(tester.getCenter(find.byIcon(Icons.keyboard_arrow_up)));
    await tester.pump(const Duration(milliseconds: 230));
    await scrollPress.up();
    await tester.pump();
    expect(ffi.input.scrolls.length, greaterThanOrEqualTo(3));
    expect(ffi.input.scrolls.every((value) => value > 0), isTrue);

    await tester.tap(find.byIcon(Icons.pan_tool_alt));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('down', MouseButtons.left));
    await tester.tap(find.byIcon(Icons.pan_tool_alt));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.left));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each icon button moves and persists independently',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.setEnabled(true);
    final ffi = _Ffi();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body:
            Stack(children: [FloatingControlPad(ffi: ffi, settings: settings)]),
      ),
    ));
    await tester.pump();

    expect(find.byKey(const ValueKey('mouse-left')), findsOneWidget);
    final otherBefore = settings.buttonPositionAt(1);
    final before = tester.getTopLeft(find.byKey(const ValueKey('mouse-left')));
    await tester.drag(
        find.byKey(const ValueKey('mouse-left')), const Offset(-150, 35));
    await tester.pump();
    final after = tester.getTopLeft(find.byKey(const ValueKey('mouse-left')));
    expect(after.dx, lessThan(before.dx));
    expect(after.dy, greaterThan(before.dy));
    expect(settings.buttonPositionAt(0).dx, lessThan(1));
    expect(settings.buttonPositionAt(1), otherBefore);
    expect(store.values.containsKey('pad-button-position-0'), isTrue);
    await settings.restoreDefaults();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('control pad button does not leak taps to the canvas below',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.setEnabled(true);
    final ffi = _Ffi();
    var canvasPointerDown = 0;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => canvasPointerDown++,
              child: const ColoredBox(color: Colors.white),
            ),
          ),
          FloatingControlPad(ffi: ffi, settings: settings),
        ]),
      ),
    ));
    await tester.pump();
    expect((ffi.cursorModel as _Cursor).rects, isNotEmpty);
    await tester.tap(find.byKey(const ValueKey('mouse-left')));
    await tester.pump();
    expect(canvasPointerDown, 0);
    expect(ffi.input.taps, [MouseButtons.left]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'rotation separates the wheel, preserves positions and scrolls both ways',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.setEnabled(true);
    await settings.setButtonPosition(0, 0.8, 0.45);
    await settings.setButtonPosition(1, 0.8, 0.45);
    final ffi = _Ffi();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final left = find.byKey(const ValueKey('mouse-left'));
    final initial = tester.getCenter(left);
    for (final size in [
      const Size(360, 780),
      const Size(780, 360),
      const Size(600, 260)
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final rects = (ffi.cursorModel as _Cursor).rects;
      expect(rects, hasLength(5));
      for (final r in rects) {
        expect(r.intersect(Offset.zero & size), r);
        expect(
            rects.where((other) => other != r && r.overlaps(other)), isEmpty);
      }
    }
    final wheel = find.bySemanticsLabel('Scroll');
    expect(tester.getCenter(wheel).dx, lessThan(100));
    await tester.drag(wheel, const Offset(0, -50));
    await tester.pump();
    expect(ffi.input.scrolls.last, greaterThan(0));
    await tester.drag(wheel, const Offset(0, 50));
    await tester.pump();
    expect(ffi.input.scrolls.last, lessThan(0));
    await tester.drag(left, const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(store.values.containsKey('pad-landscape-position-0'), isTrue);
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpAndSettle();
    expect(tester.getCenter(left), initial);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('independent floating buttons leave the canvas pixels unchanged',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.setEnabled(true);
    final ffi = _Ffi();
    final boundaryKey = GlobalKey();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFFF4F7FB))),
            FloatingControlPad(ffi: ffi, settings: settings),
          ]),
        ),
      ),
    ));
    await tester.pump();
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    int redAt(int x, int y) => bytes![(y * 400 + x) * 4];
    expect(redAt(4, 4), 0xF4);
    expect(redAt(200, 700), 0xF4);
    final center = tester.getCenter(find.byKey(const ValueKey('mouse-left')));
    final buttonRed = redAt(center.dx.round(), center.dy.round() + 5);
    expect(buttonRed, lessThan(80));
    await tester.pumpWidget(const SizedBox());
  });
}

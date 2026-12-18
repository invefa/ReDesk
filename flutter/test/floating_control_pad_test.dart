import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/floating_control_pad.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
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
}

class _Ffi extends Fake implements FFI {
  _Ffi() {
    inputModel = input;
  }

  final input = _Input();
  late final InputModel inputModel;
  final FfiModel ffiModel = _FfiModel();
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
        body: Stack(children: [
          FloatingControlPad(ffi: ffi, settings: settings)
        ]),
      ),
    ));
    await tester.pump();

    await tester.tap(find.text('L'));
    await tester.tap(find.text('R'));
    await tester.tap(find.text('M'));
    await tester.pump();
    expect(ffi.input.taps,
        [MouseButtons.left, MouseButtons.right, MouseButtons.wheel]);

    final scrollPress =
        await tester.startGesture(tester.getCenter(find.text('^')));
    await tester.pump(const Duration(milliseconds: 230));
    await scrollPress.up();
    await tester.pump();
    expect(ffi.input.scrolls.length, greaterThanOrEqualTo(3));
    expect(ffi.input.scrolls.every((value) => value > 0), isTrue);

    await tester.tap(find.text('D'));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('down', MouseButtons.left));
    await tester.tap(find.text('D'));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.left));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('control pad can collapse and snap when dragged', (tester) async {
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
        body: Stack(children: [
          FloatingControlPad(ffi: ffi, settings: settings)
        ]),
      ),
    ));
    await tester.pump();

    expect(find.text('L'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pump();
    expect(find.text('L'), findsNothing);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    expect(find.text('L'), findsOneWidget);

    await tester.drag(find.text('ReDesk'), const Offset(-160, 30));
    await tester.pumpAndSettle();
    expect(settings.xFraction, 0);
    expect(store.values['pad-x-fraction'], '0.0000');
    await settings.restoreDefaults();
    await tester.pumpWidget(const SizedBox());
  });
}

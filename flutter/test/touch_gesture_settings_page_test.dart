import 'package:flutter/material.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/gesture_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/mobile/pages/touch_gesture_settings_page.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};

  String read(String key) => values[key] ?? '';

  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
}

void main() {
  setUp(() {
    platformFFI.setBindingForTesting(_Binding());
  });

  testWidgets('scroll finger count is selectable and persists', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store();
    final settings =
        TouchGestureSettings(reader: store.read, writer: store.write)..load();
    await tester.pumpWidget(MaterialApp(
      home: TouchGestureSettingsPage(settings: settings),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Three fingers'), findsOneWidget);
    expect(
        find.text(
            'Choose how many fingers swipe to send the mouse wheel. Pick a finger count your phone does not reserve for system gestures.'),
        findsOneWidget);
    await tester.tap(find.text('Scroll gesture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Two fingers'));
    await tester.pumpAndSettle();

    expect(settings.scrollFingerCount, 2);
    expect(store.values['gesture-scroll-fingers'], '2');
    expect(find.text('Two fingers'), findsOneWidget);
    expect(
        find.text(
            'Two-finger canvas gestures are paused while two fingers are used for scrolling.'),
        findsOneWidget);

    await tester.tap(find.text('Scroll gesture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Four fingers'));
    await tester.pumpAndSettle();
    expect(settings.scrollFingerCount, 4);
    expect(store.values['gesture-scroll-fingers'], '4');
    expect(find.text('Four fingers'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('direction, speed, actions and canvas switch are editable',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store();
    final settings =
        TouchGestureSettings(reader: store.read, writer: store.write)..load();
    await tester.pumpWidget(MaterialApp(
      home: TouchGestureSettingsPage(settings: settings),
    ));
    await tester.pumpAndSettle();

    expect(
        find.text(
            'Long press applies when controlling a desktop. Android devices keep native long-press dragging.'),
        findsOneWidget);

    Future<void> chooseTile(String tile, String option) async {
      await tester.tap(find.text(tile));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(SimpleDialog),
        matching: find.text(option),
      ));
      await tester.pumpAndSettle();
    }

    await chooseTile('Scroll direction', 'Reverse');
    expect(settings.scrollInverted, isTrue);
    await chooseTile('Scroll axis', 'Both axes');
    expect(settings.scrollAxis, ScrollAxis.both);
    await chooseTile('Scroll speed', '1.5x');
    expect(settings.scrollSensitivity, 1.5);
    await chooseTile('One-Finger Tap', 'Right Mouse');
    expect(settings.tapAction, GestureTapAction.right);
    await chooseTile('Long press', 'Middle Mouse');
    expect(settings.longPressAction, GestureLongPressAction.middle);

    await tester.tap(find.text('Two-finger move and zoom'));
    await tester.pumpAndSettle();
    expect(settings.canvasGesturesEnabled, isFalse);
    expect(store.values['gesture-canvas-enabled'], 'N');
    await tester.tap(find.text('Two-finger move and zoom'));
    await tester.pumpAndSettle();
    expect(settings.canvasGesturesEnabled, isTrue);

    await tester.tap(find.text('Restore defaults'));
    await tester.pumpAndSettle();
    expect(settings.scrollFingerCount, 3);
    expect(settings.scrollAxis, ScrollAxis.vertical);
    expect(settings.scrollInverted, isFalse);
    expect(settings.scrollSensitivity, 1.0);
    expect(settings.tapAction, GestureTapAction.left);
    expect(settings.longPressAction, GestureLongPressAction.right);
    expect(settings.canvasGesturesEnabled, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}

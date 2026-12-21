import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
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

  Future<TouchGestureSettings> pumpPage(
    WidgetTester tester,
    _Store store, {
    Size size = const Size(800, 2600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings =
        TouchGestureSettings(reader: store.read, writer: store.write)..load();
    await tester.pumpWidget(MaterialApp(
      home: TouchGestureSettingsPage(
        settings: settings,
      ),
    ));
    await tester.pumpAndSettle();
    return settings;
  }

  testWidgets('recommended scroll default and finger choices persist',
      (tester) async {
    final store = _Store();
    final settings = await pumpPage(tester, store);

    expect(find.text('Two fingers'), findsOneWidget);
    await tester.tap(find.text('Scroll gesture'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.text('Two fingers'),
    ));
    await tester.pumpAndSettle();

    expect(settings.scrollFingerCount, 2);
    expect(store.values['gesture-scroll-fingers'], '2');
    expect(find.text('Two fingers'), findsOneWidget);
    expect(
        find.text(
            'With two-finger scrolling selected, parallel movement scrolls while a pinch zooms the canvas.'),
        findsOneWidget);

    await tester.ensureVisible(find.text('Scroll gesture'));
    await tester.tap(find.text('Scroll gesture'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.text('Four fingers'),
    ));
    await tester.pumpAndSettle();
    expect(settings.scrollFingerCount, 4);
    expect(store.values['gesture-scroll-fingers'], '4');
    expect(find.text('Four fingers'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('direction, speed, actions and canvas switch are editable',
      (tester) async {
    final store = _Store();
    final settings = await pumpPage(tester, store);

    expect(find.text('One-Finger Tap'), findsNothing);
    expect(find.text('Long press'), findsNothing);
    addTearDown(() => rdEffects.set('mouseBindings', null));

    Future<void> chooseTile(String tile, String option) async {
      await tester.ensureVisible(find.text(tile));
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
    await tester.tap(find.text('画面手势'));
    await tester.pumpAndSettle();
    for (final pair in {'单击': '右键', '长按': '中键'}.entries) {
      await tester.tap(find.text(pair.key));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pair.value).last);
      await tester.pumpAndSettle();
    }
    expect(
        rdEffects.option('mouseBindings'), {'tap': 'right', 'hold': 'middle'});
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Two-finger move and zoom'));
    await tester.tap(find.text('Two-finger move and zoom'));
    await tester.pumpAndSettle();
    expect(settings.canvasGesturesEnabled, isFalse);
    expect(store.values['gesture-canvas-enabled'], 'N');
    await tester.tap(find.text('Two-finger move and zoom'));
    await tester.pumpAndSettle();
    expect(settings.canvasGesturesEnabled, isTrue);

    await tester.ensureVisible(find.text('Restore defaults'));
    await tester.tap(find.text('Restore defaults'));
    await tester.pumpAndSettle();
    expect(settings.scrollInverted, isTrue);
    await tester.tap(find.text('恢复'));
    await tester.pumpAndSettle();
    expect(settings.scrollFingerCount, 2);
    expect(settings.scrollAxis, ScrollAxis.vertical);
    expect(settings.scrollInverted, isFalse);
    expect(settings.scrollSensitivity, 1.0);
    expect(settings.tapAction, GestureTapAction.left);
    expect(settings.longPressAction, GestureLongPressAction.right);
    expect(settings.canvasGesturesEnabled, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('narrow dark settings keep the pointer control usable',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: const TouchGestureSettingsPage(section: '画面与显示')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Slider), findsWidgets);
  });
}

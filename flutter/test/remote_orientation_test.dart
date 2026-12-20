import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/mobile/widgets/remote_orientation_button.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/remote_orientation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('toggle switches between landscape and portrait', () {
    expect(nextRemoteOrientation(Orientation.portrait),
        RemoteOrientation.landscape);
    expect(nextRemoteOrientation(Orientation.landscape),
        RemoteOrientation.portrait);
  });

  test('orientation requests reach the platform channel', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await applyRemoteOrientation(RemoteOrientation.landscape);
    await applyRemoteOrientation(RemoteOrientation.portrait);
    await applyRemoteOrientation(RemoteOrientation.system);

    expect(calls.map((call) => call.method),
        everyElement('SystemChrome.setPreferredOrientations'));
    expect(calls.map((call) => call.arguments), [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
      ['DeviceOrientation.portraitUp'],
      <String>[],
    ]);
  });

  testWidgets('icon button requests landscape then portrait', (tester) async {
    platformFFI.setBindingForTesting(_Binding());
    const android = MethodChannel('mChannel');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(android, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(android, null));
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        calls.add(call);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Widget appFor(Size size) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size),
            child: const Scaffold(body: RemoteOrientationButton()),
          ),
        );

    await tester.pumpWidget(appFor(const Size(400, 800)));
    expect(find.byIcon(Icons.stay_current_landscape), findsOneWidget);
    await tester.tap(find.byType(RemoteOrientationButton));
    await tester.pump();
    expect(calls.single.method, 'remote_sensor_landscape');

    await tester.pumpWidget(appFor(const Size(800, 400)));
    expect(find.byIcon(Icons.stay_current_portrait), findsOneWidget);
    await tester.tap(find.byType(RemoteOrientationButton));
    await tester.pump();
    expect(calls, hasLength(2));
    expect(calls.last.arguments, ['DeviceOrientation.portraitUp']);
    await applyRemoteOrientation(RemoteOrientation.system);
    expect(calls.last.method, 'SystemChrome.setPreferredOrientations');
    expect(calls.last.arguments, isEmpty);
  });
}

import 'dart:io' show Directory, File;
import 'dart:ffi' show Abi;
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/mobile/pages/redesk_about.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pub_semver/pub_semver.dart';

class _Options extends Fake implements RustdeskImpl {
  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
}

void main() {
  setUp(() => platformFFI.setBindingForTesting(_Options()));
  test('mobile Text literals use the English catalog', () {
    setRdLanguage('en', 'en');
    addTearDown(() => setRdLanguage('zh-cn', 'zh_CN'));
    final literal =
        RegExp(r'''(?<![\w])Text\(\s*['"]([^'"\n]*[一-龥][^'"\n]*)['"]''');
    final translated =
        RegExp(r'''rdText\(\s*['"]([^'"\n]*[一-龥][^'"\n]*)['"]\s*\)''');
    final missing = <String>{};
    for (final file in Directory('lib/mobile')
        .listSync(recursive: true)
        .whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final match in literal.allMatches(source)) {
        missing.add('${file.path} ${match[1]}');
      }
      for (final match in translated.allMatches(source)) {
        final key = match[1]!;
        if (rdText(key) == key) missing.add('${file.path} $key');
      }
    }
    expect(missing, isEmpty);
  });
  test('language preference overrides system locale and selects release notes',
      () {
    addTearDown(() => setRdLanguage('zh-cn', 'zh_CN'));
    setRdLanguage('en', 'zh_CN');
    expect(rdText('软件更新'), 'Software update');
    expect(rdText('my layout'), 'my layout');
    expect(updateNotes({'body': '中文<!-- en -->English'}, english: rdEnglish),
        'English');
    setRdLanguage('zh-cn', 'en_US');
    expect(rdText('软件更新'), '软件更新');
    expect(updateNotes({'body': '中文<!-- en -->English'}, english: rdEnglish),
        '中文');
  });
  test('update requires a matching package and SHA-256 from the release', () {
    final version = Version.parse('1.9.0');
    final file = 'ReDesk-1.9.0-x86_64.apk';
    final asset = <String, dynamic>{'name': file, 'size': 512};
    final release = {
      'assets': [asset]
    };
    expect(updateRequest(release, version, Abi.androidX64), isNull);
    asset['digest'] = 'sha256:abc';
    expect(updateRequest(release, version, Abi.androidX64), isNull);
    asset['digest'] = 'sha256:' + 'f' * 64;
    expect(updateRequest(release, version, Abi.androidArm64), isNull);
    expect(updateRequest(release, version, Abi.androidX64),
        {'file': file, 'version': '1.9.0', 'size': 512, 'hash': 'f' * 64});
  });
  testWidgets('resume a completed download and request system confirmation',
      (tester) async {
    final calls = <String>[];
    const channel = MethodChannel('redesk/update');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return {
        'state': const {
          'status': 'verify',
          'verify': 'ready',
          'install': 'permission'
        }[call.method],
        'version': '1.9.0'
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => checkReDesk(context),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(calls, ['status', 'verify']);
    await tester.tap(find.text('安装更新'));
    await tester.pumpAndSettle();
    expect(calls.last, 'install');
    expect(find.textContaining('授权后'), findsOneWidget);
  });

  testWidgets(
      'a queued transfer can be cancelled or downloaded in the foreground',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    setRdLanguage('en', 'en_US');
    addTearDown(() => setRdLanguage('zh-cn', 'zh_CN'));
    const channel = MethodChannel('redesk/update');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return {
        'state': call.method == 'cancel' ? 'failed' : 'waiting',
        'size': 30000000,
        'bytes': 1432204,
        'version': '1.9.0'
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => checkReDesk(context),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Waiting for network'), findsOneWidget);
    expect(find.text('Download in this page'), findsOneWidget);
    expect(find.text('Download update'), findsNothing);
    await tester.tap(find.text('Cancel download'));
    await tester.pump();
    expect(calls.last, 'cancel');
    await tester.pumpWidget(const SizedBox());
  });

  test('public releases supersede development builds in channel order', () {
    final versions = [
      '1.8.0-beta.4',
      '1.8.0-beta.4.dev.26',
      '1.8.0-beta.5',
      '1.8.0-beta.10',
      '1.8.0-rc.1',
      '1.8.0-rc.1.dev.39',
      '1.8.0',
      '1.8.1-0.dev.41',
      '1.8.1-beta.1'
    ].map(Version.parse).toList();
    expect(versions.reversed.toList()..sort(), versions);
    final releases = [
      {'tag_name': 'v1.8.0-rc.1', 'prerelease': true},
      {'tag_name': 'v1.8.0-beta.5'},
      {'tag_name': 'v1.9.0', 'draft': true},
      {'tag_name': 'v1.8.1-0.dev.41'},
      {'tag_name': 'v1.9.0-beta.2'},
      {'tag_name': 'v1.8.0'},
    ];
    expect(
        newestReDeskRelease(versions[1], releases.take(4), preview: true)
            ?.version,
        versions[4]);
    expect(newestReDeskRelease(versions[1], releases, preview: false)?.version,
        versions[6]);
    expect(newestReDeskRelease(versions[6], releases, preview: false), isNull);
  });
  test('prefer current ARM64 asset and support both historical ABIs', () {
    final version = Version.parse('1.8.0-beta.4');
    final assets = [
      {'name': 'ReDesk-$version-arm64-v8a.apk'},
      {'name': 'ReDesk-$version-x86_64.apk'}
    ];
    final release = {'assets': assets};
    expect(
        reDeskAsset(release, version, Abi.androidArm64), assets.first['name']);
    expect(reDeskAsset(release, version, Abi.androidX64), assets.last['name']);
    assets.add({'name': 'ReDesk-$version-arm64.apk'});
    expect(
        reDeskAsset(release, version, Abi.androidArm64), assets.last['name']);
    expect(reDeskAsset(release, version, Abi.androidArm), isNull);
  });
  testWidgets('tap shows channel and long press copies build details',
      (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: AboutBrand('1.8.0', preview: false))));
    final label = find.text('ReDesk 1.8.0');
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(find.textContaining('稳定版'), findsOneWidget);
    await tester.longPress(label);
    await tester.pump();
    expect(copied, contains('ReDesk 1.8.0'));
    expect(copied, contains('稳定版'));
  });
}

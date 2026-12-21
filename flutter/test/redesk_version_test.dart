import 'dart:ffi';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/mobile/pages/redesk_about.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pub_semver/pub_semver.dart';

void main() {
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

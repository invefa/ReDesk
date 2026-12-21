import 'dart:convert';
import 'dart:ffi';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../common.dart';
import '../../consts.dart';
import '../../models/platform_model.dart';
import '../widgets/rd_ui.dart';
import '../ui/effects.dart';

const _repo = 'https://github.com/invefa/ReDesk';
const _channel = 'redesk-release-channel';
const _ignored = 'redesk-skipped-release';
bool get _beta => bind.mainGetLocalOption(key: _channel) != 'stable';
bool _checking = false;
Future<void> _open(BuildContext context, String path) async {
  try {
    if (await launchUrl(Uri.parse('$_repo/$path'),
        mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  if (context.mounted)
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('无法打开链接，请检查浏览器设置')));
}

({Version version, Map release})? newestReDeskRelease(
    Version current, Iterable releases,
    {required bool preview}) {
  final pattern = RegExp(r'^v[0-9]+[.][0-9]+[.][0-9]+(-(beta|rc)[.][0-9]+)?$');
  ({Version version, Map release})? best;
  for (final item in releases.whereType<Map>()) {
    final tag = item['tag_name'];
    if (item['draft'] == true || tag is! String || !pattern.hasMatch(tag))
      continue;
    final candidate = Version.parse(tag.substring(1));
    if (!preview && (item['prerelease'] == true || candidate.isPreRelease))
      continue;
    if (candidate > (best?.version ?? current))
      best = (version: candidate, release: item);
  }
  return best;
}

String? reDeskAsset(Map release, Version version, Abi abi) {
  final names = (release['assets'] as List? ?? const [])
      .whereType<Map>()
      .map((a) => a['name'])
      .toSet();
  final targets = switch (abi) {
    Abi.androidArm64 => ['arm64', 'arm64-v8a'],
    Abi.androidX64 => ['x86_64'],
    _ => <String>[]
  };
  for (final arch in targets) {
    final name = 'ReDesk-$version-$arch.apk';
    if (names.contains(name)) return name;
  }
  return null;
}

Future<void> checkReDesk(BuildContext context, {bool automatic = false}) async {
  if (_checking) return;
  _checking = true;
  void notify(String message) {
    if (!automatic && context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  try {
    final current = Version.parse((await PackageInfo.fromPlatform()).version);
    final response = await http.get(
        Uri.https('api.github.com', '/repos/invefa/ReDesk/releases'),
        headers: {
          'User-Agent': 'ReDesk-Android'
        }).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      notify('暂时无法查询 GitHub Releases');
      return;
    }
    final result = newestReDeskRelease(
        current, jsonDecode(utf8.decode(response.bodyBytes)) as List,
        preview: _beta);
    if (result == null) {
      notify('当前已是所选渠道的最新版本');
      return;
    }
    final newest = result.version;
    final release = result.release;
    if (!context.mounted ||
        (automatic &&
            (bind.mainGetLocalOption(key: _ignored) == newest.toString() ||
                ModalRoute.of(context)?.isCurrent != true))) return;
    final file = reDeskAsset(release, newest, Abi.current());
    final arch =
        Abi.current() == Abi.androidArm64 ? 'ARM64' : Abi.current().toString();
    final date = (release['published_at'] as String).split('T').first;
    final body = release['body'] ?? '';
    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text('ReDesk $newest'),
                content: Text('$date · $arch\n\n$body'),
                actions: [
                  TextButton(
                      onPressed: () {
                        bind.mainSetLocalOption(
                            key: _ignored, value: newest.toString());
                        Navigator.pop(ctx);
                      },
                      child: const Text('忽略此版本')),
                  TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _open(
                            context,
                            file != null
                                ? 'releases/download/v$newest/$file'
                                : 'releases/tag/v$newest');
                      },
                      child: Text(file != null ? '下载安装包' : '查看发布页'))
                ]));
  } catch (_) {
    notify('检查更新失败，请稍后重试');
  } finally {
    _checking = false;
  }
}

class ReDeskAbout extends StatefulWidget {
  const ReDeskAbout({super.key});
  @override
  State<ReDeskAbout> createState() => _AboutState();
}

class _AboutState extends State<ReDeskAbout> {
  bool beta = _beta;
  bool automatic = mainGetLocalBoolOptionSync(kOptionEnableCheckUpdate);
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('关于 ReDesk')),
      body: ListView(children: [
        const SizedBox(height: 16),
        AboutBrand(version, preview: beta),
        RdSection('版本', [
          RdTile(Icons.system_update, '检查更新', () => checkReDesk(context)),
          RdSwitchTile(
              title: const Text('启动时检查更新'),
              value: automatic,
              onChanged: (v) async {
                await mainSetLocalBoolOption(kOptionEnableCheckUpdate, v);
                if (mounted) setState(() => automatic = v);
              }),
          RdSwitchTile(
              title: const Text('接收预览版'),
              value: beta,
              onChanged: (v) async {
                await bind.mainSetLocalOption(
                    key: _channel, value: v ? 'beta' : 'stable');
                if (mounted) setState(() => beta = v);
              }),
          RdTile(Icons.history, '更新日志', () => _open(context, 'releases'))
        ]),
        RdSection('项目', [
          for (final item in [
            (Icons.code, 'GitHub 仓库', ''),
            (Icons.feedback_outlined, '问题反馈', 'issues'),
            (
              Icons.privacy_tip_outlined,
              '隐私与数据',
              'blob/master/docs/PRIVACY.md'
            ),
            (Icons.description_outlined, 'AGPL v3', 'blob/master/LICENCE')
          ])
            RdTile(item.$1, item.$2, () => _open(context, item.$3)),
          RdTile(
              Icons.article_outlined,
              '第三方许可',
              () => showLicensePage(
                  context: context,
                  applicationName: 'ReDesk',
                  applicationVersion: version))
        ]),
        const Padding(
            padding: EdgeInsets.all(20),
            child: Text('基于 RustDesk 开发，由 invefa 独立维护',
                textAlign: TextAlign.center))
      ]));
}

class AboutBrand extends StatefulWidget {
  const AboutBrand(this.version, {super.key, this.preview = true});
  final bool preview;
  final String version;
  @override
  State<AboutBrand> createState() => _AboutBrandState();
}

class _AboutBrandState extends State<AboutBrand> {
  final _interval = Stopwatch();
  bool _expanded = false;
  static const _build = String.fromEnvironment('REDESK_BUILD');
  static const _commit = String.fromEnvironment('REDESK_COMMIT');
  static const _time = String.fromEnvironment('REDESK_TIME');
  String get _details => [
        if (_build.isNotEmpty) '构建编号  $_build',
        if (_time.isNotEmpty) '构建时间  $_time',
        if (_commit.isNotEmpty) '代码提交  $_commit',
        '更新通道  ' + (widget.preview ? '预览版' : '稳定版'),
      ].join('\n');

  Future<void> _copyVersion() async {
    await Clipboard.setData(
        ClipboardData(text: 'ReDesk ${widget.version}\n$_details'));
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已复制版本信息')));
  }

  int _taps = 0;
  bool _gallery = rdEffects.option('componentGallery') == true;

  void _tapLogo() {
    if (_gallery) return;
    if (_interval.elapsedMilliseconds > 900) _taps = 0;
    _interval
      ..reset()
      ..start();
    if (++_taps < 7) return;
    _taps = 0;
    rdEffects.set('componentGallery', true);
    setState(() => _gallery = true);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Center(
            child: GestureDetector(
                onTap: _tapLogo,
                child: Image.asset('assets/redesk_mark.png',
                    width: 68, height: 68))),
        Center(
            child: InkWell(
                borderRadius: RdStyle.controlRadius,
                onTap: () => setState(() => _expanded = !_expanded),
                onLongPress: _copyVersion,
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      Text('ReDesk ${widget.version}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium),
                      if (_expanded)
                        Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(_details,
                                textAlign: TextAlign.center,
                                style: RdStyle.hint(context)))
                    ])))),
        if (_gallery)
          RdSection('', [
            RdTile(Icons.widgets_outlined, 'UI 组件库', () async {
              final hide = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const RdPreview(canHide: true)));
              if (hide == true) {
                rdEffects.set('componentGallery', null);
                if (mounted) setState(() => _gallery = false);
              }
            })
          ]),
      ]);
}

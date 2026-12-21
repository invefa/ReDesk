part of 'redesk_about.dart';

const _updates = MethodChannel('redesk/update');
final availableUpdate = ValueNotifier<String?>(null);
typedef _Release = ({Version version, Map release});

Future<_Release?> _queryRelease() async {
  final current = Version.parse((await PackageInfo.fromPlatform()).version);
  Future<dynamic> fetch(Uri url) async {
    final response = await http.get(url, headers: {
      'User-Agent': 'ReDesk-Android'
    }).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw StateError('GitHub unavailable');
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  final preview = _beta;
  try {
    final releases = await fetch(
        Uri.https('api.github.com', '/repos/invefa/ReDesk/releases'));
    return newestReDeskRelease(current, releases as List, preview: preview);
  } catch (_) {
    final stable =
        await fetch(Uri.parse('$_repo/releases/latest/download/release.json'));
    final fallback = newestReDeskRelease(current, [stable], preview: false);
    if (preview && fallback == null) rethrow;
    return fallback;
  }
}

Map<String, dynamic>? updateRequest(Map release, Version version, Abi abi) {
  final file = reDeskAsset(release, version, abi);
  if (file == null) return null;
  final asset = (release['assets'] as List)
      .whereType<Map>()
      .firstWhere((a) => a['name'] == file);
  final digest = asset['digest'];
  if (digest is! String || !RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(digest))
    return null;
  return {
    'file': file,
    'hash': digest.substring(7),
    'version': version.toString(),
    'size': asset['size']
  };
}

Future<void> checkReDesk(BuildContext context, {bool automatic = false}) async {
  if (!automatic) {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const _UpdatePage()));
    return;
  }
  try {
    final candidate = await _queryRelease();
    final name = candidate?.version.toString();
    if (candidate == null || bind.mainGetLocalOption(key: _ignored) == name)
      return;
    final request =
        updateRequest(candidate.release, candidate.version, Abi.current());
    if (request == null) return;
    availableUpdate.value = name;
    if (rdEffects.option('wifiUpdates') == true) {
      await _updates.invokeMethod('start', {...request, 'wifi': true});
    }
  } catch (_) {/* Manual checks offer a browser fallback. */}
}

String updateNotes(Map release, {required bool english}) {
  final parts = (release['body'] as String? ?? '').split('<!-- en -->');
  return english && parts.length > 1 ? parts.last : parts.first;
}

class _UpdatePage extends StatefulWidget {
  const _UpdatePage();
  @override
  State<_UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<_UpdatePage> {
  String state = 'checking';
  String? target;
  Map<String, dynamic>? request;
  int received = 0, total = 0;
  List<String> notes = [];
  Timer? poll;
  int operation = 0;
  bool wifi = rdEffects.option('wifiUpdates') == true;
  @override
  void initState() {
    super.initState();
    run('status');
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    setState(() {
      state = 'checking';
      target = null;
      request = null;
      notes = [];
      total = received = 0;
    });
    try {
      final candidate = await _queryRelease();
      if (!mounted) return;
      if (candidate == null) {
        availableUpdate.value = null;
        setState(() => state = 'latest');
        return;
      }
      target = candidate.version.toString();
      request =
          updateRequest(candidate.release, candidate.version, Abi.current());
      total = request?['size'] as int? ?? 0;
      notes = const LineSplitter()
          .convert(updateNotes(candidate.release, english: rdEnglish))
          .where((line) => line.startsWith('- '))
          .take(6)
          .map((line) => line.substring(2).replaceAll('**', ''))
          .toList();
      setState(() => state = request == null ? 'web' : 'available');
    } catch (_) {
      if (mounted) setState(() => state = 'offline');
    }
  }

  Future<void> run(String action) async {
    final ticket = ++operation;
    poll?.cancel();
    if (action != 'status')
      setState(() => state =
          action == 'verify' || action == 'install' ? 'verifying' : 'busy');
    try {
      final data = await _updates.invokeMapMethod<String, dynamic>(
          action, action == 'start' ? request : null);
      if (!mounted || ticket != operation) return;
      final next = data!['state'] as String;
      if (next == 'idle') {
        if (action == 'cancel' && request != null) {
          setState(() {
            received = 0;
            state = 'available';
          });
        } else {
          await check();
        }
        return;
      }
      target = data['version'] as String? ?? target;
      if (target?.contains('-') == true && next != 'failed' && !_beta) {
        await run('cancel');
        return;
      }
      received = data['bytes'] as int? ?? received;
      if ((data['size'] as int? ?? 0) > 0) total = data['size'];
      if (next == 'verify') {
        await run('verify');
        return;
      }
      setState(() => state = next == 'installer' ? 'ready' : next);
      if (next == 'downloading' || next == 'waiting')
        poll = Timer(const Duration(milliseconds: 800), () => run('status'));
    } on PlatformException catch (e) {
      if (mounted && ticket == operation)
        setState(() => state = e.code == 'installer'
            ? 'installError'
            : action == 'verify' || action == 'install'
                ? 'invalid'
                : 'failed');
    } catch (_) {
      if (mounted && ticket == operation) setState(() => state = 'failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ['checking', 'busy', 'verifying'].contains(state);
    final downloading = ['downloading', 'waiting'].contains(state);
    final ready = ['ready', 'permission', 'installError'].contains(state);
    final label = const {
      'checking': '正在检查更新',
      'latest': '已是最新版本',
      'offline': '暂时无法检查更新',
      'failed': '下载失败，请检查网络或系统下载服务',
      'web': '请在发布页查看可用的安装包',
      'invalid': '安装包校验失败，已清除',
      'permission': '授权后请再次点安装更新',
      'installError': '无法打开安装程序',
      'verifying': '正在校验安装包',
      'ready': '安装包已通过校验',
      'waiting': '等待网络恢复或连接 WLAN',
      'downloading': '正在下载',
      'available': '发现新版本',
      'busy': '正在处理'
    }[state];
    String mb(int bytes) => (bytes / 1048576).toStringAsFixed(1) + ' MB';
    final path = target == null ? 'releases' : 'releases/tag/v$target';
    return Scaffold(
        appBar: AppBar(title: Text(rdText('软件更新'))),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                children: [
              Center(
                  child: Image.asset('assets/redesk_mark.png',
                      width: 68, height: 68)),
              const SizedBox(height: 14),
              Text('ReDesk ' + (target ?? version),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(rdText(label ?? ''),
                  textAlign: TextAlign.center, style: RdStyle.hint(context)),
              if (total > 0)
                Text((downloading ? mb(received) + ' / ' : '') + mb(total),
                    textAlign: TextAlign.center, style: RdStyle.hint(context)),
              if (notes.isNotEmpty)
                RdSection('本次更新', [
                  for (final line in notes)
                    Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 8),
                        child: Text(line))
                ]),
              Padding(
                  padding: const EdgeInsets.all(20),
                  child: busy || downloading
                      ? LinearProgressIndicator(
                          value: downloading && total > 0
                              ? (received / total).clamp(0.0, 1.0)
                              : null)
                      : FilledButton(
                          onPressed: () {
                            if (ready) {
                              run('install');
                            } else if (state == 'available') {
                              run('start');
                            } else if (state == 'web') {
                              _open(context, path);
                            } else if (state == 'failed') {
                              if (request != null) {
                                run('start');
                              } else {
                                run('cancel');
                              }
                            } else {
                              check();
                            }
                          },
                          child: Text(rdText(ready
                              ? '安装更新'
                              : state == 'available'
                                  ? '下载更新'
                                  : state == 'web'
                                      ? '查看发布页'
                                      : state == 'latest'
                                          ? '重新检查'
                                          : '重试')))),
              if (downloading || ready)
                TextButton(
                    onPressed: () => run('cancel'),
                    child: Text(rdText(ready ? '删除安装包' : '取消下载'))),
              RdSection('', [
                RdSwitchTile(
                    title: Text(rdText('仅在 WLAN 下自动下载')),
                    subtitle: Text(rdText('启动检查发现更新时下载'),
                        style: RdStyle.hint(context)),
                    value: wifi,
                    onChanged: (v) {
                      rdEffects.set('wifiUpdates', v);
                      setState(() => wifi = v);
                    }),
                RdTile(
                    Icons.open_in_new, '在浏览器中查看', () => _open(context, path)),
                if (state == 'available')
                  RdTile(Icons.visibility_off_outlined, '忽略此版本', () async {
                    await bind.mainSetLocalOption(
                        key: _ignored, value: target!);
                    availableUpdate.value = null;
                    if (mounted) Navigator.pop(context);
                  })
              ])
            ])));
  }
}

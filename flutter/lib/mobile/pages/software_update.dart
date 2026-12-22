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
  http.Client? direct;
  bool automatic = mainGetLocalBoolOptionSync(kOptionEnableCheckUpdate);
  bool preview = _beta;
  bool get transferring =>
      state == 'downloading' || state == 'waiting' || state == 'direct';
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
    direct?.close();
    super.dispose();
  }

  Future<void> foreground() async {
    poll?.cancel();
    final ticket = ++operation;
    final client = http.Client();
    direct = client;
    setState(() {
      received = 0;
      state = 'direct';
    });
    File? file;
    try {
      final candidate = request == null ? await _queryRelease() : null;
      if (!mounted || operation != ticket) return;
      if (candidate != null) {
        target = candidate.version.toString();
        request =
            updateRequest(candidate.release, candidate.version, Abi.current());
      }
      final package = request!;
      await _updates.invokeMethod('cancel');
      final dir = await getTemporaryDirectory();
      if (!mounted || operation != ticket) return;
      file = await File(dir.path +
              '/redesk-' +
              DateTime.now().microsecondsSinceEpoch.toString() +
              '.apk')
          .create(exclusive: true);
      final uri =
          Uri.parse('$_repo/releases/download/v$target/' + package['file']);
      final response = await client
          .send(http.Request('GET', uri))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw StateError('Download failed');
      total = package['size'] as int;
      final sink = file.openWrite();
      final refresh = Stopwatch()..start();
      try {
        await for (final chunk
            in response.stream.timeout(const Duration(seconds: 30))) {
          if (!mounted || operation != ticket) return;
          received += chunk.length;
          if (received > total) throw StateError('Incorrect file size');
          sink.add(chunk);
          if (refresh.elapsedMilliseconds >= 150) {
            refresh.reset();
            setState(() {});
          }
        }
      } finally {
        await sink.close();
      }
      if (!mounted || operation != ticket) return;
      if (received != total) throw StateError('Incomplete file');
      await run('direct', localName: file.uri.pathSegments.last);
    } catch (_) {
      if (mounted && operation == ticket) setState(() => state = 'failed');
    } finally {
      client.close();
      if (direct == client) direct = null;
      if (file != null && await file.exists()) await file.delete();
    }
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

  Future<void> run(String action, {String? localName}) async {
    final ticket = ++operation;
    if (action == 'cancel') direct?.close();
    poll?.cancel();
    if (action != 'status')
      setState(() => state =
          action == 'verify' || action == 'install' || action == 'direct'
              ? 'verifying'
              : 'busy');
    try {
      final data = await _updates.invokeMapMethod<String, dynamic>(
          action,
          action == 'direct'
              ? {...request!, 'localName': localName}
              : action == 'start'
                  ? request
                  : null);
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
            : action == 'verify' || action == 'install' || action == 'direct'
                ? 'invalid'
                : 'failed');
    } catch (_) {
      if (mounted && ticket == operation) setState(() => state = 'failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ['checking', 'busy', 'verifying'].contains(state);
    final downloading = transferring;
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
      'waiting': '等待网络',
      'direct': '下载期间请停留在此页',
      'downloading': '正在下载',
      'available': '发现新版本',
      'busy': '正在处理'
    }[state];
    String mb(int bytes) => (bytes / 1048576).toStringAsFixed(1) + ' MB';
    final path = target == null ? 'releases' : 'releases/tag/v$target';
    final canCheck = !busy && !downloading && !ready;
    final muted = RdStyle.hint(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
        appBar: AppBar(title: Text(rdText('软件更新'))),
        body: SafeArea(
            child:
                ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          RdSection('', [
            Padding(
                padding: const EdgeInsets.all(RdStyle.contentInset),
                child: Row(children: [
                  Image.asset('assets/redesk_mark.png', width: 48, height: 48),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('ReDesk ' + (target ?? version),
                            style: RdStyle.panelTitle),
                        const SizedBox(height: 3),
                        Text(rdText(label ?? ''), style: muted),
                      ])),
                  if (state == 'latest' ||
                      state == 'offline' ||
                      state == 'invalid')
                    IconButton(
                        tooltip: rdText('重新检查'),
                        onPressed: check,
                        icon: const Icon(Icons.refresh_rounded)),
                  if (busy)
                    const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                ])),
            if (downloading)
              Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: RdStyle.contentInset),
                  child: Column(children: [
                    LinearProgressIndicator(
                        borderRadius: RdStyle.fieldRadius,
                        value: total > 0 && received > 0
                            ? (received / total).clamp(0.0, 1.0)
                            : null),
                    SizedBox(
                        width: double.infinity,
                        child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                  mb(received) +
                                      (total > 0 ? ' / ' + mb(total) : ''),
                                  style: muted),
                              TextButton(
                                  onPressed: () => run('cancel'),
                                  child: Text(rdText('取消下载')))
                            ]))
                  ])),
            if (state == 'waiting' || state == 'failed')
              RdTile(Icons.download_outlined, '改用前台下载', foreground),
            if (state == 'available' || ready || state == 'failed')
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: FilledButton(
                      onPressed: () {
                        if (ready) {
                          run('install');
                        } else if (request != null) {
                          run('start');
                        } else {
                          run('cancel');
                        }
                      },
                      child: Text(ready
                          ? rdText('安装更新')
                          : state == 'failed'
                              ? rdText('重试')
                              : rdText('下载更新') +
                                  (total > 0 ? ' · ' + mb(total) : '')))),
          ]),
          if (notes.isNotEmpty)
            RdSection('本次更新', [
              Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(children: [
                    for (final line in notes)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                    padding: const EdgeInsets.only(
                                        top: 8, right: 10),
                                    child: Icon(Icons.circle,
                                        size: 5, color: primary)),
                                Expanded(
                                    child: Text(line,
                                        style: const TextStyle(
                                            fontSize: 14, height: 1.45)))
                              ]))
                  ]))
            ]),
          RdSection('更新设置', [
            RdSwitchTile(
                title: Text(rdText('启动时检查更新')),
                value: automatic,
                onChanged: (v) async {
                  await mainSetLocalBoolOption(kOptionEnableCheckUpdate, v);
                  if (mounted) setState(() => automatic = v);
                }),
            if (automatic)
              RdSwitchTile(
                  title: Text(rdText('仅在 WLAN 下自动下载')),
                  value: wifi,
                  onChanged: (v) {
                    rdEffects.set('wifiUpdates', v);
                    setState(() => wifi = v);
                  }),
            RdSwitchTile(
                title: Text(rdText('接收预览版')),
                value: preview,
                onChanged: !canCheck
                    ? null
                    : (v) async {
                        await bind.mainSetLocalOption(
                            key: _channel, value: v ? 'beta' : 'stable');
                        availableUpdate.value = null;
                        if (!mounted) return;
                        preview = v;
                        await check();
                      }),
          ]),
          RdSection('', [
            RdTile(Icons.open_in_new, '在浏览器中查看', () => _open(context, path)),
            if (ready)
              RdTile(Icons.delete_outline, '删除安装包', () => run('cancel')),
            if (state == 'available')
              RdTile(Icons.visibility_off_outlined, '忽略此版本', () async {
                await bind.mainSetLocalOption(key: _ignored, value: target!);
                availableUpdate.value = null;
                if (mounted) Navigator.pop(context);
              })
          ]),
        ])));
  }
}

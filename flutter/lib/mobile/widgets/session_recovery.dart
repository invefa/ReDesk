import '../ui/strings.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../ui/effects.dart';
import 'rd_ui.dart';

class SessionRecovery extends ChangeNotifier {
  SessionRecovery(this.connect, {Stopwatch? clock})
      : _elapsed = clock ?? Stopwatch();
  final VoidCallback connect;
  Timer? _timer;
  final Stopwatch _elapsed;
  bool online = true;
  bool _stopped = false;
  String get background =>
      rdEffects.option('retryBackground') as String? ?? 'pause';
  bool active = false, busy = false, foreground = true;
  int attempts = 0, seconds = 0;
  String reason = '';
  int get limit => (rdEffects.option('retryLimit') as num? ?? 60).round();
  int get cap => (rdEffects.option('retryCap') as num? ?? 10).round();
  bool get automatic =>
      !_stopped &&
      rdEffects.enabled('autoRetry') &&
      _elapsed.elapsed.inSeconds < limit;

  void failed(String message) {
    if (active && !busy) return;
    active = true;
    busy = false;
    reason = message;
    if (!foreground && background == 'stop') _stopped = true;
    _syncClock();
    seconds =
        attempts == 0 ? 0 : (1 << (attempts - 1).clamp(0, 10)).clamp(1, cap);
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (foreground && online && automatic && !busy) {
      _timer = Timer(Duration(seconds: seconds > 0 ? 1 : 0), () {
        if (seconds > 0) seconds--;
        if (seconds == 0 && automatic) {
          retry();
        } else {
          _schedule();
        }
      });
    }
    notifyListeners();
  }

  void retry({bool manual = false}) {
    if (!active || busy || !foreground || (!manual && (!online || !automatic)))
      return;
    _timer?.cancel();
    busy = true;
    _timer = Timer(const Duration(seconds: 20), () {
      if (active && busy) failed(rdText('等待远端响应超时'));
    });
    attempts++;
    notifyListeners();
    connect();
  }

  void _syncClock() {
    if (active &&
        online &&
        !_stopped &&
        (foreground || background == 'count')) {
      _elapsed.start();
    } else {
      _elapsed.stop();
    }
  }

  void network(bool available) {
    if (available == online) return;
    online = available;
    if (!active) return;
    _syncClock();
    if (busy) return;
    if (online && rdEffects.enabled('retryNetwork')) seconds = 0;
    _schedule();
  }

  void visibility(bool visible) {
    if (visible == foreground) return;
    foreground = visible;
    if (!active) return;
    if (!visible && background == 'stop') _stopped = true;
    if (visible && background == 'restart') _elapsed.reset();
    _syncClock();
    if (busy) return;
    if (visible && rdEffects.enabled('retryResume')) seconds = 0;
    _schedule();
  }

  void reset() {
    _timer?.cancel();
    _elapsed
      ..stop()
      ..reset();
    attempts = seconds = 0;
    busy = active = _stopped = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class RecoveryOverlay extends StatelessWidget {
  const RecoveryOverlay(this.state, this.exit, {super.key});
  final SessionRecovery state;
  final VoidCallback exit;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (!state.active) return const SizedBox.shrink();
        return Stack(fit: StackFit.expand, children: [
          ModalBarrier(
              dismissible: false,
              color: rdEffects.enabled('retryFrame')
                  ? Colors.black54
                  : Colors.black),
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 326),
                  child: Card(
                      elevation: 0,
                      color: Theme.of(context).colorScheme.surface,
                      shape: const RoundedRectangleBorder(
                          borderRadius: RdStyle.groupRadius),
                      clipBehavior: Clip.antiAlias,
                      margin: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 18, 12, 8),
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(rdText(state.busy ? '正在重新连接' : '连接已中断'),
                                    style: RdStyle.panelTitle),
                                if (!state.busy && state.automatic)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                          !state.online
                                              ? rdText('等待网络恢复')
                                              : rdEnglish
                                                  ? 'Retry #${state.attempts + 1} in ${state.seconds} s'
                                                  : '${state.seconds} 秒后进行第 ${state.attempts + 1} 次重试',
                                          style: RdStyle.hint(context))),
                                if (state.reason.isNotEmpty)
                                  ExpansionTile(
                                      iconColor: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                      tilePadding: EdgeInsets.zero,
                                      dense: true,
                                      title: Text(rdText('详细信息'),
                                          style: RdStyle.hint(context)),
                                      children: [SelectableText(state.reason)]),
                                const SizedBox(height: 10),
                                Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        alignment: WrapAlignment.end,
                                        children: [
                                          TextButton(
                                              onPressed: exit,
                                              child: Text(rdText('退出'))),
                                          FilledButton(
                                              onPressed: state.busy
                                                  ? null
                                                  : () =>
                                                      state.retry(manual: true),
                                              child: Text(rdText('立即重连')))
                                        ]))
                              ])))))
        ]);
      });
}

class RecoverySettings extends StatelessWidget {
  const RecoverySettings({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(rdText('连接与恢复'))),
      body: ListenableBuilder(
          listenable: rdEffects,
          builder: (context, _) {
            Widget toggle(String key, String label) => RdSwitchTile(
                title: Text(rdText(label)),
                value: key == 'retryIme'
                    ? rdEffects.option(key) == true
                    : rdEffects.enabled(key),
                onChanged: (v) => rdEffects.set(key, v));
            Widget time(String key, String label, int initial, int max) =>
                RdSliderTile(
                    title: label,
                    unit: '秒',
                    value:
                        (rdEffects.option(key) as num? ?? initial).toDouble(),
                    min: 1,
                    max: max.toDouble(),
                    onReset: () => rdEffects.set(key, null),
                    onChanged: (v) => rdEffects.set(key, v.round()));
            return ListView(children: [
              RdSection('断线重连', [
                toggle('autoRetry', '断线自动重连'),
                if (rdEffects.enabled('autoRetry')) ...[
                  toggle('retryNetwork', '网络恢复时立即重连'),
                  toggle('retryResume', '返回前台时立即重连'),
                  RdSelectTile(
                      title: '后台重连策略',
                      value: rdEffects.option('retryBackground') as String? ??
                          'pause',
                      options: const {
                        'pause': '暂停计时',
                        'count': '继续计时',
                        'restart': '返回时重新计时',
                        'stop': '仅手动重连',
                      },
                      onChanged: (v) => rdEffects.set('retryBackground', v)),
                  time('retryLimit', '自动重连时限', 60, 300),
                  time('retryCap', '最大重试间隔', 10, 30)
                ]
              ]),
              RdSection('恢复现场', [
                toggle('retryFrame', '保留最后一帧画面'),
                toggle('retryIme', '恢复连接后重新打开输入法')
              ])
            ]);
          }));
}

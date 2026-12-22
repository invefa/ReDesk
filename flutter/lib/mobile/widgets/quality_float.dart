import '../ui/strings.dart';
import '../../models/pointer_follow_settings.dart' show nearestOverlayPosition;
import '../ui/cursor_fade.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter/material.dart';
import '../../models/model.dart';
import '../../models/control_pad_settings.dart';
import 'rd_ui.dart';

class QualityFloat extends StatefulWidget {
  const QualityFloat(this.monitor, {super.key, this.controls = const []});
  final List<Rect> controls;
  final QualityMonitorModel monitor;
  @override
  State<QualityFloat> createState() => _QualityFloatState();
}

mixin class MonitorOptions {
  final pad = ControlPadSettings.instance;
  List<String> get labels => QualityMetric.labels;
  Map<String, dynamic> get options =>
      pad.appearance['monitor'] is Map<String, dynamic>
          ? Map.of(pad.appearance['monitor'])
          : {};
  int get mask => options['mask'] is int &&
          (options['mask'] as int) > 0 &&
          (options['mask'] as int) < 16384
      ? options['mask']
      : 79;
  double get alpha => options['alpha'] is num
      ? (options['alpha'] as num).toDouble().clamp(30, 100)
      : 80;
  bool get compact => options['compact'] == true;
  String get timeline => timelineMetrics.containsKey(options['timeline'])
      ? options['timeline'] as String
      : 'latency';
  bool get locked => options['lock'] == true;
  Future<void> change(String key, dynamic value) =>
      pad.updateStyle('monitor', {...options, key: value});
  void settings(BuildContext context,
      {QualityMonitorModel? monitor,
      bool Function()? readDefault,
      Future<void> Function(bool)? writeDefault}) {
    final show = ValueNotifier(readDefault?.call() ?? false);
    Future<void> changeDefault(bool value) async {
      await writeDefault!(value);
      show.value = readDefault!();
    }

    rdSheet<void>(
        kind: RdSheetKind.settings,
        context: context,
        builder: (ctx) => SafeArea(
            top: false,
            child: ListenableBuilder(
                listenable: Listenable.merge([pad, show]),
                builder: (context, _) =>
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                          padding: const EdgeInsets.only(left: 18, right: 8),
                          child: Row(children: [
                            Expanded(
                                child: Text(rdText('连接监测'),
                                    style: RdStyle.panelTitle)),
                            RdRecovery(readDefault == null ? '会话监测' : '连接监测', {
                              if (writeDefault != null)
                                '新连接默认显示': RdSettingValue(
                                    () => show.value, (v) => changeDefault(v),
                                    initial: false),
                              '监测窗口与指标': RdSettingValue.style(pad, 'monitor'),
                              '窗口边框': RdSettingValue.effect('quality')
                            }, sources: [
                              pad,
                              rdEffects,
                              show
                            ]),
                            CloseButton()
                          ])),
                      Flexible(
                          child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.only(bottom: 12),
                              children: [
                            RdSection('', [
                              if (readDefault != null)
                                RdSwitchTile(
                                    title: Text(rdText('新连接默认显示')),
                                    value: show.value,
                                    onChanged: writeDefault == null
                                        ? null
                                        : changeDefault),
                              ListTile(
                                  title: Text(rdText('窗口边框')),
                                  trailing: RdFrameChoice('quality')),
                              ...monitorDisplayOptions(
                                  context, compact, locked, timeline, change),
                              RdSliderTile(
                                  title: '背景不透明度',
                                  onReset: () => change('alpha', 80),
                                  min: 30,
                                  max: 100,
                                  unit: '%',
                                  value: alpha,
                                  onChanged: (v) => change('alpha', v.round())),
                            ]),
                            if (monitor != null)
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: RdStyle.pageInset),
                                  child: ListenableBuilder(
                                      listenable: monitor,
                                      builder: (context, _) =>
                                          QualityHistory(monitor.frames))),
                            RdSection(
                                '显示指标',
                                [
                                  Wrap(spacing: 8, children: [
                                    for (int i = 0; i < labels.length; i++)
                                      RdMultiSelect(
                                          label: Text(rdText(labels[i])),
                                          selected: mask & (1 << i) != 0,
                                          onSelected: (v) {
                                            final next = mask ^ (1 << i);
                                            if (next != 0) change('mask', next);
                                          })
                                  ]),
                                ],
                                inset: 12),
                            TextButton(
                                onPressed: () => change(
                                    MediaQuery.orientationOf(ctx) ==
                                            Orientation.landscape
                                        ? 'wide'
                                        : 'tall',
                                    null),
                                child: Text(rdText('重置当前方向的位置')))
                          ]))
                    ]))));
  }
}

class _QualityFloatState extends State<QualityFloat> with MonitorOptions {
  Offset? drag;
  Size? viewport;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([widget.monitor, pad, rdEffects]),
      builder: (context, _) {
        if (!widget.monitor.show) return const SizedBox.shrink();
        final key = MediaQuery.orientationOf(context) == Orientation.landscape
            ? 'wide'
            : 'tall';
        final data = widget.monitor.data;
        final rect = widget.monitor.parent.target?.ffiModel.rect;
        final stats = widget.monitor.frames;
        final direct = mask & 1024 == 0
            ? null
            : widget.monitor.parent.target?.ffiModel.direct;
        final values = [
          data.delay == null ? null : '${data.delay} ms',
          data.fps,
          data.speed,
          data.codecFormat,
          data.targetBitrate,
          data.chroma,
          rect == null
              ? null
              : '${rect.width.round()} × ${rect.height.round()}',
          stats.convertedFps?.toString(),
          stats.paintedFps?.toString(),
          stats.conversionMs == null
              ? null
              : stats.conversionMs!.toStringAsFixed(1) + ' ms',
          direct == null ? null : rdText(direct ? '直连' : '中继'),
          for (final value in [
            stats.gestureMs,
            stats.dispatchMs,
            stats.paintIntervalMs
          ])
            value == null ? null : value.toStringAsFixed(1) + ' ms',
        ];
        final rows = [
          for (final i in const [0, 10, 1, 7, 8, 9, 11, 12, 13, 2, 4, 3, 5, 6])
            if (mask & (1 << i) != 0) i
        ];
        return LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          if (viewport != size) {
            drag = null;
            viewport = size;
          }
          if (size.width < 48 || size.height < 48)
            return const SizedBox.shrink();
          final split = rows.indexWhere((i) => i == 3 || i == 5 || i == 6);
          final simple = rows.every((i) => i < 2);
          final preferred = compact && simple ? 110.0 : 150.0;
          final width = (size.width - 16).clamp(32.0, preferred);
          final fullHeight = (compact ? 10.0 : 84.0) +
              rows.length * 15 +
              (split > 0 ? 3.0 : 0);
          final height = fullHeight.clamp(32.0, size.height - 16);
          final dx = size.width - width - 16, dy = size.height - height - 16;
          final saved = options[key];
          double fraction(int i, double fallback) =>
              saved is List && saved.length == 2 && saved[i] is num
                  ? (saved[i] as num).toDouble().clamp(0, 1)
                  : fallback;
          final preferredPosition =
              Offset(8 + dx * fraction(0, 1), 8 + dy * fraction(1, 0));
          final area = (Offset.zero & size).deflate(8);
          final obstacles = [
            for (final rect in widget.controls) rect.inflate(4),
            if (pad.panMode)
              Rect.fromCenter(
                  center: Offset(size.width / 2, 24), width: 176, height: 56),
          ];
          final pos = drag ??
              nearestOverlayPosition(
                  preferredPosition, Size(width, height), area, obstacles) ??
              preferredPosition;
          return Stack(children: [
            Positioned(
                left: pos.dx,
                top: pos.dy,
                width: width,
                height: height,
                child: fade(GestureDetector(
                    onPanUpdate: locked
                        ? null
                        : (d) => setState(() {
                              final p = (drag ?? pos) + d.delta;
                              drag = Offset(
                                  p.dx.clamp(8, 8 + dx), p.dy.clamp(8, 8 + dy));
                            }),
                    onPanCancel:
                        locked ? null : () => setState(() => drag = null),
                    onPanEnd: locked
                        ? null
                        : (_) {
                            final p = drag;
                            if (p == null) return;
                            change(key, [
                              dx > 0 ? (p.dx - 8) / dx : 1,
                              dy > 0 ? (p.dy - 8) / dy : 0
                            ]).whenComplete(() {
                              if (mounted && drag == p)
                                setState(() => drag = null);
                            });
                          },
                    child: QualityPanel(
                      compact: compact,
                      locked: locked,
                      opacity: alpha / 100,
                      metric: timeline,
                      samples: compact ? const [] : stats.history,
                      onLock: () {
                        drag = null;
                        change('lock', !locked);
                      },
                      onSettings: () =>
                          settings(context, monitor: widget.monitor),
                      rows: [
                        for (final i in rows) ...[
                          if (split > 0 && i == rows[split])
                            const SizedBox(height: 3),
                          QualityMetric(i, values[i])
                        ]
                      ],
                    ))))
          ]);
        });
      });
  Widget fade(Widget child) {
    final ffi = widget.monitor.parent.target;
    if (ffi == null || pad.overlayBehavior != 'fade') return child;
    final cursor = ffi.cursorModel, canvas = ffi.canvasModel;
    return CursorFade(
        changes: Listenable.merge([cursor, canvas]),
        opacity: pad.fadeOpacity,
        radius: pad.fadeRadius,
        position: () => CursorViewport.global(
            context,
            cursor.getCursorViewportPosition(
                canvas.x, canvas.y + canvas.getAdjustY())),
        child: child);
  }
}

List<Widget> monitorDisplayOptions(BuildContext context, bool compact,
        bool locked, String metric, void Function(String, dynamic) update) =>
    [
      RdSwitchTile(
          title: Text(rdText('紧凑模式')),
          value: compact,
          onChanged: (v) => update('compact', v)),
      if (!compact)
        RdSelectTile(
            title: '时间轴指标',
            value: metric,
            options: timelineMetrics,
            onChanged: (v) => update('timeline', v)),
      RdSwitchTile(
          title: Text(rdText('锁定位置')),
          value: locked,
          subtitle:
              Text(rdText('锁定后，按钮以外的触摸会传到远程画面。'), style: RdStyle.hint(context)),
          onChanged: (v) => update('lock', v)),
    ];

const timelineMetrics = {
  'latency': '延迟',
  'video': '帧率',
  'render': '绘制帧率',
  'queue': '转换前等待',
  'convert': '转换耗时'
};

List<double?> _series(List<VideoSample> samples, String metric) => samples
    .map((s) => switch (metric) {
          'video' => s.videoFps?.toDouble(),
          'render' => s.renderFps.toDouble(),
          'queue' => s.queueMs,
          'convert' => s.conversionMs,
          _ => s.latency?.toDouble(),
        })
    .toList();

String _reading(String metric, double value) {
  final unit = metric == 'video' || metric == 'render' ? 'FPS' : 'ms';
  final decimals = metric == 'queue' || metric == 'convert' ? 1 : 0;
  return '${value.toStringAsFixed(decimals)} $unit';
}

double _peak(List<double?> values) =>
    values.whereType<double>().fold(0.0, (double a, b) => a > b ? a : b);

class QualityPanel extends StatelessWidget {
  const QualityPanel(
      {super.key,
      required this.compact,
      required this.locked,
      required this.rows,
      required this.onLock,
      required this.onSettings,
      required this.samples,
      this.metric = 'latency',
      this.opacity = 1});
  final bool compact, locked;
  final double opacity;
  final String metric;
  final List<VideoSample> samples;
  final List<Widget> rows;
  final VoidCallback onLock, onSettings;

  @override
  Widget build(BuildContext context) {
    final values = _series(samples, metric);
    const caption = TextStyle(fontSize: 10, color: Colors.white70);
    Widget action(String label, IconData icon, VoidCallback callback) =>
        SizedBox.square(
            dimension: 32,
            child: IconButton(
                tooltip: rdText(label),
                padding: EdgeInsets.zero,
                icon: Icon(icon, size: 16, color: Colors.white70),
                onPressed: callback));
    final header = Padding(
        padding: const EdgeInsets.only(left: 9, right: 65),
        child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rdText(timelineMetrics[metric]!), style: caption),
                      if (values.lastOrNull != null)
                        Text(_reading(metric, values.last!),
                            style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xff91baff),
                                fontFeatures: [FontFeature.tabularFigures()]))
                    ]))));
    final body = ListView(
        primary: false,
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(7, compact ? 5 : 0, compact ? 32 : 7, 5),
        children: [
          if (!compact) ...[
            SizedBox(
                height: 30,
                child: values.any((v) => v != null)
                    ? CustomPaint(
                        painter: _TrendPainter(samples, values, _peak(values),
                            const Color(0xff91baff), Colors.white12))
                    : Center(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(rdText('等待采样'), style: caption)))),
            SizedBox(
                height: 17,
                child: Row(children: [
                  Expanded(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('−60 s', style: caption))),
                  Expanded(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(rdText('现在'), style: caption)))
                ]))
          ],
          ...rows
        ]);
    // Keep the Material and scrollable out of hit testing when locked.
    // The buttons are siblings so they stay interactive.
    return Stack(fit: StackFit.expand, children: [
      IgnorePointer(
          ignoring: locked,
          child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: onSettings,
              child: Material(
                  color: RdStyle.overlaySurface.withOpacity(opacity),
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                      borderRadius: RdStyle.controlRadius,
                      side: BorderSide(
                          color: rdEffects.frame('quality')
                              ? Colors.white24
                              : Colors.transparent)),
                  child: Column(children: [
                    if (!compact) SizedBox(height: 32, child: header),
                    Expanded(child: body)
                  ])))),
      Align(
          alignment: Alignment.topRight,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Material(
                  type: MaterialType.transparency,
                  child: Row(
                      textDirection: TextDirection.ltr,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!compact) action('监测设置', Icons.tune, onSettings),
                        action(
                            locked ? '解锁位置' : '锁定位置',
                            locked
                                ? Icons.lock_outline
                                : Icons.lock_open_rounded,
                            onLock),
                      ]))))
    ]);
  }
}

class QualityMetric extends StatelessWidget {
  const QualityMetric(this.i, this.raw, {super.key});
  final int i;
  final String? raw;
  static const labels = [
    '延迟',
    '帧率',
    '接收速率',
    '编码',
    '目标码率',
    '色度',
    '分辨率',
    '转换帧率',
    '绘制帧率',
    '转换耗时',
    '连接方式',
    '手势耗时',
    '本地派发',
    '绘制间隔'
  ];
  @override
  Widget build(BuildContext context) {
    final value = raw?.trim() ?? '—';
    final match = RegExp(r'^([0-9., ]+) *([a-zA-Z/%]+)$').firstMatch(value);
    final unit = match?.group(2) ??
        (i == 1 || i == 7 || i == 8
            ? 'FPS'
            : i == 0
                ? 'ms'
                : '');
    final number = match?.group(1)?.trim() ?? value;
    final n = double.tryParse(number);
    Color color = Colors.white;
    if (n != null && i == 0) {
      color = n < 60
          ? const Color(0xff79dfb6)
          : n < 130
              ? const Color(0xffffcb70)
              : const Color(0xffff918b);
    }
    if (n != null && (i == 1 || i == 7 || i == 8)) {
      color = n >= 30
          ? const Color(0xff79dfb6)
          : n >= 15
              ? const Color(0xffffcb70)
              : const Color(0xffff918b);
    }
    if (i == 2 || i == 4) color = const Color(0xff98ccff);
    final digits = TextStyle(
        fontSize: 10,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()]);
    final label = switch (i) {
      2 => '速率',
      4 => '码率',
      _ => labels[i],
    };
    final suffix = i == 4 && unit.isEmpty && n != null ? 'kb' : unit;
    return SizedBox(
        height: 15,
        child: Row(children: [
          Expanded(
              flex: 4,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(rdText(label),
                      style: TextStyle(
                          fontSize: 10, color: const Color(0xffa6afbd))))),
          SizedBox(width: 7),
          Expanded(
              flex: 6,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                      TextSpan(text: number, style: digits, children: [
                    if (suffix.isNotEmpty && number != '—')
                      TextSpan(
                          text: ' $suffix',
                          style: TextStyle(
                              fontSize: 9, color: const Color(0xff929ca9)))
                  ]))))
        ]));
  }
}

class QualityHistory extends StatefulWidget {
  const QualityHistory(this.frames, {super.key});
  final VideoFrameStats frames;

  @override
  State<QualityHistory> createState() => _QualityHistoryState();
}

class _QualityHistoryState extends State<QualityHistory> {
  List<VideoSample>? paused;
  String metric = 'latency';

  @override
  Widget build(BuildContext context) {
    final samples = paused ?? widget.frames.history;
    final colors = Theme.of(context).colorScheme;
    final values = _series(samples, metric);
    final latest = values.lastOrNull;
    final peak = _peak(values);
    return Material(
        color: colors.surface,
        borderRadius: RdStyle.groupRadius,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: RdSelect(
                        value: metric,
                        options: timelineMetrics,
                        onChanged: (v) => setState(() => metric = v))),
                Text(latest == null ? '—' : _reading(metric, latest),
                    style: RdStyle.rowTitle),
                IconButton(
                    tooltip: rdText(paused == null ? '暂停曲线' : '继续更新'),
                    onPressed: () => setState(
                        () => paused = paused == null ? samples : null),
                    icon: Icon(
                        paused == null
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 20))
              ]),
              SizedBox(
                  height: 76,
                  width: double.infinity,
                  child: values.every((v) => v == null)
                      ? Center(
                          child: Text(rdText('等待采样'),
                              style: RdStyle.hint(context)))
                      : CustomPaint(
                          painter: _TrendPainter(
                              samples,
                              values,
                              peak,
                              colors.primary,
                              colors.onSurface.withOpacity(.10)))),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child:
                        Text(rdText('最近 60 秒'), style: RdStyle.hint(context))),
                if (values.any((v) => v != null))
                  Text('0 – ${_reading(metric, peak)}',
                      style: RdStyle.hint(context))
              ])
            ])));
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(
      this.samples, this.values, this.peak, this.accent, this.grid);
  final List<VideoSample> samples;
  final List<double?> values;
  final double peak;
  final Color accent, grid;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = grid;
    for (final y in [1.0, size.height / 2, size.height - 1]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    line
      ..color = accent
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    Offset? previous;
    for (var i = 0; i < samples.length; i++) {
      final value = values[i];
      if (value == null) {
        previous = null;
        continue;
      }
      final x = (size.width - 4) *
              (1 - (samples.last.timeMs - samples[i].timeMs) / 60000) +
          2;
      final y =
          size.height - 2 - (peak == 0 ? 0 : value / peak) * (size.height - 4);
      final point = Offset(x, y);
      if (previous != null &&
          samples[i].timeMs - samples[i - 1].timeMs <= 3000) {
        canvas.drawLine(previous, point, line);
      } else {
        canvas.drawCircle(point, 1.5, line);
      }
      previous = point;
    }
    if (previous != null) canvas.drawCircle(previous, 2, line);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      values != old.values || accent != old.accent || grid != old.grid;
}

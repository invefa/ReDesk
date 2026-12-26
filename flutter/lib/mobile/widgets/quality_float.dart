import '../ui/strings.dart';
import '../../models/pointer_follow_settings.dart' show nearestOverlayPosition;
import '../ui/cursor_fade.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter/material.dart';
import '../../models/model.dart';
import '../../models/control_pad_settings.dart';
import 'rd_ui.dart';
import '../ui/menu.dart';

part 'monitor_editor.dart';

class QualityFloat extends StatefulWidget {
  const QualityFloat(this.monitor, {super.key, this.controls = const []});
  final List<Rect> controls;
  final QualityMonitorModel monitor;
  @override
  State<QualityFloat> createState() => _QualityFloatState();
}

mixin class MonitorOptions {
  final pad = ControlPadSettings.instance;
  Map<String, dynamic> get options =>
      pad.appearance['monitor'] is Map<String, dynamic>
          ? Map.of(pad.appearance['monitor'])
          : {};
  double get alpha => options['alpha'] is num
      ? (options['alpha'] as num).toDouble().clamp(30, 100)
      : 80;
  bool get compact => options['compact'] == true;
  bool get locked => options['lock'] == true;
  Future<void> change(String key, dynamic value) =>
      pad.updateStyle('monitor', MonitorConfig(options).updated(key, value));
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
        heightId: monitor == null ? 'connection-monitor' : 'session-monitor',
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
                                  context, MonitorConfig(options), change),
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
                            MonitorEditor(MonitorConfig(options), change),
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
        final config = MonitorConfig(options);
        final direct = config.mask & 1024 == 0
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
              : '${stats.conversionMs!.toStringAsFixed(1)} ms',
          direct == null ? null : rdText(direct ? '直连' : '中继'),
          for (final value in [
            stats.gestureMs,
            stats.dispatchMs,
            stats.paintIntervalMs
          ])
            value == null ? null : '${value.toStringAsFixed(1)} ms',
          stats.queueMs == null
              ? null
              : '${stats.queueMs!.toStringAsFixed(1)} ms',
        ];
        final rows = config.visible;
        final charts = rows.where(config.graph).toList();
        return LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          if (viewport != size) {
            drag = null;
            viewport = size;
          }
          if (size.width < 48 || size.height < 48) {
            return const SizedBox.shrink();
          }
          final width = (size.width - 16).clamp(32.0, config.widthFor(context));
          final height = config.panelHeight.clamp(32.0, size.height - 16);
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
                              if (mounted && drag == p) {
                                setState(() => drag = null);
                              }
                            });
                          },
                    child: QualityPanel(
                      compact: compact,
                      locked: locked,
                      opacity: alpha / 100,
                      config: config,
                      charts: charts,
                      samples: charts.isEmpty
                          ? const []
                          : stats.recent(config.seconds),
                      onLock: () {
                        drag = null;
                        change('lock', !locked);
                      },
                      onSettings: () =>
                          settings(context, monitor: widget.monitor),
                      rows: [
                        for (final i in rows)
                          if (!config.graph(i))
                            QualityMetric(i, values[i], colored: config.colored)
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

final timelineMetrics = {
  for (final e in _chartKeys.entries) e.value: QualityMetric.labels[e.key]
};

List<double?> _series(List<VideoSample> samples, String metric) => samples
    .map((s) => switch (metric) {
          'video' => s.videoFps?.toDouble(),
          'speed' => s.receiveKB,
          'bitrate' => s.bitrate,
          'converted' => s.convertedFps?.toDouble(),
          'gesture' => s.gestureMs,
          'dispatch' => s.dispatchMs,
          'interval' => s.intervalMs,
          'render' => s.renderFps?.toDouble(),
          'queue' => s.queueMs,
          'convert' => s.conversionMs,
          _ => s.latency?.toDouble(),
        })
    .toList();

String _unit(String metric) => switch (metric) {
      'video' || 'converted' || 'render' => 'FPS',
      'speed' => 'kB/s',
      'bitrate' => 'kbps',
      _ => 'ms',
    };

String _reading(String metric, double value) {
  final unit = _unit(metric);
  final decimals = metric == 'speed'
      ? 2
      : unit == 'ms' && metric != 'latency'
          ? 1
          : 0;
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
      required this.config,
      required this.charts,
      this.opacity = 1});
  final bool compact, locked;
  final double opacity;
  final MonitorConfig config;
  final List<int> charts;
  final List<VideoSample> samples;
  final List<QualityMetric> rows;
  final VoidCallback onLock, onSettings;

  @override
  Widget build(BuildContext context) {
    Widget heading(int i) {
      final metric = _chartKeys[i]!;
      final value =
          samples.isEmpty ? null : _series([samples.last], metric).single;
      return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(TextSpan(
              style:
                  TextStyle(fontSize: config.fontSize, color: Colors.white70),
              children: [
                TextSpan(text: rdText(QualityMetric.labels[i])),
                TextSpan(
                    text:
                        '  ${value == null ? '—' : config.rule(i).reading(value)}',
                    style: TextStyle(
                        color: config.colored
                            ? config.rule(i).resolve(value, config.color(i))
                            : Colors.white,
                        fontFeatures: const [FontFeature.tabularFigures()]))
              ])));
    }

    Widget plot(int i) {
      final values = _series(samples, _chartKeys[i]!);
      return SizedBox(
          height: config.height,
          child: values.any((v) => v != null)
              ? CustomPaint(
                  painter: _TrendPainter(
                      samples,
                      values,
                      config.limit(i) ?? _peak(values),
                      config.lineColor(i, values.lastOrNull),
                      config.grid ? Colors.white12 : Colors.transparent,
                      seconds: config.seconds,
                      fill: config.fill))
              : Center(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(rdText('等待采样'),
                          style: const TextStyle(
                              fontSize: 10, color: Colors.white54)))));
    }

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
            child: charts.isEmpty
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(rdText('连接监测'), style: caption))
                : heading(charts.first)));
    final labelWidth = QualityMetric.measure(
        context, rows.map((row) => row.i), config.fontSize);
    final body = ListView(
        primary: false,
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(7, compact ? 5 : 0, 7, 5),
        children: [
          for (final i in charts) ...[
            if (i != charts.first)
              SizedBox(
                  height: 20,
                  child: Align(
                      alignment: Alignment.centerLeft, child: heading(i))),
            plot(i),
          ],
          if (charts.isNotEmpty)
            SizedBox(
                height: 17,
                child: Row(children: [
                  Expanded(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('−${config.seconds} s', style: caption))),
                  Expanded(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(rdText('现在'), style: caption)))
                ])),
          for (int index = 0; index < rows.length; index++)
            rows[index].aligned(
                config,
                labelWidth,
                compact &&
                    (index < 2 ||
                        rows.length * config.rowHeight + 10 >
                            MediaQuery.sizeOf(context).height - 16))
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
  const QualityMetric(this.i, this.raw,
      {super.key,
      this.colored = true,
      this.lockInset = false,
      this.config,
      this.labelWidth = 42});
  final bool lockInset;
  final double labelWidth;
  final MonitorConfig? config;
  QualityMetric aligned(MonitorConfig config, double width, bool inset) =>
      QualityMetric(i, raw,
          config: config,
          colored: colored,
          lockInset: inset,
          labelWidth: width);
  static String labelFor(int i) =>
      rdText(switch (i) { 1 => '帧率', 2 => '速率', 4 => '码率', _ => labels[i] });
  static double measure(BuildContext context, Iterable<int> ids,
      [double font = 10]) {
    final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context));
    var width = 24.0;
    for (final id in ids) {
      painter.text = TextSpan(
          text: labelFor(id),
          style: DefaultTextStyle.of(context).style.copyWith(fontSize: font));
      painter.layout();
      if (painter.width > width) width = painter.width.ceilToDouble();
    }
    painter.dispose();
    return width + 2;
  }

  final bool colored;
  final int i;
  final String? raw;
  static const labels = [
    '延迟',
    '视频帧率',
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
    '绘制间隔',
    '转换前等待'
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
    final rule = config?.rule(i);
    final font = config?.fontSize ?? 10.0;
    var number = match?.group(1)?.trim() ?? value;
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
    final sample = i == 2 ? VideoSample.receiveRate(value) ?? n : n;
    if (rule != null) {
      color = rule.resolve(sample, color, route: value);
      if (n != null && rule.numeric && rule.digits != null)
        number = n.toStringAsFixed(rule.digits!);
    }
    final digits = TextStyle(
        fontSize: font,
        color: colored ? color : Colors.white,
        fontFeatures: const [FontFeature.tabularFigures()]);
    final suffix = rule?.units == false
        ? ''
        : i == 4 && unit.isEmpty && n != null
            ? 'kbps'
            : unit;
    return SizedBox(
        height: font + 5,
        child: Row(children: [
          SizedBox(
              width: labelWidth,
              child: Text(labelFor(i),
                  maxLines: 1,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: font, color: const Color(0xffa6afbd)))),
          SizedBox(width: 7),
          Expanded(
              flex: 6,
              child: Padding(
                  padding: EdgeInsets.only(right: lockInset ? 22 : 0),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                          TextSpan(text: number, style: digits, children: [
                        if (suffix.isNotEmpty && number != '—')
                          TextSpan(
                              text: ' $suffix',
                              style: TextStyle(
                                  fontSize: font - 1,
                                  color: const Color(0xff929ca9)))
                      ])))))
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
  int? cursorTime;
  void inspect(List<VideoSample> samples, double x, double width, int seconds) {
    if (samples.isEmpty || width <= 4) return;
    final target = samples.last.timeMs -
        (1 - ((x - 2) / (width - 4)).clamp(0, 1)) * seconds * 1000;
    final closest = samples.reduce((a, b) =>
        (a.timeMs - target).abs() <= (b.timeMs - target).abs() ? a : b);
    setState(() {
      paused ??= widget.frames.recent(120);
      cursorTime = closest.timeMs;
    });
  }

  String metric = 'latency';

  @override
  Widget build(BuildContext context) {
    final config = MonitorConfig(MonitorOptions().options);
    final seconds = config.seconds;
    final frozen = paused;
    final samples = frozen == null || frozen.isEmpty
        ? frozen ?? widget.frames.recent(seconds)
        : frozen
            .where((s) => frozen.last.timeMs - s.timeMs <= seconds * 1000)
            .toList();
    final id = _chartKeys.keys.firstWhere((i) => _chartKeys[i] == metric);
    final colors = Theme.of(context).colorScheme;
    final values = _series(samples, metric);
    final index = cursorTime == null
        ? -1
        : samples.indexWhere((s) => s.timeMs == cursorTime);
    final latest = index < 0 ? values.lastOrNull : values[index];
    final age = index < 0
        ? null
        : ((samples.last.timeMs - samples[index].timeMs) / 1000)
            .toStringAsFixed(1);
    final peak = config.limit(id) ?? _peak(values);
    return Material(
        color: colors.surface,
        borderRadius: RdStyle.groupRadius,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Row(children: [
                  Flexible(
                      child: RdSelect(
                          value: metric,
                          options: timelineMetrics,
                          onChanged: (v) => setState(() => metric = v))),
                  const SizedBox(width: 5),
                  Flexible(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                              latest == null
                                  ? '—'
                                  : config.rule(id).reading(latest),
                              style: RdStyle.rowTitle))),
                ])),
                IconButton(
                    tooltip: rdText(paused == null ? '暂停曲线' : '继续更新'),
                    onPressed: () => setState(() {
                          cursorTime = null;
                          paused =
                              paused == null ? widget.frames.recent(120) : null;
                        }),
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
                      : LayoutBuilder(
                          builder: (ctx, box) => GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (d) => inspect(samples,
                                  d.localPosition.dx, box.maxWidth, seconds),
                              onHorizontalDragUpdate: (d) => inspect(samples,
                                  d.localPosition.dx, box.maxWidth, seconds),
                              child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _TrendPainter(
                                      samples,
                                      values,
                                      peak,
                                      config.lineColor(id, latest),
                                      config.grid
                                          ? colors.onSurface.withOpacity(.10)
                                          : Colors.transparent,
                                      seconds: seconds,
                                      fill: config.fill,
                                      cursor: index))))),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child: Text(
                        age != null
                            ? '−$age s'
                            : rdEnglish
                                ? 'Last $seconds seconds'
                                : '最近 $seconds 秒',
                        style: RdStyle.hint(context))),
                if (values.any((v) => v != null))
                  Flexible(
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('0 – ${_reading(metric, peak)}',
                                  style: RdStyle.hint(context)))))
              ])
            ])));
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(
      this.samples, this.values, this.peak, this.accent, this.grid,
      {this.seconds = 60, this.fill = false, this.cursor = -1});
  final int cursor;
  final int seconds;
  final bool fill;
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
    final shade = Paint()..color = accent.withOpacity(.13);
    double xAt(int i) =>
        (size.width - 4) *
            (1 - (samples.last.timeMs - samples[i].timeMs) / (seconds * 1000)) +
        2;
    if (cursor >= 0 && cursor < samples.length) {
      final x = xAt(cursor);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height),
          Paint()..color = accent.withOpacity(.65));
    }
    Offset? previous;
    for (var i = 0; i < samples.length; i++) {
      final value = values[i];
      if (value == null) {
        previous = null;
        continue;
      }
      final x = xAt(i);
      final y = size.height -
          2 -
          (peak == 0 ? 0 : (value / peak).clamp(0.0, 1.0)) * (size.height - 4);
      final point = Offset(x, y);
      if (previous != null &&
          samples[i].timeMs - samples[i - 1].timeMs <= 3000) {
        if (fill) {
          canvas.drawPath(
              Path()
                ..moveTo(previous.dx, size.height)
                ..lineTo(previous.dx, previous.dy)
                ..lineTo(point.dx, point.dy)
                ..lineTo(point.dx, size.height)
                ..close(),
              shade);
        }
        canvas.drawLine(previous, point, line);
      } else {
        canvas.drawCircle(point, 1.5, line);
      }
      if (i == cursor) canvas.drawCircle(point, 4, line);
      previous = point;
    }
    if (previous != null) canvas.drawCircle(previous, 2, line);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      cursor != old.cursor ||
      values != old.values ||
      accent != old.accent ||
      grid != old.grid ||
      seconds != old.seconds ||
      fill != old.fill ||
      peak != old.peak;
}

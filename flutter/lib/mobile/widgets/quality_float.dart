import 'package:flutter/material.dart';
import '../../models/model.dart';
import '../../models/control_pad_settings.dart';
import 'rd_ui.dart';

class QualityFloat extends StatefulWidget {
  const QualityFloat(this.monitor, {super.key});
  final QualityMonitorModel monitor;
  @override
  State<QualityFloat> createState() => _QualityFloatState();
}

class _QualityFloatState extends State<QualityFloat> {
  final pad = ControlPadSettings.instance;
  static const labels = ['延迟', '帧率', '接收速率', '编码', '目标码率', '色度', '分辨率'];
  Offset? drag;
  Size? viewport;
  Map<String, dynamic> get options =>
      pad.appearance['monitor'] is Map<String, dynamic>
          ? Map.of(pad.appearance['monitor'])
          : {};
  int get mask => options['mask'] is int &&
          (options['mask'] as int) > 0 &&
          (options['mask'] as int) < 128
      ? options['mask']
      : 79;
  double get alpha => options['alpha'] is num
      ? (options['alpha'] as num).toDouble().clamp(30, 100)
      : 80;
  bool get locked => options['lock'] == true;
  Future<void> change(String key, dynamic value) =>
      pad.updateStyle('monitor', {...options, key: value});
  void settings() {
    rdSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
            top: false,
            child: ListenableBuilder(
                listenable: pad,
                builder: (context, _) => ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        children: [
                          Row(children: [
                            const Expanded(
                                child: Text('质量监测', style: RdStyle.panelTitle)),
                            CloseButton()
                          ]),
                          RdSwitchTile(
                              title: const Text('锁定位置'),
                              value: locked,
                              onChanged: (v) => change('lock', v)),
                          RdSlider(
                              title: '背景不透明度',
                              stacked: true,
                              min: 30,
                              max: 100,
                              unit: '%',
                              value: alpha,
                              onChanged: (v) => change('alpha', v.round())),
                          Wrap(spacing: 8, children: [
                            for (int i = 0; i < labels.length; i++)
                              FilterChip(
                                  label: Text(labels[i]),
                                  selected: mask & (1 << i) != 0,
                                  onSelected: (v) {
                                    final next = mask ^ (1 << i);
                                    if (next != 0) change('mask', next);
                                  })
                          ]),
                          TextButton(
                              onPressed: () => change(
                                  MediaQuery.orientationOf(ctx) ==
                                          Orientation.landscape
                                      ? 'wide'
                                      : 'tall',
                                  null),
                              child: const Text('重置当前方向的位置'))
                        ]))));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([widget.monitor, pad]),
      builder: (context, _) {
        if (!widget.monitor.show) return const SizedBox.shrink();
        final key = MediaQuery.orientationOf(context) == Orientation.landscape
            ? 'wide'
            : 'tall';
        final data = widget.monitor.data;
        final rect = widget.monitor.parent.target?.ffiModel.rect;
        final values = [
          data.delay == null ? null : '${data.delay} ms',
          data.fps,
          data.speed,
          data.codecFormat,
          data.targetBitrate,
          data.chroma,
          rect == null ? null : '${rect.width.round()} × ${rect.height.round()}'
        ];
        final rows = [
          for (int i = 0; i < labels.length; i++)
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
          final width = (size.width - 16).clamp(32.0, 168.0);
          final height =
              (34.0 + rows.length * 21).clamp(32.0, size.height - 16);
          final dx = size.width - width - 16, dy = size.height - height - 16;
          final saved = options[key];
          double fraction(int i, double fallback) =>
              saved is List && saved.length == 2 && saved[i] is num
                  ? (saved[i] as num).toDouble().clamp(0, 1)
                  : fallback;
          final pos =
              drag ?? Offset(8 + dx * fraction(0, 1), 8 + dy * fraction(1, 0));
          return Stack(children: [
            Positioned(
                left: pos.dx,
                top: pos.dy,
                width: width,
                height: height,
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: settings,
                    onPanUpdate: locked
                        ? null
                        : (d) => setState(() {
                              final p = (drag ?? pos) + d.delta;
                              drag = Offset(
                                  p.dx.clamp(8, 8 + dx), p.dy.clamp(8, 8 + dy));
                            }),
                    onPanCancel: () => setState(() => drag = null),
                    onPanEnd: locked
                        ? null
                        : (_) {
                            final p = drag;
                            if (p != null) {
                              change(key, [
                                dx > 0 ? (p.dx - 8) / dx : 1,
                                dy > 0 ? (p.dy - 8) / dy : 0
                              ]).whenComplete(() {
                                if (mounted && drag == p)
                                  setState(() => drag = null);
                              });
                            }
                          },
                    child: Material(
                        color: const Color(0xff171c24).withOpacity(alpha / 100),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Colors.white24)),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            child: Column(children: [
                              SizedBox(
                                  height: 30,
                                  child: Row(children: [
                                    const Expanded(
                                        child: Text('质量监测',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600))),
                                    Icon(
                                        locked
                                            ? Icons.lock_outline
                                            : Icons.tune,
                                        size: 15,
                                        color: Colors.white70)
                                  ])),
                              Expanded(
                                  child: ListView(
                                      padding: EdgeInsets.zero,
                                      physics: height >= 34 + rows.length * 21
                                          ? const NeverScrollableScrollPhysics()
                                          : null,
                                      children: [
                                    for (final i in rows)
                                      SizedBox(
                                          height: 21,
                                          child: Row(children: [
                                            Flexible(
                                                child: Text(labels[i],
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            Colors.white70))),
                                            const SizedBox(width: 5),
                                            Expanded(
                                                flex: 2,
                                                child: FittedBox(
                                                    alignment:
                                                        Alignment.centerRight,
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                        values[i] ?? '—',
                                                        style: const TextStyle(
                                                            fontSize: 12,
                                                            color:
                                                                Colors.white))))
                                          ]))
                                  ]))
                            ])))))
          ]);
        });
      });
}

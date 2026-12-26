part of 'quality_float.dart';

// IDs also index the saved metric mask. New entries must be appended.
const _defaultOrder = [0, 10, 1, 7, 8, 9, 14, 11, 12, 13, 2, 4, 3, 5, 6];
const _chartKeys = <int, String>{
  0: 'latency',
  1: 'video',
  2: 'speed',
  4: 'bitrate',
  7: 'converted',
  8: 'render',
  9: 'convert',
  11: 'gesture',
  12: 'dispatch',
  13: 'interval',
  14: 'queue'
};
const _palette = {
  'blue': Color(0xff91baff),
  'green': Color(0xff79dfb6),
  'amber': Color(0xffffcb70),
  'rose': Color(0xffff989e),
  'purple': Color(0xffb9a5ff)
};
const _colorNames = {
  'auto': '自动',
  'blue': '蓝色',
  'green': '绿色',
  'amber': '琥珀',
  'rose': '玫红',
  'purple': '紫罗兰'
};

class MetricValueRule {
  MetricValueRule(this.id, this.data);
  final int id;
  final Map<String, dynamic> data;
  bool get numeric => _chartKeys.containsKey(id);
  Map<String, String> get modes => {
        'auto': '默认',
        'fixed': '固定',
        if (numeric) ...{'steps': '分段', 'gradient': '渐变'},
        if (id == 10) 'route': '按连接方式'
      };
  String get mode => modes.containsKey(data['mode']) ? data['mode'] : 'auto';
  bool get gradient => mode == 'gradient';
  bool get units => data['units'] != false;
  int? get digits =>
      data['digits'] is int && const [0, 1, 2].contains(data['digits'])
          ? data['digits']
          : null;
  late final List<double> limits = _limits();
  List<double> _limits() {
    final list = data['limits'];
    if (list is List &&
        list.length >= (gradient ? 2 : 1) &&
        list.length <= 5 &&
        list.every((v) => v is num && v.isFinite && v >= 0 && v <= 1000000)) {
      final values = list.cast<num>().map((e) => e.toDouble()).toList();
      if (values
          .asMap()
          .entries
          .every((e) => e.key == 0 || e.value - values[e.key - 1] >= .09999))
        return values;
    }
    return switch (id) {
      1 || 7 || 8 => [15, 30],
      0 => [60, 130],
      2 => [128, 1024],
      4 => [1000, 4000],
      _ => [8, 16]
    };
  }

  String name(int index) {
    final saved = data['shade$index'];
    if (saved == 'white' || _palette.containsKey(saved)) return saved;
    if (mode == 'fixed') return 'blue';
    if (mode == 'route') return ['green', 'amber', 'white'][index];
    final highGood = const [1, 2, 4, 7, 8].contains(id);
    if (index == 0) return highGood ? 'rose' : 'green';
    if (index == limits.length - (gradient ? 1 : 0))
      return highGood ? 'green' : 'rose';
    return 'amber';
  }

  Color shade(int j) => _palette[name(j)] ?? Colors.white;
  Color resolve(double? n, Color fallback, {String? route}) {
    if (mode == 'route')
      return shade(route == rdText('直连')
          ? 0
          : route == rdText('中继')
              ? 1
              : 2);
    if (mode == 'fixed') return shade(0);
    if (n == null || !n.isFinite || mode == 'auto') return fallback;
    for (var j = 0; j < limits.length; j++) {
      if (n >= limits[j]) continue;
      if (!gradient || j == 0) return shade(j);
      return Color.lerp(shade(j - 1), shade(j),
          (n - limits[j - 1]) / (limits[j] - limits[j - 1]))!;
    }
    return shade(limits.length - (gradient ? 1 : 0));
  }

  String reading(double value) {
    final metric = _chartKeys[id]!;
    final number = digits == null
        ? _reading(metric, value).split(' ').first
        : value.toStringAsFixed(digits!);
    return units ? '$number ${_unit(metric)}' : number;
  }
}

class MonitorConfig {
  MonitorConfig(this.raw);
  final Map<String, dynamic> raw;
  bool get compact => raw['compact'] == true;
  bool get independent => raw['independent'] == true;
  bool get separate => compact && independent;
  bool get colored => raw['colored'] != false;
  bool get grid => raw['grid'] != false;
  bool get fill => raw['fill'] == true;
  int get seconds => const [10, 30, 60, 120].contains(raw['seconds'])
      ? (raw['seconds'] as num).toInt()
      : 60;
  double get height => raw['height'] is num
      ? (raw['height'] as num).toDouble().clamp(20, 80)
      : 30;
  String get maskKey => separate ? 'compactMask' : 'mask';
  String get orderKey => separate ? 'compactOrder' : 'order';
  int _mask(String key, int fallback) {
    final n = raw[key];
    return n is int && n > 0 && n < (1 << QualityMetric.labels.length)
        ? n
        : fallback;
  }

  int get mask {
    final ordinary = _mask('mask', 79);
    if (separate) return _mask('compactMask', 3);
    if (raw['graphs'] == null && raw['timeline'] != null) {
      return ordinary | graphs;
    }
    return ordinary;
  }

  Map<String, dynamic> updated(String key, dynamic value) {
    final next = {...raw};
    if (next.containsKey('timeline') && next['graphs'] == null) {
      next['mask'] = _mask('mask', 79) | graphs;
      next['graphs'] = graphs;
      next.remove('timeline');
    }
    if (value == null) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    return next;
  }

  int get graphs {
    final value = raw['graphs'];
    if (value is int && value >= 0) return value;
    final old =
        _chartKeys.entries.where((e) => e.value == raw['timeline']).firstOrNull;
    return 1 << (old?.key ?? 0);
  }

  List<int> get order {
    final list = raw[orderKey];
    return {
      if (list is List) ...list.whereType<int>().where(_defaultOrder.contains),
      ..._defaultOrder
    }.toList();
  }

  MetricValueRule rule(int i) => MetricValueRule(
      i, raw['value$i'] is Map<String, dynamic> ? raw['value$i'] : {});
  double get fontSize =>
      raw['font'] is int ? (raw['font'] as int).clamp(9, 16).toDouble() : 10;
  double get rowHeight => fontSize + 5;
  Color lineColor(int i, double? value) => rule(i).data['follow'] == true
      ? rule(i).resolve(value, color(i))
      : color(i);
  double widthFor(BuildContext context) {
    final labels = QualityMetric.measure(
        context, visible.where((i) => !graph(i)), fontSize);
    return width + (labels - 42 * fontSize / 10).clamp(0.0, double.infinity);
  }

  double get width =>
      fontSize /
      10 *
      (compact ? (visible.every((i) => i < 2) ? 98.0 : 126.0) : 150.0);
  double get panelHeight {
    final rows = visible;
    final count = rows.where(graph).length;
    return (compact ? 10.0 : 37.0) +
        (rows.length - count) * rowHeight +
        (count == 0 ? 0 : count * height + (count - 1) * 20 + 17);
  }

  bool graph(int i) =>
      !compact && _chartKeys.containsKey(i) && (graphs & (1 << i)) != 0;
  late final List<int> visible =
      order.where((i) => mask & (1 << i) != 0).toList();
  String colorName(int i) =>
      _palette.containsKey(raw['color$i']) ? raw['color$i'] : 'auto';
  Color color(int i) =>
      _palette[colorName(i)] ??
      _palette[switch (i) {
        1 || 7 || 8 => 'green',
        9 || 14 => 'purple',
        11 || 12 || 13 => 'amber',
        _ => 'blue'
      }]!;
  double defaultLimit(int i) => switch (i) {
        1 || 7 || 8 => 120,
        2 => 2048,
        4 => 10000,
        0 => 250,
        _ => 50
      };
  double? limit(int i) {
    final n = raw['limit$i'];
    return n is num && n.isFinite && n >= 1 && n <= 1000000
        ? n.toDouble()
        : null;
  }
}

typedef MonitorChange = void Function(String, dynamic);

List<Widget> monitorDisplayOptions(
        BuildContext context, MonitorConfig config, MonitorChange change) =>
    [
      RdSwitchTile(
          title: Text(rdText('紧凑模式')),
          value: config.compact,
          onChanged: (v) => change('compact', v)),
      if (config.compact)
        RdSwitchTile(
            title: Text(rdText('紧凑模式独立指标')),
            value: config.independent,
            onChanged: (v) => change('independent', v)),
      RdSwitchTile(
          title: Text(rdText('锁定位置')),
          value: config.raw['lock'] == true,
          subtitle:
              Text(rdText('锁定后，按钮以外的触摸会传到远程画面。'), style: RdStyle.hint(context)),
          onChanged: (v) => change('lock', v)),
    ];

class MonitorEditor extends StatelessWidget {
  const MonitorEditor(this.config, this.change, {super.key});
  final MonitorConfig config;
  final MonitorChange change;

  @override
  Widget build(BuildContext context) {
    final order = config.order;
    final mask = config.mask;
    return Column(children: [
      RdSection(config.separate ? '紧凑模式指标' : '显示指标', [
        ReorderableListView.builder(
            proxyDecorator: (child, index, animation) => Material(
                elevation: 3,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: RdStyle.controlRadius,
                clipBehavior: Clip.antiAlias,
                child: child),
            buildDefaultDragHandles: false,
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: order.length,
            onReorder: (from, to) {
              final next = [...order];
              next.insert(to > from ? to - 1 : to, next.removeAt(from));
              change(config.orderKey, next);
            },
            itemBuilder: (context, index) {
              final i = order[index];
              final bit = 1 << i;
              final enabled = mask & bit != 0;
              final graph = config.graph(i);
              final title = rdText(QualityMetric.labels[i]);
              final label = graph ? '曲线' : '数值';
              return Padding(
                  key: ValueKey(i),
                  padding: const EdgeInsets.only(right: 16),
                  child: Row(children: [
                    ReorderableDragStartListener(
                        index: index,
                        child: SizedBox(
                            width: 38,
                            height: 48,
                            child: Icon(Icons.drag_indicator,
                                size: 18,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant))),
                    Expanded(
                        child: InkWell(
                            borderRadius: RdStyle.controlRadius,
                            onTap: () => _editValue(context, i),
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Row(children: [
                                  Flexible(
                                      child:
                                          Text(title, style: RdStyle.rowTitle)),
                                  const SizedBox(width: 3),
                                  Icon(Icons.chevron_right,
                                      size: 15,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant)
                                ])))),
                    if (!config.compact && _chartKeys.containsKey(i) && enabled)
                      RdMenu.button(context,
                          tooltip: title,
                          child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 12),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (graph)
                                      Icon(Icons.show_chart,
                                          size: 16, color: config.color(i)),
                                    Text(rdText(label),
                                        style: RdStyle.hint(context)),
                                    const Icon(Icons.expand_more, size: 16)
                                  ])),
                          itemBuilder: (ctx) => [
                                RdMenu.option(ctx, 'value', '数值',
                                    checked: !graph),
                                RdMenu.option(ctx, 'graph', '曲线',
                                    checked: graph),
                                if (graph)
                                  RdMenu.option(ctx, 'style', '曲线设置',
                                      icon: Icons.tune),
                              ],
                          onSelected: (mode) {
                            if (mode == 'style') {
                              _editGraph(context, i);
                            } else {
                              change(
                                  'graphs',
                                  mode == 'graph'
                                      ? config.graphs | bit
                                      : config.graphs & ~bit);
                            }
                          }),
                    const SizedBox(width: 6),
                    RdSwitch(
                        value: enabled,
                        onChanged: mask == bit
                            ? null
                            : (_) => change(config.maskKey, mask ^ bit))
                  ]));
            })
      ]),
      RdSection('数值与曲线', [
        RdSliderTile(
            title: '指标字号',
            min: 9,
            max: 16,
            unit: 'sp',
            value: config.fontSize,
            onChanged: (v) => change('font', v.round()),
            onReset: () => change('font', null)),
        RdSwitchTile(
            title: Text(rdText('数值着色')),
            value: config.colored,
            onChanged: (v) => change('colored', v)),
        if (!config.compact) ...[
          RdSelectTile(
              title: '时间范围',
              value: config.seconds.toString(),
              options: {
                for (final n in [10, 30, 60, 120]) '$n': '$n ${rdText('秒')}'
              },
              onChanged: (v) => change('seconds', int.parse(v))),
          RdSliderTile(
              title: '曲线高度',
              min: 20,
              max: 80,
              value: config.height,
              unit: 'dp',
              onReset: () => change('height', null),
              onChanged: (v) => change('height', v)),
          RdSwitchTile(
              title: Text(rdText('网格线')),
              value: config.grid,
              onChanged: (v) => change('grid', v)),
          RdSwitchTile(
              title: Text(rdText('曲线填充')),
              value: config.fill,
              onChanged: (v) => change('fill', v))
        ]
      ])
    ]);
  }

  void _editValue(BuildContext context, int i) {
    var rule = config.rule(i);
    final colors = {'white': '白色', ..._colorNames}..remove('auto');
    rdSheet<void>(
        context: context,
        kind: RdSheetKind.settings,
        heightId: 'metric-value-$i',
        builder: (ctx) => StatefulBuilder(builder: (context, refresh) {
              void save(Map<String, dynamic> data) {
                refresh(() => rule = MetricValueRule(i, data));
                change('value$i', data.isEmpty ? null : data);
              }

              void set(String key, dynamic value) =>
                  save({...rule.data, key: value});
              final stops = rule.limits;
              final gradient = rule.gradient;
              final unit = rule.numeric ? _unit(_chartKeys[i]!) : '';
              Widget color(int index, String label) => RdSelectTile(
                  title: label,
                  value: rule.name(index),
                  options: colors,
                  onChanged: (v) => set('shade$index', v));
              final sources = [
                for (final j in _chartKeys.keys)
                  if (i != j &&
                      _unit(_chartKeys[j]!) == unit &&
                      config.rule(j).data.isNotEmpty)
                    j
              ];
              Widget stop(int j) {
                final index = gradient ? j : j + 1;
                return Row(children: [
                  const SizedBox(width: 12),
                  if (!gradient) const Text('≥ '),
                  Flexible(
                      child: RdNumberButton(
                          title: rdText('阈值'),
                          unit: unit,
                          value: stops[j],
                          digits: 1,
                          min: j == 0 ? 0 : stops[j - 1] + .1,
                          max: j == stops.length - 1
                              ? 1000000
                              : stops[j + 1] - .1,
                          onChanged: (v) =>
                              set('limits', [...stops]..[j] = v))),
                  Expanded(
                      child: RdSelect(
                          value: rule.name(index),
                          options: colors,
                          onChanged: (v) => set('shade$index', v))),
                  IconButton(
                      tooltip: rdText('删除阈值'),
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                      onPressed: stops.length <= (gradient ? 2 : 1)
                          ? null
                          : () {
                              final next = {
                                ...rule.data,
                                'limits': [...stops]..removeAt(j)
                              };
                              final last = stops.length - (gradient ? 1 : 0);
                              for (var k = index; k < last; k++) {
                                next['shade$k'] = rule.name(k + 1);
                              }
                              next.remove('shade$last');
                              save(next);
                            })
                ]);
              }

              return SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                      child: RdSection(QualityMetric.labels[i], [
                    RdSelectTile(
                        title: '数值颜色',
                        value: rule.mode,
                        options: rule.modes,
                        onChanged: (v) => set('mode', v)),
                    if (rule.mode == 'fixed') color(0, '颜色'),
                    if (rule.mode == 'route') ...[
                      color(0, '直连'),
                      color(1, '中继'),
                      color(2, '未知')
                    ],
                    if (gradient || rule.mode == 'steps') ...[
                      if (!gradient) color(0, '低于首个阈值'),
                      for (var j = 0; j < stops.length; j++) stop(j),
                      if (stops.length < 5 && stops.last <= 999999.9)
                        TextButton(
                            onPressed: () => set('limits', [
                                  ...stops,
                                  (stops.last + 10).clamp(0, 1000000)
                                ]),
                            child: Text(rdText('添加阈值'))),
                    ],
                    if (rule.numeric) ...[
                      RdSwitchTile(
                          title: Text(rdText('曲线跟随数值颜色')),
                          value: rule.data['follow'] == true,
                          onChanged: (v) => set('follow', v)),
                      RdSwitchTile(
                          title: Text(rdText('显示单位')),
                          value: rule.units,
                          onChanged: (v) => set('units', v)),
                      RdSelectTile(
                          title: '小数位数',
                          value: rule.digits?.toString() ?? 'auto',
                          options: const {
                            'auto': '默认',
                            '0': '0',
                            '1': '1',
                            '2': '2'
                          },
                          onChanged: (v) => set('digits', int.tryParse(v))),
                      if (sources.isNotEmpty)
                        RdSelectTile(
                            title: '复制颜色规则',
                            value: 'choose',
                            options: {
                              'choose': '选择指标',
                              for (final j in sources)
                                '$j': QualityMetric.labels[j]
                            },
                            onChanged: (v) {
                              final source = int.tryParse(v);
                              if (source != null)
                                save({
                                  ...config.rule(source).data,
                                  'units': rule.units,
                                  'digits': rule.digits
                                });
                            }),
                    ],
                    TextButton(
                        onPressed: () => save({}), child: Text(rdText('恢复默认')))
                  ])));
            }));
  }

  void _editGraph(BuildContext context, int i) {
    var color = config.colorName(i);
    var limit = config.limit(i);
    rdSheet<void>(
        context: context,
        kind: RdSheetKind.settings,
        heightId: 'metric-graph-$i',
        builder: (ctx) => StatefulBuilder(
            builder: (context, refresh) => SafeArea(
                top: false,
                child: SingleChildScrollView(
                    child: RdSection(QualityMetric.labels[i], [
                  RdSelectTile(
                      title: '曲线颜色',
                      value: color,
                      options: _colorNames,
                      onChanged: (v) {
                        refresh(() => color = v);
                        change('color$i', v);
                      }),
                  RdSelectTile(
                      title: '纵轴范围',
                      value: limit == null ? 'auto' : 'fixed',
                      options: const {'auto': '自动', 'fixed': '固定'},
                      onChanged: (v) {
                        refresh(() => limit =
                            v == 'auto' ? null : config.defaultLimit(i));
                        change('limit$i', limit);
                      }),
                  if (limit != null)
                    ListTile(
                        title: Text(rdText('纵轴上限')),
                        trailing: RdNumberButton(
                            title: rdText('纵轴上限'),
                            value: limit!,
                            min: 1,
                            max: 1000000,
                            unit: _unit(_chartKeys[i]!),
                            onChanged: (v) {
                              refresh(() => limit = v);
                              change('limit$i', v);
                            })),
                ])))));
  }
}

import 'package:flutter_hbb/mobile/ui/strings.dart';
import '../ui/code_editor.dart';
import '../ui/lua_language.dart';
import '../../models/control_program.dart';
import 'control_surface.dart';
import 'session_controls.dart' show previewLayoutPreset;
import 'package:flutter/material.dart';
import '../../models/control_pad_settings.dart';
import '../ui/input.dart';
import '../ui/menu.dart';
import '../ui/ui_failures.dart';
import 'floating_control_pad.dart';
import 'quality_float.dart';
import '../../models/model.dart' show VideoSample;
import 'rd_ui.dart';

const _catalog = {
  '基础组件': {
    '按钮': Icons.touch_app_outlined,
    '开关': Icons.toggle_on_outlined,
    '单选': Icons.radio_button_checked,
    '多选': Icons.checklist_rounded,
    '滑动条': Icons.tune_rounded,
    '输入框': Icons.text_fields,
    '搜索框': Icons.search,
    '自适应表单': Icons.view_list_outlined,
    '精确数值': Icons.pin_outlined,
    '代码编辑器': Icons.code_rounded
  },
  '导航与容器': {
    '底部导航': Icons.space_dashboard_outlined,
    '设置选择行': Icons.chevron_right,
    '分段选择': Icons.view_week_outlined,
    '列表与分组': Icons.view_agenda_outlined,
    '折叠区域': Icons.expand_more,
    '菜单': Icons.more_horiz,
    '选项菜单': Icons.arrow_drop_down_circle_outlined,
    '设置恢复': Icons.history,
    '布局预览': Icons.dashboard_outlined,
    '排列形态': Icons.grid_view_rounded,
    '抽屉': Icons.vertical_align_bottom,
    '弹窗': Icons.web_asset_outlined
  },
  '远控组件': {
    '控制按键': Icons.mouse_outlined,
    '堆叠': Icons.layers_outlined,
    '扇形与环形': Icons.radar,
    '网格与条状': Icons.grid_view,
    '方向键': Icons.control_camera,
    '分段组合': Icons.view_column,
    '滚轮与摇杆': Icons.gamepad_outlined,
    '连接监测': Icons.monitor_heart_outlined
  }
};

class RdPreview extends StatefulWidget {
  const RdPreview({super.key, this.canHide = false});
  final bool canHide;
  @override
  State<RdPreview> createState() => _GalleryState();
}

class _GalleryState extends State<RdPreview> {
  int mode = 0;
  bool narrow = false, large = false;
  String? detail;
  void select(String? name) => setState(() => detail = name);
  @override
  Widget build(BuildContext context) {
    final brightness =
        [Theme.of(context).brightness, Brightness.light, Brightness.dark][mode];
    final theme = rdMobileTheme(ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorSchemeSeed: const Color(0xff093eb0)));
    return PopScope(
        canPop: detail == null,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && detail != null) select(null);
        },
        child: Theme(
            data: theme,
            child: Builder(
                builder: (ctx) => Scaffold(
                    appBar: AppBar(
                        title: Text(detail ?? 'UI 组件库'),
                        leading: detail == null
                            ? null
                            : BackButton(onPressed: () => select(null)),
                        actions: [
                          RdMenu.button(ctx,
                              tooltip: '组件库选项',
                              icon: const Icon(Icons.more_horiz),
                              itemBuilder: (_) => [
                                    RdMenu.option(ctx, 'narrow', '窄屏预览',
                                        checked: narrow),
                                    RdMenu.option(ctx, 'large', '放大文字',
                                        checked: large),
                                    if (detail != null)
                                      RdMenu.option(ctx, 'mode', '切换深浅色'),
                                    if (detail == null)
                                      RdMenu.option(ctx, 'errors', '界面异常记录'),
                                    if (widget.canHide && detail == null)
                                      RdMenu.option(ctx, 'hide', '隐藏关于页入口')
                                  ],
                              onSelected: (v) {
                                if (v == 'errors') {
                                  Navigator.push(
                                      ctx,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const UiFailurePage()));
                                  return;
                                }
                                if (v == 'hide') {
                                  Navigator.pop(ctx, true);
                                  return;
                                }
                                setState(() {
                                  if (v == 'large') large = !large;
                                  if (v == 'narrow') narrow = !narrow;
                                  if (v == 'mode')
                                    mode =
                                        brightness == Brightness.light ? 2 : 1;
                                });
                              })
                        ]),
                    body: SafeArea(
                        top: false,
                        child: Center(
                            child: ConstrainedBox(
                                constraints: BoxConstraints(
                                    maxWidth: narrow ? 320 : 660),
                                child: MediaQuery(
                                    data: MediaQuery.of(ctx).copyWith(
                                        textScaler: large
                                            ? const TextScaler.linear(1.4)
                                            : MediaQuery.textScalerOf(ctx)),
                                    child: detail == null
                                        ? ListView(
                                            key:
                                                const PageStorageKey('gallery'),
                                            padding: const EdgeInsets.only(
                                                bottom: 18),
                                            children: [
                                                Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 12),
                                                    child: RdSegments(
                                                        options: const [
                                                          '跟随系统',
                                                          '浅色',
                                                          '深色'
                                                        ],
                                                        index: mode,
                                                        select: (v) => setState(
                                                            () => mode = v))),
                                                for (final group
                                                    in _catalog.entries)
                                                  RdSection(group.key, [
                                                    for (final item
                                                        in group.value.entries)
                                                      ListTile(
                                                          onTap: () =>
                                                              select(item.key),
                                                          leading: Icon(
                                                              item.value,
                                                              size: 21),
                                                          title: Text(item.key),
                                                          trailing: Row(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                ExcludeSemantics(
                                                                    child: IgnorePointer(
                                                                        child: previewIcon(
                                                                            ctx,
                                                                            item.key))),
                                                                const SizedBox(
                                                                    width: 9),
                                                                const Icon(
                                                                    Icons
                                                                        .chevron_right,
                                                                    size: 17)
                                                              ]))
                                                  ])
                                              ])
                                        : _Detail(detail!,
                                            key: ValueKey(detail))))))))));
  }

  Widget previewIcon(BuildContext context, String name) {
    final c = Theme.of(context).colorScheme;
    return switch (name) {
      '开关' => RdSwitch(value: true, onChanged: (_) {}),
      '按钮' => FilledButton(onPressed: () {}, child: Text(rdText('确定'))),
      '单选' => Icon(Icons.radio_button_checked, color: c.primary, size: 19),
      '多选' => const Row(children: [
          RdCheckbox(value: true),
          SizedBox(width: 6),
          RdCheckbox(value: false)
        ]),
      '滑动条' => SizedBox(
          width: 62,
          child: LinearProgressIndicator(
              value: .65, borderRadius: BorderRadius.circular(4))),
      '输入框' => Text('Aa', style: TextStyle(color: c.onSurfaceVariant)),
      '分段选择' => Icon(Icons.view_week_rounded, color: c.primary),
      '连接监测' =>
        Text('30 FPS', style: RdStyle.caption.copyWith(color: c.primary)),
      _ => const SizedBox.shrink()
    };
  }
}

class _Detail extends StatefulWidget {
  const _Detail(this.name, {super.key});
  final String name;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  bool enabled = true;
  Map<String, dynamic> monitorStyle = <String, dynamic>{'mask': 1039};
  MonitorConfig get monitorConfig =>
      MonitorConfig({...monitorStyle, 'compact': enabled});

  void monitorSettings() {
    rdSheet<void>(
        context: context,
        kind: RdSheetKind.settings,
        heightId: 'gallery-monitor',
        builder: (ctx) => StatefulBuilder(builder: (context, refresh) {
              void update(String key, dynamic value) {
                edit(() {
                  if (key == 'compact') enabled = value;
                  monitorStyle = monitorConfig.updated(key, value);
                });
                refresh(() {});
              }

              return SafeArea(
                  top: false,
                  child: ListView(shrinkWrap: true, children: [
                    RdSection('连接监测',
                        monitorDisplayOptions(context, monitorConfig, update)),
                    MonitorEditor(monitorConfig, update),
                  ]));
            }));
  }

  int index = 0, mask = 17, count = 4, interval = 240;
  double size = 44;
  final picked = {'Ctrl'};
  String arrangement = 'auto';
  String status = '', effect = 'shift', shape = 'auto';
  final pad = ControlPadSettings();
  final trace = ValueNotifier('');
  String get name => widget.name;
  bool get remote => _catalog['远控组件']!.containsKey(name);
  @override
  void initState() {
    super.initState();
    if (remote) configure();
  }

  @override
  void dispose() {
    trace.dispose();
    pad.dispose();
    super.dispose();
  }

  void configure() {
    trace.value = '';
    final layout = ControlLayout();
    const center = Offset(.5, .5);
    if (name == '方向键') {
      layout.addDirectionalPad();
      final panel = layout.panels.single;
      panel.landscape = panel.portrait = center;
    } else if (name == '网格与条状' || name == '分段组合') {
      layout.addEditingStack();
      final panel = layout.panels.single;
      panel.axis = name == '分段组合'
          ? 'segments'
          : index == 0
              ? 'grid'
              : 'horizontal';
      panel.landscape = panel.portrait = center;
    } else if (name == '堆叠' || name == '扇形与环形') {
      layout.addEditingStack();
      final panel = layout.panels.first;
      panel.portrait = panel.landscape = center;
      panel.style = {
        'movable': false,
        'stackEffect': effect,
        'browseShape': shape,
        'browseOpen': interval,
        'browseClose': interval,
        'arc': 180,
        'heading': 270
      };
      if (name == '扇形与环形') {
        panel.axis = index == 0 ? 'fan' : 'ring';
        panel.foldable = true;
      }
      if (count < 4) panel.keys.removeRange(count, 4);
      while (panel.keys.length < count) {
        panel.keys.add(ControlKey(
            layout.nextId, 'F' + (panel.keys.length + 1).toString()));
      }
    } else if (name != '连接监测') {
      final joystick = name == '滚轮与摇杆' && index == 1;
      layout.keys.add(ControlKey(
          0,
          name == '控制按键'
              ? ['left', 'middle', 'right'][index]
              : joystick
                  ? 'touchArea'
                  : 'wheel',
          portrait: center,
          landscape: center,
          style: {
            'movable': false,
            if (joystick) ...{
              'touchMode': 'joystick',
              'widthPct': 250,
              'heightPct': 250
            }
          }));
    }
    pad.layout = layout;
    pad.buttonSize = size.round();
  }

  void edit(VoidCallback fn) => setState(() {
        fn();
        if (name == '设置恢复') trace.value = size.toString();
        if (remote) configure();
      });
  void show(String v) => setState(() => status = v);
  Widget segment(List<String> options) => RdSegments(
      options: options, index: index, select: (i) => edit(() => index = i));
  Widget toggle(String text) => RdSwitchTile(
      title: Text(text),
      value: enabled,
      onChanged: (v) => edit(() => enabled = v));
  Widget slider() => RdSlider(
      stacked: true,
      title: '大小',
      min: 32,
      max: 64,
      unit: ' dp',
      value: size,
      onChanged: (v) => edit(() => size = v));
  Widget multi() => Wrap(spacing: 7, runSpacing: 6, children: [
        for (final s in ['Ctrl', 'Alt', 'Shift', 'Win'])
          RdMultiSelect(
              label: Text(s),
              selected: picked.contains(s),
              onSelected: (on) => edit(() {
                    if (on) {
                      picked.add(s);
                    } else {
                      picked.remove(s);
                    }
                  }))
      ]);
  Widget demo(BuildContext ctx) {
    switch (name) {
      case '按钮':
        return Wrap(spacing: 8, children: [
          FilledButton(
              onPressed: enabled ? () => show('已确认') : null,
              child: Text(rdText('确定'))),
          TextButton(
              onPressed: enabled ? () => show('已取消') : null,
              child: Text(rdText('取消')))
        ]);
      case '开关':
        return RdSwitch(
            value: enabled, onChanged: (v) => edit(() => enabled = v));
      case '单选':
        return Column(children: [
          for (final e in ['均衡', '高清', '流畅'].asMap().entries)
            RdChoice(
                Text(e.value), e.key, index, (v) => edit(() => index = e.key))
        ]);
      case '多选':
        return multi();
      case '滑动条':
        return slider();
      case '代码编辑器':
        return const LuaExample(full: false);
      case '布局预览':
        return FilledButton.tonalIcon(
          icon: const Icon(Icons.preview_outlined),
          label: Text(rdText('预览鼠标布局')),
          onPressed: () async {
            final layout = ControlLayout.standard(mouse: true);
            final applied = await previewLayoutPreset(ctx, pad, '鼠标布局', layout);
            if (applied && mounted) {
              pad.layout = layout;
              show('已应用到当前示例');
            }
          },
        );
      case '排列形态':
        return RdArrangementPicker(
            arrangement, (axis) => edit(() => arrangement = axis));
      case '搜索框':
        return RdSearchField(hint: '搜索组件', onChanged: (v) => show(v));
      case '精确数值':
        return RdNumberButton(
            title: '按键大小',
            value: size,
            min: 32,
            max: 64,
            unit: ' dp',
            onChanged: (v) => edit(() => size = v));
      case '选项菜单':
        return RdSelect(
            value: index.toString(),
            options: const {'0': '自动', '1': '横向', '2': '纵向'},
            onChanged: (v) => edit(() => index = int.parse(v)));
      case '设置恢复':
        return Row(children: [
          Expanded(child: slider()),
          RdRecovery(
              '示例',
              {
                '大小': RdSettingValue(() => size,
                    (v) async => edit(() => size = (v as num).toDouble()),
                    initial: 44.0)
              },
              sources: [trace],
              draft: true)
        ]);
      case '自适应表单':
        return const RdForm(
            labels: ['名称', '快捷键'],
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              RdFormField(label: '名称', child: RdInput(hint: '复制')),
              SizedBox(height: 10),
              RdFormField(label: '快捷键', child: RdInput(hint: 'Ctrl+C'))
            ]));
      case '输入框':
        return RdInput(
            hint: '设备名称',
            enabled: enabled,
            error: index == 1 ? '请填写设备名称' : null);
      case '底部导航':
        return RdNavigation(
            index: index,
            select: (v) => edit(() => index = v),
            items: const [
              (
                '设备',
                Icons.desktop_windows_outlined,
                Icons.desktop_windows_rounded
              ),
              ('本机', Icons.smartphone_outlined, Icons.smartphone_rounded),
              ('设置', Icons.settings_outlined, Icons.settings_rounded)
            ]);
      case '设置选择行':
        return RdValueRow(
            title: '点击策略',
            value: ['自动', '即时响应', '优先组合手势'][index],
            onTap: (anchor) async {
              final value = await rdAnchoredChoice(
                  anchor, const {'0': '自动', '1': '即时响应', '2': '优先组合手势'},
                  selected: index.toString());
              if (mounted && value != null)
                edit(() => index = int.parse(value));
            });
      case '分段选择':
        return segment(['最近访问', '收藏', '已发现']);
      case '折叠区域':
        return RdExpandable('demo',
            title: Text(rdText('更多选项')), children: [toggle('指针跟随')]);
      case '列表与分组':
        return Column(children: [
          RdTile(Icons.desktop_windows_outlined, '工作站', () => show('工作站'),
              value: '在线'),
          toggle('自动重连'),
          RdSelectTile(
              title: '排列方向',
              value: index.toString(),
              options: const {'0': '自动', '1': '横向', '2': '纵向'},
              onChanged: (v) => edit(() => index = int.parse(v))),
          RdSliderTile(
              title: '大小',
              min: 32,
              max: 64,
              unit: 'dp',
              value: size,
              onChanged: (v) => edit(() => size = v))
        ]);
      case '菜单':
        return RdMenu.button(ctx,
            tooltip: '打开菜单',
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => [
                  for (final s in ['重命名', '收藏', '设备信息'])
                    RdMenu.option(ctx, s, s)
                ],
            onSelected: show);
      case '弹窗':
        return FilledButton.tonal(
            onPressed: () async {
              final result = await rdConfirm(ctx, '恢复默认外观？', '此操作仅用于预览。');
              if (mounted) show(result ? '已确认' : '已取消');
            },
            child: Text(rdText('打开弹窗')));
      case '抽屉':
        return FilledButton.tonal(
            onPressed: () => rdSheet<void>(
                context: ctx,
                kind: RdSheetKind.settings,
                heightId: 'gallery-display',
                builder: (c) => RdSheetPage(
                        title: '画面设置',
                        close: () => Navigator.pop(c),
                        children: [
                          RdSection('图像质量', [
                            for (final e in ['均衡', '高清', '流畅'].asMap().entries)
                              RdChoice(Text(e.value), e.key, index, (_) {
                                edit(() => index = e.key);
                                Navigator.pop(c);
                              })
                          ])
                        ])),
            child: Text(rdText('打开抽屉')));
      case '连接监测':
        final config = monitorConfig;
        final charts = config.visible.where(config.graph).toList();
        final values = [
          '28 ms',
          '30',
          '1250 kB/s',
          'H264',
          '1500',
          '4:2:0',
          '1920 × 1080',
          '30',
          '30',
          '1.1 ms',
          rdText('直连'),
          '4 ms',
          '2 ms',
          '33 ms',
          '0.4 ms'
        ];
        return SizedBox(
            width: config.widthFor(context),
            height: config.panelHeight,
            child: QualityPanel(
              compact: enabled,
              locked: monitorStyle['lock'] == true,
              onLock: () => edit(
                  () => monitorStyle['lock'] = monitorStyle['lock'] != true),
              onSettings: monitorSettings,
              config: config,
              charts: charts,
              samples: [
                for (var i = 120 - config.seconds; i <= 120; i++)
                  VideoSample(
                      timeMs: i * 1000,
                      latency:
                          i == 120 ? 28 : 21 + i * 7 % 9 + (i == 113 ? 32 : 0),
                      videoFps: i == 113 ? 18 : 30,
                      renderFps: i == 113 ? 17 : 30,
                      queueMs: .4,
                      conversionMs: 1.1,
                      receiveKB: 1250,
                      bitrate: 1500,
                      convertedFps: 30,
                      gestureMs: 4,
                      dispatchMs: 2,
                      intervalMs: 33)
              ],
              rows: [
                for (final i in config.visible)
                  if (!config.graph(i))
                    QualityMetric(i, values[i], colored: config.colored)
              ],
            ));
      default:
        return Stack(children: [
          FloatingControlPad.preview(
              key:
                  ValueKey((name, index, count, effect, shape, size, interval)),
              settings: pad,
              trace: (s) => trace.value = s,
              onEdit: (id) => trace.value = pad.layout.key(id).command)
        ]);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: RdPreviewFrame(
                child: Material(
                    type: MaterialType.transparency,
                    child: Container(
                        constraints: const BoxConstraints(minHeight: 126),
                        height: remote ? 246 : null,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(6),
                        child: demo(context))))),
        if (remote)
          ValueListenableBuilder<String>(
              valueListenable: trace,
              builder: (_, s, __) => Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                      s.isEmpty
                          ? (name == '连接监测'
                              ? '模拟连接数据'
                              : name == '堆叠'
                                  ? '滑动切换，长按展开，轻触试用'
                                  : '本地试用')
                          : s,
                      textAlign: TextAlign.center,
                      style: RdStyle.hint(context)))),
        if (status.isNotEmpty) Center(child: Text(status)),
        if (name == '控制按键' || name == '滚轮与摇杆' || name == '扇形与环形')
          RdSection(
              '外观',
              [
                segment(name == '控制按键'
                    ? ['左键', '中键', '右键']
                    : name == '滚轮与摇杆'
                        ? ['滚轮', '摇杆']
                        : ['扇形', '环形']),
                slider()
              ],
              inset: 12),
        if (name == '网格与条状')
          RdSection('排列', [
            segment(['网格', '条状'])
          ]),
        if (name == '堆叠')
          RdSection(
              '排列与行为',
              [
                ListTile(
                    title: Text(rdText('切换动效')),
                    trailing: RdSelect(
                        value: effect,
                        options: const {
                          'draw': '抽叠',
                          'shift': '抽牌',
                          'linear': '平移',
                          'flip': '翻转',
                          'fade': '淡切'
                        },
                        onChanged: (v) => edit(() => effect = v))),
                ListTile(
                    title: Text(rdText('长按展开')),
                    trailing: RdSelect(
                        value: shape,
                        options: const {
                          'auto': '自动',
                          'row': '横排',
                          'column': '竖排',
                          'grid': '网格',
                          'ring': '环形',
                          'fan': '扇形',
                          'stair': '阶梯'
                        },
                        onChanged: (v) => edit(() => shape = v))),
                RdSlider(
                    stacked: true,
                    title: '成员数量',
                    min: 2,
                    max: 8,
                    value: count.toDouble(),
                    onChanged: (v) => edit(() => count = v.round())),
                RdSlider(
                    stacked: true,
                    title: '展开时长',
                    min: 80,
                    max: 500,
                    value: interval.toDouble(),
                    unit: ' ms',
                    onChanged: (v) => edit(() => interval = v.round()))
              ],
              inset: 12),
        if (name == '连接监测') RdSection('显示', [toggle('紧凑模式')]),
        if (name == '多选')
          RdSection('方向与列表', [
            RdDirectionPicker(
                mask: mask, onChanged: (v) => edit(() => mask = v)),
            for (final v in [true, false, null])
              ListTile(
                  title: Text(v == null
                      ? '部分选中'
                      : v
                          ? '选中'
                          : '未选中'),
                  trailing: RdCheckbox(value: v))
          ]),
        if (['开关', '按钮', '输入框'].contains(name))
          RdSection('状态', [
            toggle(name == '开关' ? '自动重连' : '启用'),
            if (name == '开关')
              RdSwitchTile(
                  title: Text(rdText('禁用状态')), value: false, onChanged: null),
            if (name == '输入框') segment(['普通', '错误'])
          ]),
        if (name == '分段选择' || name == '单选' || name == '抽屉')
          RdSection('当前选择', [
            ListTile(
                title: Text((name == '分段选择'
                    ? ['最近访问', '收藏', '已发现']
                    : ['均衡', '高清', '流畅'])[index]))
          ]),
      ]);
}

class LuaExample extends StatefulWidget {
  const LuaExample({super.key, this.full = true});
  final bool full;
  @override
  State<LuaExample> createState() => _LuaExampleState();
}

class _LuaExampleState extends State<LuaExample> {
  final doc = LuaDocument('''-- 轻点切换复制和粘贴
local ink = param.color("指示灯", 0xff65daab)
local size = param.number("缩放", 92, 60, 100)
local light = param.boolean("显示指示灯", true)
if event == Event.Tap then
  action(state + 1)
  remember(1 - state)
  print(event, state)
end

if state == 1 then
  if light then circle(0.8, 0.2, 0.08, ink) end
  transform(0, 0, size / 100, 0)
end
animate(160, 1)''');
  final feedback = ValueNotifier<List<String>>([]);
  late Map program = sample();
  @override
  void initState() {
    super.initState();
    doc.addListener(() {
      if (program['lua'] != doc.text) program = sample();
    });
  }

  Map sample() => {
        'lua': doc.text,
        'events': ['tap'],
        'steps': [
          {'command': 'Ctrl+C'},
          {'command': 'Ctrl+V'}
        ]
      };
  @override
  void dispose() {
    doc.dispose();
    feedback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RdCodeEditor(
      full: widget.full,
      document: doc,
      feedback: feedback,
      actions: const ['复制', '粘贴'],
      steps: program['steps'],
      events: const {'tap'},
      check: () {
        try {
          ControlFrame.evaluate(program, 'tap', 0);
          return null;
        } on FormatException catch (e) {
          return e.message;
        }
      },
      preview: (_) => Center(
          child: ControlSurface(
              program: program,
              delay: const Duration(milliseconds: 350),
              trace: (s) => feedback.value = [s, ...feedback.value.take(19)],
              child: const SizedBox.square(
                  dimension: 64, child: Icon(Icons.copy)))));
}

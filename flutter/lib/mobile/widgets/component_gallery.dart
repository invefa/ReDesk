import 'package:flutter/material.dart';
import '../../models/control_pad_settings.dart';
import '../ui/input.dart';
import '../ui/menu.dart';
import '../ui/ui_failures.dart';
import 'floating_control_pad.dart';
import 'quality_float.dart';
import 'rd_ui.dart';

const _catalog = {
  '基础组件': {
    '按钮': Icons.touch_app_outlined,
    '开关': Icons.toggle_on_outlined,
    '单选': Icons.radio_button_checked,
    '多选': Icons.checklist_rounded,
    '滑动条': Icons.tune_rounded,
    '输入框': Icons.text_fields
  },
  '导航与容器': {
    '分段选择': Icons.view_week_outlined,
    '列表与分组': Icons.view_agenda_outlined,
    '折叠区域': Icons.expand_more,
    '菜单': Icons.more_horiz,
    '抽屉': Icons.vertical_align_bottom,
    '弹窗': Icons.web_asset_outlined
  },
  '远控组件': {
    '控制按键': Icons.mouse_outlined,
    '堆叠': Icons.layers_outlined,
    '扇形与环形': Icons.radar,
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
      '按钮' => FilledButton(onPressed: () {}, child: const Text('确定')),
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
  int index = 0, mask = 17, count = 4, interval = 240;
  double size = 44;
  final picked = {'Ctrl'};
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
    final layout = ControlLayout();
    const center = Offset(.5, .5);
    if (name == '堆叠' || name == '扇形与环形') {
      layout.addEditingStack();
      final panel = layout.panels.first;
      panel.portrait = panel.landscape = center;
      panel.style = {
        'movable': false,
        'stackEffect': effect,
        'browseShape': shape,
        'browseOpen': interval,
        'browseClose': interval,
        'stackDuration': interval,
        'arc': 180,
        'heading': 270
      };
      if (name == '扇形与环形') panel.axis = index == 0 ? 'fan' : 'ring';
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
              child: const Text('确定')),
          TextButton(
              onPressed: enabled ? () => show('已取消') : null,
              child: const Text('取消'))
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
      case '输入框':
        return RdInput(
            hint: '设备名称',
            enabled: enabled,
            error: index == 1 ? '请填写设备名称' : null);
      case '分段选择':
        return segment(['最近访问', '收藏', '已发现']);
      case '折叠区域':
        return RdExpandable('demo',
            title: const Text('更多选项'), children: [toggle('指针跟随')]);
      case '列表与分组':
        return Column(children: [
          RdTile(Icons.desktop_windows_outlined, '工作站', () => show('工作站'),
              value: '在线'),
          toggle('自动重连')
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
            child: const Text('打开弹窗'));
      case '抽屉':
        return FilledButton.tonal(
            onPressed: () => rdSheet<void>(
                context: ctx,
                kind: RdSheetKind.settings,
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
            child: const Text('打开抽屉'));
      case '连接监测':
        return Material(
            color: RdStyle.overlaySurface,
            borderRadius: RdStyle.controlRadius,
            child: SizedBox(
                width: enabled ? 126 : 164,
                child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      for (final e in {
                        0: '28 ms',
                        1: '30',
                        2: '1.2 MB/s',
                        3: 'H264',
                        10: '直连'
                      }.entries)
                        QualityMetric(e.key, e.value, compact: enabled)
                    ]))));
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
                      style: RdStyle.caption))),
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
        if (name == '堆叠')
          RdSection(
              '排列与行为',
              [
                ListTile(
                    title: const Text('切换动效'),
                    trailing: RdSelect(
                        value: effect,
                        options: const {
                          'draw': '抽叠',
                          'shift': '循环抽叠',
                          'flip': '翻转',
                          'fade': '淡切'
                        },
                        onChanged: (v) => edit(() => effect = v))),
                ListTile(
                    title: const Text('长按展开'),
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
              const RdSwitchTile(
                  title: Text('禁用状态'), value: false, onChanged: null),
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

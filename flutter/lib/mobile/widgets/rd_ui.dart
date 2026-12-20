export '../ui/selection.dart';
export '../ui/recovery.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:flutter/material.dart';

import '../ui/controls.dart';
import '../ui/input.dart';
import '../ui/menu.dart';
import '../ui/panel.dart';
export '../ui/panel.dart';
import '../ui/slider.dart';
import '../ui/theme.dart';
export '../ui/controls.dart';
export '../ui/slider.dart';
export '../ui/theme.dart';

class RdSection extends StatelessWidget {
  const RdSection(this.title, this.children,
      {super.key, this.inset = 0, this.actions});
  final String title;
  final List<Widget> children;
  final double inset;
  final Widget? actions;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: RdStyle.pageInset, vertical: 6),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(
                    left: RdStyle.contentInset, top: 6, bottom: 8),
                child: Row(children: [
                  Expanded(
                      child: Text(title,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: colors.onSurfaceVariant))),
                  if (actions != null) actions!
                ])),
          Material(
              color: colors.surface,
              borderRadius: RdStyle.groupRadius,
              clipBehavior: Clip.antiAlias,
              child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: inset, vertical: inset + 2),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children)))
        ]));
  }
}

class RdTile extends StatelessWidget {
  const RdTile(this.icon, this.label, this.tap, {super.key, this.value = ''});
  final IconData icon;
  final String label, value;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: tap,
      leading: Icon(icon, size: 24),
      minLeadingWidth: 24,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: RdStyle.contentInset),
      horizontalTitleGap: 12,
      title: Text(label),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value.isNotEmpty)
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 5),
        const Icon(Icons.chevron_right, size: 18)
      ]));
}

class RdPreview extends StatefulWidget {
  const RdPreview({super.key, this.canHide = false});
  final bool canHide;
  @override
  State<RdPreview> createState() => _PreviewState();
}

class _PreviewState extends State<RdPreview> {
  bool enabled = true, narrow = false, large = false;
  int mode = 0;
  String shape = 'round';
  String quality = '均衡';
  double speed = 1;
  @override
  Widget build(BuildContext context) => Theme(
      data: rdMobileTheme(ThemeData(
          useMaterial3: true,
          brightness: [
            Theme.of(context).brightness,
            Brightness.light,
            Brightness.dark
          ][mode],
          colorSchemeSeed: const Color(0xff093eb0))),
      child: Builder(
          builder: (context) => Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              appBar: AppBar(title: const Text('UI 组件库'), actions: [
                if (widget.canHide)
                  RdMenu.button(context,
                      tooltip: '组件库选项',
                      icon: const Icon(Icons.more_horiz),
                      itemBuilder: (_) =>
                          [RdMenu.option(context, 'hide', '隐藏关于页入口')],
                      onSelected: (_) => Navigator.pop(context, true))
              ]),
              body: Center(
                  child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: narrow ? 320 : double.infinity),
                      child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                              textScaler: large
                                  ? const TextScaler.linear(1.4)
                                  : MediaQuery.textScalerOf(context)),
                          child: ListView(children: [
                            RdSection('外观', [
                              RdSegments(
                                  options: const ['跟随系统', '浅色', '深色'],
                                  index: mode,
                                  select: (v) => setState(() => mode = v)),
                              RdSwitchTile(
                                  title: const Text('窄屏预览'),
                                  value: narrow,
                                  onChanged: (v) => setState(() => narrow = v)),
                              RdSwitchTile(
                                  title: const Text('放大文字'),
                                  value: large,
                                  onChanged: (v) => setState(() => large = v)),
                              ListTile(
                                  title: const Text('形状'),
                                  subtitle: const Text('选择组件轮廓'),
                                  trailing: RdSelect(
                                      value: shape,
                                      options: const {
                                        'round': '圆角矩形',
                                        'circle': '圆形'
                                      },
                                      onChanged: (v) =>
                                          setState(() => shape = v))),
                              Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: RdPreviewFrame(
                                      child: Center(
                                          child: Container(
                                              width: 50,
                                              height: 50,
                                              decoration: BoxDecoration(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          shape == 'circle'
                                                              ? 25
                                                              : 10)),
                                              child: Icon(
                                                  Icons.touch_app_outlined,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onPrimary)))))
                            ]),
                            const RdSection(
                                '输入和状态',
                                [
                                  RdInput(hint: '设备名称'),
                                  SizedBox(height: 10),
                                  RdInput(hint: '服务器地址', error: '请填写地址'),
                                  RdSwitchTile(
                                      title: Text('禁用状态'),
                                      value: false,
                                      onChanged: null),
                                  LinearProgressIndicator(value: .65),
                                ],
                                inset: 12),
                            RdSection('设备与操作', [
                              RdTile(
                                  Icons.desktop_windows_outlined,
                                  '工作站',
                                  () => rdSheet<void>(
                                      context: context,
                                      builder: (c) => SafeArea(
                                              child: RdSection('设备操作', [
                                            RdTile(Icons.close, '取消',
                                                () => Navigator.pop(c))
                                          ]))),
                                  value: '在线'),
                              RdSwitchTile(
                                  title: const Text('指针跟随'),
                                  value: enabled,
                                  onChanged: (v) =>
                                      setState(() => enabled = v)),
                              ListTile(
                                  title: const Text('移动速度'),
                                  subtitle: RdSlider(
                                      title: '移动速度',
                                      digits: 1,
                                      unit: '倍',
                                      value: speed,
                                      min: .5,
                                      max: 2,
                                      onChanged: (v) =>
                                          setState(() => speed = v)))
                            ]),
                            RdSection('面板', [
                              RdTile(
                                  Icons.tune,
                                  '画面设置',
                                  () => rdSheet<void>(
                                      kind: RdSheetKind.settings,
                                      context: context,
                                      builder: (ctx) => RdSheetPage(
                                              title: '画面设置',
                                              close: () => Navigator.pop(ctx),
                                              children: [
                                                RdSection('图像质量', [
                                                  for (final v in ['均衡', '高清'])
                                                    RdChoice(
                                                        Text(v), v, quality,
                                                        (_) {
                                                      setState(
                                                          () => quality = v);
                                                      Navigator.pop(ctx);
                                                    })
                                                ])
                                              ])),
                                  value: quality)
                            ]),
                            RdSection(
                                '操作反馈',
                                [
                                  FilledButton(
                                      onPressed: () => showDialog<void>(
                                          context: context,
                                          builder: (c) => AlertDialog(
                                                  title: const Text('断开当前连接？'),
                                                  actions: [
                                                    TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(c),
                                                        child:
                                                            const Text('取消')),
                                                    FilledButton(
                                                        onPressed: () {
                                                          Navigator.pop(c);
                                                          ScaffoldMessenger.of(
                                                                  context)
                                                              .showSnackBar(
                                                                  const SnackBar(
                                                                      content: Text(
                                                                          '预览完成')));
                                                        },
                                                        child: const Text('确认'))
                                                  ])),
                                      child: const Text('预览确认弹窗'))
                                ],
                                inset: 16)
                          ])))))));
}

class RdSettingsIndex extends StatefulWidget {
  const RdSettingsIndex(
      {super.key, required this.groups, required this.shortcuts});
  final List<RdSection> groups;
  final List<RdTile> shortcuts;

  @override
  State<RdSettingsIndex> createState() => _RdSettingsIndexState();
}

class _RdSettingsIndexState extends State<RdSettingsIndex> {
  final query = TextEditingController();
  final searchFocus = FocusNode();
  static const keywords = {
    '画面与显示': '缩放 平移 指针跟随 键盘避让 余量',
    '鼠标与触控': '点击 长按 滚动 手势 触摸',
    '键盘与输入': '快捷键 扩展键盘 输入法 布局',
    '控制布局': '组件 摇杆 触控板 滚轮 工具栏 堆叠 脚本 lua',
    '组件默认值': '长按移动 自由移动 大小 不透明度 淡化',
    '预设库': '导入 分享 布局预设 组件预设',
    '进阶手势': '滚动 灵敏度 惯性 判定 缩放 容差',
    '连接监测': '帧率 延迟 质量 fps',
    '外观与动效': '主题 动画 深色 浅色',
    '网络与服务器': 'id 中继 代理',
    '安全与被控': '密码 权限',
  };

  @override
  void dispose() {
    searchFocus.dispose();
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final term = query.text.trim().toLowerCase();
    final results = <RdSection>[];
    for (final group in [
      ...widget.groups,
      if (term.isNotEmpty) RdSection('快捷入口', widget.shortcuts),
    ]) {
      final items = group.children.whereType<RdTile>().where((tile) {
        final words = [group.title, tile.label, keywords[tile.label] ?? ''];
        return words.any((word) => word.toLowerCase().contains(term));
      }).toList();
      if (items.isNotEmpty) results.add(RdSection(group.title, items));
    }
    return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: RdStyle.pageInset, vertical: 4),
              child: RdSearchField(
                  controller: query,
                  focusNode: searchFocus,
                  hint: '搜索设置',
                  onChanged: (_) => setState(() {}))),
          ...results,
          if (results.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('没有匹配的设置')))
        ]);
  }
}

class RdSettingsList extends StatelessWidget {
  const RdSettingsList({super.key, required this.sections});
  final List<AbstractSettingsSection> sections;
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: ListView(
            padding: const EdgeInsets.only(top: 4, bottom: 32),
            children: [
              for (final section in sections)
                if (section is SettingsSection) ...[
                  if (section.tiles.isNotEmpty)
                    RdSection(
                        section.title is Text
                            ? (section.title as Text).data ?? ''
                            : '',
                        [
                          for (final tile in section.tiles)
                            if (tile is SettingsTile)
                              _RdSetting(tile, key: tile.key)
                            else if (tile is CustomSettingsTile)
                              tile.child
                            else
                              tile
                        ])
                ] else if (section is CustomSettingsSection)
                  section.child
                else
                  section
            ]));
  }
}

class _RdSetting extends StatelessWidget {
  const _RdSetting(this.tile, {super.key});
  final SettingsTile tile;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final toggle = tile.onToggle;
    final press = tile.onPressed;
    final isSwitch = tile.tileType == SettingsTileType.switchTile;
    final active =
        tile.enabled && (!isSwitch || toggle != null || press != null);
    final value = tile.initialValue ?? false;
    final trailing = tile.trailing;
    final inline = trailing is Icon || trailing is RdSelect;
    final secondary = theme.textTheme.bodySmall!.copyWith(
        fontSize: 13, height: 1.45, color: theme.colorScheme.onSurfaceVariant);
    return InkWell(
        borderRadius: RdStyle.controlRadius,
        onTap: !active
            ? null
            : press != null
                ? () => press(context)
                : toggle != null
                    ? () => toggle(!value)
                    : null,
        child: Container(
            constraints: const BoxConstraints(minHeight: RdStyle.rowHeight),
            alignment: AlignmentDirectional.centerStart,
            padding: EdgeInsets.symmetric(
                horizontal: RdStyle.contentInset, vertical: isSwitch ? 6 : 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    if (tile.leading != null) ...[
                      IconTheme.merge(
                          data: const IconThemeData(size: 24),
                          child: tile.leading!),
                      const SizedBox(width: 12)
                    ],
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          DefaultTextStyle(
                              style: RdStyle.rowTitle.copyWith(
                                  color: active
                                      ? theme.colorScheme.onSurface
                                      : theme.disabledColor),
                              child: tile.title),
                          if (tile.value != null)
                            DefaultTextStyle(
                                style: secondary, child: tile.value!)
                        ])),
                    if (isSwitch)
                      RdSwitch(
                          value: value,
                          onChanged: active && toggle != null
                              ? (v) => toggle(v)
                              : null)
                    else if (inline && trailing != null)
                      IconTheme.merge(
                          data: const IconThemeData(size: 16), child: trailing)
                    else if (press != null && trailing == null)
                      const Icon(Icons.chevron_right, size: 18)
                  ]),
                  if (tile.description != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: DefaultTextStyle(
                            style: secondary, child: tile.description!)),
                  if (trailing != null && !inline) trailing
                ])));
  }
}

enum RdSheetKind { quick, settings, editor }

class _SheetOutline extends CustomPainter {
  const _SheetOutline(this.screenWidth, this.insets);
  final double screenWidth;
  final EdgeInsets insets;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = .6;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final radius = RdStyle.sheetRadius.topLeft;
    final limited = size.width < screenWidth - insets.horizontal - .5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    for (final left in [true, false]) {
      final exposed = limited || (left ? insets.left : insets.right) > 0;
      canvas.save();
      if (!left) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      final path = Path()
        ..moveTo(size.width / 2, rect.top)
        ..lineTo(rect.left + radius.x, rect.top)
        ..arcToPoint(Offset(rect.left, rect.top + radius.y),
            radius: radius, clockwise: false);
      if (exposed) path.lineTo(rect.left, size.height);
      final fade = (32 / size.height).clamp(.01, .48);
      paint.shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [
                Color(0x29ffffff),
                Color(0x12ffffff),
                Color(0x12ffffff),
                Color(0x00ffffff)
              ],
              stops: exposed ? [0, fade, 1 - fade, 1] : const [0, .45, .50, 1])
          .createShader(Rect.fromLTWH(
              0, 0, size.width, exposed ? size.height : radius.y));
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SheetOutline old) =>
      old.screenWidth != screenWidth || old.insets != insets;
}

Future<T?> rdSheet<T>(
    {required BuildContext context,
    required WidgetBuilder builder,
    RdSheetKind kind = RdSheetKind.quick,
    bool isScrollControlled = true,
    bool useSafeArea = true}) {
  final colors = Theme.of(context).colorScheme;
  final dark = colors.brightness == Brightness.dark;
  return showModalBottomSheet<T>(
      sheetAnimationStyle: rdEffects.animation,
      context: context,
      useSafeArea: useSafeArea,
      isScrollControlled: isScrollControlled,
      showDragHandle: false,
      clipBehavior: Clip.antiAlias,
      backgroundColor: colors.surfaceContainerLow,
      shape: const RoundedRectangleBorder(borderRadius: RdStyle.sheetRadius),
      builder: (ctx) => CustomPaint(
          foregroundPainter: dark
              ? _SheetOutline(
                  MediaQuery.sizeOf(ctx).width,
                  useSafeArea
                      ? MediaQueryData.fromView(View.of(ctx)).padding
                      : EdgeInsets.zero)
              : null,
          child: Theme(
              data: Theme.of(ctx).copyWith(
                  visualDensity: VisualDensity.compact,
                  listTileTheme: ListTileThemeData(
                      shape: const RoundedRectangleBorder(
                          borderRadius: RdStyle.controlRadius),
                      minTileHeight: RdStyle.compactRow,
                      titleTextStyle: RdStyle.rowTitle.copyWith(
                          color: colors.onSurface, fontSize: 15, height: 1.35),
                      subtitleTextStyle: RdStyle.caption
                          .copyWith(color: colors.onSurfaceVariant),
                      minLeadingWidth: 20,
                      horizontalTitleGap: 10,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: RdStyle.contentInset),
                      minVerticalPadding: 6),
                  chipTheme: Theme.of(ctx).chipTheme.copyWith(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 5))),
              child: Padding(
                  padding: EdgeInsets.symmetric(
                      vertical:
                          MediaQuery.orientationOf(ctx) == Orientation.landscape
                              ? 4
                              : 8),
                  child: kind == RdSheetKind.quick
                      ? Builder(builder: builder)
                      : SizedBox(
                          height: MediaQuery.sizeOf(ctx).height *
                              (MediaQuery.orientationOf(ctx) ==
                                      Orientation.landscape
                                  ? .94
                                  : kind == RdSheetKind.editor
                                      ? .83
                                      : .76),
                          child: Builder(builder: builder))))));
}

class RdFrameChoice extends StatelessWidget {
  const RdFrameChoice(this.id, {super.key, this.legacy = true, this.onChanged});
  final String id;
  final bool legacy;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: rdEffects,
      builder: (_, __) => RdSelect(
          value: !legacy && rdEffects.mode(id) == 'auto'
              ? 'off'
              : rdEffects.mode(id),
          options: const {'auto': '跟随全局', 'on': '开启', 'off': '关闭'},
          onChanged: (v) {
            rdEffects.set(id, v == 'auto' ? null : v == 'on');
            onChanged?.call();
          }));
}

Future<void> rdDisplaySheet(
    BuildContext context,
    Widget Function(
            VoidCallback close, ValueChanged<Widget> open, VoidCallback back)
        buildPage) async {
  Widget? detail;
  await rdSheet<void>(
      context: context,
      kind: RdSheetKind.settings,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
            void back() => refresh(() => detail = null);
            void close() => Navigator.of(ctx).pop();
            return PopScope(
                canPop: detail == null,
                onPopInvokedWithResult: (didPop, result) {
                  if (!didPop && detail != null) back();
                },
                child: IndexedStack(
                    index: detail == null ? 0 : 1,
                    sizing: StackFit.expand,
                    children: [
                      buildPage(
                          close, (page) => refresh(() => detail = page), back),
                      detail ?? const SizedBox.shrink()
                    ]));
          }));
}

class RdPreviewFrame extends StatelessWidget {
  const RdPreviewFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Theme.of(context).dividerColor),
          color: Theme.of(context).colorScheme.onSurface.withOpacity(.035),
        ),
        padding: const EdgeInsets.all(5),
        child: child,
      );
}

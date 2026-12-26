export '../ui/selection.dart';
export '../ui/recovery.dart';
import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart'
    show DeviceGestureSettings, DragStartBehavior;

import '../ui/controls.dart';
export 'component_gallery.dart' show RdPreview;
export '../ui/panel.dart';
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
                      child: Text(rdText(title),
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
      title: Text(rdText(label)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value.isNotEmpty)
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 5),
        const Icon(Icons.chevron_right, size: 18)
      ]));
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
    '配置与备份': '导入 导出 剪贴板 复制操作配置 恢复 import export clipboard backup',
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
        final words = [rdText(group.title), rdText(tile.label), group.title, tile.label, keywords[tile.label] ?? ''];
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
                  hint: rdText('搜索设置'),
                  onChanged: (_) => setState(() {}))),
          ...results,
          if (results.isEmpty)
            Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(rdText('没有匹配的设置'))))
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
    final inline =
        trailing is Icon || trailing is RdSelect || trailing is RdValue;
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
    // Stable page identity. Anonymous sheets only retain their in-route size.
    String? heightId,
    bool isScrollControlled = true,
    bool useSafeArea = true}) {
  final colors = Theme.of(context).colorScheme;
  final parent = context.findAncestorStateOfType<_SheetFrameState>();
  final parentSize = parent?.context.size;
  final parentOrientation = MediaQuery.orientationOf(context);
  return showModalBottomSheet<T>(
      sheetAnimationStyle: rdEffects.animation,
      context: context,
      useSafeArea: useSafeArea,
      isScrollControlled: isScrollControlled,
      showDragHandle: false,
      enableDrag: kind == RdSheetKind.quick,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (ctx) => _SheetFrame(
          kind: kind,
          heightId: heightId,
          parentHeight: parentSize?.height,
          parentOrientation: parentOrientation,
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
              child: Builder(builder: builder))));
}

class _SheetFrame extends StatefulWidget {
  const _SheetFrame(
      {required this.kind,
      required this.child,
      required this.heightId,
      required this.parentHeight,
      required this.parentOrientation});
  final String? heightId;
  final double? parentHeight;
  final Orientation parentOrientation;
  final RdSheetKind kind;
  final Widget child;
  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(vsync: this);
  Orientation? activeOrientation;

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  final ratios = <Orientation, double>{};
  final previous = <Orientation, double>{};
  double? start;
  double initial = 0;
  double rawHeight = 0;
  double oldRatio = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, box) {
        final orientation = MediaQuery.orientationOf(ctx);
        final wide = orientation == Orientation.landscape;
        final quick = widget.kind == RdSheetKind.quick;
        final base = wide
            ? .96
            : widget.kind == RdSheetKind.editor
                ? .83
                : .76;
        final pref = widget.heightId == null
            ? null
            : 'sheet-${widget.heightId}-${orientation.name}';
        final maxHeight = box.maxHeight;
        final minimum =
            (wide ? 270.0 : 330.0).clamp(maxHeight * .48, maxHeight);
        final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
        final outline = Theme.of(ctx).brightness == Brightness.dark
            ? _SheetOutline(MediaQuery.sizeOf(ctx).width,
                MediaQueryData.fromView(View.of(ctx)).padding)
            : null;
        final colors = Theme.of(ctx).colorScheme;
        if (activeOrientation != orientation) {
          activeOrientation = orientation;
          start = null;
          final stored = pref == null ? null : rdEffects.option(pref);
          final parent = widget.parentHeight;
          final initialRatio = parent != null &&
                  widget.parentOrientation == orientation &&
                  maxHeight > 0
              ? ((parent - (wide ? 12 : 18)) / maxHeight).clamp(0.0, base)
              : base;
          motion.value = ratios[orientation] ??
              (stored is num ? stored.toDouble() : initialRatio);
        }
        double currentHeight() =>
            (motion.value * maxHeight).clamp(minimum, maxHeight);
        void settle(double value, {bool remember = false}) {
          ratios[orientation] = value;
          motion.animateTo(value,
              duration: rdEffects.time(165), curve: Curves.easeOutCubic);
          if (remember && pref != null && rdEffects.option(pref) != value)
            rdEffects.set(pref, value);
        }

        void toggle() {
          final full = currentHeight() >= maxHeight - 1;
          if (!full) previous[orientation] = motion.value;
          settle(full ? previous[orientation] ?? base : 1.0);
        }

        void begin(Offset p) {
          motion.stop();
          start = p.dy;
          oldRatio = motion.value;
          initial = rawHeight = currentHeight();
        }

        void move(Offset p) {
          if (start == null || maxHeight == 0) return;
          rawHeight = initial + start! - p.dy;
          final next = rawHeight.clamp(minimum, maxHeight) / maxHeight;
          if (next != motion.value) motion.value = next;
        }

        void cancel() {
          if (start == null) return;
          start = null;
          settle(oldRatio);
        }

        void finish(double speed) {
          if (start == null) return;
          if (speed > 750 || rawHeight < minimum - 56) {
            start = null;
            Navigator.of(ctx).maybePop().then((popped) {
              if (!popped && mounted) {
                settle(oldRatio);
              }
            });
            return;
          }
          start = null;
          if (speed < -750) {
            if (oldRatio < 1) previous[orientation] = oldRatio;
            settle(1.0);
            return;
          }
          var value = motion.value;
          for (final stop in [1.0, base, .5]) {
            if ((value - stop).abs() * maxHeight <= 12) {
              value = stop;
              break;
            }
          }
          settle(value, remember: true);
        }

        return AnimatedBuilder(
            animation: motion,
            child: RepaintBoundary(child: widget.child),
            builder: (context, content) {
              final height = currentHeight();
              final full = !quick && (height >= maxHeight - 1 || keyboard > 0);
              return Material(
                  animationDuration: Duration.zero,
                  color: colors.surfaceContainerLow,
                  borderRadius: full ? BorderRadius.zero : RdStyle.sheetRadius,
                  clipBehavior: Clip.antiAlias,
                  child: CustomPaint(
                      foregroundPainter: full ? null : outline,
                      child: quick
                          ? Padding(
                              padding:
                                  EdgeInsets.symmetric(vertical: wide ? 4 : 8),
                              child: content)
                          : SizedBox(
                              height: full ? maxHeight : height,
                              child: Stack(fit: StackFit.expand, children: [
                                Padding(
                                    padding: EdgeInsets.only(
                                        top: wide ? 6 : 9,
                                        bottom: wide ? 0 : 4),
                                    child: content),
                                if (keyboard == 0)
                                  Align(
                                      alignment: Alignment.topCenter,
                                      child: Semantics(
                                          key: const ValueKey("sheet-grip"),
                                          label: '调整抽屉高度',
                                          button: true,
                                          onTap: toggle,
                                          onIncrease: () =>
                                              settle((motion.value + .1).clamp(.5, 1.0),
                                                  remember: true),
                                          onDecrease: () =>
                                              settle((motion.value - .1).clamp(.5, 1.0),
                                                  remember: true),
                                          child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              dragStartBehavior:
                                                  DragStartBehavior.down,
                                              onDoubleTap: toggle,
                                              onVerticalDragStart: (d) =>
                                                  begin(d.globalPosition),
                                              onVerticalDragUpdate: (d) =>
                                                  move(d.globalPosition),
                                              onVerticalDragEnd: (d) => finish(
                                                  d.primaryVelocity ?? 0),
                                              onVerticalDragCancel: cancel,
                                              onLongPressStart: (d) =>
                                                  begin(d.globalPosition),
                                              onLongPressMoveUpdate: (d) =>
                                                  move(d.globalPosition),
                                              onLongPressEnd: (d) => finish(d.velocity.pixelsPerSecond.dy),
                                              child: SizedBox(width: 140, height: 24, child: Align(alignment: Alignment.topCenter, child: Container(width: 32, height: 3, margin: const EdgeInsets.only(top: 4), decoration: BoxDecoration(color: colors.onSurfaceVariant.withOpacity(.36), borderRadius: BorderRadius.circular(3))))))))
                              ]))));
            });
      });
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
      heightId: 'remote-display',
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

/// Descendant recognizers get first chance. A drag on an unused part of
/// the canvas must not start scrolling the host list.
class RdTrialCanvas extends StatelessWidget {
  const RdTrialCanvas({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragStart: (_) {},
      child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
              gestureSettings: const DeviceGestureSettings(touchSlop: 8)),
          child: child));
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
        child: RdTrialCanvas(child: child),
      );
}

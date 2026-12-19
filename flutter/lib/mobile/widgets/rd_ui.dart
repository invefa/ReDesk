import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:flutter/material.dart';

import '../ui/controls.dart';
import '../ui/panel.dart';
export '../ui/panel.dart';
import '../ui/slider.dart';
import '../ui/theme.dart';
export '../ui/controls.dart';
export '../ui/slider.dart';
export '../ui/theme.dart';

class RdSection extends StatelessWidget {
  const RdSection(this.title, this.children,
      {super.key, this.inset = 0, this.actions, this.framed});
  final String title;
  final List<Widget> children;
  final bool? framed;
  final double inset;
  final Widget? actions;
  @override
  Widget build(BuildContext context) {
    final framed = this.framed ??
        (ModalRoute.of(context) is PageRoute &&
            context.findAncestorWidgetOfExactType<BottomSheet>() == null);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 5),
                child: Row(children: [
                  Expanded(
                      child: Text(title,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: dark
                                  ? const Color(0xffa4afbf)
                                  : const Color(0xff626f83)))),
                  if (actions != null) actions!
                ])),
          Container(
              decoration: framed
                  ? BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      border: Border.all(color: Theme.of(context).dividerColor),
                      borderRadius: BorderRadius.circular(12),
                    )
                  : null,
              clipBehavior: framed ? Clip.antiAlias : Clip.none,
              padding:
                  EdgeInsets.symmetric(horizontal: inset, vertical: inset + 2),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0)
                        Divider(
                            height: 1,
                            indent: children[i] is RdTile ||
                                    (children[i] is ListTile &&
                                        (children[i] as ListTile).leading !=
                                            null)
                                ? 54
                                : 16,
                            endIndent: 16,
                            thickness: .4),
                      children[i]
                    ]
                  ]))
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
      leading: Icon(icon, size: 21),
      minLeadingWidth: 22,
      visualDensity: const VisualDensity(vertical: -1),
      horizontalTitleGap: 12,
      title: Text(label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value.isNotEmpty)
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 5),
        const Icon(Icons.chevron_right, size: 18)
      ]));
}

class RdPreview extends StatefulWidget {
  const RdPreview({super.key});
  @override
  State<RdPreview> createState() => _PreviewState();
}

class _PreviewState extends State<RdPreview> {
  bool dark = false, enabled = true;
  double speed = 1;
  @override
  Widget build(BuildContext context) => Theme(
      data: rdMobileTheme(ThemeData(
          useMaterial3: true,
          brightness: dark ? Brightness.dark : Brightness.light,
          colorSchemeSeed: const Color(0xff093eb0))),
      child: Builder(
          builder: (context) => Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              appBar: AppBar(title: const Text('界面预览')),
              body: ListView(children: [
                RdSection('外观', [
                  RdSwitchTile(
                      title: const Text('深色模式'),
                      value: dark,
                      onChanged: (v) => setState(() => dark = v))
                ]),
                const RdSection(
                    '输入和状态',
                    [
                      TextField(decoration: InputDecoration(labelText: '设备名称')),
                      TextField(
                          decoration: InputDecoration(
                              labelText: '服务器地址', errorText: '请填写地址')),
                      RdSwitchTile(
                          title: Text('禁用状态'), value: false, onChanged: null),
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
                                RdTile(
                                    Icons.close, '取消', () => Navigator.pop(c))
                              ]))),
                      value: '在线'),
                  RdSwitchTile(
                      title: const Text('指针跟随'),
                      value: enabled,
                      onChanged: (v) => setState(() => enabled = v)),
                  ListTile(
                      title: const Text('移动速度'),
                      subtitle: RdSlider(
                          title: '移动速度',
                          digits: 1,
                          unit: '倍',
                          value: speed,
                          min: .5,
                          max: 2,
                          onChanged: (v) => setState(() => speed = v)))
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
                                        RdChoice(Text(v), v, '均衡',
                                            (_) => Navigator.pop(ctx))
                                    ])
                                  ])))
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
                                            onPressed: () => Navigator.pop(c),
                                            child: const Text('取消')),
                                        FilledButton(
                                            onPressed: () {
                                              Navigator.pop(c);
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(const SnackBar(
                                                      content: Text('预览完成')));
                                            },
                                            child: const Text('确认'))
                                      ])),
                          child: const Text('预览确认弹窗'))
                    ],
                    inset: 16)
              ]))));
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
        fontSize: 13,
        height: 1.45,
        color: theme.colorScheme.onSurface.withOpacity(.65));
    return InkWell(
        borderRadius: RdStyle.controlRadius,
        onTap: !active
            ? null
            : press != null
                ? () => press(context)
                : toggle != null
                    ? () => toggle(!value)
                    : null,
        child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: 16, vertical: isSwitch ? 4 : 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    if (tile.leading != null) ...[
                      IconTheme.merge(
                          data: const IconThemeData(size: 21),
                          child: tile.leading!),
                      const SizedBox(width: 12)
                    ],
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          DefaultTextStyle(
                              style: theme.textTheme.bodyLarge!.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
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

Future<T?> rdSheet<T>(
        {required BuildContext context,
        required WidgetBuilder builder,
        RdSheetKind kind = RdSheetKind.quick,
        bool isScrollControlled = true,
        bool useSafeArea = true}) =>
    showModalBottomSheet<T>(
        sheetAnimationStyle: rdEffects.animation,
        context: context,
        useSafeArea: useSafeArea,
        isScrollControlled: isScrollControlled,
        showDragHandle: false,
        clipBehavior: Clip.antiAlias,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
        builder: (ctx) => Theme(
            data: Theme.of(ctx).copyWith(
                visualDensity: VisualDensity.compact,
                listTileTheme: const ListTileThemeData(
                    shape: RoundedRectangleBorder(
                        borderRadius: RdStyle.controlRadius),
                    dense: true,
                    minLeadingWidth: 20,
                    horizontalTitleGap: 10,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                    minVerticalPadding: 6),
                chipTheme: Theme.of(ctx).chipTheme.copyWith(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                            (MediaQuery.orientationOf(ctx) == Orientation.landscape
                                ? .94
                                : kind == RdSheetKind.editor
                                    ? .83
                                    : .76),
                        child: Builder(builder: builder)))));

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

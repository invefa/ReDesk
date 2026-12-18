import 'package:settings_ui/settings_ui.dart';
import 'package:flutter/material.dart';

class RdSection extends StatelessWidget {
  const RdSection(this.title, this.children, {super.key, this.inset = 0});
  final String title;
  final List<Widget> children;
  final double inset;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(left: 3, bottom: 9),
                child: Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: dark
                            ? const Color(0xffa4afbf)
                            : const Color(0xff626f83)))),
          Material(
              color: dark ? const Color(0xff1f232b) : Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                      color: dark
                          ? const Color(0xff303641)
                          : const Color(0xffe4e8ef))),
              child: Padding(
                  padding: EdgeInsets.all(inset),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < children.length; i++) ...[
                          if (i > 0)
                            const Divider(
                                height: 1,
                                indent: 54,
                                endIndent: 16,
                                thickness: .4),
                          children[i]
                        ]
                      ])))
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
      data: ThemeData(
          useMaterial3: true,
          brightness: dark ? Brightness.dark : Brightness.light,
          colorSchemeSeed: const Color(0xff093eb0)),
      child: Builder(
          builder: (context) => Scaffold(
              backgroundColor:
                  dark ? const Color(0xff15181e) : const Color(0xfff8f9fc),
              appBar: AppBar(title: const Text('界面预览')),
              body: ListView(children: [
                RdSection('外观', [
                  SwitchListTile(
                      title: const Text('深色模式'),
                      value: dark,
                      onChanged: (v) => setState(() => dark = v))
                ]),
                RdSection('设备与操作', [
                  RdTile(
                      Icons.desktop_windows_outlined,
                      '工作站',
                      () => showModalBottomSheet<void>(
                          context: context,
                          builder: (c) => SafeArea(
                                  child: RdSection('设备操作', [
                                RdTile(
                                    Icons.close, '取消', () => Navigator.pop(c))
                              ]))),
                      value: '在线'),
                  SwitchListTile(
                      title: const Text('指针跟随'),
                      value: enabled,
                      onChanged: (v) => setState(() => enabled = v)),
                  ListTile(
                      title: Text('移动速度  ${speed.toStringAsFixed(1)} 倍'),
                      subtitle: Slider(
                          value: speed,
                          min: .5,
                          max: 2,
                          onChanged: (v) => setState(() => speed = v)))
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
        color: dark ? const Color(0xff15181e) : const Color(0xfff8f9fc),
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
    final inline = trailing is Icon;
    final secondary = theme.textTheme.bodySmall!.copyWith(
        fontSize: 13,
        height: 1.45,
        color: theme.colorScheme.onSurface.withOpacity(.65));
    return InkWell(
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
                      Switch(
                          value: value,
                          activeColor: tile.activeSwitchColor,
                          onChanged: active && toggle != null
                              ? (v) => toggle(v)
                              : null)
                    else if (inline)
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

Future<T?> rdSheet<T>(
        {required BuildContext context,
        required WidgetBuilder builder,
        bool isScrollControlled = true,
        bool useSafeArea = true}) =>
    showModalBottomSheet<T>(
        context: context,
        useSafeArea: useSafeArea,
        isScrollControlled: isScrollControlled,
        showDragHandle: true,
        clipBehavior: Clip.antiAlias,
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xff1f232b)
            : Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
        builder: (ctx) => Theme(
            data: Theme.of(ctx).copyWith(
                visualDensity: VisualDensity.compact,
                listTileTheme: const ListTileThemeData(
                    dense: true,
                    minLeadingWidth: 20,
                    horizontalTitleGap: 10,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                    minVerticalPadding: 6),
                chipTheme: Theme.of(ctx).chipTheme.copyWith(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 5))),
            child: Builder(builder: builder)));

ThemeData rdMobileTheme(ThemeData theme) {
  final dark = theme.brightness == Brightness.dark;
  return theme.copyWith(
      switchTheme: SwitchThemeData(
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          trackOutlineWidth: const WidgetStatePropertyAll(0),
          thumbColor: const WidgetStatePropertyAll(Colors.white),
          trackColor: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            final color = selected
                ? (dark ? const Color(0xff3575de) : const Color(0xff093eb0))
                : (dark ? const Color(0xff565e6d) : const Color(0xffbac2ce));
            return states.contains(WidgetState.disabled)
                ? color.withOpacity(.45)
                : color;
          })));
}

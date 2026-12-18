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
                  RdSwitchTile(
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
                      RdSwitch(
                          value: value,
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

ThemeData rdMobileTheme(ThemeData theme) =>
    theme.copyWith(switchTheme: _switchTheme(theme));
SwitchThemeData _switchTheme(ThemeData theme) {
  final dark = theme.brightness == Brightness.dark;
  final edge = dark ? const Color(0xffa9b0be) : const Color(0xff626b79);
  final accent = dark ? const Color(0xff22edf4) : const Color(0xff007b89);
  return SwitchThemeData(
    trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
        states.contains(WidgetState.selected) ? Colors.transparent : edge),
    trackOutlineWidth: const WidgetStatePropertyAll(1),
    thumbColor: WidgetStateProperty.resolveWith((states) =>
        states.contains(WidgetState.selected)
            ? (dark ? const Color(0xff002439) : Colors.white)
            : edge),
    trackColor: WidgetStateProperty.resolveWith((states) =>
        states.contains(WidgetState.selected) ? accent : Colors.transparent),
  );
}

class RdSwitch extends StatelessWidget {
  const RdSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = _switchTheme(Theme.of(context));
    final states = <WidgetState>{if (value) WidgetState.selected};
    const duration = Duration(milliseconds: 150);
    return Opacity(
        opacity: onChanged == null ? .45 : 1,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ExcludeSemantics(
              child: Text(value ? '开' : '关',
                  style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(width: 6),
          Stack(alignment: Alignment.center, children: [
            AnimatedContainer(
                duration: duration,
                width: 42,
                height: 21,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: theme.trackColor!.resolve(states),
                    border: Border.all(
                        color: theme.trackOutlineColor!.resolve(states)!)),
                child: AnimatedAlign(
                    duration: duration,
                    curve: Curves.easeOut,
                    alignment: value
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.thumbColor!.resolve(states))))),
            // Delegate touch, keyboard and accessibility actions to the native switch.
            SizedBox(
                width: 50,
                height: 42,
                child: Opacity(
                    opacity: 0,
                    alwaysIncludeSemantics: true,
                    child: Switch(value: value, onChanged: onChanged)))
          ])
        ]));
  }
}

class RdSwitchTile extends StatelessWidget {
  const RdSwitchTile(
      {super.key,
      required this.title,
      required this.value,
      required this.onChanged,
      this.subtitle,
      this.secondary,
      this.contentPadding,
      this.visualDensity});
  final Widget title;
  final Widget? subtitle, secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? contentPadding;
  final VisualDensity? visualDensity;
  @override
  Widget build(BuildContext context) => MergeSemantics(
      child: ListTile(
          title: title,
          subtitle: subtitle,
          leading: secondary,
          contentPadding: contentPadding,
          visualDensity: visualDensity,
          enabled: onChanged != null,
          onTap: onChanged == null ? null : () => onChanged!(!value),
          trailing: RdSwitch(value: value, onChanged: onChanged)));
}

class RdSelect extends StatelessWidget {
  const RdSelect(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged,
      this.icons = const {}});
  final String value;
  final Map<String, String> options;
  final Map<String, IconData> icons;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget label(String key) => Row(mainAxisSize: MainAxisSize.min, children: [
          if (icons[key] != null) ...[
            Icon(icons[key], size: 17),
            const SizedBox(width: 8)
          ],
          Flexible(
              child: Text(options[key] ?? key,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14)))
        ]);
    return PopupMenuButton<String>(
        position: PopupMenuPosition.under,
        elevation: 4,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.onSurface.withOpacity(.12))),
        onSelected: onChanged,
        itemBuilder: (_) => [
              for (final key in options.keys)
                PopupMenuItem(
                    value: key,
                    height: 40,
                    child: Row(children: [
                      Expanded(child: label(key)),
                      if (key == value)
                        Icon(Icons.check, size: 18, color: colors.primary)
                    ]))
            ],
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
                color: colors.onSurface.withOpacity(.06),
                borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: label(value)),
              const SizedBox(width: 6),
              const Icon(Icons.expand_more, size: 17)
            ])));
  }
}

class RdSlider extends StatelessWidget {
  const RdSlider(
      {super.key,
      required this.title,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged,
      this.unit = '',
      this.digits = 0});
  final String title, unit;
  final double value, min, max;
  final int digits;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) {
    final divisions = ((max - min) * (digits == 1 ? 10 : 1)).round();
    return Row(children: [
      Expanded(
          child: Slider(
              min: min,
              max: max,
              divisions: divisions,
              value: value,
              onChanged: (v) =>
                  onChanged(double.parse(v.toStringAsFixed(digits))))),
      RdNumberButton(
          title: title,
          value: value,
          min: min,
          max: max,
          unit: unit,
          digits: digits,
          onChanged: onChanged)
    ]);
  }
}

class RdNumberButton extends StatelessWidget {
  const RdNumberButton(
      {super.key,
      required this.title,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged,
      this.unit = '',
      this.digits = 0});
  final String title, unit;
  final double value, min, max;
  final int digits;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) => TextButton(
      style: TextButton.styleFrom(
          minimumSize: const Size(46, 36),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          backgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(.08),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
      onPressed: () async {
        final result = await showDialog<double>(
            context: context, builder: (_) => _NumberDialog(this));
        if (result != null && context.mounted) onChanged(result);
      },
      child: Text([value.toStringAsFixed(digits), if (unit.isNotEmpty) unit]
          .join(' ')));
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog(this.field);
  final RdNumberButton field;
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  RdNumberButton get field => widget.field;
  late final controller =
      TextEditingController(text: field.value.toStringAsFixed(field.digits));
  @override
  void initState() {
    super.initState();
    controller.selection =
        TextSelection(baseOffset: 0, extentOffset: controller.text.length);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = controller.text.trim().replaceAll(',', '.');
    final number = double.tryParse(input);
    final valid = number != null &&
        number >= field.min &&
        number <= field.max &&
        RegExp(r'^[0-9]+([.][0-9]+)?$').hasMatch(input) &&
        (!input.contains('.') || input.split('.').last.length <= field.digits);
    Widget step(int direction) => IconButton(
        icon: Icon(direction < 0 ? Icons.remove : Icons.add),
        onPressed: !valid
            ? null
            : () {
                final next =
                    (number + direction * (field.digits == 1 ? 0.1 : 1))
                        .clamp(field.min, field.max);
                setState(
                    () => controller.text = next.toStringAsFixed(field.digits));
              });
    void submit() {
      if (valid) Navigator.pop(context, number);
    }

    final range = [
      field.min.toStringAsFixed(field.digits),
      field.max.toStringAsFixed(field.digits)
    ].join(' – ');
    return AlertDialog(
        title: Text(field.title),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            step(-1),
            Expanded(
                child: TextField(
                    controller: controller,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.numberWithOptions(
                        decimal: field.digits > 0),
                    decoration: InputDecoration(suffixText: field.unit),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => submit())),
            step(1)
          ]),
          Text(valid ? range : '请输入范围内的有效数值  $range',
              style: TextStyle(
                  fontSize: 13,
                  color: valid ? null : Theme.of(context).colorScheme.error))
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
              onPressed: valid ? submit : null, child: const Text('确定'))
        ]);
  }
}

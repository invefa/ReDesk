import 'package:flutter/material.dart';

import 'theme.dart';

class RdSwitch extends StatefulWidget {
  const RdSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  State<RdSwitch> createState() => _RdSwitchState();
}

class _RdSwitchState extends State<RdSwitch> {
  bool pressed = false;
  bool focused = false;
  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final onChanged = widget.onChanged;
    final theme = rdSwitchTheme(Theme.of(context));
    final states = <WidgetState>{if (value) WidgetState.selected};
    const duration = RdStyle.motion;
    return Opacity(
        opacity: onChanged == null ? .45 : 1,
        child: Focus(
            canRequestFocus: false,
            onFocusChange: (v) => setState(() => focused = v),
            child: Listener(
                onPointerDown: onChanged == null
                    ? null
                    : (_) => setState(() => pressed = true),
                onPointerCancel: (_) => setState(() => pressed = false),
                onPointerUp: (_) => setState(() => pressed = false),
                child: Stack(alignment: Alignment.center, children: [
                  AnimatedContainer(
                      duration: duration,
                      width: 38,
                      height: 21,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: theme.trackColor!.resolve(states),
                          boxShadow: focused
                              ? [
                                  BoxShadow(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withOpacity(.25),
                                      spreadRadius: 3)
                                ]
                              : null,
                          border: Border.all(
                              color:
                                  theme.trackOutlineColor!.resolve(states)!)),
                      child: AnimatedAlign(
                          duration: duration,
                          curve: Curves.easeOut,
                          alignment: value
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: AnimatedContainer(
                              duration: RdStyle.motion,
                              width: pressed ? 17 : 13,
                              height: 13,
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(7),
                                  color: theme.thumbColor!.resolve(states))))),
                  // Delegate touch, keyboard and accessibility actions to the native switch.
                  SizedBox(
                      width: 50,
                      height: 42,
                      child: Opacity(
                          opacity: 0,
                          alwaysIncludeSemantics: true,
                          child: Switch(value: value, onChanged: onChanged)))
                ]))));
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
                    height: RdStyle.menuHeight,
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

class RdSegments extends StatelessWidget {
  const RdSegments(
      {required this.options, required this.index, required this.select});
  final List<String> options;
  final int index;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (options.length <= 4 && options.every((v) => v.length <= 5)) {
      return Padding(
          padding: const EdgeInsets.all(10),
          child: Material(
              color: colors.onSurface.withOpacity(.055),
              borderRadius: RdStyle.controlRadius,
              child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Stack(children: [
                    Positioned.fill(
                        child: AnimatedAlign(
                            duration: RdStyle.motion,
                            curve: Curves.easeOut,
                            alignment: AlignmentDirectional(
                                options.length == 1
                                    ? 0
                                    : (2 * index / (options.length - 1)) - 1,
                                0),
                            child: FractionallySizedBox(
                                widthFactor: 1 / options.length,
                                child: Material(
                                    color: colors.surface,
                                    borderRadius: RdStyle.controlRadius,
                                    elevation: 1)))),
                    Row(children: [
                      for (var i = 0; i < options.length; i++)
                        Expanded(
                            child: Semantics(
                                selected: i == index,
                                child: TextButton(
                                    style: TextButton.styleFrom(
                                        foregroundColor: i == index
                                            ? colors.primary
                                            : colors.onSurface,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 3),
                                        minimumSize: const Size(0, 36)),
                                    onPressed: () => select(i),
                                    child: Text(
                                        options[i].isEmpty ? '未命名' : options[i],
                                        textAlign: TextAlign.center))))
                    ])
                  ]))));
    }
    return Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < options.length; i++)
            Semantics(
                selected: index == i,
                child: TextButton(
                    style: TextButton.styleFrom(
                        backgroundColor:
                            (index == i ? colors.primary : colors.onSurface)
                                .withOpacity(index == i ? 0.13 : .045),
                        foregroundColor:
                            index == i ? colors.primary : colors.onSurface,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7)),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(44, 36)),
                    onPressed: () => select(i),
                    child: Text(options[i].isEmpty ? '未命名' : options[i],
                        overflow: TextOverflow.ellipsis)))
        ]));
  }
}

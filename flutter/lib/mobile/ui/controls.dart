import 'menu.dart';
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
    final theme = Theme.of(context).switchTheme;
    final states = <WidgetState>{if (value) WidgetState.selected};
    final duration = RdStyle.motion;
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
                      width: 46,
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          color: theme.trackColor?.resolve(states) ??
                              (value
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey),
                          boxShadow: focused
                              ? [
                                  BoxShadow(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withOpacity(.25),
                                      spreadRadius: 3)
                                ]
                              : null),
                      child: AnimatedAlign(
                          duration: duration,
                          curve: Curves.easeOut,
                          alignment: value
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: AnimatedContainer(
                              duration: RdStyle.motion,
                              width: pressed ? 23 : 20,
                              height: 20,
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: theme.thumbColor?.resolve(states) ??
                                      Colors.white)))),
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
                  style:
                      TextStyle(fontSize: 14, color: colors.onSurfaceVariant)))
        ]);
    return RdMenu.button(context,
        onSelected: onChanged,
        itemBuilder: (ctx) => [
              for (final entry in options.entries)
                RdMenu.option(ctx, entry.key, entry.value,
                    icon: icons[entry.key], checked: entry.key == value)
            ],
        child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: label(value)),
              const SizedBox(width: 6),
              Icon(Icons.expand_more, size: 17, color: colors.onSurfaceVariant)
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
    if (options.length <= 5 &&
        options.every(
            (v) => v.length <= 5 || (options.length == 2 && v.length <= 8))) {
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Material(
              color: Colors.transparent,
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
                                heightFactor: 1,
                                child: Material(
                                    color: colors.primary.withOpacity(.14),
                                    borderRadius: RdStyle.controlRadius)))),
                    Row(children: [
                      for (var i = 0; i < options.length; i++)
                        Expanded(
                            child: Semantics(
                                selected: i == index,
                                child: TextButton(
                                    style: TextButton.styleFrom(
                                        shape: const RoundedRectangleBorder(
                                            borderRadius:
                                                RdStyle.controlRadius),
                                        foregroundColor: i == index
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                        textStyle: TextStyle(
                                            fontSize: 14,
                                            fontWeight: i == index
                                                ? FontWeight.w500
                                                : FontWeight.w400),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 3),
                                        minimumSize: const Size(0, 42)),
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

class RdSearchField extends StatefulWidget {
  const RdSearchField(
      {super.key,
      this.controller,
      required this.hint,
      required this.onChanged,
      this.focusNode});
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  @override
  State<RdSearchField> createState() => _RdSearchFieldState();
}

class _RdSearchFieldState extends State<RdSearchField> {
  final local = TextEditingController();
  @override
  void dispose() {
    local.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller ?? local;
    final RdSearchField(:focusNode, :hint, :onChanged) = widget;
    final colors = Theme.of(context).colorScheme;
    return TextField(
        controller: controller,
        focusNode: focusNode,
        onTapOutside: (_) =>
            (focusNode ?? FocusManager.instance.primaryFocus)?.unfocus(),
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
            hintText: hint,
            fillColor: WidgetStateColor.resolveWith((states) =>
                states.contains(WidgetState.focused)
                    ? Color.alphaBlend(
                        colors.primary.withOpacity(.08), colors.surface)
                    : colors.surface),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            prefixIcon: const Icon(Icons.search, size: 20),
            prefixIconConstraints: const BoxConstraints(minWidth: 42),
            suffixIconConstraints:
                const BoxConstraints(maxHeight: 44, maxWidth: 44),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (_, value, __) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: '清除搜索',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        }))));
  }
}

/// A separate storage path keeps expanded flags out of the scroll offset.
class RdExpandable extends StatefulWidget {
  const RdExpandable(this.id,
      {super.key,
      required this.title,
      this.leading,
      this.subtitle,
      this.tilePadding,
      required this.children});
  final Object id;
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final EdgeInsetsGeometry? tilePadding;
  final List<Widget> children;
  @override
  State<RdExpandable> createState() => _RdExpandableState();
}

class _RdExpandableState extends State<RdExpandable> {
  // Descendants such as text fields have their own scroll positions.
  final _content = PageStorageBucket();
  @override
  Widget build(BuildContext context) => ExpansionTile(
          key: PageStorageKey<Object>(widget.id),
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: widget.tilePadding,
          leading: widget.leading,
          title: widget.title,
          subtitle: widget.subtitle,
          expansionAnimationStyle: AnimationStyle(
              duration: RdStyle.motion, curve: Curves.easeOutCubic),
          children: [
            PageStorage(
                bucket: _content, child: Column(children: widget.children))
          ]);
}

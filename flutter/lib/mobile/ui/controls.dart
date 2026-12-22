import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'menu.dart';
import 'effects.dart';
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

/// One painted surface for both selection and press feedback.
class RdPress extends StatefulWidget {
  const RdPress(
      {super.key,
      required this.onTap,
      required this.child,
      this.selected = false});
  final VoidCallback? onTap;
  final Widget child;
  final bool selected;
  @override
  State<RdPress> createState() => _RdPressState();
}

class _RdPressState extends State<RdPress> {
  bool down = false, focused = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final pressed = widget.onTap != null && (down || focused);
    return Semantics(
        button: true,
        selected: widget.selected,
        enabled: widget.onTap != null,
        child: InkWell(
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            onTap: widget.onTap,
            onFocusChange: (v) => setState(() => focused = v &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional),
            onHighlightChanged: (v) => setState(() => down = v),
            child: AnimatedContainer(
                duration: down ? Duration.zero : rdEffects.time(120),
                decoration: BoxDecoration(
                    color: widget.selected
                        ? c.primary.withOpacity(pressed ? .23 : .14)
                        : c.onSurface.withOpacity(pressed ? .08 : 0),
                    borderRadius: RdStyle.controlRadius),
                child: widget.child)));
  }
}

class RdValueRow extends StatelessWidget {
  const RdValueRow(
      {super.key,
      required this.title,
      required this.value,
      required this.onTap,
      this.hint});
  final String title, value;
  final String? hint;
  final ValueChanged<BuildContext>? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
      enabled: onTap != null,
      onTap: onTap == null ? null : () => onTap!(context),
      title: Text(rdText(title)),
      subtitle: hint == null
          ? null
          : Text(rdText(hint!), style: RdStyle.hint(context)),
      trailing: RdValue(value));
}

class RdValue extends StatelessWidget {
  const RdValue(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (ctx, box) => ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: box.hasBoundedWidth
                  ? box.maxWidth * .54
                  : MediaQuery.sizeOf(ctx).width * .45),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
                child: Text(rdText(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RdStyle.hint(ctx).copyWith(fontSize: 14))),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 18, color: Theme.of(ctx).colorScheme.onSurfaceVariant)
          ])));
}

class RdNavigation extends StatelessWidget {
  const RdNavigation(
      {super.key,
      required this.items,
      required this.index,
      required this.select});
  final List<(String, IconData, IconData)> items;
  final int index;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: Row(children: [
        for (final item in items.asMap().entries)
          Expanded(
              child: _NavigationItem(
                  item.value, index == item.key, () => select(item.key)))
      ]));
}

class _NavigationItem extends StatefulWidget {
  const _NavigationItem(this.item, this.selected, this.tap);
  final (String, IconData, IconData) item;
  final bool selected;
  final VoidCallback tap;
  @override
  State<_NavigationItem> createState() => _NavigationItemState();
}

class _NavigationItemState extends State<_NavigationItem> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = widget.selected ? c.primary : c.onSurfaceVariant;
    return Semantics(
        button: true,
        selected: widget.selected,
        child: InkWell(
            onTap: widget.tap,
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith((s) =>
                s.contains(WidgetState.focused)
                    ? c.primary.withOpacity(.06)
                    : Colors.transparent),
            borderRadius: RdStyle.controlRadius,
            onHighlightChanged: (v) => setState(() => down = v),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedContainer(
                      duration: down ? Duration.zero : rdEffects.time(120),
                      width: 48,
                      height: 26,
                      decoration: BoxDecoration(
                          color: widget.selected
                              ? c.primary.withOpacity(down ? .22 : .14)
                              : ink.withOpacity(down ? .1 : 0),
                          borderRadius: RdStyle.controlRadius),
                      child: Icon(
                          widget.selected ? widget.item.$3 : widget.item.$2,
                          size: 20,
                          color: ink)),
                  const SizedBox(height: 2),
                  Text(widget.item.$1,
                      style: TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w400))
                ]))));
  }
}

class RdSelectTile extends StatelessWidget {
  const RdSelectTile(
      {super.key,
      required this.title,
      required this.value,
      required this.options,
      required this.onChanged});
  final String title, value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final select =
            RdSelect(value: value, options: options, onChanged: onChanged);
        final narrow =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(330);
        return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: RdStyle.contentInset),
            title: Text(rdText(title)),
            subtitle: narrow
                ? Align(
                    alignment: AlignmentDirectional.centerStart, child: select)
                : null,
            trailing: narrow
                ? null
                : ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * .49),
                    child: select));
      });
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
              child: Text(rdText(options[key] ?? key),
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
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
          child: IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                for (var i = 0; i < options.length; i++)
                  Expanded(
                      child: RdPress(
                          key: ValueKey('segment-$i'),
                          selected: i == index,
                          onTap: () => select(i),
                          child: Container(
                              constraints: const BoxConstraints(minHeight: 42),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 3, vertical: 5),
                              child: Text(
                                  options[i].isEmpty ? '未命名' : options[i],
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      color: i == index
                                          ? colors.primary
                                          : colors.onSurfaceVariant)))))
              ])));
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
  Widget build(BuildContext context) =>
      ExpansionTile(
          key: PageStorageKey<Object>(widget.id),
          shape:
              const RoundedRectangleBorder(borderRadius: RdStyle.controlRadius),
          collapsedShape:
              const RoundedRectangleBorder(borderRadius: RdStyle.controlRadius),
          clipBehavior: Clip.antiAlias,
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

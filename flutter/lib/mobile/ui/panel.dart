import 'package:flutter/material.dart';
import 'theme.dart';

class RdPanel extends StatelessWidget {
  const RdPanel(
      {super.key,
      this.status,
      this.onBack,
      required this.title,
      required this.close,
      required this.children});
  final Widget? status;
  final VoidCallback? onBack;
  final String title;
  final VoidCallback close;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
        child: Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: LayoutBuilder(builder: (context, box) {
              final side = box.maxWidth >= 540 && box.maxWidth > box.maxHeight;
              final edge = side
                  ? const BorderRadius.horizontal(left: Radius.circular(16))
                  : const BorderRadius.vertical(top: Radius.circular(16));
              final header = Row(children: [
                if (onBack != null)
                  BackButton(onPressed: onBack)
                else
                  const SizedBox(width: 18),
                Expanded(
                    child: Text(title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600))),
                if (status != null) Flexible(child: status!),
                IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: close,
                    icon: const Icon(Icons.close, size: 20))
              ]);
              final short = box.maxHeight < 180 ||
                  MediaQuery.textScalerOf(context).scale(16) > 23;
              return Align(
                  alignment:
                      side ? Alignment.centerRight : Alignment.bottomCenter,
                  child: Material(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: edge,
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                          constraints: BoxConstraints(
                              maxWidth: side
                                  ? (box.maxWidth * .41).clamp(284.0, 340.0)
                                  : 520,
                              maxHeight: box.maxHeight * (side ? 1 : .60)),
                          child: ListTileTheme.merge(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              horizontalTitleGap: 10,
                              minLeadingWidth: 20,
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!short) header,
                                    Flexible(
                                        child: ListView(
                                            shrinkWrap: true,
                                            padding: const EdgeInsets.only(
                                                bottom: 14),
                                            children: [
                                          if (short) header,
                                          ...children
                                        ]))
                                  ])))));
            })));
  }
}

class RdChoice<T> extends StatelessWidget {
  const RdChoice(this.title, this.value, this.current, this.changed,
      {super.key});
  final Widget title;
  final T value, current;
  final ValueChanged<T?>? changed;
  @override
  Widget build(BuildContext context) {
    final selected = current == value;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: ListTile(
            dense: true,
            shape: const RoundedRectangleBorder(
                borderRadius: RdStyle.controlRadius),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            selected: selected,
            selectedTileColor: colors.primary.withOpacity(.07),
            enabled: changed != null,
            title: DefaultTextStyle.merge(
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                child: title),
            trailing: selected
                ? Icon(Icons.check_rounded, color: colors.primary, size: 19)
                : null,
            onTap: changed == null ? null : () => changed!(value)));
  }
}

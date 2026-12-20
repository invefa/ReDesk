import 'package:flutter/material.dart';
import '../../common/widgets/toolbar.dart';
import 'rd_ui.dart';

class RdDisplayGroup extends StatefulWidget {
  const RdDisplayGroup(this.title, this.items, {super.key, this.extra, this.choiceLabels = const {}});
  final String title;
  final Map<String, String> choiceLabels;
  final List<TRadioMenu<String>> items;
  final Widget Function(String)? extra;
  @override
  State<RdDisplayGroup> createState() => _DisplayGroupState();
}

class _DisplayGroupState extends State<RdDisplayGroup> {
  late String selected = widget.items.first.groupValue;
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final active =
        widget.items.where((item) => item.value == selected).firstOrNull;
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: RdStyle.pageInset, vertical: 4),
        child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: RdStyle.groupRadius,
            clipBehavior: Clip.antiAlias,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  title: Text(widget.title),
                  trailing: FractionallySizedBox(
                      widthFactor: .52,
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                                child: DefaultTextStyle.merge(
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    child: active?.child ?? const Text('—'))),
                            const SizedBox(width: 6),
                            AnimatedRotation(
                                turns: expanded ? 0.5 : 0,
                                duration: RdStyle.motion,
                                child: const Icon(Icons.expand_more, size: 18))
                          ])),
                  onTap: () => setState(() => expanded = !expanded)),
              AnimatedSize(
                  duration: RdStyle.motion,
                  alignment: Alignment.topCenter,
                  child: expanded
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          for (final item in widget.items)
                            RdChoice<String>(
                                widget.choiceLabels.containsKey(item.value)
                                    ? Text(widget.choiceLabels[item.value]!)
                                    : item.child,
                                item.value,
                                selected,
                                item.onChanged == null
                                    ? null
                                    : (v) {
                                        if (v == null) return;
                                        setState(() {
                                          selected = v;
                                          expanded = false;
                                        });
                                        item.onChanged!(v);
                                      })
                        ])
                      : const SizedBox(width: double.infinity)),
              if (widget.extra != null) widget.extra!(selected)
            ])));
  }
}

class RdDisplayToggles extends StatelessWidget {
  const RdDisplayToggles(this.title, this.items, {super.key});
  final String title;
  final List<TToggleMenu> items;
  @override
  Widget build(BuildContext context) =>
      RdSection(title, [for (final item in items) _Toggle(item)]);
}

class _Toggle extends StatefulWidget {
  const _Toggle(this.item);
  final TToggleMenu item;
  @override
  State<_Toggle> createState() => _ToggleState();
}

class _ToggleState extends State<_Toggle> {
  late bool value = widget.item.value;
  @override
  Widget build(BuildContext context) => RdSwitchTile(
      title: widget.item.child,
      value: value,
      onChanged: widget.item.onChanged == null
          ? null
          : (next) {
              setState(() => value = next);
              widget.item.onChanged!(next);
            });
}

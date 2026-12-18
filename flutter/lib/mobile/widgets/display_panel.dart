import 'package:flutter/material.dart';
import '../../common/widgets/toolbar.dart';
import 'rd_ui.dart';

class RdDisplayGroup extends StatefulWidget {
  const RdDisplayGroup(this.title, this.items, {super.key, this.extra});
  final String title;
  final List<TRadioMenu<String>> items;
  final Widget Function(String)? extra;
  @override
  State<RdDisplayGroup> createState() => _DisplayGroupState();
}

class _DisplayGroupState extends State<RdDisplayGroup> {
  late String selected = widget.items.first.groupValue;
  @override
  Widget build(BuildContext context) => RdSection(widget.title, [
        for (final item in widget.items)
          RdChoice<String>(
              item.child,
              item.value,
              selected,
              item.onChanged == null
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() => selected = v);
                      item.onChanged!(v);
                    }),
        if (widget.extra != null) widget.extra!(selected),
      ]);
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

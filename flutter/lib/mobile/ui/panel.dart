import 'package:flutter/material.dart';
import 'theme.dart';

class RdSheetPage extends StatelessWidget {
  const RdSheetPage(
      {super.key,
      required this.title,
      required this.close,
      this.status,
      this.onBack,
      required this.children});
  final String title;
  final VoidCallback close;
  final VoidCallback? onBack;
  final Widget? status;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    final header = Row(children: [
      if (onBack != null)
        BackButton(onPressed: onBack)
      else
        const SizedBox(width: 18),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: RdStyle.panelTitle),
        if (status != null)
          DefaultTextStyle.merge(
              style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
              child: status!)
      ])),
      CloseButton(onPressed: close)
    ]);
    return SafeArea(
        top: false,
        child: LayoutBuilder(builder: (ctx, box) {
          final short = box.maxHeight < 175;
          return Column(children: [
            if (!short)
              Padding(
                  padding: EdgeInsets.symmetric(vertical: compact ? 0 : 4),
                  child: header),
            Expanded(
                child: ListView(
                    primary: false,
                    padding: const EdgeInsets.only(bottom: 14),
                    children: [if (short) header, ...children]))
          ]);
        }));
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

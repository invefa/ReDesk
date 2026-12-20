import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theme.dart';

class RdMultiSelect extends StatelessWidget {
  const RdMultiSelect(
      {super.key,
      required this.label,
      required this.selected,
      required this.onSelected});
  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
        selected: selected,
        button: true,
        child: TextButton(
            style: TextButton.styleFrom(
                backgroundColor: selected
                    ? ink.withOpacity(.16)
                    : colors.onSurface.withOpacity(.065),
                foregroundColor: ink,
                minimumSize: const Size(40, 36),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: const RoundedRectangleBorder(
                    borderRadius: RdStyle.controlRadius),
                animationDuration: RdStyle.motion),
            onPressed: onSelected == null ? null : () => onSelected!(!selected),
            child: label));
  }
}

class RdDirectionPicker extends StatelessWidget {
  const RdDirectionPicker(
      {super.key,
      required this.mask,
      required this.onChanged,
      this.diagonal = true});
  final int mask;
  final bool diagonal;
  final ValueChanged<int> onChanged;
  static const _names = ['右', '右下', '下', '左下', '左', '左上', '上', '右上'];
  @override
  Widget build(BuildContext context) {
    Widget cell(int i) {
      if (i < 0)
        return const Center(child: Icon(Icons.radio_button_checked, size: 18));
      if (!diagonal && i.isOdd) return const SizedBox.shrink();
      final bit = 1 << i;
      return RdMultiSelect(
          label: Transform.rotate(
              angle: i * math.pi / 4,
              child: Icon(Icons.arrow_forward_rounded,
                  semanticLabel: _names[i], size: 20)),
          selected: mask & bit != 0,
          onSelected: (_) {
            final next = mask ^ bit;
            if (next != 0) onChanged(next);
          });
    }

    return Column(children: [
      for (final row in const [
        [5, 6, 7],
        [4, -1, 0],
        [3, 2, 1]
      ])
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final i in row)
            Padding(
                padding: const EdgeInsets.all(3),
                child: SizedBox(width: 46, height: 42, child: cell(i)))
        ])
    ]);
  }
}

class RdCheckbox extends StatelessWidget {
  const RdCheckbox({super.key, required this.value, this.onChanged});
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mark = AnimatedContainer(
        duration: RdStyle.motion,
        width: 21,
        height: 21,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value == false ? Colors.transparent : colors.primary,
            border: Border.all(
                color: value == false ? colors.outline : colors.primary,
                width: 1.4)),
        child: AnimatedScale(
            duration: RdStyle.motion,
            scale: value == false ? 0 : 1,
            child: Icon(value == null ? Icons.remove : Icons.check_rounded,
                color: colors.onPrimary, size: 16)));
    return Semantics(
        checked: value == true,
        mixed: value == null,
        child: onChanged == null
            ? mark
            : InkResponse(
                onTap: () => onChanged!(value != true),
                child: SizedBox.square(
                    dimension: 44, child: Center(child: mark))));
  }
}

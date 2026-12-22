import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theme.dart';
import 'controls.dart';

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

class RdArrangementPicker extends StatefulWidget {
  const RdArrangementPicker(this.axis, this.select, {super.key});
  final String axis;
  final ValueChanged<String> select;
  @override
  State<RdArrangementPicker> createState() => _ArrangementState();
}

class _ArrangementState extends State<RdArrangementPicker> {
  bool expanded = false;
  String get axis => widget.axis;
  ValueChanged<String> get select => widget.select;
  static const directions = ['auto', 'horizontal', 'vertical'];
  static const kinds = {
    'auto': ('条状', Icons.view_week_outlined),
    'grid': ('网格', Icons.grid_view_rounded),
    'cross': ('方向键', Icons.control_camera),
    'segments': ('分段', Icons.view_column_rounded),
    'ring': ('环形', Icons.blur_circular),
    'fan': ('扇形', Icons.radar_rounded),
    'stack': ('堆叠', Icons.layers_outlined)
  };
  @override
  Widget build(BuildContext context) {
    final bar = directions.contains(axis);
    final kind = bar ? 'auto' : axis;
    final current = kinds[kind]!;
    return Column(children: [
      ListTile(
          title: Text(rdText('排列形态')),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(current.$2, size: 18),
            const SizedBox(width: 6),
            Text(current.$1),
            const Icon(Icons.expand_more, size: 18)
          ]),
          onTap: () => setState(() => expanded = !expanded)),
      AnimatedSize(
          duration: RdStyle.motion,
          alignment: Alignment.topCenter,
          child: !expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                  child: LayoutBuilder(builder: (_, box) {
                    final columns = (box.maxWidth /
                            MediaQuery.textScalerOf(context).scale(90))
                        .floor()
                        .clamp(2, 4);
                    return Wrap(spacing: 10, runSpacing: 12, children: [
                      for (final entry in kinds.entries)
                        SizedBox(
                            width:
                                (box.maxWidth - 10 * (columns - 1)) / columns,
                            child: RdMultiSelect(
                                selected: entry.key == kind,
                                onSelected: (_) {
                                  setState(() => expanded = false);
                                  if (entry.key != kind) select(entry.key);
                                },
                                label: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(entry.value.$2, size: 24),
                                          const SizedBox(height: 8),
                                          Text(entry.value.$1)
                                        ]))))
                    ]);
                  }))),
      if (bar)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: RdSegments(
                options: const ['自动', '横向', '纵向'],
                index: directions.indexOf(axis),
                select: (i) => select(directions[i])))
    ]);
  }
}

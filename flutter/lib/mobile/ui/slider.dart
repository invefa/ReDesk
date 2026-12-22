import 'dart:async';
import 'dart:math' show pow;

import 'package:flutter/material.dart';

import 'recovery.dart';
import 'strings.dart';
import 'theme.dart';

class RdSliderTile extends StatelessWidget {
  const RdSliderTile(
      {super.key,
      required this.title,
      required this.min,
      required this.max,
      required this.value,
      required this.onChanged,
      this.unit = '',
      this.digits = 0,
      this.onReset});
  final String title, unit;
  final double min, max, value;
  final int digits;
  final ValueChanged<double> onChanged;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: RdStyle.contentInset, vertical: 4),
      child: RdSlider(
          stacked: true,
          title: title,
          value: value,
          min: min,
          max: max,
          digits: digits,
          unit: rdText(unit),
          onChanged: onChanged,
          onReset: onReset));
}

class RdSlider extends StatefulWidget {
  const RdSlider(
      {super.key,
      required this.title,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged,
      this.onReset,
      this.stacked = false,
      this.unit = '',
      this.digits = 0});
  final VoidCallback? onReset;
  final bool stacked;
  final String title, unit;
  final double value, min, max;
  final int digits;
  final ValueChanged<double> onChanged;
  @override
  State<RdSlider> createState() => _RdSliderState();
}

class _RdSliderState extends State<RdSlider> {
  Object? drag;
  @override
  Widget build(BuildContext context) {
    final RdSlider(
      :min,
      :max,
      :value,
      :digits,
      :title,
      :unit,
      :onChanged,
      :stacked
    ) = widget;
    final divisions = ((max - min) * pow(10, digits)).round();
    final slider = Slider(
        min: min,
        max: max,
        divisions: divisions,
        onChangeStart: (_) => drag = Object(),
        onChangeEnd: (_) => drag = null,
        value: value,
        onChanged: (v) => RdRecovery.duringDrag(
            drag, () => onChanged(double.parse(v.toStringAsFixed(digits)))));
    final number = RdNumberButton(
        title: rdText(title),
        onReset: widget.onReset,
        value: value,
        min: min,
        max: max,
        unit: unit,
        digits: digits,
        onChanged: onChanged);
    if (!stacked) return Row(children: [Expanded(child: slider), number]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(child: Text(rdText(title), style: RdStyle.rowTitle)),
        number
      ]),
      slider
    ]);
  }
}

class RdNumberButton extends StatelessWidget {
  final VoidCallback? onReset;
  const RdNumberButton(
      {super.key,
      this.onReset,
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
          textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              fontFeatures: [FontFeature.tabularFigures()]),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
          shape:
              const RoundedRectangleBorder(borderRadius: RdStyle.fieldRadius)),
      onLongPress: onReset,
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
    repeat?.cancel();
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
    void nudge(int direction) {
      final current =
          double.tryParse(controller.text.trim().replaceAll(',', '.'));
      if (current == null || !valid) return;
      final next = (current + direction / pow(10, field.digits))
          .clamp(field.min, field.max);
      setState(() => controller.text = next.toStringAsFixed(field.digits));
    }

    Widget step(int direction) => GestureDetector(
        onLongPressStart: valid
            ? (_) {
                repeat?.cancel();
                repeat = Timer.periodic(const Duration(milliseconds: 110),
                    (timer) => nudge(direction * (timer.tick > 15 ? 3 : 1)));
              }
            : null,
        onLongPressEnd: (_) => repeat?.cancel(),
        onLongPressCancel: () => repeat?.cancel(),
        child: IconButton(
            icon: Icon(direction < 0 ? Icons.remove : Icons.add),
            onPressed: valid ? () => nudge(direction) : null));
    void submit() {
      if (valid) Navigator.pop(context, number);
    }

    final media = MediaQuery.of(context);
    final compact = media.size.height - media.viewInsets.bottom < 300;
    final colors = Theme.of(context).colorScheme;
    final range = [
      field.min.toStringAsFixed(field.digits),
      field.max.toStringAsFixed(field.digits)
    ].join(' – ');
    const border = OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide.none);
    final editor = Row(children: [
      step(-1),
      Expanded(
          child: TextField(
              controller: controller,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400),
              keyboardType:
                  TextInputType.numberWithOptions(decimal: field.digits > 0),
              decoration: InputDecoration(
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  suffixText: field.unit,
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => submit())),
      step(1)
    ]);
    final actions = Wrap(alignment: WrapAlignment.end, children: [
      if (field.onReset != null)
        TextButton(
            onPressed: () {
              Navigator.pop(context);
              field.onReset!();
            },
            child: Text(rdText('恢复默认'))),
      TextButton(
          onPressed: () => Navigator.pop(context), child: Text(rdText('取消'))),
      FilledButton(onPressed: valid ? submit : null, child: Text(rdText('确定')))
    ]);
    return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 490 : 330),
            child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                    horizontal: 16, vertical: compact ? 5 : 16),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(field.title,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w500)),
                            Text(valid ? range : '${rdText('请输入有效数值')}  $range',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: valid
                                        ? colors.onSurfaceVariant
                                        : colors.error))
                          ]),
                      SizedBox(height: compact ? 3 : 12),
                      if (compact &&
                          !rdEnglish &&
                          media.size.width >
                              (field.onReset == null ? 440 : 540) &&
                          media.textScaler.scale(14) < 18)
                        Row(children: [Expanded(child: editor), actions])
                      else ...[
                        editor,
                        Align(alignment: Alignment.centerRight, child: actions)
                      ]
                    ]))));
  }

  Timer? repeat;
}

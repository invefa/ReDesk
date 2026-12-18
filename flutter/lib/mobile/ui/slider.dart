import 'package:flutter/material.dart';

class RdSlider extends StatelessWidget {
  const RdSlider(
      {super.key,
      required this.title,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged,
      this.stacked = false,
      this.unit = '',
      this.digits = 0});
  final bool stacked;
  final String title, unit;
  final double value, min, max;
  final int digits;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) {
    final divisions = ((max - min) * (digits == 1 ? 10 : 1)).round();
    final slider = Slider(
        min: min,
        max: max,
        divisions: divisions,
        value: value,
        onChanged: (v) => onChanged(double.parse(v.toStringAsFixed(digits))));
    final number = RdNumberButton(
        title: title,
        value: value,
        min: min,
        max: max,
        unit: unit,
        digits: digits,
        onChanged: onChanged);
    if (!stacked) return Row(children: [Expanded(child: slider), number]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w500))),
        number
      ]),
      slider
    ]);
  }
}

class RdNumberButton extends StatelessWidget {
  const RdNumberButton(
      {super.key,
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
          padding: const EdgeInsets.symmetric(horizontal: 8),
          backgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(.08),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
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
    Widget step(int direction) => IconButton(
        icon: Icon(direction < 0 ? Icons.remove : Icons.add),
        onPressed: !valid
            ? null
            : () {
                final next =
                    (number + direction * (field.digits == 1 ? 0.1 : 1))
                        .clamp(field.min, field.max);
                setState(
                    () => controller.text = next.toStringAsFixed(field.digits));
              });
    void submit() {
      if (valid) Navigator.pop(context, number);
    }

    final range = [
      field.min.toStringAsFixed(field.digits),
      field.max.toStringAsFixed(field.digits)
    ].join(' – ');
    return AlertDialog(
        title: Text(field.title),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            step(-1),
            Expanded(
                child: TextField(
                    controller: controller,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.numberWithOptions(
                        decimal: field.digits > 0),
                    decoration: InputDecoration(suffixText: field.unit),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => submit())),
            step(1)
          ]),
          Text(valid ? range : '请输入范围内的有效数值  $range',
              style: TextStyle(
                  fontSize: 13,
                  color: valid ? null : Theme.of(context).colorScheme.error))
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
              onPressed: valid ? submit : null, child: const Text('确定'))
        ]);
  }
}

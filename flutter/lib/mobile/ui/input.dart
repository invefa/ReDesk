import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android treats disabled suggestions as a visible password variation.
class RdInput extends StatelessWidget {
  const RdInput(
      {super.key,
      this.controller,
      this.initialValue,
      this.secret = false,
      this.obscure = false,
      this.maxLength,
      this.hint,
      this.error,
      this.helper,
      this.validator,
      this.onChanged,
      this.onSubmitted,
      this.suffix,
      this.autofocus = false,
      this.enabled = true,
      this.type = TextInputType.text,
      this.formatters,
      this.maxLines = 1});
  final TextEditingController? controller;
  final bool secret, obscure;
  final int? maxLength;
  final String? initialValue, hint, error, helper;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged, onSubmitted;
  final Widget? suffix;
  final bool autofocus, enabled;
  final TextInputType type;
  final List<TextInputFormatter>? formatters;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const border = OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide.none);
    return TextFormField(
        controller: controller,
        initialValue: initialValue,
        enabled: enabled,
        autofocus: autofocus,
        keyboardType: type,
        autocorrect: false,
        enableSuggestions: !secret,
        obscureText: obscure,
        maxLength: maxLength,
        enableIMEPersonalizedLearning: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
        inputFormatters: formatters,
        validator: validator,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted,
        textInputAction:
            onSubmitted == null ? TextInputAction.done : TextInputAction.go,
        minLines: 1,
        maxLines: maxLines,
        style: TextStyle(
            fontSize: 15, fontWeight: FontWeight.w400, color: colors.onSurface),
        decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.error)
                    ? colors.error.withOpacity(.08)
                    : states.contains(WidgetState.focused)
                        ? colors.primary.withOpacity(.10)
                        : colors.onSurface.withOpacity(.055)),
            border: border,
            enabledBorder: border,
            focusedBorder: border,
            errorBorder: border,
            focusedErrorBorder: border,
            errorMaxLines: 3,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            hintText: hint,
            helperText: helper,
            helperMaxLines: 3,
            errorText: error,
            suffixIcon: suffix));
  }
}

class RdForm extends StatelessWidget {
  const RdForm(
      {super.key,
      required this.labels,
      required this.child,
      this.suffixWidth = 0});
  final List<String> labels;
  final Widget child;
  final double suffixWidth;
  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: Theme.of(context).colorScheme.onSurfaceVariant);
    double longest = 0;
    for (final label in labels) {
      final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler)
        ..layout();
      if (painter.width > longest) longest = painter.width.ceilToDouble();
      painter.dispose();
    }
    return LayoutBuilder(builder: (context, box) {
      final inline =
          box.maxWidth >= longest + 12 + scaler.scale(132) + suffixWidth;
      return _FormLayout(
          width: inline ? longest : 0, style: style, child: child);
    });
  }
}

class _FormLayout extends InheritedWidget {
  const _FormLayout(
      {required this.width, required this.style, required super.child});
  final double width;
  final TextStyle style;
  @override
  bool updateShouldNotify(_FormLayout old) =>
      old.width != width || old.style != style;
}

class RdFormField extends StatelessWidget {
  const RdFormField(
      {super.key, required this.label, required this.child, this.note});
  final String label;
  final Widget child;
  final Widget? note;
  @override
  Widget build(BuildContext context) {
    final layout = context.dependOnInheritedWidgetOfExactType<_FormLayout>();
    if (layout == null)
      return RdForm(
          labels: [label],
          child: RdFormField(label: label, child: child, note: note));
    final inline = layout.width > 0;
    return Flex(
        direction: inline ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: inline ? layout.width : null,
              child: Padding(
                  padding: EdgeInsets.only(top: inline ? 11 : 0),
                  child: Text(label, style: layout.style))),
          SizedBox(width: 12, height: inline ? 0 : 6),
          Flexible(
              flex: inline ? 1 : 0,
              fit: inline ? FlexFit.tight : FlexFit.loose,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [child, if (note != null) note!]))
        ]);
  }
}

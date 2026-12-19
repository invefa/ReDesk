import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter/material.dart';
import 'theme.dart';

class RdMenu {
  static const bounds = BoxConstraints(minWidth: 144, maxWidth: 272);
  static RoundedRectangleBorder shape(BuildContext context) =>
      RoundedRectangleBorder(
          borderRadius: RdStyle.menuRadius,
          side: BorderSide(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(.12)));

  static PopupMenuItem<String> option(
      BuildContext context, String value, String label,
      {bool? checked,
      IconData? icon,
      bool danger = false,
      bool enabled = true}) {
    final colors = Theme.of(context).colorScheme;
    final color = !enabled
        ? Theme.of(context).disabledColor
        : danger
            ? colors.error
            : colors.onSurface;
    return PopupMenuItem<String>(
        enabled: enabled,
        value: value,
        height: RdStyle.menuHeight,
        padding: RdStyle.menuPadding,
        child: Semantics(
            checked: checked,
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8)
              ],
              Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: color))),
              if (checked != null) ...[
                const SizedBox(width: 6),
                SizedBox(
                    width: 18,
                    child: checked
                        ? Icon(Icons.check,
                            size: 18, color: enabled ? colors.primary : color)
                        : null)
              ]
            ])));
  }

  static Widget button(BuildContext context,
          {required PopupMenuItemBuilder<String> itemBuilder,
          required ValueChanged<String> onSelected,
          Widget? icon,
          Widget? child,
          String? tooltip,
          BoxConstraints constraints = bounds}) =>
      PopupMenuButton<String>(popUpAnimationStyle:rdEffects.animation,
          icon: icon,
          child: child,
          tooltip: tooltip,
          position: PopupMenuPosition.under,
          constraints: constraints,
          shape: shape(context),
          surfaceTintColor: Colors.transparent,
          elevation: 4,
          itemBuilder: itemBuilder,
          onSelected: onSelected);
}

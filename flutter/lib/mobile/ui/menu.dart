import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'dart:async';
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
                  child: Text(rdText(label),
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
      Material(
          type: MaterialType.transparency,
          borderRadius: RdStyle.controlRadius,
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<String>(
              style: IconButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size.square(34),
                  fixedSize: const Size.square(34),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  shape: const RoundedRectangleBorder(
                      borderRadius: RdStyle.fieldRadius)),
              clipBehavior: Clip.antiAlias,
              popUpAnimationStyle: rdEffects.animation,
              icon: icon,
              child: child,
              tooltip: tooltip,
              position: PopupMenuPosition.under,
              constraints: constraints,
              shape: shape(context),
              surfaceTintColor: Colors.transparent,
              elevation: 4,
              itemBuilder: itemBuilder,
              onSelected: onSelected));
}

// The menu stays in the existing route so the IME keeps its input connection.
Future<String?> rdAnchoredChoice(
    BuildContext context, Map<String, String> choices,
    {String? selected}) async {
  final overlay = Overlay.of(context);
  final box = context.findRenderObject() as RenderBox;
  final parent = overlay.context.findRenderObject() as RenderBox;
  final anchor = box.localToGlobal(Offset.zero, ancestor: parent) & box.size;
  final result = Completer<String?>();
  void close([String? value]) {
    if (!result.isCompleted) result.complete(value);
  }

  final history = LocalHistoryEntry(onRemove: close);
  final route = ModalRoute.of(context);
  route?.addLocalHistoryEntry(history);
  final keys = choices.keys.toList();
  ScrollController? controller;
  final entry = OverlayEntry(builder: (ctx) {
    final media = MediaQuery.of(ctx);
    final top = media.padding.top + 8;
    final bottom =
        parent.size.height - media.viewInsets.bottom - media.padding.bottom - 8;
    final below = bottom - anchor.bottom - 4, above = anchor.top - top - 4;
    final rowHeight = 24 + media.textScaler.scale(14);
    final fullHeight = choices.length * rowHeight + 8;
    final up = below < fullHeight && above > below;
    final height =
        fullHeight.clamp(0.0, (up ? above : below).clamp(0.0, double.infinity));
    final width = (parent.size.width - 16).clamp(0.0, 212.0);
    final x = (anchor.right - width).clamp(
        8.0, (parent.size.width - width - 8).clamp(8.0, double.infinity));
    return Stack(children: [
      Positioned.fill(
          child:
              GestureDetector(behavior: HitTestBehavior.opaque, onTap: close)),
      Positioned(
          left: x,
          top: up ? anchor.top - height - 4 : anchor.bottom + 4,
          width: width,
          height: height,
          child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: rdEffects.time(130),
              builder: (_, t, child) => Opacity(opacity: t, child: child),
              child: Material(
                  elevation: 5,
                  shape: RdMenu.shape(ctx),
                  clipBehavior: Clip.antiAlias,
                  color: Theme.of(ctx).colorScheme.surface,
                  child: ListView.builder(
                      primary: false,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemExtent: rowHeight,
                      itemCount: keys.length,
                      controller: controller ??= ScrollController(
                          initialScrollOffset:
                              (keys.indexOf(selected ?? '') * rowHeight -
                                      height / 2 +
                                      rowHeight / 2)
                                  .clamp(0.0, fullHeight - height)),
                      itemBuilder: (_, i) => InkWell(
                          borderRadius: RdStyle.controlRadius,
                          onTap: () => close(keys[i]),
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(children: [
                                Expanded(
                                    child: Text(rdText(choices[keys[i]]!),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 14))),
                                if (keys[i] == selected)
                                  Icon(Icons.check,
                                      size: 17,
                                      color: Theme.of(ctx).colorScheme.primary)
                              ])))))))
    ]);
  });
  overlay.insert(entry);
  try {
    return await result.future;
  } finally {
    entry.remove();
    entry.dispose();
    if (route != null) history.remove();
    controller?.dispose();
  }
}

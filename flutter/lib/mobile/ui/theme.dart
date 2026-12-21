import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter/material.dart';

class RdStyle {
  // Remote overlays keep light glyphs over arbitrary desktop content.
  static const overlaySurface = Color(0xff222326);
  static const keyRadius = BorderRadius.all(Radius.circular(6));
  static const pageInset = 12.0;
  static const fieldRadius = BorderRadius.all(Radius.circular(10));
  static const compactRow = 48.0;
  static const caption =
      TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w400);
  static TextStyle hint(BuildContext context) =>
      caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
  static const contentInset = 16.0;
  static const rowHeight = 55.0;
  static const groupRadius = BorderRadius.all(Radius.circular(16));
  static const sheetRadius = BorderRadius.vertical(top: Radius.circular(24));
  static const rowTitle = TextStyle(fontSize: 16, fontWeight: FontWeight.w400);
  static const panelTitle =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w500);
  static const panelAction =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
  static const menuRadius = BorderRadius.all(Radius.circular(16));
  static const controlRadius = BorderRadius.all(Radius.circular(12));
  static const dialogRadius = BorderRadius.all(Radius.circular(22));
  static Duration get motion => rdEffects.time(160);
  static const menuHeight = 38.0;
  static const menuPadding = EdgeInsets.symmetric(horizontal: 12);
}

ThemeData rdMobileTheme(ThemeData theme, {int? seed}) {
  final dark = theme.brightness == Brightness.dark;
  final surface = dark ? const Color(0xff222326) : Colors.white;
  final page = dark ? const Color(0xff0b0c0e) : const Color(0xfff5f5f7);
  final muted = dark ? const Color(0xff2d2e32) : const Color(0xffedeef2);
  final border = dark ? const Color(0xff353940) : const Color(0xffe3e6eb);
  final ink = dark ? const Color(0xfff1f3f6) : const Color(0xff171a20);
  final secondary = dark ? const Color(0xffa6adb8) : const Color(0xff69717d);
  final accent = seed != null
      ? ColorScheme.fromSeed(
              seedColor: Color(seed), brightness: theme.brightness)
          .primary
      : dark
          ? const Color(0xff91baff)
          : const Color(0xff093eb0);
  final title = theme.textTheme.titleMedium
      ?.copyWith(color: ink, fontWeight: FontWeight.w500, fontSize: 18);
  const control = RoundedRectangleBorder(borderRadius: RdStyle.controlRadius);
  const field = OutlineInputBorder(
      borderRadius: RdStyle.fieldRadius, borderSide: BorderSide.none);
  return theme.copyWith(
    splashFactory: NoSplash.splashFactory,
    highlightColor: ink.withOpacity(.065),
    iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
            shape:
                const RoundedRectangleBorder(borderRadius: RdStyle.fieldRadius),
            splashFactory: NoSplash.splashFactory)),
    colorScheme: theme.colorScheme.copyWith(
        surface: surface,
        surfaceContainerLow: dark ? const Color(0xff151619) : page,
        surfaceContainerHighest: muted,
        onSurface: ink,
        onSurfaceVariant: secondary,
        primary: accent,
        onPrimary: dark ? const Color(0xff092651) : Colors.white),
    scaffoldBackgroundColor: page,
    cardColor: surface,
    tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        showDuration: const Duration(milliseconds: 1500),
        verticalOffset: 26,
        preferBelow: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        textStyle: TextStyle(fontSize: 13, color: surface),
        decoration: BoxDecoration(
            color: ink.withOpacity(.94), borderRadius: RdStyle.controlRadius)),
    dividerColor: border,
    textTheme: theme.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
            bodySmall: theme.textTheme.bodySmall?.copyWith(color: secondary)),
    appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: page,
        foregroundColor: ink,
        titleTextStyle: title,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent),
    switchTheme: rdSwitchTheme(theme, seed),
    iconTheme: theme.iconTheme.copyWith(color: ink),
    primaryColor: accent,
    dividerTheme: DividerThemeData(color: border, space: 12, thickness: .6),
    listTileTheme: theme.listTileTheme.copyWith(
        shape: control,
        iconColor: secondary,
        selectedColor: accent,
        horizontalTitleGap: 12,
        minLeadingWidth: 20,
        minTileHeight: RdStyle.rowHeight,
        titleTextStyle: RdStyle.rowTitle.copyWith(color: ink),
        subtitleTextStyle: theme.textTheme.bodySmall
            ?.copyWith(color: secondary, fontSize: 13)),
    elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
            shape: control,
            elevation: 0,
            backgroundColor: muted,
            foregroundColor: ink)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: control,
            side: BorderSide(color: border),
            foregroundColor: accent)),
    checkboxTheme: theme.checkboxTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: accent, linearTrackColor: muted),
    expansionTileTheme: theme.expansionTileTheme.copyWith(
        shape: control,
        collapsedShape: control,
        iconColor: accent,
        collapsedIconColor: secondary),
    dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        titleTextStyle: title,
        contentTextStyle: TextStyle(fontSize: 15, height: 1.45, color: ink),
        shape:
            const RoundedRectangleBorder(borderRadius: RdStyle.dialogRadius)),
    popupMenuTheme: theme.popupMenuTheme.copyWith(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 5,
        shape: RoundedRectangleBorder(
            borderRadius: RdStyle.menuRadius, side: BorderSide(color: border)),
        textStyle: TextStyle(fontSize: 14, color: ink)),
    bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: secondary.withOpacity(.45),
        dragHandleSize: const Size(36, 4)),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: muted,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        border: field,
        enabledBorder: field,
        focusedBorder: field,
        focusColor: accent.withOpacity(.06),
        prefixIconColor: WidgetStateColor.resolveWith((states) =>
            states.contains(WidgetState.focused) ? accent : secondary),
        errorBorder: field.copyWith(
            borderSide: BorderSide(color: theme.colorScheme.error)),
        focusedErrorBorder: field.copyWith(
            borderSide: BorderSide(color: theme.colorScheme.error, width: 2)),
        hintStyle: TextStyle(color: secondary, fontSize: 14),
        errorMaxLines: 3),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withOpacity(.24),
        selectionHandleColor: accent),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            shape: control, minimumSize: const Size(72, 40))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            shape: control,
            foregroundColor: accent,
            textStyle:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w400))),
    sliderTheme: theme.sliderTheme.copyWith(
        trackHeight: 4,
        activeTrackColor: accent,
        inactiveTrackColor: ink.withOpacity(.12),
        thumbColor: accent,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
        tickMarkShape: SliderTickMarkShape.noTickMark),
    chipTheme: theme.chipTheme.copyWith(
        shape: control,
        backgroundColor: muted,
        selectedColor: accent.withOpacity(.16),
        side: BorderSide.none),
    snackBarTheme: theme.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        shape: control,
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: surface, fontSize: 14)),
  );
}

SwitchThemeData rdSwitchTheme(ThemeData theme, int? seed) {
  final dark = theme.brightness == Brightness.dark;
  final inactive = dark ? const Color(0xff565960) : const Color(0xffaeb2bb);
  // Text accents in dark mode are too pale behind a white thumb.
  final accent = seed == null
      ? (dark ? const Color(0xff2979f5) : const Color(0xff1768e8))
      : Color.lerp(Color(seed), Colors.white, dark ? .14 : 0)!;
  return SwitchThemeData(
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    trackOutlineWidth: const WidgetStatePropertyAll(0),
    thumbColor: const WidgetStatePropertyAll(Colors.white),
    trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? accent : inactive),
  );
}

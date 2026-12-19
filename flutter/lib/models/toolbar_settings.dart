import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

const _kOptionToolbarDisplay = 'toolbar-show-display';
const _kOptionToolbarKeyboard = 'toolbar-show-keyboard';
const _kOptionToolbarInputMode = 'toolbar-show-input-mode';
const _kOptionToolbarOrientation = 'toolbar-show-orientation';
const _kOptionToolbarChat = 'toolbar-show-chat';
const _kOptionToolbarSnap = 'toolbar-snap-to-edge';
const _kOptionToolbarFloating = 'toolbar-floating';
const _kOptionToolbarBackground = 'toolbar-background';
const _kOptionToolbarForeground = 'toolbar-foreground';
const _kOptionToolbarOpacity = 'toolbar-opacity';
const _kOptionToolbarFloatingAlignment = 'toolbar-floating-alignment';
const _kOptionToolbarCustomBackground = 'toolbar-custom-background';
const _kOptionToolbarCustomIcon = 'toolbar-custom-icon';
const _kOptionToolbarFloatX = 'toolbar-floating-x';
const _kOptionToolbarFloatY = 'toolbar-floating-y';

const Map<String, Color> kToolbarBackgroundColors = {
  'theme': Color(0xFF2196F3),
  'ink': Color(0xFF263238),
  'ocean': Color(0xFF245B7A),
  'forest': Color(0xFF246B63),
  'plum': Color(0xFF6A4C6D),
  'graphite': Color(0xFF30343B),
};
const Map<String, Color> kToolbarIconColors = {
  'white': Color(0xFFFFFFFF),
  'warm': Color(0xFFFFF3D6),
  'cyan': Color(0xFFBDEBFF),
  'gold': Color(0xFFF4D58D),
  'dark': Color(0xFF17212B),
};

typedef ToolbarOptionReader = String Function(String key);
typedef ToolbarOptionWriter = Future<void> Function(String key, String value);

class ToolbarSettings extends ChangeNotifier {
  ToolbarSettings({ToolbarOptionReader? reader, ToolbarOptionWriter? writer})
      : _reader = reader,
        _writer = writer;
  static final ToolbarSettings instance = ToolbarSettings();
  ToolbarOptionReader? _reader;
  ToolbarOptionWriter? _writer;

  bool _showDisplaySettings = true;
  bool _showKeyboard = true;
  bool _showInputMode = true;
  bool _showOrientation = true;
  bool _showChat = true;
  bool _snapToEdge = true;
  bool get snapToEdge => _snapToEdge;
  bool _floatingToolbar = false;
  String _backgroundStyle = 'theme';
  String _iconStyle = 'white';
  int _opacity = 100;
  double _floatingAlignment = 0;
  int _customBackground = 0xFF2196F3;
  int _customIcon = 0xFFFFFFFF;
  double _floatingXFrac = 0.5;
  double _floatingYFrac = 1.0;

  bool get showDisplaySettings => _showDisplaySettings;
  bool get showKeyboard => _showKeyboard;
  bool get showInputMode => _showInputMode;
  bool get showOrientation => _showOrientation;
  bool get showChat => _showChat;
  bool get floatingToolbar => _floatingToolbar;
  String get backgroundStyle => _backgroundStyle;
  String get iconStyle => _iconStyle;
  int get opacity => _opacity;
  double get floatingXFrac => _floatingXFrac;
  double get floatingYFrac => _floatingYFrac;
  double get floatingAlignment => _floatingAlignment;
  Color? get backgroundOverride => _backgroundStyle == 'theme'
      ? null
      : _backgroundStyle == 'custom'
          ? Color(_customBackground)
          : kToolbarBackgroundColors[_backgroundStyle];
  Color get iconColor => _iconStyle == 'custom'
      ? Color(_customIcon)
      : kToolbarIconColors[_iconStyle]!;
  double get opacityFactor => _opacity / 100;

  void configureStorage({
    required ToolbarOptionReader reader,
    required ToolbarOptionWriter writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  void load() {
    String read(String key) => _reader?.call(key) ?? '';
    _showDisplaySettings = read(_kOptionToolbarDisplay) != 'N';
    _showKeyboard = read(_kOptionToolbarKeyboard) != 'N';
    _showInputMode = read(_kOptionToolbarInputMode) != 'N';
    _showOrientation = read(_kOptionToolbarOrientation) != 'N';
    _showChat = read(_kOptionToolbarChat) != 'N';
    _snapToEdge = read(_kOptionToolbarSnap) != 'N';
    _floatingToolbar = read(_kOptionToolbarFloating) == 'Y';
    final bg = read(_kOptionToolbarBackground);
    _backgroundStyle =
        kToolbarBackgroundColors.containsKey(bg) || bg == 'custom'
            ? bg
            : 'theme';
    final fg = read(_kOptionToolbarForeground);
    _iconStyle =
        kToolbarIconColors.containsKey(fg) || fg == 'custom' ? fg : 'white';
    _opacity =
        (int.tryParse(read(_kOptionToolbarOpacity)) ?? 100).clamp(30, 100);
    _floatingAlignment =
        (double.tryParse(read(_kOptionToolbarFloatingAlignment)) ?? 0)
            .clamp(-1.0, 1.0);
    _customBackground =
        int.tryParse(read(_kOptionToolbarCustomBackground)) ?? 0xFF2196F3;
    _customIcon = int.tryParse(read(_kOptionToolbarCustomIcon)) ?? 0xFFFFFFFF;
    _floatingXFrac =
        (double.tryParse(read(_kOptionToolbarFloatX)) ?? 0.5).clamp(0.0, 1.0);
    _floatingYFrac =
        (double.tryParse(read(_kOptionToolbarFloatY)) ?? 1.0).clamp(0.0, 1.0);
    notifyListeners();
  }

  Future<void> _apply(String key, bool value, VoidCallback update) async {
    await _writer?.call(key, value ? 'Y' : 'N');
    update();
    notifyListeners();
  }

  Future<void> setShowDisplaySettings(bool value) =>
      _apply(_kOptionToolbarDisplay, value, () => _showDisplaySettings = value);
  Future<void> setShowKeyboard(bool value) =>
      _apply(_kOptionToolbarKeyboard, value, () => _showKeyboard = value);
  Future<void> setShowInputMode(bool value) =>
      _apply(_kOptionToolbarInputMode, value, () => _showInputMode = value);
  Future<void> setShowOrientation(bool value) =>
      _apply(_kOptionToolbarOrientation, value, () => _showOrientation = value);
  Future<void> setShowChat(bool value) =>
      _apply(_kOptionToolbarChat, value, () => _showChat = value);
  Future<void> setSnapToEdge(bool value) =>
      _apply(_kOptionToolbarSnap, value, () => _snapToEdge = value);

  Future<void> setFloatingToolbar(bool value) =>
      _apply(_kOptionToolbarFloating, value, () => _floatingToolbar = value);

  Future<void> setBackgroundStyle(String value) async {
    if (!kToolbarBackgroundColors.containsKey(value)) return;
    await _writer?.call(_kOptionToolbarBackground, value);
    _backgroundStyle = value;
    notifyListeners();
  }

  Future<void> setIconStyle(String value) async {
    if (!kToolbarIconColors.containsKey(value)) return;
    await _writer?.call(_kOptionToolbarForeground, value);
    _iconStyle = value;
    notifyListeners();
  }

  Future<void> setOpacity(int value) async {
    final normalized = value.clamp(30, 100);
    await _writer?.call(_kOptionToolbarOpacity, '$normalized');
    _opacity = normalized;
    notifyListeners();
  }

  Future<void> setFloatingAlignment(double value) async {
    final normalized = value.clamp(-1.0, 1.0).toDouble();
    await _writer?.call(_kOptionToolbarFloatingAlignment, '$normalized');
    _floatingAlignment = normalized;
    notifyListeners();
  }

  Future<void> setCustomBackground(Color color) async {
    _customBackground = color.value;
    _backgroundStyle = 'custom';
    await _writer?.call(_kOptionToolbarCustomBackground, '$_customBackground');
    await _writer?.call(_kOptionToolbarBackground, 'custom');
    notifyListeners();
  }

  Future<void> setCustomIcon(Color color) async {
    _customIcon = color.value;
    _iconStyle = 'custom';
    await _writer?.call(_kOptionToolbarCustomIcon, '$_customIcon');
    await _writer?.call(_kOptionToolbarForeground, 'custom');
    notifyListeners();
  }

  Future<void> setFloatingPosition(double xFraction, double yFraction) async {
    _floatingXFrac = xFraction.clamp(0.0, 1.0).toDouble();
    _floatingYFrac = yFraction.clamp(0.0, 1.0).toDouble();
    await _writer?.call(_kOptionToolbarFloatX, '$_floatingXFrac');
    await _writer?.call(_kOptionToolbarFloatY, '$_floatingYFrac');
    notifyListeners();
  }

  Future<void> restoreDefaults() async {
    await setShowDisplaySettings(true);
    await setShowKeyboard(true);
    await setShowInputMode(true);
    await setShowOrientation(true);
    await setShowChat(true);
    await setFloatingToolbar(false);
    await setSnapToEdge(true);
    await setBackgroundStyle('theme');
    await setIconStyle('white');
    await setOpacity(100);
    await setFloatingAlignment(0);
    await _writer?.call(_kOptionToolbarCustomBackground, '${0xFF2196F3}');
    await _writer?.call(_kOptionToolbarCustomIcon, '${0xFFFFFFFF}');
    _customBackground = 0xFF2196F3;
    _customIcon = 0xFFFFFFFF;
    await setFloatingPosition(0.5, 1.0);
  }
}

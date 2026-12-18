import 'package:flutter/foundation.dart';

const _kOptionToolbarDisplay = 'toolbar-show-display';
const _kOptionToolbarKeyboard = 'toolbar-show-keyboard';
const _kOptionToolbarInputMode = 'toolbar-show-input-mode';
const _kOptionToolbarOrientation = 'toolbar-show-orientation';
const _kOptionToolbarChat = 'toolbar-show-chat';
const _kOptionToolbarFloating = 'toolbar-floating';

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
  bool _floatingToolbar = false;

  bool get showDisplaySettings => _showDisplaySettings;
  bool get showKeyboard => _showKeyboard;
  bool get showInputMode => _showInputMode;
  bool get showOrientation => _showOrientation;
  bool get showChat => _showChat;
  bool get floatingToolbar => _floatingToolbar;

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
    _floatingToolbar = read(_kOptionToolbarFloating) == 'Y';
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

  Future<void> setFloatingToolbar(bool value) =>
      _apply(_kOptionToolbarFloating, value, () => _floatingToolbar = value);

  Future<void> restoreDefaults() async {
    await setShowDisplaySettings(true);
    await setShowKeyboard(true);
    await setShowInputMode(true);
    await setShowOrientation(true);
    await setShowChat(true);
    await setFloatingToolbar(false);
  }
}

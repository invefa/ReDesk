import 'package:flutter_hbb/mobile/ui/toolbar_actions.dart';
import 'package:flutter_hbb/models/toolbar_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store {
  final values = <String, String>{};

  String read(String key) => values[key] ?? '';

  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test('mixed legacy and current toolbar ids retain order without duplicates',
      () {
    final ids = toolbarOrder(['更多', '控制', 'controls', 'unknown', '键盘']);
    expect(ids.take(3), ['more', 'controls', 'keyboard']);
    expect(ids.length, toolbarActions.length);
    expect(toolbarOrder(ids), ids);
  });
  test('toolbar buttons default to visible', () {
    final settings = ToolbarSettings();
    settings.load();
    expect(settings.showDisplaySettings, isTrue);
    expect(settings.showKeyboard, isTrue);
    expect(settings.showInputMode, isTrue);
    expect(settings.showOrientation, isTrue);
    expect(settings.showChat, isTrue);
    expect(settings.floatingToolbar, isFalse);
    expect(settings.snapToEdge, isTrue);
  });

  test('toolbar choices persist independently and restore together', () async {
    final store = _Store();
    final settings = ToolbarSettings(reader: store.read, writer: store.write);
    await settings.setShowDisplaySettings(false);
    await settings.setShowKeyboard(false);
    await settings.setShowInputMode(false);
    await settings.setShowOrientation(false);
    await settings.setShowChat(false);

    expect(store.values['toolbar-show-display'], 'N');
    expect(store.values['toolbar-show-keyboard'], 'N');
    expect(store.values['toolbar-show-input-mode'], 'N');
    expect(store.values['toolbar-show-orientation'], 'N');
    expect(store.values['toolbar-show-chat'], 'N');
    await settings.setFloatingToolbar(true);
    await settings.setSnapToEdge(false);
    expect(store.values['toolbar-floating'], 'Y');

    final reloaded = ToolbarSettings(reader: store.read, writer: store.write)
      ..load();
    expect(reloaded.showOrientation, isFalse);
    expect(reloaded.showChat, isFalse);
    expect(reloaded.floatingToolbar, isTrue);
    expect(reloaded.snapToEdge, isFalse);
    await reloaded.restoreDefaults();
    expect(reloaded.showDisplaySettings, isTrue);
    expect(reloaded.showKeyboard, isTrue);
    expect(reloaded.showInputMode, isTrue);
    expect(reloaded.showOrientation, isTrue);
    expect(reloaded.showChat, isTrue);
    expect(reloaded.floatingToolbar, isFalse);
    expect(reloaded.snapToEdge, isTrue);
    expect(store.values['toolbar-floating'], 'N');
  });
}

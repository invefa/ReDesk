import 'package:flutter_hbb/mobile/ui/strings.dart';
import '../ui/effects.dart';
import 'dart:convert';
import '../widgets/rd_ui.dart';
import '../widgets/session_controls.dart';
import '../../models/control_pad_settings.dart';
import '../../models/platform_model.dart';
// flutter/lib/mobile/pages/mobile_keyboard_shortcuts_page.dart
//
// Mobile shell for the Keyboard Shortcuts configuration page. Mirrors
// `desktop/pages/desktop_keyboard_shortcuts_page.dart` but with a touch-
// friendly layout (ListTile rows instead of dense rows) and a hint banner
// that explains the recording flow only works with a physical keyboard.
//
// All actual logic — group definitions, JSON I/O, conflict-replace flow,
// recording-dialog round-trip, "Reset to defaults" — lives in the shared
// `common/widgets/keyboard_shortcuts/page_body.dart`. This file only
// supplies the AppBar, the AppBar action, and the platform hint banner.
//
// Mobile keyboard detection limitation: Flutter has no reliable
// "is a physical keyboard attached?" API on iOS or Android. Soft keyboards
// don't generate the `KeyDownEvent`s the recording dialog listens for, so
// in practice the dialog only does anything useful when the user actually
// has a hardware keyboard plugged in (USB / Bluetooth / Smart Connector).
// For V1 we don't try to detect attachment — we just surface the
// requirement as an in-page hint instead of disabling the Edit button.

import 'package:flutter/material.dart';

import '../../common.dart';
import '../../common/widgets/keyboard_shortcuts/page_body.dart';

class MobileKeyboardShortcutsPage extends StatefulWidget {
  const MobileKeyboardShortcutsPage({Key? key}) : super(key: key);

  @override
  State<MobileKeyboardShortcutsPage> createState() =>
      _MobileKeyboardShortcutsPageState();
}

class _MobileKeyboardShortcutsPageState
    extends State<MobileKeyboardShortcutsPage> {
  final GlobalKey<KeyboardShortcutsPageBodyState> _bodyKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(rdText('外接键盘快捷键')),
        actions: [
          IconButton(
            tooltip: translate('Reset to defaults'),
            onPressed: () =>
                _bodyKey.currentState?.resetToDefaultsWithConfirm(),
            icon: const Icon(Icons.restore),
          ),
        ],
      ),
      body: KeyboardShortcutsPageBody(
        key: _bodyKey,
        compact: false,
        editButtonHint: translate('shortcut-mobile-physical-keyboard-tip'),
        headerBanner: _PhysicalKeyboardHintBanner(theme: theme),
      ),
    );
  }
}

/// A muted info banner shown above the master toggle on mobile. We can't
/// reliably detect whether a physical keyboard is attached, so instead of
/// disabling the Edit button we surface the requirement up front.
class _PhysicalKeyboardHintBanner extends StatelessWidget {
  final ThemeData theme;
  const _PhysicalKeyboardHintBanner({required this.theme});

  @override
  Widget build(BuildContext context) {
    final color = theme.colorScheme.primary.withOpacity(0.08);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              translate('shortcut-mobile-physical-keyboard-tip'),
              style: TextStyle(
                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showKeyboardInputSettings(BuildContext context) async {
  final pad = ControlPadSettings.instance;
  await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (ctx) => Scaffold(
              appBar: AppBar(title: Text(rdText('键盘与输入')), actions: [
                RdRecovery('键盘与输入', {
                  '默认键盘': RdSettingValue(
                      () => pad.keyboardMode, (v) => pad.setKeyboardMode(v),
                      initial: 'both'),
                  '扩展键盘布局': RdSettingValue(() => jsonEncode(pad.layouts),
                      (v) => pad.saveLayouts(jsonDecode(v)),
                      hasDefault: false),
                  '面板边框': RdSettingValue.effect('keyboard')
                }, sources: [
                  pad,
                  rdEffects
                ])
              ]),
              body: ListenableBuilder(
                  listenable: pad,
                  builder: (_, __) => ListView(children: [
                        RdSection('输入方式', [
                          ListTile(
                              title: Text(rdText('默认键盘')),
                              trailing: RdSelect(
                                  value: pad.keyboardMode,
                                  options: const {
                                    'both': '组合输入',
                                    'ime': '仅系统键盘',
                                    'panel': '仅扩展键盘'
                                  },
                                  onChanged: pad.setKeyboardMode))
                        ]),
                        RdSection('扩展键盘', [
                          RdTile(Icons.keyboard_outlined, '扩展键盘布局',
                              () => showKeyboardEditor(ctx, pad)),
                          ListTile(
                              title: Text(rdText('面板边框')),
                              trailing: RdFrameChoice('keyboard'))
                        ]),
                        if (!bind.isDisableSettings())
                          RdSection('外接键盘', [
                            RdTile(
                                Icons.keyboard_command_key,
                                '外接键盘快捷键',
                                () => Navigator.push(
                                    ctx,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const MobileKeyboardShortcutsPage())))
                          ])
                      ])))));
}

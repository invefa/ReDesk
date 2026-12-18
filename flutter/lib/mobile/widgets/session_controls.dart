import 'package:flutter/material.dart';
import '../../models/control_pad_settings.dart';
import '../../models/model.dart';

const _labels = {
  'left': '左键',
  'middle': '中键',
  'right': '右键',
  'dragLock': '锁定拖拽',
  'doubleClick': '双击',
  'scrollUp': '向上滚动',
  'scrollDown': '向下滚动',
  'scrollRight': '向右滚动',
  'scrollLeft': '向左滚动',
  'resetCanvas': '重置画面',
  'chat': '聊天'
};

Future<String?> _chooseAction(BuildContext context, {required bool keyboard}) {
  final modifiers = <String>{};
  final keys = [
    'Esc',
    'Tab',
    'Enter',
    'Space',
    'Backspace',
    'Del',
    'Ins',
    'Home',
    'End',
    'PgUp',
    'PgDn',
    'Left',
    'Up',
    'Down',
    'Right',
    for (var i = 1; i <= 12; i++) 'F$i',
    ...'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'.split('')
  ];
  return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
          builder: (context, refresh) => FractionallySizedBox(
              heightFactor: 0.85,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (!keyboard)
                  Wrap(spacing: 6, children: [
                    for (final e in _labels.entries)
                      ActionChip(
                          label: Text(e.value),
                          onPressed: () => Navigator.pop(context, e.key))
                  ]),
                const ListTile(
                    title: Text('组合键'), subtitle: Text('可先选择修饰键，再点按目标键')),
                Wrap(spacing: 6, children: [
                  for (final key in ['Ctrl', 'Alt', 'Shift', 'Win'])
                    FilterChip(
                        label: Text(key),
                        selected: modifiers.contains(key),
                        onSelected: (v) => refresh(() {
                              if (v) {
                                modifiers.add(key);
                              } else {
                                modifiers.remove(key);
                              }
                            }))
                ]),
                const Divider(),
                Wrap(spacing: 6, children: [
                  for (final key in keys)
                    ActionChip(
                        label: Text(key),
                        onPressed: () => Navigator.pop(
                            context, [...modifiers, key].join('+')))
                ])
              ]))));
}

Future<void> showSessionControls(BuildContext context, FFI ffi,
    {bool keyboard = false}) async {
  final pad = ControlPadSettings.instance;
  await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
          heightFactor: 0.8,
          child: ListenableBuilder(
              listenable: pad,
              builder: (context, _) {
                final wide =
                    MediaQuery.orientationOf(context) == Orientation.landscape;
                Future<void> edit([int? id]) async {
                  final command =
                      await _chooseAction(context, keyboard: keyboard);
                  if (command == null) return;
                  if (keyboard) {
                    final keys = List.of(pad.keys);
                    if (id == null) {
                      keys.add(command);
                    } else {
                      keys[id] = command;
                    }
                    await pad.setKeys(keys);
                  } else if (id != null && id < 6) {
                    await pad.setCommand(id, command);
                  } else {
                    await pad.editButton(id, command);
                  }
                }

                final actions = keyboard
                    ? pad.keys.asMap()
                    : {for (final id in pad.slots) id: pad.commandAt(id)};
                final visibility = [
                  pad.showLeft,
                  pad.showRight,
                  pad.showMiddle,
                  pad.showScroll,
                  pad.showScroll,
                  pad.showDrag
                ];
                final toggles = [
                  pad.setShowLeft,
                  pad.setShowRight,
                  pad.setShowMiddle,
                  pad.setShowScroll,
                  pad.setShowScroll,
                  pad.setShowDrag
                ];
                return ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      ListTile(
                          title: Text(keyboard ? '电脑按键' : '控制按钮',
                              style: Theme.of(context).textTheme.titleLarge),
                          trailing: IconButton(
                              icon: const Icon(Icons.done),
                              onPressed: () => Navigator.pop(context))),
                      if (!keyboard) ...[
                        SwitchListTile(
                            title: const Text('触控模式'),
                            value: ffi.ffiModel.touchMode,
                            onChanged: (_) {
                              ffi.ffiModel.toggleTouchMode();
                              Navigator.pop(context);
                            }),
                        SwitchListTile(
                            title: const Text('显示控制按钮'),
                            value: pad.enabled,
                            onChanged: pad.setEnabled),
                        SwitchListTile(
                            secondary:
                                Icon(pad.locked ? Icons.lock : Icons.lock_open),
                            title: const Text('锁定位置'),
                            subtitle: const Text('解锁后拖动按钮调整位置，锁定后操作电脑'),
                            value: pad.locked,
                            onChanged: pad.setLocked),
                        SwitchListTile(
                            title: const Text('对齐辅助线与吸附'),
                            value: pad.align,
                            onChanged: pad.setAlign),
                        ListTile(
                            leading: const Icon(Icons.restart_alt),
                            title: Text(wide ? '重置横屏位置' : '重置竖屏位置'),
                            onTap: () => pad.resetPositions(wide)),
                        ListTile(
                            leading: const Icon(Icons.keyboard),
                            title: const Text('电脑按键与输入方式'),
                            onTap: () => showSessionControls(context, ffi,
                                keyboard: true)),
                      ] else ...[
                        for (final entry in const {
                          'both': '手机输入法和电脑按键',
                          'ime': '仅手机输入法',
                          'panel': '仅电脑按键'
                        }.entries)
                          RadioListTile<String>(
                              title: Text(entry.value),
                              value: entry.key,
                              groupValue: pad.keyboardMode,
                              onChanged: (v) => pad.setKeyboardMode(v!)),
                        ListTile(
                            title: const Text('恢复默认按键'),
                            onTap: () =>
                                pad.setKeys(ControlPadSettings.defaultKeys)),
                      ],
                      const Divider(),
                      ListTile(
                          leading: const Icon(Icons.add),
                          title: Text(keyboard ? '添加按键' : '添加控制按钮'),
                          onTap: () => edit()),
                      for (final e in actions.entries)
                        ListTile(
                            title: Text(_labels[e.value] ?? e.value),
                            leading: const Icon(Icons.edit_outlined),
                            onTap: () => edit(e.key),
                            trailing: !keyboard && e.key < 6
                                ? Switch(
                                    value: visibility[e.key],
                                    onChanged: toggles[e.key])
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        if (keyboard && e.key > 0)
                                          IconButton(
                                              icon: const Icon(
                                                  Icons.arrow_upward),
                                              onPressed: () {
                                                final keys = List.of(pad.keys);
                                                keys.insert(e.key - 1,
                                                    keys.removeAt(e.key));
                                                pad.setKeys(keys);
                                              }),
                                        IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline),
                                            onPressed: () {
                                              if (keyboard) {
                                                pad.setKeys(List.of(pad.keys)
                                                  ..removeAt(e.key));
                                              } else {
                                                pad.editButton(e.key, null);
                                              }
                                            })
                                      ])),
                    ]);
              })));
}

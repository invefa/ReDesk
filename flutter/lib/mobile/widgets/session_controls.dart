import 'package:flutter_hbb/models/session_actions.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import '../../models/pad_keys.dart';
import '../../models/operation_preferences.dart';
import '../ui/menu.dart';
import '../ui/input.dart';
import '../ui/pad_icons.dart';
import 'rd_ui.dart';
import 'package:flutter/material.dart';
import 'dart:convert';

import '../../models/control_pad_settings.dart';
import '../../models/model.dart';

import 'dart:async';
part 'keyboard_editor.dart';
part 'keyboard_rows.dart';

final _labels = {
  'left': '左键',
  'middle': '中键',
  'right': '右键',
  'dragLock': '锁定拖拽',
  'doubleClick': '双击',
  'scrollUp': '向上滚动',
  'scrollDown': '向下滚动',
  'scrollRight': '向右滚动',
  'scrollLeft': '向左滚动',
  for (final entry in sessionActions.entries) entry.key: entry.value.label
};

Future<String?> _chooseAction(BuildContext context,
    {required bool keyboard, ValueChanged<String>? onAdd}) {
  bool continuous = false;
  int added = 0;
  final modifiers = <String>{};
  var query = '';
  var category = 0;
  String literal = '';
  bool matches(String key) =>
      (key + ' ' + (keyAliases[key] ?? '')).toLowerCase().contains(query);
  const groups = ['常用', '鼠标', '按键', '功能', '字符'];
  final keys = padKeyCatalog;
  return rdSheet<String>(
      kind: RdSheetKind.editor,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(builder: (context, refresh) {
            void pick(String key) {
              if (continuous && onAdd != null) {
                onAdd(key);
                refresh(() => added++);
              } else {
                Navigator.pop(context, key);
              }
            }

            final theme = Theme.of(context);
            final inset = MediaQuery.viewInsetsOf(context).bottom;
            return Padding(
                padding: EdgeInsets.only(bottom: inset),
                child: SafeArea(
                    top: false,
                    child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * .82,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Column(children: [
                              if (inset == 0)
                                Row(children: [
                                  Expanded(
                                      child: Text(keyboard ? '添加按键' : '选择动作',
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600))),
                                  TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('完成'))
                                ]),
                              TextField(
                                  decoration: const InputDecoration(
                                      hintText: '搜索动作或按键',
                                      prefixIcon: Icon(Icons.search, size: 20)),
                                  onChanged: (v) => refresh(
                                      () => query = v.trim().toLowerCase())),
                              RdSegments(
                                  options: keyboard
                                      ? groups
                                      : groups.take(4).toList(),
                                  index: category,
                                  select: (i) => refresh(() {
                                        if (category != i) literal = '';
                                        category = i;
                                      })),
                              Expanded(
                                  child: Theme(
                                      data: theme.copyWith(
                                          chipTheme: theme.chipTheme.copyWith(
                                              side: BorderSide.none,
                                              labelStyle: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w400,
                                                  color: theme
                                                      .colorScheme.onSurface)),
                                          textButtonTheme: TextButtonThemeData(
                                              style: TextButton.styleFrom(
                                                  textStyle: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w400)))),
                                      child:
                                          ListView(key: ValueKey(category), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
                                        if (category == 4) ...[
                                          RdInput(
                                              hint: '输入字符或短文本',
                                              maxLength: 128,
                                              onChanged: (v) =>
                                                  refresh(() => literal = v)),
                                          TextButton(
                                              onPressed: literal.isEmpty
                                                  ? null
                                                  : () =>
                                                      pick('text:' + literal),
                                              child: const Text('添加文本键')),
                                          Wrap(
                                              spacing: 4,
                                              runSpacing: 4,
                                              children: [
                                                for (final v in [
                                                  ...r'''~!@#$%^&*()_+-={}[]|\:;"'<>,.?/，。！？、（）【】《》'''
                                                      .split(''),
                                                  String.fromCharCode(96),
                                                  '->',
                                                  '=>',
                                                  '::',
                                                  '==',
                                                  '!=',
                                                  '&&',
                                                  '||',
                                                  '/*',
                                                  '*/',
                                                  '//'
                                                ])
                                                  if (matches(v))
                                                    TextButton(
                                                        style: TextButton.styleFrom(
                                                            minimumSize:
                                                                const Size(
                                                                    40, 36),
                                                            padding:
                                                                const EdgeInsets
                                                                    .all(6)),
                                                        onPressed: () =>
                                                            pick('text:' + v),
                                                        child: Text(v))
                                              ])
                                        ],
                                        if (category == 0)
                                          Wrap(children: [
                                            for (final k in [
                                              'Ctrl+C',
                                              'Ctrl+V',
                                              'Ctrl+Z',
                                              'Ctrl+S',
                                              'Ctrl+A',
                                              'Ctrl+/',
                                              'Ctrl+Shift+P',
                                              'Alt+Tab',
                                              'Alt+F4',
                                              'Win+E',
                                              'Win+D'
                                            ])
                                              if (matches(k))
                                                TextButton(
                                                    onPressed: () => pick(k),
                                                    child: Text(k))
                                          ]),
                                        if (keyboard &&
                                            (category == 0 || category == 3))
                                          Wrap(spacing: 6, children: [
                                            for (final k in [
                                              'Ctrl',
                                              'Alt',
                                              'Shift',
                                              'Win',
                                              '空白',
                                              '分隔线',
                                              '切换布局',
                                              '收起',
                                              '输入法',
                                              '固定',
                                              '设置',
                                            ])
                                              if (matches(k))
                                                ActionChip(
                                                    label: Text(k),
                                                    onPressed: () => pick(k))
                                          ]),
                                        if (category == 0 || category == 1)
                                          Wrap(spacing: 6, children: [
                                            for (final e in _labels.entries)
                                              if ((!keyboard ||
                                                      e.key != 'dragLock') &&
                                                  (!sessionActions
                                                          .containsKey(e.key) ||
                                                      category == 0 &&
                                                          [
                                                            'chat',
                                                            'resetCanvas'
                                                          ].contains(e.key)) &&
                                                  (matches(e.value) ||
                                                      matches(e.key)))
                                                ActionChip(
                                                    label: Text(e.value),
                                                    onPressed: () =>
                                                        pick(e.key))
                                          ]),
                                        if (category == 3 ||
                                            category == 0 && query.isNotEmpty)
                                          for (final group in [
                                            '画面',
                                            '显示器',
                                            '会话',
                                            '工具栏'
                                          ])
                                            Builder(builder: (ctx) {
                                              final actions = sessionActions
                                                  .entries
                                                  .where((e) =>
                                                      e.value.group == group &&
                                                      (category == 3 ||
                                                          ![
                                                            'chat',
                                                            'resetCanvas'
                                                          ].contains(e.key)) &&
                                                      (matches(e.value.label) ||
                                                          matches(group) ||
                                                          matches(e.value.id)));
                                              if (actions.isEmpty)
                                                return const SizedBox.shrink();
                                              return Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(
                                                                top: 12,
                                                                bottom: 4),
                                                        child: Text(group,
                                                            style: Theme.of(ctx)
                                                                .textTheme
                                                                .labelSmall)),
                                                    Wrap(spacing: 6, children: [
                                                      for (final e in actions)
                                                        ActionChip(
                                                            avatar: Icon(
                                                                e.value.icon,
                                                                size: 16),
                                                            label: Text(
                                                                e.value.label),
                                                            onPressed: () =>
                                                                pick(e.key))
                                                    ])
                                                  ]);
                                            }),
                                        if (category == 0 || category == 2) ...[
                                          const ListTile(
                                              title: Text('组合键'),
                                              subtitle: Text('可先选择修饰键，再点按目标键')),
                                          Wrap(spacing: 6, children: [
                                            for (final key in [
                                              'Ctrl',
                                              'Alt',
                                              'Shift',
                                              'Win'
                                            ])
                                              FilterChip(
                                                  label: Text(key),
                                                  selected:
                                                      modifiers.contains(key),
                                                  onSelected: (v) =>
                                                      refresh(() {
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
                                              if (matches(key) ||
                                                  matches([...modifiers, key]
                                                      .join('+')))
                                                ActionChip(
                                                    label: Text(key),
                                                    onPressed: () => pick([
                                                          ...modifiers,
                                                          key
                                                        ].join('+')))
                                          ])
                                        ]
                                      ]))),
                              if (onAdd != null && inset == 0) ...[
                                const Divider(height: 1, thickness: 0),
                                Row(children: [
                                  FilterChip(
                                      side: BorderSide.none,
                                      label: const Text('连续添加',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w400)),
                                      selected: continuous,
                                      onSelected: (v) =>
                                          refresh(() => continuous = v)),
                                  const Spacer(),
                                  if (added > 0)
                                    Text('已添加 $added 个',
                                        style: const TextStyle(fontSize: 12))
                                ])
                              ]
                            ])))));
          }));
}

Future<void> showSessionControls(BuildContext context, FFI? ffi,
    {bool keyboard = false}) async {
  final pad = ControlPadSettings.instance;
  if (keyboard) {
    await showKeyboardEditor(context, pad);
    return;
  }
  await rdSheet<void>(
      kind: RdSheetKind.settings,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SizedBox(
          height: MediaQuery.sizeOf(context).height * .80,
          child: ListenableBuilder(
              listenable: pad,
              builder: (context, _) {
                final wide =
                    MediaQuery.orientationOf(context) == Orientation.landscape;
                Future<void> edit() async {
                  final command = await _chooseAction(context, keyboard: false);
                  if (command != null && context.mounted)
                    await _editAppearance(context, pad, null, initial: command);
                }

                final actions = {
                  for (final id in pad.slots) id: pad.commandAt(id)
                };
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
                    shrinkWrap: true,
                    padding: EdgeInsets.only(
                        bottom: MediaQuery.paddingOf(context).bottom + 10),
                    children: [
                      ListTile(
                          title: Text(keyboard ? '扩展键盘' : '控制键',
                              style: RdStyle.panelTitle),
                          trailing: IconButton(
                              icon: const Icon(Icons.done),
                              onPressed: () => Navigator.pop(context))),
                      ...[
                        if (ffi != null)
                          RdSwitchTile(
                              title: const Text('此设备独立操作偏好'),
                              subtitle:
                                  const Text('单独保存布局、工具栏和手势的改动，关闭后恢复全局设置'),
                              value: OperationPreferences.instance.independent,
                              onChanged: (enabled) async {
                                if (!enabled) {
                                  final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                              title: const Text('清除此设备的独立设置？'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(ctx),
                                                    child: const Text('取消')),
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, true),
                                                    child: const Text('恢复全局'))
                                              ]));
                                  if (ok != true || !context.mounted) return;
                                }
                                await OperationPreferences.instance
                                    .toggle(enabled);
                              }),
                        if (ffi != null)
                          RdSwitchTile(
                              title: const Text('触控模式'),
                              value: ffi.ffiModel.touchMode,
                              onChanged: (_) {
                                ffi.ffiModel.toggleTouchMode();
                                Navigator.pop(context);
                              }),
                        RdSwitchTile(
                            title: const Text('显示控制键'),
                            value: pad.enabled,
                            onChanged: pad.setEnabled),
                        const ListTile(
                            title: Text('按钮边框'),
                            trailing: RdFrameChoice('pad')),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: RdSlider(
                            stacked: true,
                            title: '控制键大小',
                            unit: 'dp',
                            min: ControlPadSettings.minButtonSize.toDouble(),
                            max: ControlPadSettings.maxButtonSize.toDouble(),
                            value: pad.buttonSize.toDouble(),
                            onChanged: (v) => pad.setButtonSize(v.round()),
                          ),
                        ),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: RdSlider(
                                stacked: true,
                                title: '默认不透明度',
                                unit: '%',
                                min: 10,
                                max: 100,
                                value: pad.defaultOpacity.toDouble(),
                                onChanged: (v) =>
                                    pad.setDefaultOpacity(v.round()))),
                        RdSwitchTile(
                            title: const Text('默认允许移动'),
                            value: pad.defaultMovable,
                            onChanged: pad.setDefaultMovable),
                        RdSwitchTile(
                            secondary:
                                Icon(pad.locked ? Icons.lock : Icons.lock_open),
                            title: const Text('编辑布局'),
                            subtitle: const Text('编辑时可拖动未固定的控制键'),
                            value: !pad.locked,
                            onChanged: (v) => pad.setLocked(!v)),
                        RdSwitchTile(
                            title: const Text('对齐辅助线与吸附'),
                            value: pad.align,
                            onChanged: pad.setAlign),
                        ListTile(
                            leading: const Icon(Icons.restart_alt),
                            title: Text(wide ? '重置横屏位置' : '重置竖屏位置'),
                            onTap: () => pad.resetPositions(wide)),
                        ListTile(
                            leading: const Icon(Icons.keyboard),
                            title: const Text('扩展键盘与输入方式'),
                            onTap: () => showSessionControls(context, ffi,
                                keyboard: true)),
                        if (ffi != null)
                          ListTile(
                              leading: const Icon(Icons.pan_tool_outlined),
                              title: Text(pad.panMode ? '结束移动画面' : '移动画面'),
                              subtitle: const Text('单指平移，双指缩放'),
                              onTap: () {
                                pad.togglePan();
                                Navigator.pop(context);
                              }),
                        ListTile(
                            title: const Text('指针经过控制键'),
                            trailing: RdSelect(
                                value: pad.overlayBehavior,
                                options: const {
                                  'normal': '正常显示',
                                  'fade': '自动淡化',
                                  'avoid': '自动避让'
                                },
                                onChanged: pad.setOverlayBehavior)),
                        if (ffi != null) ...[
                          RdSwitchTile(
                              title: const Text('紧凑布局'),
                              value: pad.compact,
                              onChanged: pad.setCompact),
                          ListTile(
                              title: const Text('自由平移'),
                              trailing: RdSelect(
                                  value: pad.freePan,
                                  options: const {
                                    'off': '关闭',
                                    'keyboard': '键盘展开时',
                                    'always': '始终开启'
                                  },
                                  onChanged: pad.setFreePan)),
                          RdSwitchTile(
                              title: const Text('展开键盘时避让鼠标'),
                              value: pad.focusInput,
                              onChanged: pad.setFocusInput),
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: RdSlider(
                                  stacked: true,
                                  title: '键盘避让余量',
                                  unit: 'dp',
                                  min: 0,
                                  max: 80,
                                  value: pad.keyboardMargin.toDouble(),
                                  onChanged: (v) =>
                                      pad.setKeyboardMargin(v.round()))),
                        ],
                      ],
                      const Divider(),
                      ListTile(
                          leading: const Icon(Icons.add),
                          title: Text(keyboard ? '添加按键' : '添加控制键'),
                          onTap: () => edit()),
                      for (final e in actions.entries)
                        if (!(e.key == 4 &&
                            actions[3] == 'scrollUp' &&
                            actions[4] == 'scrollDown'))
                          Builder(
                              builder: (row) => ListTile(
                                  leading: Icon(
                                      padIcons[pad.styleFor(e.key)['icon']] ??
                                          Icons.gamepad_outlined),
                                  title: Text(e.key == 3 &&
                                          e.value == 'scrollUp' &&
                                          actions[4] == 'scrollDown'
                                      ? '滚轮'
                                      : pad.styleFor(e.key)['label'] ??
                                          _labels[e.value] ??
                                          e.value),
                                  subtitle: pad.styleFor(e.key)['label'] != null
                                      ? Text(_labels[e.value] ?? e.value)
                                      : null,
                                  onTap: () =>
                                      _editAppearance(context, pad, e.key),
                                  trailing: e.key < 6
                                      ? RdSwitch(value: visibility[e.key], onChanged: toggles[e.key])
                                      : const Icon(Icons.chevron_right, size: 18))),
                    ]);
              })));
}

Future<void> _editAppearance(
    BuildContext context, ControlPadSettings pad, int? slot,
    {String? initial}) async {
  final id = slot ?? (pad.slots.reduce((a, b) => a > b ? a : b) + 1);
  final style = Map<String, dynamic>.of(pad.styleFor(id));
  var command = initial ?? pad.commandAt(id);
  var down = pad.commandAt(4);
  final wheel = id == 3 && command == 'scrollUp' && down == 'scrollDown';
  bool remove = false;
  String? icon = style['icon'];
  String label = style['label'] ?? '';
  int? size = style['size'];
  var mode = icon != null
      ? 1
      : label.isEmpty
          ? 0
          : 2;
  var filter = '';
  final recent = (pad.appearance['recent'] as List? ?? [])
      .whereType<String>()
      .where(padIcons.containsKey);
  final result = await rdSheet<bool>(
      kind: RdSheetKind.editor,
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
            final diameter = (size ?? pad.buttonSize).toDouble();
            return ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(
                    16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom + 18),
                children: [
                  Row(children: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('取消')),
                    const Expanded(
                        child: Center(
                            child: Text('编辑控制键', style: RdStyle.panelTitle))),
                    TextButton(
                        onPressed: mode == 1 && icon == null ||
                                mode == 2 && label.trim().isEmpty
                            ? null
                            : () => Navigator.pop(ctx, true),
                        child: const Text('保存'))
                  ]),
                  Center(
                      child: Opacity(
                          opacity: ((style['opacity'] as int?) ??
                                  pad.defaultOpacity) /
                              100,
                          child: CircleAvatar(
                              radius: diameter / 2,
                              child: mode == 1
                                  ? Icon(padIcons[icon] ?? Icons.add,
                                      size: diameter * .53)
                                  : Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: FittedBox(
                                          child: Text(mode == 2
                                              ? label
                                              : (_labels[command] ??
                                                  command))))))),
                  for (final secondary in [false, if (wheel) true])
                    ListTile(
                        title: Text(secondary
                            ? '下滑动作'
                            : wheel
                                ? '上滑动作'
                                : '绑定动作'),
                        trailing: Text(_labels[secondary ? down : command] ??
                            (secondary ? down : command)),
                        onTap: () async {
                          final selected =
                              await _chooseAction(ctx, keyboard: false);
                          if (selected != null && ctx.mounted)
                            refresh(() {
                              if (secondary) {
                                down = selected;
                              } else {
                                command = selected;
                              }
                            });
                        }),
                  if (!wheel ||
                      command != 'scrollUp' ||
                      down != 'scrollDown') ...[
                    RdSegments(
                        options: const ['自动', '图标', '文字'],
                        index: mode,
                        select: (i) => refresh(() => mode = i)),
                    if (mode == 2)
                      RdFormField(
                          label: '按钮文字',
                          child: RdInput(
                              initialValue: label,
                              maxLength: 12,
                              onChanged: (v) => refresh(() => label = v))),
                    if (mode == 1) ...[
                      TextField(
                          decoration: const InputDecoration(
                              hintText: '搜索图标', prefixIcon: Icon(Icons.search)),
                          onChanged: (v) => refresh(() => filter = v.trim())),
                      Wrap(children: [
                        for (final name in {...recent, ...padIcons.keys})
                          if (name.contains(filter))
                            IconButton(
                                tooltip: name,
                                isSelected: icon == name,
                                style: IconButton.styleFrom(
                                    backgroundColor: icon == name
                                        ? Theme.of(ctx)
                                            .colorScheme
                                            .primary
                                            .withOpacity(.16)
                                        : null),
                                icon: Icon(padIcons[name]),
                                onPressed: () => refresh(() => icon = name))
                      ])
                    ]
                  ],
                  const Divider(height: 24),
                  for (final isSize in [true, false])
                    Row(children: [
                      Expanded(
                          child: RdSlider(
                              stacked: true,
                              title: (isSize ? '大小' : '不透明度') +
                                  ((isSize ? size : style['opacity']) == null
                                      ? ' · 跟随默认'
                                      : ''),
                              unit: isSize ? 'dp' : '%',
                              min: isSize ? 32 : 10,
                              max: isSize ? 64 : 100,
                              value: isSize
                                  ? diameter
                                  : ((style['opacity'] as int?) ??
                                          pad.defaultOpacity)
                                      .toDouble(),
                              onChanged: (v) => refresh(() {
                                    if (isSize) {
                                      size = v.round();
                                    } else {
                                      style['opacity'] = v.round();
                                    }
                                  }))),
                      IconButton(
                          tooltip: '恢复继承',
                          icon: const Icon(Icons.restore, size: 18),
                          onPressed: (isSize ? size : style['opacity']) == null
                              ? null
                              : () => refresh(() {
                                    if (isSize) {
                                      size = null;
                                    } else {
                                      style.remove('opacity');
                                    }
                                  }))
                    ]),
                  for (final e in const {
                    'border': '显示边框',
                    'fade': '指针经过时淡化',
                    'movable': '允许移动'
                  }.entries)
                    ListTile(
                        title: Text(e.value),
                        trailing: RdSelect(
                            value: style[e.key]?.toString() ?? 'auto',
                            options: const {
                              'auto': '跟随默认',
                              'true': '开启',
                              'false': '关闭'
                            },
                            onChanged: (v) => refresh(() {
                                  if (v == 'auto') {
                                    style.remove(e.key);
                                  } else {
                                    style[e.key] = v == 'true';
                                  }
                                }))),
                  if (slot != null && id >= 6)
                    TextButton(
                        onPressed: () {
                          remove = true;
                          Navigator.pop(ctx, true);
                        },
                        child: Text('删除控制键',
                            style: TextStyle(
                                color: Theme.of(ctx).colorScheme.error))),
                  TextButton(
                      onPressed: () => refresh(() {
                            style.remove('border');
                            style.remove('opacity');
                            mode = 0;
                            size = null;
                            icon = null;
                            label = '';
                          }),
                      child: const Text('恢复默认外观'))
                ]);
          }));
  if (result != true) return;
  if (remove) {
    await pad.editButton(id, null);
    return;
  }
  if (id < 6) {
    if (command != pad.commandAt(id)) await pad.setCommand(id, command);
  } else {
    await pad.editButton(id, command);
  }
  if (wheel && down != pad.commandAt(4)) await pad.setCommand(4, down);
  await pad.updateStyle(id.toString(), {
    for (final key in ['border', 'fade', 'movable', 'opacity'])
      if (style.containsKey(key)) key: style[key],
    if (mode == 1) 'icon': icon,
    if (mode == 2) 'label': label.trim(),
    if (size != null) 'size': size
  });
  if (mode == 1)
    await pad.updateStyle('recent', {icon, ...recent}.take(6).toList());
}

import 'package:flutter_hbb/mobile/ui/strings.dart';
import '../../common/widgets/screen_gestures.dart';
import '../../models/gesture_model.dart';
import '../ui/lua_language.dart';
import '../ui/code_editor.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import '../../models/control_share.dart';
import '../../models/control_program.dart';
import 'control_surface.dart';
import '../../models/control_geometry.dart';
import 'fan_angle_editor.dart';
import 'floating_control_pad.dart'
    show
        ControlHold,
        FloatingControlPad,
        FloatingControlPadState,
        layoutIcons,
        ControlLanding,
        ControlOutlinePainter,
        stableControlDrop;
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
part 'screen_bindings.dart';
part 'control_program_editor.dart';
part 'control_share_sheet.dart';
part 'keyboard_rows.dart';
part 'control_layout_editor.dart';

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
    {required bool keyboard,
    bool grouped = false,
    bool allowTargets = true,
    ControlLayout? layout,
    bool allowMove = false,
    bool programOnly = false,
    ValueChanged<String>? onAdd}) {
  final source = layout ?? ControlPadSettings.instance.layout;
  final children = source.childParents;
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
      heightId: 'control-action',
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
                        height: double.infinity,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Column(children: [
                              if (inset == 0)
                                Row(children: [
                                  Expanded(
                                      child: Text(keyboard ? '添加按键' : '选择动作',
                                          style: RdStyle.panelTitle)),
                                  TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: Text(rdText('完成')))
                                ]),
                              RdSearchField(
                                  hint: '搜索动作或按键',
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
                                              child: Text(rdText('添加文本键'))),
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
                                            if (allowMove && matches('移动当前组件'))
                                              TextButton.icon(
                                                  onPressed: () =>
                                                      pick(moveControl),
                                                  icon: const Icon(
                                                      Icons.open_with),
                                                  label: Text(rdText('移动当前组件'))),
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
                                        if (!keyboard &&
                                            (category == 0 || category == 3))
                                          Wrap(spacing: 6, children: [
                                            if (programOnly)
                                              for (final action
                                                  in stateActions.entries)
                                                if (matches(action.value))
                                                  ActionChip(
                                                      label: Text(action.value),
                                                      onPressed: () =>
                                                          pick(action.key)),
                                            if (!programOnly)
                                              for (final e
                                                  in layoutCommands.entries)
                                                if ((!grouped ||
                                                        !standaloneControl(
                                                            e.key)) &&
                                                    matches(e.value))
                                                  ActionChip(
                                                      label: Text(e.value),
                                                      onPressed: () =>
                                                          pick(e.key)),
                                            if (allowTargets)
                                              for (final panel in source.panels)
                                                if (!children
                                                    .containsKey(panel.id))
                                                  for (final op in const {
                                                    'toggle': '切换',
                                                    'show': '展开',
                                                    'hide': '收起'
                                                  }.entries)
                                                    if (matches(
                                                        op.value + panel.name))
                                                      ActionChip(
                                                          label: Text(op.value +
                                                              panel.name),
                                                          onPressed: () => pick(
                                                              '${op.key}:${panel.id}'))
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
                                              return RdSection(
                                                  group,
                                                  [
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
                                                  ],
                                                  inset: 8);
                                            }),
                                        if (category == 0 || category == 2)
                                          RdSection(
                                              '',
                                              [
                                                ListTile(
                                                    title: Text(rdText('组合键')),
                                                    subtitle:
                                                        Text(rdText('可先选择修饰键，再点按目标键'))),
                                                Wrap(spacing: 6, children: [
                                                  for (final key in [
                                                    'Ctrl',
                                                    'Alt',
                                                    'Shift',
                                                    'Win'
                                                  ])
                                                    RdMultiSelect(
                                                        label: Text(key),
                                                        selected: modifiers
                                                            .contains(key),
                                                        onSelected: (v) =>
                                                            refresh(() {
                                                              if (v) {
                                                                modifiers
                                                                    .add(key);
                                                              } else {
                                                                modifiers
                                                                    .remove(
                                                                        key);
                                                              }
                                                            }))
                                                ]),
                                                const SizedBox(height: 8),
                                                Wrap(spacing: 6, children: [
                                                  for (final key in keys)
                                                    if (matches(key) ||
                                                        matches([
                                                          ...modifiers,
                                                          key
                                                        ].join('+')))
                                                      ActionChip(
                                                          label: Text(key),
                                                          onPressed: () => pick(
                                                                  [
                                                                ...modifiers,
                                                                key
                                                              ].join('+')))
                                                ])
                                              ],
                                              inset: 8)
                                      ]))),
                              if (onAdd != null && inset == 0) ...[
                                const SizedBox(height: 4),
                                Row(children: [
                                  RdMultiSelect(
                                      label: Text(rdText('连续添加'),
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w400)),
                                      selected: continuous,
                                      onSelected: (v) =>
                                          refresh(() => continuous = v)),
                                  const Spacer(),
                                  if (added > 0)
                                    Text(rdEnglish ? 'Added: $added' : '已添加 $added 个',
                                        style: RdStyle.hint(context))
                                ])
                              ]
                            ])))));
          }));
}

Future<void> showSessionControls(BuildContext context, FFI? ffi,
    {bool keyboard = false, int initialTab = 0}) async {
  final pad = ControlPadSettings.instance;
  if (keyboard) {
    await showKeyboardEditor(context, pad);
    return;
  }
  await _layoutEditor(context, pad, ffi, initialTab: initialTab);
}

Future<bool> _allowMovement(BuildContext context, String? conflict) async {
  if (conflict == null) return true;
  return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
                  title: Text(rdText('允许自由移动？')),
                  content: Text(rdEnglish
                      ? 'Moving this control may interfere with ${rdText(conflict)}. You can reposition it in the layout editor.'
                      : '自由移动可能干扰' + conflict + '。也可以在「调整位置」中移动组件。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialog, false),
                        child: Text(rdText('取消'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: Text(rdText('仍然开启')))
                  ])) ??
      false;
}

String _movementHelp(String action, Map<String, dynamic> style) {
  final conflict = movementConflict(action, style);
  if (conflict == null) return '可在远控画面中拖动调整位置。';
  return '避免与$conflict冲突，可在编辑布局中调整位置。';
}

Future<void> editControlKey(
    BuildContext context, ControlPadSettings pad, int? slot,
    {String? initial, int? panelId}) async {
  final next = pad.layout.copy();
  if (slot != null) {
    final child = next.childOf(next.key(slot));
    if (child != null) {
      await _editGroup(context, pad, null, child.id);
      return;
    }
  }
  final id = slot ?? next.nextId;
  final owner = panelId == null ? next.owner(id) : next.panel(panelId);
  final list = owner?.keys ?? next.keys;
  final key = slot == null ? ControlKey(id, initial!) : next.key(id);
  final style = Map<String, dynamic>.of(key.style);
  var command = key.command;
  bool getWheel() => isTrack(command);
  void initialStyle() {
    if (command == 'touchArea')
      style.addAll({'widthPct': 300, 'heightPct': 220, 'shape': 'round'});
    if (command == 'slider')
      style.addAll({
        'startAction': 'Up',
        'endAction': 'Down',
        'negativeAction': 'Up',
        'positiveAction': 'Down'
      });
  }

  if (slot == null) initialStyle();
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
  if (slot == null) list.add(key);
  final preview = ControlPadSettings()
    ..layout = next
    ..appearance = pad.appearance
    ..buttonSize = pad.buttonSize
    ..defaultOpacity = pad.defaultOpacity
    ..defaultMovement = pad.defaultMovement;
  final changes = ValueNotifier<int>(0);
  var textRevision = 0;
  String snapshot() => jsonEncode([command, style, size, icon, label, mode]);
  final result = await rdSheet<bool>(
      kind: RdSheetKind.editor,
      heightId: 'control-key',
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            void refresh(VoidCallback edit) {
              if (!ctx.mounted) return;
              update(edit);
              changes.value++;
            }

            final recovery = RdRecovery(
                '编辑控制组件',
                {
                  '组件设置': RdSettingValue(snapshot, (v) async {
                    final data = jsonDecode(v) as List;
                    update(() {
                      command = data[0];
                      style
                        ..clear()
                        ..addAll(data[1]);
                      size = data[2];
                      icon = data[3];
                      label = data[4];
                      mode = data[5];
                      filter = '';
                      textRevision++;
                    });
                  }, hasDefault: false)
                },
                sources: [changes],
                draft: true);
            key.command = command;
            key.style = {...style}
              ..remove('icon')
              ..remove('label')
              ..remove('size');
            if (size != null) key.style['size'] = size;
            if (!getWheel() && mode == 1 && icon != null)
              key.style['icon'] = icon;
            if (!getWheel() && mode == 2) key.style['label'] = label.trim();
            final diameter = preview.diameter(id);
            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            final valid = getWheel() ||
                mode == 0 ||
                (mode == 1 ? icon != null : label.trim().isNotEmpty);
            final header = Row(children: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: Text(rdText('取消'))),
              Expanded(
                  child: Center(
                      child: Text(rdText('编辑控制组件'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RdStyle.panelTitle))),
              recovery,
              FilledButton(
                  onPressed: valid ? () => Navigator.pop(ctx, true) : null,
                  child: Text(rdText('保存')))
            ]);
            Widget binding(String event, String title) {
              final value = style[event];
              return ListTile(
                  title: Text(title),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                            value == null
                                ? (getWheel() ? '默认滚动' : '未设置')
                                : value == moveControl
                                    ? '移动当前组件'
                                    : _controlLabel(next, value),
                            overflow: TextOverflow.ellipsis)),
                    if (value != null)
                      IconButton(
                          tooltip: '清除绑定',
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () => refresh(() => style.remove(event)))
                    else
                      const Icon(Icons.chevron_right, size: 18)
                  ]),
                  onTap: () async {
                    final picked = await _chooseAction(ctx,
                        keyboard: false,
                        grouped: true,
                        allowTargets: false,
                        allowMove: event == 'hold' && owner == null);
                    if (picked == moveControl &&
                        holdCompanions.any(style.containsKey)) {
                      if (!ctx.mounted) return;
                      final replace = await showDialog<bool>(
                          context: ctx,
                          builder: (dialog) => AlertDialog(
                                  title: Text(rdText('改为长按移动？')),
                                  content:
                                      Text(rdText('这会清除已绑定的长按拖动、另一指拖动和松开动作。')),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(dialog),
                                        child: Text(rdText('取消'))),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialog, true),
                                        child: Text(rdText('更改')))
                                  ]));
                      if (replace != true) return;
                    }
                    if (ctx.mounted && picked != null)
                      refresh(() {
                        if (picked == moveControl) {
                          for (final field in holdCompanions) {
                            style.remove(field);
                          }
                        }
                        style[event] = picked;
                        style.remove('movable');
                      });
                  });
            }

            Widget touchSlider(
                    {required bool stacked,
                    required String title,
                    required double min,
                    required double max,
                    required double value,
                    required String unit,
                    required ValueChanged<double> onChanged}) =>
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: RdSlider(
                        stacked: stacked,
                        title: title,
                        min: min,
                        max: max,
                        value: value,
                        unit: unit,
                        onChanged: onChanged));
            final fields = SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RdSection('动作与手势', [
                        ListTile(
                            leading: Icon(layoutIcons[command] ??
                                Icons.touch_app_outlined),
                            title: Text(rdText('绑定动作')),
                            subtitle: Text(_controlLabel(next, command),
                                overflow: TextOverflow.ellipsis),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              final selected = await _chooseAction(ctx,
                                  keyboard: false,
                                  grouped: owner != null,
                                  layout: next);
                              if (selected != null && ctx.mounted)
                                refresh(() {
                                  if (selected != command &&
                                      movementConflict(selected, style) != null)
                                    style.remove('movable');
                                  if (standaloneControl(selected)) {
                                    style.remove('program');
                                    if (movesOnHold(style))
                                      style.remove('hold');
                                  }
                                  if (command != selected) {
                                    if (isTrack(command)) {
                                      for (final field in [
                                        'startAction',
                                        'endAction',
                                        'negativeAction',
                                        'positiveAction'
                                      ]) {
                                        style.remove(field);
                                      }
                                    }
                                    command = selected;
                                    initialStyle();
                                  }
                                });
                            }),
                        if (!standaloneControl(command) &&
                            owner?.axis != 'stack')
                          ListTile(
                              title: Text(rdText('自定义行为')),
                              subtitle: Text(style['program'] == null
                                  ? '动作序列、条件和脚本'
                                  : '已接管普通手势 · 点击试用或修改'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final result = await _editProgram(ctx,
                                    style['program'], command, preview, id);
                                if (result != null && ctx.mounted)
                                  refresh(() {
                                    if (result.isEmpty) {
                                      style.remove('program');
                                    } else {
                                      style['program'] = result;
                                      style.remove('movable');
                                    }
                                  });
                              }),
                        if (!standaloneControl(command) &&
                            owner?.axis != 'stack' &&
                            style['program'] == null)
                          RdExpandable('gestures',
                              tilePadding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              title: Text(rdText('更多手势')),
                              subtitle: movesOnHold(style)
                                  ? Text(rdText('长按移动当前组件'))
                                  : null,
                              children: [
                                for (final item in const {
                                  'doubleTap': '双击',
                                  'hold': '长按',
                                  'drag': '长按后拖动',
                                  'secondDrag': '长按后另一指拖动',
                                  'release': '长按松开'
                                }.entries)
                                  if (!movesOnHold(style) ||
                                      !holdCompanions.contains(item.key))
                                    binding(item.key, item.value),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 6),
                                    child: Text(
                                        movesOnHold(style)
                                            ? '长按后拖动组件，松手保存位置。轻点仍执行绑定动作。'
                                            : '长按绑定鼠标键时会保持按下，松手自动释放。拖动绑定鼠标键时会按住该键并移动指针。',
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: Theme.of(ctx)
                                                    .colorScheme
                                                    .onSurfaceVariant)))
                              ]),
                        if (command == 'touchArea') ...[
                          ListTile(
                              title: Text(rdText('操作方式')),
                              trailing: RdSelect(
                                  value: style['touchMode'] ?? 'touchpad',
                                  options: const {
                                    'touchpad': '触控板',
                                    'joystick': '摇杆'
                                  },
                                  onChanged: (v) =>
                                      refresh(() => style['touchMode'] = v))),
                          RdSwitchTile(
                              title: Text(rdText('轻触左键')),
                              value: style['touchTap'] != false,
                              onChanged: (v) =>
                                  refresh(() => style['touchTap'] = v)),
                          if (style['touchMode'] == 'joystick') ...[
                            touchSlider(
                                stacked: true,
                                title: '摇杆速度',
                                min: 25,
                                max: 300,
                                value:
                                    (style['joystickSpeed'] ?? 100).toDouble(),
                                unit: '%',
                                onChanged: (v) => refresh(
                                    () => style['joystickSpeed'] = v.round())),
                            touchSlider(
                                stacked: true,
                                title: '中心死区',
                                min: 0,
                                max: 60,
                                value: (style['joystickDeadZone'] ?? 14)
                                    .toDouble(),
                                unit: '%',
                                onChanged: (v) => refresh(() =>
                                    style['joystickDeadZone'] = v.round())),
                          ] else ...[
                            touchSlider(
                                stacked: true,
                                title: '指针速度',
                                min: 25,
                                max: 300,
                                value: (style['touchSpeed'] ?? 100).toDouble(),
                                unit: '%',
                                onChanged: (v) => refresh(
                                    () => style['touchSpeed'] = v.round()))
                          ]
                        ],
                        if (getWheel())
                          for (final item in {
                            if (style['ends'] != false) ...{
                              'startAction':
                                  style['horizontal'] == true ? '左端按键' : '上端按键',
                              'endAction':
                                  style['horizontal'] == true ? '右端按键' : '下端按键'
                            },
                            'negativeAction':
                                style['horizontal'] == true ? '向左滑动' : '向上滑动',
                            'positiveAction':
                                style['horizontal'] == true ? '向右滑动' : '向下滑动'
                          }.entries)
                            binding(item.key, item.value),
                      ]),
                      RdSection(
                          '外观',
                          [
                            if (!getWheel()) ...[
                              ListTile(
                                  title: Text(rdText('显示方式')),
                                  trailing: RdSelect(
                                      value: mode.toString(),
                                      options: const {
                                        '0': '自动',
                                        '1': '图标',
                                        '2': '文字'
                                      },
                                      onChanged: (v) => refresh(() {
                                            mode = int.parse(v);
                                            filter = '';
                                          }))),
                              if (mode == 2)
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: RdFormField(
                                        label: '按钮文字',
                                        child: RdInput(
                                            key: ValueKey(textRevision),
                                            initialValue: label,
                                            maxLength: 12,
                                            onChanged: (v) =>
                                                refresh(() => label = v)))),
                              if (mode == 1) ...[
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    child: RdSearchField(
                                        key: ValueKey(textRevision),
                                        hint: '搜索图标',
                                        onChanged: (v) =>
                                            update(() => filter = v.trim()))),
                                SizedBox(
                                    height: 144,
                                    child: SingleChildScrollView(
                                        child: Wrap(children: [
                                      for (final name in {
                                        ...recent,
                                        ...padIcons.keys
                                      })
                                        if (name.contains(filter))
                                          IconButton(
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                      width: 36, height: 36),
                                              visualDensity:
                                                  VisualDensity.standard,
                                              padding: EdgeInsets.zero,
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
                                              onPressed: () =>
                                                  refresh(() => icon = name))
                                    ])))
                              ]
                            ],
                            _ShapeFields(
                                style: style,
                                resize: owner == null && !getWheel(),
                                wheel: getWheel(),
                                write: (k, v) => refresh(() {
                                      if (v == null) {
                                        style.remove(k);
                                      } else {
                                        style[k] = v;
                                      }
                                    })),
                            for (final isSize in [true, false])
                              Padding(
                                  padding:
                                      const EdgeInsets.only(left: 16, right: 4),
                                  child: Row(children: [
                                    Expanded(
                                        child: RdSlider(
                                            stacked: true,
                                            title: (isSize ? '大小' : '不透明度') +
                                                ((isSize
                                                            ? size
                                                            : style[
                                                                'opacity']) ==
                                                        null
                                                    ? ' · 跟随默认'
                                                    : ''),
                                            unit: isSize ? 'dp' : '%',
                                            min: isSize ? 32 : 10,
                                            max: isSize ? 64 : 100,
                                            value: isSize
                                                ? diameter
                                                : ((style['opacity']
                                                            as int?) ??
                                                        (owner?.style['opacity']
                                                            as int?) ??
                                                        pad.defaultOpacity)
                                                    .toDouble(),
                                            onChanged: (v) => refresh(() {
                                                  if (isSize) {
                                                    size = v.round();
                                                  } else {
                                                    style['opacity'] =
                                                        v.round();
                                                  }
                                                }))),
                                    IconButton(
                                        tooltip: '恢复继承',
                                        icon:
                                            const Icon(Icons.restore, size: 18),
                                        onPressed: (isSize
                                                    ? size
                                                    : style['opacity']) ==
                                                null
                                            ? null
                                            : () => refresh(() {
                                                  if (isSize) {
                                                    size = null;
                                                  } else {
                                                    style.remove('opacity');
                                                  }
                                                }))
                                  ])),
                          ],
                          actions: TextButton(
                              onPressed: () => refresh(() {
                                    style.removeWhere((k, _) => const {
                                          'shape',
                                          'cornerRadius',
                                          'widthPct',
                                          'heightPct',
                                          'border',
                                          'color'
                                        }.contains(k));
                                    style.remove('opacity');
                                    mode = 0;
                                    size = null;
                                    icon = null;
                                    label = '';
                                    textRevision++;
                                  }),
                              child: Text(rdText('恢复默认')))),
                      RdSection('交互', [
                        for (final e in {
                          if (const {'Up', 'Left', 'Right', 'Down'}
                              .contains(command))
                            'repeat': '长按连发',
                          'border': '显示边框',
                          'fade': '指针经过时淡化',
                          if (!movesOnHold(style)) 'movable': '自由移动',
                          if (movesOnHold(style) ||
                              (style['movable'] ??
                                  (movementConflict(command, style) == null &&
                                      pad.defaultMovable)))
                            'snap': '自动靠边',
                          'replace': '展开后隐藏此键'
                        }.entries)
                          if (!(owner != null &&
                                  ['movable', 'snap', 'replace', 'fade']
                                      .contains(e.key)) &&
                              (e.key != 'replace' ||
                                  ControlLayout.target(command) != null))
                            Builder(builder: (row) {
                              const choices = {
                                'auto': '跟随默认',
                                'true': '开启',
                                'false': '关闭'
                              };
                              final conflict = e.key == 'movable'
                                  ? movementConflict(command, style)
                                  : null;
                              final current = style[e.key]?.toString() ??
                                  (conflict == null ? 'auto' : 'false');
                              final subtitle = e.key == 'movable'
                                  ? (current == 'true'
                                      ? '直接拖动组件可调整位置。'
                                      : current == 'auto'
                                          ? movementModes[pad.defaultMovement]
                                          : conflict == null
                                              ? '仅在编辑布局时移动。'
                                              : _movementHelp(command, style))
                                  : conflict != null && current == 'false'
                                      ? '跟随默认自由移动时会干扰$conflict'
                                      : null;
                              return ListTile(
                                  title: Text(e.value),
                                  subtitle: subtitle != null
                                      ? Text(subtitle,
                                          style: RdStyle.caption.copyWith(
                                              color: Theme.of(row)
                                                  .colorScheme
                                                  .onSurface
                                                  .withOpacity(.58)))
                                      : null,
                                  trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(choices[current]!,
                                            style: Theme.of(row)
                                                .textTheme
                                                .bodySmall),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.expand_more, size: 16)
                                      ]),
                                  onTap: () async {
                                    final value = await rdAnchoredChoice(
                                        row, choices,
                                        selected: current);
                                    if (value == null || !ctx.mounted) return;
                                    if (value == 'true' &&
                                        !await _allowMovement(ctx, conflict))
                                      return;
                                    if (!ctx.mounted) return;
                                    refresh(() {
                                      if (e.key == 'repeat' && value != 'false')
                                        style.remove('movable');
                                      if (value == 'auto') {
                                        style.remove(e.key);
                                      } else {
                                        style[e.key] = value == 'true';
                                      }
                                    });
                                  });
                            }),
                      ]),
                      _ComponentActions(
                          save: owner == null && valid
                              ? () => _saveComponent(ctx, pad, next, id)
                              : null,
                          copy: slot == null || !valid
                              ? null
                              : () {
                                  list.insert(
                                      list.indexOf(key) + 1,
                                      ControlKey(next.nextId, key.command,
                                          style: Map<String, dynamic>.from(
                                              jsonDecode(
                                                  jsonEncode(key.style)))));
                                  Navigator.pop(ctx, true);
                                },
                          remove: slot == null
                              ? null
                              : () async {
                                  if (!await rdConfirm(
                                          ctx, '删除组件？', '将从当前布局移除此组件。',
                                          confirm: '删除', danger: true) ||
                                      !ctx.mounted) return;
                                  remove = true;
                                  Navigator.pop(ctx, true);
                                })
                    ]));
            return Padding(
                padding: EdgeInsets.only(bottom: inset),
                child: SafeArea(
                    top: false,
                    child: LayoutBuilder(builder: (ctx, space) {
                      final bar = Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: header);
                      if (space.maxHeight < 110)
                        return SingleChildScrollView(
                            child: Column(children: [bar, fields]));
                      return Column(children: [
                        bar,
                        Expanded(
                            child: _ControlPreview(
                                fields: fields,
                                height: getWheel() ? 132 : 82,
                                child: _KeyTrial(
                                    key: ValueKey(
                                        (id, command, style['touchMode'])),
                                    settings: preview,
                                    slot: id)))
                      ]);
                    })));
          }));
  if (result != true) return;
  if (remove) list.removeWhere((k) => k.id == id);
  await pad.saveLayout(next);
  if (!remove && key.style.containsKey('icon'))
    await pad.updateStyle('recent', {icon, ...recent}.take(6).toList());
}

class _ComponentActions extends StatelessWidget {
  const _ComponentActions({this.save, this.copy, this.remove});
  final VoidCallback? save, copy, remove;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final actions = [
      if (save != null) (Icons.bookmark_add_outlined, '保存预设', save),
      if (copy != null) (Icons.copy_outlined, '复制组件', copy),
      if (remove != null) (Icons.delete_outline, '删除组件', remove),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: RdStyle.pageInset, vertical: 12),
        child: Row(children: [
          for (final action in actions) ...[
            if (action != actions.first) const SizedBox(width: 8),
            Expanded(
                child: TextButton(
                    style: TextButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: action.$1 == Icons.delete_outline
                            ? colors.error
                            : colors.onSurface,
                        shape: const RoundedRectangleBorder(
                            borderRadius: RdStyle.controlRadius),
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 3)),
                    onPressed: action.$3,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(action.$1, size: 20),
                      const SizedBox(height: 5),
                      Text(action.$2, style: const TextStyle(fontSize: 13))
                    ])))
          ]
        ]));
  }
}

class _KeyTrial extends StatefulWidget {
  const _KeyTrial({super.key, required this.settings, required this.slot});
  final ControlPadSettings settings;
  final int slot;
  @override
  State<_KeyTrial> createState() => _KeyTrialState();
}

class _KeyTrialState extends State<_KeyTrial> {
  String trace = '';
  @override
  Widget build(BuildContext context) =>
      Stack(alignment: Alignment.center, children: [
        Positioned.fill(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: FloatingControlPad.preview(
                    key: context
                        .findAncestorStateOfType<_ControlPreviewState>()
                        ?.player,
                    settings: widget.settings,
                    previewSlot: widget.slot,
                    trace: (value) {
                      if (mounted && value != trace)
                        setState(() => trace = value);
                    }))),
        if (trace.isNotEmpty)
          Positioned(
              left: 6,
              bottom: 2,
              right: 6,
              child: IgnorePointer(
                  child: Align(
                      alignment: Alignment.bottomLeft,
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surface
                                  .withOpacity(.85),
                              borderRadius: BorderRadius.circular(5)),
                          child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              child: Text(trace,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RdStyle.caption))))))
      ]);
}

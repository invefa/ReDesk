part of 'session_controls.dart';

const panelIcons = {
  '键盘': Icons.keyboard,
  '复制': Icons.copy,
  '粘贴': Icons.paste,
  '保存': Icons.save,
  '设置': Icons.tune,
  '固定': Icons.push_pin,
  '收起': Icons.expand_more,
  '切换布局': Icons.swap_horiz
};
const panelModifiers = ['Ctrl', 'Alt', 'Shift', 'Win'];
const docks = {
  'bottom': '输入法上方',
  'top': '顶部',
  'left': '左侧',
  'right': '右侧',
  'float': '悬浮'
};
Map<String, dynamic> panelKey(String key) => {
      'key': key,
      'label': key.startsWith('text:') ? key.substring(5) : _labels[key] ?? key,
      'width': key.length > 5 ? 1.6 : 1.0,
      'repeat':
          ['Backspace', 'Left', 'Right', 'Up', 'Down', 'Del'].contains(key),
      'icon': panelIcons.containsKey(key) ? key : ''
    };
Map<String, dynamic> panelPreset(String name, List<List<String>> rows) => {
      'name': name,
      'rows': [
        for (final row in rows) [for (final key in row) panelKey(key)]
      ],
      'dock': 'bottom',
      'size': 32.0,
      'gap': 4.0,
      'opacity': 0.94
    };
Map<String, dynamic> panelData(ControlPadSettings settings) {
  if (settings.layouts['profiles'] is List &&
      settings.layouts['profiles'].isNotEmpty)
    return jsonDecode(jsonEncode(settings.layouts));
  return {
    'profiles': [
      panelPreset('日常', [
        [
          ...panelModifiers,
          ...settings.keys,
          'Left',
          'Right',
          '切换布局',
          '设置',
          '收起'
        ]
      ]),
      panelPreset('编程', [
        ['Esc', 'Tab', ...panelModifiers, 'Ctrl+S', 'Ctrl+Z', 'Ctrl+/'],
        ['{', '}', '[', ']', ';', 'Left', 'Up', 'Down', 'Right']
      ]),
      panelPreset('文档', [
        ['Ctrl+A', 'Ctrl+C', 'Ctrl+X', 'Ctrl+V', 'Ctrl+Z', 'Ctrl+Y', 'Ctrl+S'],
        ['Home', 'End', 'PgUp', 'PgDn', 'Left', 'Up', 'Down', 'Right']
      ]),
      panelPreset('精简', [
        ['Esc', 'Tab', 'Ctrl', 'Alt', 'Shift', 'Left', 'Right', 'Enter']
      ]),
      panelPreset('功能键', [
        [for (var n = 1; n <= 6; n++) 'F$n'],
        [for (var n = 7; n <= 12; n++) 'F$n']
      ])
    ],
    'portrait': 0,
    'landscape': 0,
    'shared': true
  };
}

String panelSlot(Map data, bool wide) =>
    wide && data['shared'] == false ? 'landscape' : 'portrait';
Future<void> showKeyboardEditor(
    BuildContext context, ControlPadSettings pad) async {
  var data = panelData(pad);
  final undo = <String>[];
  final redo = <String>[];
  var mode = pad.keyboardMode;
  var wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  await rdSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(builder: (context, redraw) {
            final List profiles = data['profiles'];
            String snapshot() => jsonEncode([data, mode, wide]);
            void refresh(VoidCallback change) {
              final previous = snapshot();
              redraw(change);
              if (previous != snapshot()) {
                undo.add(previous);
                if (undo.length > 50) undo.removeAt(0);
                redo.clear();
              }
            }

            void restore(List<String> from, List<String> to) {
              to.add(snapshot());
              final state = jsonDecode(from.removeLast());
              redraw(() {
                data = state[0];
                mode = state[1];
                wide = state[2];
              });
            }

            final slot = panelSlot(data, wide);
            final int index = data[slot];
            final Map profile = profiles[index];
            final List rows = profile['rows'];
            Future<void> edit(List row, int? at) async {
              final Map key;
              if (at == null) {
                final command = await _chooseAction(context,
                    keyboard: true,
                    onAdd: (v) => refresh(() => row.add(panelKey(v))));
                if (command == null || !context.mounted) return;
                key = panelKey(command);
              } else {
                key = Map.of(row[at]);
              }
              final result = await showDialog<String>(
                  context: context,
                  builder: (dialog) => StatefulBuilder(
                      builder: (dialog, update) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              insetPadding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 16),
                              scrollable: true,
                              title: Text(key['key']),
                              content: SingleChildScrollView(
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                    RdFormField(
                                        label: '显示名称',
                                        child: RdInput(
                                            key: ValueKey(key['key']),
                                            initialValue: key['label'],
                                            onChanged: (v) =>
                                                key['label'] = v)),
                                    TextButton(
                                        onPressed: () async {
                                          final v = await _chooseAction(dialog,
                                              keyboard: true);
                                          if (v != null && dialog.mounted)
                                            update(
                                                () => key.addAll(panelKey(v)));
                                        },
                                        child: const Text('更换动作')),
                                    ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: const Text('显示方式'),
                                        trailing: RdSelect(
                                            value: key['icon'],
                                            icons: panelIcons,
                                            options: {
                                              '': '显示文字',
                                              for (final name
                                                  in panelIcons.keys)
                                                name: name
                                            },
                                            onChanged: (v) =>
                                                update(() => key['icon'] = v))),
                                    RdSlider(
                                        stacked: true,
                                        title: '按键宽度',
                                        unit: '倍',
                                        digits: 1,
                                        min: .5,
                                        max: 3,
                                        value: key['width'],
                                        onChanged: (v) =>
                                            update(() => key['width'] = v)),
                                    RdSwitchTile(
                                        title: const Text('长按连续触发'),
                                        value: key['repeat'],
                                        onChanged: (v) =>
                                            update(() => key['repeat'] = v))
                                  ])),
                              actions: [
                                if (at != null)
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialog, 'delete'),
                                      child: const Text('删除')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, 'copy'),
                                    child: const Text('追加')),
                                FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, 'save'),
                                    child: const Text('确定'))
                              ])));
              if (result == null || !context.mounted) return;
              refresh(() {
                if (result == 'delete') {
                  row.removeAt(at!);
                } else if (at == null || result == 'copy') {
                  row.add(key);
                } else {
                  row[at] = key;
                }
              });
            }

            Widget drop(List row, int at, Widget child) => DragTarget<Map>(
                onAcceptWithDetails: (d) => refresh(() {
                      final moving = d.data;
                      for (final List source in rows) {
                        source.remove(moving);
                      }
                      row.insert(at.clamp(0, row.length), moving);
                    }),
                builder: (_, items, __) => ColoredBox(
                    color: items.isEmpty
                        ? Colors.transparent
                        : Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(.14),
                    child: child));
            return Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom),
                child: SafeArea(
                    top: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child:
                                const Text('取消', style: RdStyle.panelAction)),
                        const Expanded(
                            child: Center(
                                child:
                                    Text('电脑键盘布局', style: RdStyle.panelTitle))),
                        TextButton(
                            onPressed: () async {
                              await pad.saveLayouts(data);
                              await pad.setKeyboardMode(mode);
                              if (context.mounted) Navigator.pop(context);
                            },
                            child: const Text('保存', style: RdStyle.panelAction))
                      ]),
                      Flexible(
                          child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.only(bottom: 10),
                              children: [
                            ListTile(
                                title: const Text('输入方式'),
                                trailing: RdSelect(
                                    value: mode,
                                    options: const {
                                      'both': '组合输入',
                                      'ime': '仅输入法',
                                      'panel': '仅电脑按键'
                                    },
                                    onChanged: (v) => refresh(() => mode = v))),
                            RdSwitchTile(
                                title: const Text('横竖屏共用布局'),
                                value: data['shared'],
                                onChanged: (v) =>
                                    refresh(() => data['shared'] = v)),
                            if (!data['shared'])
                              RdSegments(
                                  options: const ['竖屏', '横屏'],
                                  index: wide ? 1 : 0,
                                  select: (i) => refresh(() => wide = i == 1)),
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Row(children: [
                                  const Expanded(child: Text('布局预设')),
                                  IconButton(
                                      tooltip: '撤销',
                                      icon: const Icon(Icons.undo, size: 19),
                                      onPressed: undo.isEmpty
                                          ? null
                                          : () => restore(undo, redo)),
                                  IconButton(
                                      tooltip: '重做',
                                      icon: const Icon(Icons.redo, size: 19),
                                      onPressed: redo.isEmpty
                                          ? null
                                          : () => restore(redo, undo)),
                                  Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                            tooltip: '新建布局',
                                            icon:
                                                const Icon(Icons.add, size: 20),
                                            onPressed: () => refresh(() {
                                                  profiles.add(
                                                      panelPreset('新布局', [[]]));
                                                  data[slot] =
                                                      profiles.length - 1;
                                                })),
                                        RdMenu.button(context,
                                            tooltip: '布局操作',
                                            icon: const Icon(Icons.more_horiz,
                                                size: 20),
                                            onSelected: (action) async {
                                              if (action == 'rename') {
                                                var name =
                                                    profile['name'] as String;
                                                final result = await showDialog<
                                                        String>(
                                                    context: context,
                                                    builder: (ctx) =>
                                                        AlertDialog(
                                                            title: const Text(
                                                                '重命名布局'),
                                                            content: RdInput(
                                                                initialValue:
                                                                    name,
                                                                autofocus: true,
                                                                onChanged:
                                                                    (v) =>
                                                                        name =
                                                                            v,
                                                                onSubmitted: (v) =>
                                                                    Navigator
                                                                        .pop(
                                                                            ctx,
                                                                            v)),
                                                            actions: [
                                                              TextButton(
                                                                  onPressed: () =>
                                                                      Navigator
                                                                          .pop(
                                                                              ctx),
                                                                  child:
                                                                      const Text(
                                                                          '取消')),
                                                              TextButton(
                                                                  onPressed: () =>
                                                                      Navigator.pop(
                                                                          ctx,
                                                                          name),
                                                                  child:
                                                                      const Text(
                                                                          '保存'))
                                                            ]));
                                                if (context.mounted &&
                                                    result != null &&
                                                    result.trim().isNotEmpty)
                                                  refresh(() =>
                                                      profile['name'] =
                                                          result.trim());
                                                return;
                                              }
                                              if (action == 'library') {
                                                final library = [
                                                  ...panelData(
                                                          ControlPadSettings())[
                                                      'profiles'],
                                                  panelPreset('终端', [
                                                    [
                                                      'Esc',
                                                      'Tab',
                                                      'Ctrl+C',
                                                      'Ctrl+D',
                                                      'Ctrl+R',
                                                      'Up',
                                                      'Down'
                                                    ],
                                                    [
                                                      'text:|',
                                                      'text:~',
                                                      'text:->',
                                                      'text:&&',
                                                      'text:/'
                                                    ]
                                                  ]),
                                                  panelPreset('数字', [
                                                    [
                                                      'Numpad7',
                                                      'Numpad8',
                                                      'Numpad9',
                                                      'NumDiv'
                                                    ],
                                                    [
                                                      'Numpad4',
                                                      'Numpad5',
                                                      'Numpad6',
                                                      'NumMul'
                                                    ],
                                                    [
                                                      'Numpad1',
                                                      'Numpad2',
                                                      'Numpad3',
                                                      'NumSub'
                                                    ],
                                                    [
                                                      'Numpad0',
                                                      'NumDot',
                                                      'NumAdd',
                                                      'Enter'
                                                    ]
                                                  ]),
                                                  panelPreset('字符', [
                                                    [
                                                      'text:{',
                                                      'text:}',
                                                      'text:[',
                                                      'text:]',
                                                      'text:(',
                                                      'text:)'
                                                    ],
                                                    [
                                                      'text:=>',
                                                      'text:->',
                                                      'text:::',
                                                      'text:==',
                                                      'text:!='
                                                    ]
                                                  ]),
                                                  panelPreset('完整键盘', [
                                                    for (final line in [
                                                      '1234567890',
                                                      'QWERTYUIOP',
                                                      'ASDFGHJKL',
                                                      'ZXCVBNM'
                                                    ])
                                                      line.split(''),
                                                    [
                                                      'Ctrl',
                                                      'Alt',
                                                      'Shift',
                                                      'Space',
                                                      'Backspace',
                                                      'Enter'
                                                    ]
                                                  ])
                                                ];
                                                final chosen =
                                                    await rdSheet<int>(
                                                        context: context,
                                                        builder:
                                                            (ctx) => ListView(
                                                                    shrinkWrap:
                                                                        true,
                                                                    children: [
                                                                      for (var i =
                                                                              0;
                                                                          i <
                                                                              library
                                                                                  .length;
                                                                          i++)
                                                                        ListTile(
                                                                            title:
                                                                                Text(library[i]['name']),
                                                                            trailing: const Icon(Icons.add, size: 18),
                                                                            onTap: () => Navigator.pop(ctx, i))
                                                                    ]));
                                                if (context.mounted &&
                                                    chosen != null)
                                                  refresh(() {
                                                    profiles
                                                        .add(library[chosen]);
                                                    data[slot] =
                                                        profiles.length - 1;
                                                  });
                                                return;
                                              }
                                              refresh(() {
                                                if (action == 'copy') {
                                                  final copy = jsonDecode(
                                                      jsonEncode(profile));
                                                  copy['name'] += ' 副本';
                                                  profiles.add(copy);
                                                  data[slot] =
                                                      profiles.length - 1;
                                                } else if (action ==
                                                    'defaults') {
                                                  data[slot] = profiles.length;
                                                  profiles.addAll(panelData(
                                                          ControlPadSettings())[
                                                      'profiles']);
                                                } else if (action == 'delete' &&
                                                    profiles.length > 1) {
                                                  profiles.removeAt(index);
                                                  for (final k in [
                                                    'portrait',
                                                    'landscape'
                                                  ]) {
                                                    if (data[k] >= index) {
                                                      data[k] = (data[k] - 1)
                                                          .clamp(
                                                              0,
                                                              profiles.length -
                                                                  1);
                                                    }
                                                  }
                                                }
                                              });
                                            },
                                            itemBuilder: (context) => [
                                                  RdMenu.option(
                                                      context, 'rename', '重命名',
                                                      icon:
                                                          Icons.edit_outlined),
                                                  RdMenu.option(
                                                      context, 'library', '预设库',
                                                      icon: Icons
                                                          .library_add_outlined),
                                                  RdMenu.option(
                                                      context, 'copy', '复制布局',
                                                      icon:
                                                          Icons.copy_outlined),
                                                  RdMenu.option(context,
                                                      'defaults', '添加默认预设',
                                                      icon: Icons
                                                          .library_add_outlined),
                                                  if (profiles.length > 1) ...[
                                                    const PopupMenuDivider(
                                                        height: 6),
                                                    RdMenu.option(context,
                                                        'delete', '删除布局',
                                                        icon: Icons
                                                            .delete_outline,
                                                        danger: true)
                                                  ]
                                                ])
                                      ])
                                ])),
                            SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Row(children: [
                                  for (int i = 0; i < profiles.length; i++)
                                    InkWell(
                                        onTap: () =>
                                            refresh(() => data[slot] = i),
                                        child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 9),
                                            decoration: BoxDecoration(
                                                border: Border(
                                                    bottom: BorderSide(
                                                        width: 2,
                                                        color: index == i
                                                            ? Theme.of(context)
                                                                .colorScheme
                                                                .primary
                                                            : Colors
                                                                .transparent))),
                                            child: Text(profiles[i]['name'],
                                                style: TextStyle(
                                                    fontSize: 14,
                                                    color: index == i
                                                        ? Theme.of(context)
                                                            .colorScheme
                                                            .primary
                                                        : Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant))))
                                ])),
                            const Padding(
                                padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                                child: Text('轻点编辑，长按拖动或跨行移动',
                                    style: TextStyle(fontSize: 12))),
                            Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 5),
                                decoration: BoxDecoration(
                                    color: const Color(0xff20262e)
                                        .withOpacity(profile['opacity']),
                                    borderRadius: BorderRadius.circular(10)),
                                child: Column(children: [
                                  for (final List row in rows)
                                    Padding(
                                        padding: EdgeInsets.fromLTRB(
                                            8,
                                            profile['gap'] / 2,
                                            2,
                                            profile['gap'] / 2),
                                        child: Row(children: [
                                          Expanded(
                                              child: SingleChildScrollView(
                                                  scrollDirection:
                                                      Axis.horizontal,
                                                  child: Row(children: [
                                                    for (var i = 0;
                                                        i < row.length;
                                                        i++)
                                                      drop(
                                                          row,
                                                          i,
                                                          Padding(
                                                              padding: EdgeInsets.only(
                                                                  right: profile[
                                                                      'gap']),
                                                              child: LongPressDraggable<Map>(
                                                                  data: row[i],
                                                                  feedback: Material(
                                                                      type: MaterialType
                                                                          .transparency,
                                                                      child: PanelKeyFace(row[i],
                                                                          size: profile[
                                                                              'size'])),
                                                                  child: PanelKeyFace(
                                                                      row[i],
                                                                      size: profile[
                                                                          'size'],
                                                                      onTap: () =>
                                                                          edit(row, i))))),
                                                  ]))),
                                          drop(
                                              row,
                                              row.length,
                                              IconButton(
                                                  tooltip: '添加按键',
                                                  icon: const Icon(Icons.add,
                                                      color: Colors.white,
                                                      size: 20),
                                                  onPressed: () =>
                                                      edit(row, null))),
                                          IconButton(
                                              tooltip: '删除此行',
                                              icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                  color: Colors.white60,
                                                  size: 18),
                                              onPressed: () async {
                                                if (row.isNotEmpty) {
                                                  final remove = await showDialog<
                                                          bool>(
                                                      context: context,
                                                      builder: (dialog) =>
                                                          AlertDialog(
                                                              title: const Text(
                                                                  '删除这一行？'),
                                                              content: Text(
                                                                  '将移除这一行的 ${row.length} 个按键。'),
                                                              actions: [
                                                                TextButton(
                                                                    onPressed: () =>
                                                                        Navigator.pop(
                                                                            dialog,
                                                                            false),
                                                                    child: const Text(
                                                                        '取消')),
                                                                TextButton(
                                                                    onPressed: () =>
                                                                        Navigator.pop(
                                                                            dialog,
                                                                            true),
                                                                    child:
                                                                        const Text(
                                                                            '删除'))
                                                              ]));
                                                  if (remove != true ||
                                                      !context.mounted) return;
                                                }
                                                refresh(() => rows.remove(row));
                                              })
                                        ])),
                                ])),
                            TextButton(
                                onPressed: () => refresh(() => rows.add([])),
                                child: const Text('添加一行')),
                            const Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                child: Text('面板外观',
                                    style: TextStyle(fontSize: 13))),
                            ListTile(
                                title: const Text('停靠位置'),
                                trailing: RdSelect(
                                    value: profile['dock'],
                                    options: docks,
                                    onChanged: (v) =>
                                        refresh(() => profile['dock'] = v))),
                            for (final e in const {
                              'size': ('按键大小', 28.0, 56.0),
                              'gap': ('间距', 0.0, 12.0),
                              'opacity': ('不透明度', 30.0, 100.0)
                            }.entries)
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 3),
                                  child: Row(children: [
                                    SizedBox(
                                        width: 68,
                                        child: Text(e.value.$1,
                                            style:
                                                const TextStyle(fontSize: 14))),
                                    Expanded(
                                        child: RdSlider(
                                            stacked: false,
                                            title: e.value.$1,
                                            min: e.value.$2,
                                            max: e.value.$3,
                                            unit:
                                                e.key == 'opacity' ? '%' : 'dp',
                                            value: profile[e.key] *
                                                (e.key == 'opacity'
                                                    ? 100.0
                                                    : 1.0),
                                            onChanged: (v) => refresh(() =>
                                                profile[e.key] =
                                                    e.key == 'opacity'
                                                        ? v / 100
                                                        : v)))
                                  ]))
                          ]))
                    ])));
          }));
}

class PanelKeyFace extends StatelessWidget {
  const PanelKeyFace(this.data,
      {super.key,
      required this.size,
      this.onTap,
      this.active = false,
      this.locked = false});
  final Map data;
  final double size;
  final VoidCallback? onTap;
  final bool active, locked;
  @override
  Widget build(BuildContext context) {
    final icon = panelIcons[data['icon']];
    final colors = Theme.of(context).colorScheme;
    return Semantics(
        label: data['label'],
        button: true,
        child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                width: size * data['width'],
                height: size,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: locked
                        ? colors.primary
                        : active
                            ? colors.primary.withOpacity(.45)
                            : Colors.white12),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: icon == null
                        ? Text(data['label'],
                            style: TextStyle(
                                color: locked ? colors.onPrimary : Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w500))
                        : Icon(icon, color: Colors.white, size: 17)))));
  }
}

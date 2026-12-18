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
      'label': _labels[key] ?? key,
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
      'size': 36.0,
      'gap': 3.0,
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
        [for (var n = 1; n <= 12; n++) 'F$n'],
        [for (var n = 13; n <= 24; n++) 'F$n']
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
  final data = panelData(pad);
  final List profiles = data['profiles'];
  var mode = pad.keyboardMode;
  var wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  await rdSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(builder: (context, refresh) {
            final slot = panelSlot(data, wide);
            final int index = data[slot];
            final Map profile = profiles[index];
            final List rows = profile['rows'];
            Future<void> edit(List row, int? at) async {
              final Map key;
              if (at == null) {
                final command = await _chooseAction(context, keyboard: true);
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
                            child: const Text('取消',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500))),
                        const Expanded(
                            child: Center(
                                child: Text('电脑键盘布局',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600)))),
                        TextButton(
                            onPressed: () async {
                              await pad.saveLayouts(data);
                              await pad.setKeyboardMode(mode);
                              if (context.mounted) Navigator.pop(context);
                            },
                            child: const Text('保存',
                                style: TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w500)))
                      ]),
                      Flexible(
                          child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.only(bottom: 10),
                              children: [
                            RdSection('输入方式', [
                              RdSegments(
                                  options: const ['组合输入', '仅输入法', '仅电脑按键'],
                                  index: const ['both', 'ime', 'panel']
                                      .indexOf(mode),
                                  select: (i) => refresh(() => mode =
                                      const ['both', 'ime', 'panel'][i])),
                              RdSwitchTile(
                                  title: const Text('横竖屏共用布局'),
                                  value: data['shared'],
                                  onChanged: (v) =>
                                      refresh(() => data['shared'] = v)),
                              if (!data['shared'])
                                RdSegments(
                                    options: const ['竖屏', '横屏'],
                                    index: wide ? 1 : 0,
                                    select: (i) => refresh(() => wide = i == 1))
                            ]),
                            RdSection(
                                '布局预设',
                                [
                                  RdSegments(
                                      options: [
                                        for (final p in profiles) p['name']
                                      ],
                                      index: index,
                                      select: (i) =>
                                          refresh(() => data[slot] = i)),
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 12),
                                      child: RdFormField(
                                          label: '布局名称',
                                          child: RdInput(
                                              key: ObjectKey(profile),
                                              initialValue: profile['name'],
                                              onChanged: (v) => refresh(
                                                  () => profile['name'] = v)))),
                                ],
                                actions: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                          tooltip: '新建布局',
                                          icon: const Icon(Icons.add, size: 20),
                                          onPressed: () => refresh(() {
                                                profiles.add(
                                                    panelPreset('新布局', [[]]));
                                                data[slot] =
                                                    profiles.length - 1;
                                              })),
                                      PopupMenuButton<String>(
                                          icon: const Icon(Icons.more_horiz,
                                              size: 20),
                                          onSelected: (action) => refresh(() {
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
                                              }),
                                          itemBuilder: (context) => [
                                                const PopupMenuItem(
                                                    value: 'copy',
                                                    height: 40,
                                                    child: Text('复制布局')),
                                                const PopupMenuItem(
                                                    value: 'defaults',
                                                    height: 40,
                                                    child: Text('添加默认预设')),
                                                if (profiles.length > 1)
                                                  PopupMenuItem(
                                                      value: 'delete',
                                                      height: 40,
                                                      child: Text('删除布局',
                                                          style: TextStyle(
                                                              color: Theme.of(
                                                                      context)
                                                                  .colorScheme
                                                                  .error)))
                                              ])
                                    ])),
                            RdSection('点击编辑，长按拖动排序或跨行移动', [
                              for (final List row in rows)
                                Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(12, 9, 6, 9),
                                    child: Row(children: [
                                      Expanded(
                                          child: Wrap(
                                              spacing: 7,
                                              runSpacing: 4,
                                              children: [
                                            for (var i = 0; i < row.length; i++)
                                              drop(
                                                  row,
                                                  i,
                                                  LongPressDraggable<Map>(
                                                      data: row[i],
                                                      feedback: Material(
                                                          type: MaterialType
                                                              .transparency,
                                                          child:
                                                              _KeyCap(row[i])),
                                                      child: _KeyCap(row[i],
                                                          onTap: () =>
                                                              edit(row, i)))),
                                            drop(
                                                row,
                                                row.length,
                                                IconButton(
                                                    icon: const Icon(Icons.add),
                                                    onPressed: () =>
                                                        edit(row, null)))
                                          ])),
                                      IconButton(
                                          icon: const Icon(
                                              Icons.remove_circle_outline),
                                          onPressed: () =>
                                              refresh(() => rows.remove(row)))
                                    ])),
                              TextButton(
                                  onPressed: () => refresh(() => rows.add([])),
                                  child: const Text('添加一行')),
                            ]),
                            RdSection('面板外观', [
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
                                        horizontal: 14, vertical: 8),
                                    child: RdSlider(
                                        stacked: true,
                                        title: e.value.$1,
                                        min: e.value.$2,
                                        max: e.value.$3,
                                        unit: e.key == 'opacity' ? '%' : 'dp',
                                        value: profile[e.key] *
                                            (e.key == 'opacity' ? 100.0 : 1.0),
                                        onChanged: (v) => refresh(() =>
                                            profile[e.key] = e.key == 'opacity'
                                                ? v / 100
                                                : v)))
                            ])
                          ]))
                    ])));
          }));
}

class _KeyCap extends StatelessWidget {
  const _KeyCap(this.data, {this.onTap});
  final Map data;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = panelIcons[data['icon']];
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Material(
            color: Color.alphaBlend(
                colors.onSurface.withOpacity(.055), colors.surface),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7),
                side: BorderSide(color: colors.onSurface.withOpacity(.13))),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: onTap,
                child: Container(
                    constraints: BoxConstraints(
                        minWidth: 34.0 * data['width'], minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Center(
                        widthFactor: 1,
                        child: icon == null
                            ? Text(data['label'],
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500, fontSize: 13))
                            : Icon(icon,
                                size: 18, semanticLabel: data['label']))))));
  }
}

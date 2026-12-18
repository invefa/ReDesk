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
                              title: Text(key['key']),
                              content: SingleChildScrollView(
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                    TextFormField(
                                        initialValue: key['label'],
                                        decoration: const InputDecoration(
                                            labelText: '显示名称'),
                                        onChanged: (v) => key['label'] = v),
                                    TextButton(
                                        onPressed: () async {
                                          final v = await _chooseAction(dialog,
                                              keyboard: true);
                                          if (v != null && dialog.mounted)
                                            update(
                                                () => key.addAll(panelKey(v)));
                                        },
                                        child: const Text('更换动作')),
                                    DropdownButton<String>(
                                        value: key['icon'],
                                        items: [
                                          for (final name in [
                                            '',
                                            ...panelIcons.keys
                                          ])
                                            DropdownMenuItem(
                                                value: name,
                                                child: Text(name.isEmpty
                                                    ? '显示文字'
                                                    : name))
                                        ],
                                        onChanged: (v) =>
                                            update(() => key['icon'] = v)),
                                    Text(
                                        '宽度 ${key["width"].toStringAsFixed(1)} 倍'),
                                    Slider(
                                        min: 0.5,
                                        max: 3,
                                        divisions: 25,
                                        value: key['width'],
                                        onChanged: (v) =>
                                            update(() => key['width'] = v)),
                                    SwitchListTile(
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
                        : Colors.amber.shade200,
                    child: child));
            return FractionallySizedBox(
                heightFactor: 0.95,
                child: Column(children: [
                  Row(children: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('取消')),
                    const Expanded(child: Center(child: Text('电脑键盘布局'))),
                    TextButton(
                        onPressed: () async {
                          await pad.saveLayouts(data);
                          await pad.setKeyboardMode(mode);
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text('保存'))
                  ]),
                  Expanded(
                      child: ListView(
                          padding: EdgeInsets.fromLTRB(16, 0, 16,
                              MediaQuery.viewInsetsOf(context).bottom + 24),
                          children: [
                        Wrap(spacing: 6, children: [
                          for (final e in const {
                            'both': '组合输入',
                            'ime': '仅输入法',
                            'panel': '仅电脑按键'
                          }.entries)
                            ChoiceChip(
                                label: Text(e.value),
                                selected: mode == e.key,
                                onSelected: (_) => refresh(() => mode = e.key))
                        ]),
                        SwitchListTile(
                            title: const Text('横竖屏共用布局'),
                            value: data['shared'],
                            onChanged: (v) =>
                                refresh(() => data['shared'] = v)),
                        if (!data['shared'])
                          Wrap(children: [
                            for (final flag in [false, true])
                              ChoiceChip(
                                  label: Text(flag ? '横屏' : '竖屏'),
                                  selected: wide == flag,
                                  onSelected: (_) => refresh(() => wide = flag))
                          ]),
                        Wrap(spacing: 6, children: [
                          for (var n = 0; n < profiles.length; n++)
                            ChoiceChip(
                                label: Text(profiles[n]['name']),
                                selected: index == n,
                                onSelected: (_) =>
                                    refresh(() => data[slot] = n))
                        ]),
                        TextFormField(
                            key: ObjectKey(profile),
                            initialValue: profile['name'],
                            decoration:
                                const InputDecoration(labelText: '布局名称'),
                            onChanged: (v) =>
                                refresh(() => profile['name'] = v)),
                        Wrap(children: [
                          for (final clone in [false, true])
                            TextButton(
                                onPressed: () => refresh(() {
                                      profiles.add(clone
                                          ? jsonDecode(jsonEncode(profile))
                                          : panelPreset('新布局', [[]]));
                                      data[slot] = profiles.length - 1;
                                      if (clone) profiles.last['name'] += ' 副本';
                                    }),
                                child: Text(clone ? '复制布局' : '新建布局')),
                          if (profiles.length > 1)
                            TextButton(
                                onPressed: () => refresh(() {
                                      profiles.removeAt(index);
                                      for (final k in [
                                        'portrait',
                                        'landscape'
                                      ]) {
                                        if (data[k] >= index)
                                          data[k] = (data[k] - 1)
                                              .clamp(0, profiles.length - 1);
                                      }
                                    }),
                                child: const Text('删除布局')),
                          TextButton(
                              onPressed: () => refresh(() {
                                    final defaults =
                                        panelData(ControlPadSettings());
                                    profiles.addAll(defaults['profiles']);
                                    data[slot] = profiles.length - 5;
                                  }),
                              child: const Text('添加默认预设'))
                        ]),
                        const Text('点击编辑，长按拖动排序或跨行移动'),
                        for (final List row in rows)
                          Row(children: [
                            Expanded(
                                child: Wrap(spacing: 4, children: [
                              for (var i = 0; i < row.length; i++)
                                drop(
                                    row,
                                    i,
                                    LongPressDraggable<Map>(
                                        data: row[i],
                                        feedback: Material(
                                            child: Chip(
                                                label: Text(row[i]['label']))),
                                        child: ActionChip(
                                            label: Text(row[i]['label']),
                                            onPressed: () => edit(row, i)))),
                              drop(
                                  row,
                                  row.length,
                                  IconButton(
                                      icon: const Icon(Icons.add),
                                      onPressed: () => edit(row, null)))
                            ])),
                            IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () =>
                                    refresh(() => rows.remove(row)))
                          ]),
                        TextButton(
                            onPressed: () => refresh(() => rows.add([])),
                            child: const Text('添加一行')),
                        DropdownButton<String>(
                            value: profile['dock'],
                            items: [
                              for (final e in docks.entries)
                                DropdownMenuItem(
                                    value: e.key, child: Text(e.value))
                            ],
                            onChanged: (v) =>
                                refresh(() => profile['dock'] = v)),
                        for (final e in const {
                          'size': ('按键大小', 28.0, 56.0),
                          'gap': ('间距', 0.0, 12.0),
                          'opacity': ('不透明度', 0.3, 1.0)
                        }.entries)
                          Row(children: [
                            Text(e.value.$1),
                            Expanded(
                                child: Slider(
                                    value: profile[e.key],
                                    min: e.value.$2,
                                    max: e.value.$3,
                                    onChanged: (v) =>
                                        refresh(() => profile[e.key] = v)))
                          ])
                      ]))
                ]));
          }));
}

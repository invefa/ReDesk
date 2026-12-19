part of 'session_controls.dart';

String _controlLabel(ControlLayout layout, String command) {
  final id = ControlLayout.target(command);
  if (id == null) return layoutCommands[command] ?? _labels[command] ?? command;
  final verb = const {
    'show': '展开',
    'hide': '收起',
    'toggle': '切换'
  }[command.split(':').first];
  return '$verb · ${layout.panel(id)?.name}';
}

Future<bool> _confirmLayout(
        BuildContext context, String title, String message) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(title),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('确认'))
                ])) ??
    false;
Future<void> restoreControlLayout(
    BuildContext context, ControlPadSettings pad) async {
  if (await _confirmLayout(context, '恢复默认布局？', '当前控制组件将替换为默认工具栏。'))
    await pad.saveLayout(ControlLayout.standard(), reset: true);
}

Future<void> _saveLayoutPreset(
    BuildContext context, ControlPadSettings pad) async {
  final snapshot = pad.layout.copy();
  var name = '';
  final result = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
                  scrollable: true,
                  title: const Text('保存当前布局'),
                  content: TextField(
                      autofocus: true,
                      maxLength: 32,
                      decoration: const InputDecoration(hintText: '布局名称'),
                      onChanged: (v) => refresh(() => name = v.trim()),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
                      }),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: name.isEmpty
                            ? null
                            : () => Navigator.pop(ctx, name),
                        child: const Text('保存'))
                  ])));
  if (result == null || !context.mounted) return;
  if (pad.layoutPresets.contains(result) &&
      !await _confirmLayout(context, '覆盖同名布局？', '已保存的「' + result + '」将被替换。'))
    return;
  await pad.storePreset(result, snapshot);
}

Future<void> _saveComponent(BuildContext context, ControlPadSettings pad,
    ControlLayout source, int id) async {
  final snapshot = source.component(id);
  String name =
      source.panel(id)?.name ?? _controlLabel(source, source.key(id).command);
  final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
              scrollable: true,
              title: const Text('保存为组件'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                    initialValue: name,
                    autofocus: true,
                    maxLength: 40,
                    onChanged: (v) => name = v.trim(),
                    decoration: const InputDecoration(hintText: '组件名称')),
                if (snapshot.panels.length > (source.panel(id) == null ? 0 : 1))
                  const Text('关联的组合将一起保存。')
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('取消')),
                FilledButton(
                    onPressed: () {
                      if (name.isNotEmpty) Navigator.pop(dialog, name);
                    },
                    child: const Text('保存'))
              ]));
  if (result == null || !context.mounted) return;
  if (pad.componentPresets.contains(result) &&
      !await _confirmLayout(context, '覆盖同名组件？', '已保存的「' + result + '」将被替换。'))
    return;
  await pad.saveComponent(result, snapshot);
}

Future<void> _layoutEditor(
    BuildContext context, ControlPadSettings pad, FFI? ffi,
    {int? panelId}) async {
  var tab = 0;
  await rdSheet<void>(
      context: context,
      kind: RdSheetKind.settings,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
          builder: (ctx, refresh) => ListenableBuilder(
              listenable: pad,
              builder: (ctx, _) {
                final layout = pad.layout;
                final panel = panelId == null ? null : layout.panel(panelId);
                if (panelId != null && panel == null)
                  return const SizedBox.shrink();
                final keys = panel?.keys ?? layout.keys;
                final wide =
                    MediaQuery.orientationOf(ctx) == Orientation.landscape;
                Future<void> add() async {
                  final command = await _chooseAction(ctx,
                      keyboard: false, grouped: panel != null);
                  if (command != null && ctx.mounted)
                    await editControlKey(ctx, pad, null,
                        initial: command, panelId: panelId);
                }

                Future<void> change(void Function(ControlPanel) update) {
                  final next = pad.layout.copy();
                  update(next.panel(panelId!)!);
                  return pad.saveLayout(next);
                }

                Future<void> rename() async {
                  String name = panel?.name ?? '组合 ${layout.panels.length + 1}';
                  final result = await showDialog<String>(
                      context: ctx,
                      builder: (d) => AlertDialog(
                              scrollable: true,
                              title: Text(panel == null ? '新建组合' : '组合名称'),
                              content: TextFormField(
                                  initialValue: name,
                                  autofocus: true,
                                  maxLength: 24,
                                  onChanged: (v) => name = v,
                                  onFieldSubmitted: (v) {
                                    if (v.trim().isNotEmpty)
                                      Navigator.pop(d, v.trim());
                                  }),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(d),
                                    child: const Text('取消')),
                                FilledButton(
                                    onPressed: () {
                                      if (name.trim().isNotEmpty)
                                        Navigator.pop(d, name.trim());
                                    },
                                    child: const Text('确定'))
                              ]));
                  if (result == null || !ctx.mounted) return;
                  if (panel != null) {
                    await change((p) => p.name = result);
                    return;
                  }
                  final next = layout.copy();
                  final id = next.nextId;
                  next.panels.add(ControlPanel(id, result, keys: []));
                  await pad.saveLayout(next);
                  if (ctx.mounted)
                    await _layoutEditor(ctx, pad, ffi, panelId: id);
                }

                Widget slider(String title, double min, double max, num value,
                        ValueChanged<int> write, {String unit = 'dp'}) =>
                    Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        child: RdSlider(
                            stacked: true,
                            title: title,
                            min: min,
                            max: max,
                            unit: unit,
                            value: value.toDouble(),
                            onChanged: (v) => write(v.round())));
                Widget choice(
                        String title,
                        String value,
                        Map<String, String> options,
                        ValueChanged<String> write) =>
                    ListTile(
                        title: Text(title),
                        trailing: RdSelect(
                            value: value, options: options, onChanged: write));
                final style = panel?.style ?? {};
                Future<void> property(String key, dynamic value) => change((p) {
                      if ((key == 'distribution' && value == 'pages') ||
                          (key == 'slide' && value == true))
                        p.style.remove('movable');
                      if (value == null) {
                        p.style.remove(key);
                      } else {
                        p.style[key] = value;
                      }
                    });
                Widget previewGroup(ControlPanel group) {
                  final copy = layout.copy().panel(group.id)!;
                  copy.dock = 'free';
                  if (group.axis != 'fan')
                    copy.portrait = copy.landscape = const Offset(.5, .5);
                  copy.visible = true;
                  copy.style['movable'] = false;
                  final model = ControlPadSettings()
                    ..layout = ControlLayout(panels: [
                      copy,
                      ...layout.panels.where((p) => p.id != group.id).map((p) =>
                          ControlPanel(p.id, p.name,
                              visible: false, foldable: false))
                    ])
                    ..buttonSize = pad.buttonSize
                    ..defaultOpacity = pad.defaultOpacity;
                  final height = switch (group.axis) {
                    'ring' || 'fan' => 260.0,
                    'cross' || 'grid' || 'vertical' => 196.0,
                    _ => 88.0
                  };
                  return SizedBox(
                      height: height,
                      child: Stack(children: [
                        FloatingControlPad.preview(
                            settings: model,
                            onEdit: (id) => editControlKey(ctx, pad, id))
                      ]));
                }

                return SizedBox(
                    height: MediaQuery.sizeOf(ctx).height * .86,
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          child: Row(children: [
                            if (panel != null)
                              IconButton(
                                  tooltip: '返回',
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: const Icon(Icons.arrow_back)),
                            Expanded(
                                child: Text(panel?.name ?? '控制布局',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RdStyle.panelTitle)),
                            if (panel != null)
                              IconButton(
                                  tooltip: '重命名',
                                  onPressed: rename,
                                  icon: const Icon(Icons.edit_outlined,
                                      size: 19)),
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('完成'))
                          ])),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: RdSegments(
                              options: panel == null
                                  ? const ['组件', '默认外观', '预设']
                                  : const ['成员', '排列与行为', '外观'],
                              index: tab,
                              select: (v) => refresh(() => tab = v))),
                      Expanded(
                          child: ListView(
                              key: ValueKey(tab),
                              padding: EdgeInsets.only(
                                  top: 6,
                                  bottom:
                                      MediaQuery.paddingOf(ctx).bottom + 12),
                              children: [
                            if (tab == 0) ...[
                              if (panel == null) ...[
                                if (ffi != null)
                                  RdSection('当前会话', [
                                    RdTile(Icons.open_with, '调整位置', () {
                                      pad.setLocked(false);
                                      Navigator.pop(ctx);
                                    }),
                                    RdSwitchTile(
                                        title: const Text('此设备独立设置'),
                                        value: OperationPreferences
                                            .instance.independent,
                                        onChanged: (on) async {
                                          if (on ||
                                              await _confirmLayout(
                                                  ctx,
                                                  '恢复全局设置？',
                                                  '将清除此设备独立保存的布局、键盘和手势设置。'))
                                            await OperationPreferences.instance
                                                .toggle(on);
                                        }),
                                    RdSwitchTile(
                                        title: const Text('触控模式'),
                                        value: ffi.ffiModel.touchMode,
                                        onChanged: (_) {
                                          ffi.ffiModel.toggleTouchMode();
                                          Navigator.pop(ctx);
                                        }),
                                    RdTile(Icons.pan_tool_outlined,
                                        pad.panMode ? '结束移动画面' : '移动画面', () {
                                      pad.togglePan();
                                      Navigator.pop(ctx);
                                    }),
                                    RdTile(Icons.keyboard_outlined, '扩展键盘',
                                        () => showKeyboardEditor(ctx, pad))
                                  ]),
                              ],
                              RdSection(panel == null ? '控制组件' : '成员', [
                                if (panel == null)
                                  for (final p in layout.panels)
                                    RdTile(
                                        Icons.view_week_outlined,
                                        p.name,
                                        () => _layoutEditor(ctx, pad, ffi,
                                            panelId: p.id),
                                        value: '组合 · ' +
                                            p.keys.length.toString() +
                                            ' 项'),
                                if (panel != null && keys.isNotEmpty)
                                  Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: previewGroup(panel)),
                                if (keys.isNotEmpty)
                                  ReorderableListView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      buildDefaultDragHandles: false,
                                      itemCount: keys.length,
                                      onReorder: (from, to) {
                                        final next = layout.copy();
                                        final list = panel == null
                                            ? next.keys
                                            : next.panel(panel.id)!.keys;
                                        list.insert(to > from ? to - 1 : to,
                                            list.removeAt(from));
                                        pad.saveLayout(next);
                                      },
                                      itemBuilder: (ctx, i) {
                                        final k = keys[i];
                                        return ListTile(
                                            key: ValueKey(k.id),
                                            dense: true,
                                            leading: Icon(
                                                padIcons[k.style['icon']] ??
                                                    layoutIcons[k.command] ??
                                                    sessionActions[k.command]
                                                        ?.icon ??
                                                    Icons.touch_app_outlined,
                                                size: 20),
                                            title: Text(
                                                k.style['label'] ??
                                                    _controlLabel(
                                                        layout, k.command),
                                                style: const TextStyle(
                                                    fontSize: 14)),
                                            trailing: ReorderableDragStartListener(
                                                index: i,
                                                child: const Padding(
                                                    padding: EdgeInsets.all(8),
                                                    child: Icon(
                                                        Icons.drag_handle,
                                                        size: 20))),
                                            onTap: () =>
                                                editControlKey(ctx, pad, k.id));
                                      }),
                                RdTile(Icons.add,
                                    panel == null ? '添加按钮' : '添加成员', add),
                                if (panel == null)
                                  RdTile(Icons.dashboard_customize_outlined,
                                      '新建组合', rename)
                              ]),
                              if (panel == null)
                                RdSection('位置', [
                                  RdTile(Icons.align_horizontal_center, '对齐与吸附',
                                      () => _layoutOptions(ctx, pad, false)),
                                  RdTile(Icons.touch_app_outlined, '操作反馈',
                                      () => _layoutOptions(ctx, pad, true)),
                                  RdTile(
                                      Icons.restart_alt,
                                      wide ? '重置横屏位置' : '重置竖屏位置',
                                      () => pad.resetPositions(wide))
                                ])
                              else
                                RdSection('管理', [
                                  RdTile(
                                      Icons.bookmark_add_outlined,
                                      '保存为组件',
                                      () => _saveComponent(
                                          ctx, pad, layout, panel.id)),
                                  RdTile(Icons.copy_outlined, '复制组合', () {
                                    final next = layout.copy();
                                    next.duplicatePanel(panel.id);
                                    pad.saveLayout(next);
                                  }),
                                  RdTile(Icons.delete_outline, '删除组合',
                                      () async {
                                    if (await _confirmLayout(ctx, '删除组合？',
                                            '组合内的按键和指向此组合的控制组件将一并删除。') &&
                                        ctx.mounted) {
                                      Navigator.pop(ctx);
                                      await pad.saveLayout(
                                          layout.copy()..removePanel(panel.id));
                                    }
                                  })
                                ])
                            ],
                            if (tab == 1 && panel == null) ...[
                              RdSection('组件默认值', [
                                slider('大小', 32, 64, pad.buttonSize,
                                    pad.setButtonSize),
                                slider('不透明度', 10, 100, pad.defaultOpacity,
                                    pad.setDefaultOpacity,
                                    unit: '%'),
                                const ListTile(
                                    title: Text('边框'),
                                    trailing: RdFrameChoice('pad')),
                                RdSwitchTile(
                                    title: const Text('自由移动'),
                                    value: pad.defaultMovable,
                                    onChanged: pad.setDefaultMovable)
                              ]),
                              RdSection('指针经过', [
                                choice(
                                    '处理方式',
                                    pad.overlayBehavior,
                                    const {
                                      'normal': '正常显示',
                                      'fade': '自动淡化',
                                      'avoid': '自动避让'
                                    },
                                    pad.setOverlayBehavior),
                                if (pad.overlayBehavior == 'fade') ...[
                                  slider(
                                      '淡化后不透明度',
                                      10,
                                      100,
                                      pad.fadeOpacity * 100,
                                      (v) => pad.updateStyle('alpha', v),
                                      unit: '%'),
                                  slider('感应距离', 0, 64, pad.fadeRadius,
                                      (v) => pad.updateStyle('fadeRadius', v))
                                ]
                              ])
                            ],
                            if (tab == 1 && panel != null) ...[
                              RdSection('排列', [
                                choice(
                                    '方向',
                                    panel.axis,
                                    const {
                                      'auto': '自动条状',
                                      'horizontal': '横向',
                                      'vertical': '纵向',
                                      'grid': '网格',
                                      'cross': '方向键',
                                      'segments': '分段',
                                      'ring': '环形',
                                      'fan': '扇形',
                                      'stack': '堆叠'
                                    },
                                    (v) => change((p) {
                                          p.axis = v;
                                          if (movementConflict(v, p.style) !=
                                              null) p.style.remove('movable');
                                          p.style.remove('barMask');
                                        })),
                                if (panel.foldable &&
                                    const {'auto', 'horizontal', 'vertical'}
                                        .contains(panel.axis)) ...[
                                  const ListTile(
                                      title: Text('允许展开的方向'),
                                      subtitle: Text('单选固定方向，多选自动选择')),
                                  Builder(builder: (_) {
                                    final mask = style['barMask'] as int? ??
                                        (panel.axis == 'vertical'
                                            ? 68
                                            : panel.axis == 'horizontal'
                                                ? 17
                                                : 85);
                                    return Wrap(spacing: 6, children: [
                                      for (final i in [4, 0, 6, 2])
                                        FilterChip(
                                            label: Text(compass[i]),
                                            selected: (mask & (1 << i)) != 0,
                                            onSelected: (_) {
                                              final next = mask ^ (1 << i);
                                              if (next != 0)
                                                property('barMask', next);
                                            })
                                    ]);
                                  })
                                ],
                                slider('按键间距', 0, 16, panel.gap,
                                    (v) => change((p) => p.gap = v)),
                                choice(
                                    '位置',
                                    panel.dock,
                                    const {
                                      'anchor': '跟随触发键',
                                      'free': '自由定位',
                                      'top': '顶部',
                                      'bottom': '底部',
                                      'left': '左侧',
                                      'right': '右侧'
                                    },
                                    (v) => change((p) => p.dock = v))
                              ]),
                              if (panel.axis == 'fan' ||
                                  panel.axis == 'ring') ...[
                                previewGroup(panel),
                                RdSection('展开范围', [
                                  RdSwitchTile(
                                      title: const Text('边缘融合'),
                                      value: style['fuse'] == true,
                                      onChanged: (v) => property('fuse', v)),
                                  if (panel.axis == 'fan') ...[
                                    if ((style['heading'] ?? -1) >= 0 &&
                                        style['autoArc'] != true)
                                      FanAngleEditor(
                                          heading: style['heading'],
                                          arc: style['arc'] ?? 180,
                                          onChanged: (heading, arc) =>
                                              change((p) {
                                                p.style['heading'] = heading;
                                                p.style['arc'] = arc;
                                              })),
                                    RdSwitchTile(
                                        title: const Text('自动朝向'),
                                        value: (style['heading'] ?? -1) == -1,
                                        onChanged: (v) =>
                                            property('heading', v ? -1 : 225)),
                                    if ((style['heading'] ?? -1) == -1)
                                      Wrap(spacing: 6, children: [
                                        for (var i = 0; i < 8; i++)
                                          FilterChip(
                                              label: Text(compass[i]),
                                              selected: ((style['directions']
                                                              as int? ??
                                                          255) &
                                                      (1 << i)) !=
                                                  0,
                                              onSelected: (_) {
                                                final mask =
                                                    (style['directions']
                                                                as int? ??
                                                            255) ^
                                                        (1 << i);
                                                if (mask != 0)
                                                  property('directions', mask);
                                              })
                                      ])
                                    else
                                      slider('中心朝向', 0, 359, style['heading'],
                                          (v) => property('heading', v),
                                          unit: '°'),
                                    RdSwitchTile(
                                        title: const Text('自动调整角度'),
                                        value: style['autoArc'] == true,
                                        onChanged: (v) =>
                                            property('autoArc', v)),
                                    if (style['autoArc'] != true) ...[
                                      Wrap(spacing: 6, children: [
                                        for (final angle in [
                                          60,
                                          90,
                                          120,
                                          180,
                                          270,
                                          360
                                        ])
                                          ChoiceChip(
                                              label:
                                                  Text(angle.toString() + '°'),
                                              selected: (style['arc'] ?? 180) ==
                                                  angle,
                                              onSelected: (_) =>
                                                  property('arc', angle))
                                      ]),
                                      slider(
                                          '展开角度',
                                          30,
                                          360,
                                          style['arc'] ?? 180,
                                          (v) => property('arc', v),
                                          unit: '°')
                                    ]
                                  ],
                                  choice(
                                      '排列策略',
                                      style['distribution'] ?? 'single',
                                      const {
                                        'single': '单层',
                                        'layers': '多层',
                                        'pages': '分页'
                                      },
                                      (v) => property('distribution', v)),
                                  if (style['distribution'] == 'pages')
                                    slider('每页数量', 1, 12, style['perPage'] ?? 5,
                                        (v) => property('perPage', v),
                                        unit: '项'),
                                  slider('最小半径', 0, 240, style['radius'] ?? 0,
                                      (v) => property('radius', v)),
                                  if (panel.foldable)
                                    RdSwitchTile(
                                        title: const Text('长按滑动选择'),
                                        value: style['slide'] != false,
                                        onChanged: (v) => property('slide', v)),
                                ])
                              ],
                              RdSection('显示与操作', [
                                RdSwitchTile(
                                    title: const Text('允许折叠'),
                                    value: panel.foldable,
                                    onChanged: (v) => change((p) {
                                          p.foldable = v;
                                          if (!v) {
                                            p.visible = true;
                                            p.dismiss = false;
                                          }
                                        })),
                                if (panel.foldable)
                                  RdSwitchTile(
                                      title: const Text('连接时展开'),
                                      value: panel.visible,
                                      onChanged: (v) =>
                                          change((p) => p.visible = v)),
                                if (panel.foldable)
                                  RdSwitchTile(
                                      title: const Text('点按外部收起'),
                                      value: panel.dismiss,
                                      onChanged: (v) =>
                                          change((p) => p.dismiss = v)),
                                if (panel.dock == 'free')
                                  RdSwitchTile(
                                      title: const Text('自动靠边'),
                                      value: panel.snap,
                                      onChanged: (v) =>
                                          change((p) => p.snap = v))
                              ])
                            ],
                            if (tab == 2 && panel == null)
                              RdSection('我的布局', [
                                RdTile(Icons.bookmark_add_outlined, '保存当前布局',
                                    () => _saveLayoutPreset(ctx, pad)),
                                for (final name in pad.layoutPresets)
                                  ListTile(
                                      leading: const Icon(
                                          Icons.bookmark_outline,
                                          size: 20),
                                      title: Text(name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      onTap: () async {
                                        if (await _confirmLayout(ctx,
                                            '应用「' + name + '」？', '当前控制组件将被替换。'))
                                          await pad.applyPreset(name);
                                      },
                                      trailing: IconButton(
                                          tooltip: '删除布局预设',
                                          icon: const Icon(Icons.delete_outline,
                                              size: 19),
                                          onPressed: () async {
                                            if (await _confirmLayout(
                                                ctx,
                                                '删除「' + name + '」？',
                                                '当前正在使用的布局会保留。'))
                                              await pad.storePreset(name, null);
                                          }))
                              ]),
                            if (tab == 2 && panel == null)
                              if (pad.componentPresets.isNotEmpty)
                                RdSection('我的组件', [
                                  for (final name in pad.componentPresets)
                                    ListTile(
                                        leading: const Icon(Icons.add),
                                        title: Text(name,
                                            overflow: TextOverflow.ellipsis),
                                        onTap: () => pad.insertComponent(name),
                                        trailing: IconButton(
                                            tooltip: '删除组件预设',
                                            icon: const Icon(
                                                Icons.delete_outline),
                                            onPressed: () async {
                                              if (await _confirmLayout(ctx,
                                                  '删除组件预设？', '已添加到布局中的组件会保留。'))
                                                await pad.saveComponent(
                                                    name, null);
                                            }))
                                ]),
                            if (tab == 2 && panel == null)
                              RdSection('添加组件', [
                                RdTile(
                                    Icons.pie_chart_outline,
                                    '角落快捷菜单',
                                    () => pad.saveLayout(
                                        layout.copy()..addCornerFan())),
                                RdTile(
                                    Icons.control_camera,
                                    '添加方向键',
                                    () => pad.saveLayout(
                                        layout.copy()..addDirectionalPad())),
                                RdTile(
                                    Icons.layers_outlined,
                                    '添加堆叠编辑键',
                                    () => pad.saveLayout(
                                        layout.copy()..addEditingStack())),
                                RdTile(
                                    Icons.view_column_outlined,
                                    '添加分段鼠标三键',
                                    () => pad.saveLayout(
                                        layout.copy()..addMouseGroup())),
                                RdTile(
                                    Icons.view_week_outlined,
                                    '添加工具栏',
                                    () => pad.saveLayout(
                                        layout.copy()..addToolbar())),
                                RdTile(
                                    Icons.mouse_outlined,
                                    '添加鼠标组件',
                                    () => pad
                                        .saveLayout(layout.copy()..addMouse())),
                              ]),
                            if (tab == 2 && panel == null)
                              RdSection('替换完整布局', [
                                for (final preset in LayoutPreset.values)
                                  ListTile(
                                      title: Text(preset.title),
                                      subtitle: Text(preset.description),
                                      trailing: const Icon(Icons.chevron_right,
                                          size: 18),
                                      onTap: () async {
                                        if (await _confirmLayout(
                                            ctx,
                                            '应用「' + preset.title + '」？',
                                            '当前控制组件将被替换。'))
                                          await pad.saveLayout(preset.create(),
                                              reset: true);
                                      }),
                                RdTile(Icons.restore, '恢复默认布局',
                                    () => restoreControlLayout(ctx, pad)),
                                RdTile(Icons.clear_all, '清空布局', () async {
                                  if (await _confirmLayout(
                                      ctx, '清空布局？', '双击系统返回键后，仍可编辑或恢复布局。'))
                                    await pad.saveLayout(ControlLayout(),
                                        reset: true);
                                })
                              ]),
                            if (tab == 2 && panel != null)
                              RdSection('组合外观', [
                                slider(
                                    '按键大小',
                                    32,
                                    64,
                                    style['size'] ?? pad.buttonSize,
                                    (v) => property('size', v)),
                                slider(
                                    '不透明度',
                                    10,
                                    100,
                                    style['opacity'] ?? pad.defaultOpacity,
                                    (v) => property('opacity', v),
                                    unit: '%'),
                                choice(
                                    '底色',
                                    style['color']?.toString() ?? 'auto',
                                    const {
                                      'auto': '默认',
                                      '4278190080': '纯黑',
                                      '4280040544': '深蓝',
                                      '4281545523': '石墨',
                                      '4282730060': '松绿'
                                    },
                                    (v) => property('color', int.tryParse(v))),
                                for (final e in const {
                                  'border': '边框',
                                  'fade': '指针经过时淡化',
                                  'movable': '自由移动'
                                }.entries)
                                  choice(
                                      e.value,
                                      style[e.key]?.toString() ??
                                          (e.key == 'movable' &&
                                                  movementConflict(
                                                          panel.axis, style) !=
                                                      null
                                              ? 'false'
                                              : 'auto'),
                                      const {
                                        'auto': '跟随默认',
                                        'true': '开启',
                                        'false': '关闭'
                                      }, (v) async {
                                    if (e.key == 'movable' &&
                                        v == 'true' &&
                                        !await _allowMovement(
                                            ctx,
                                            movementConflict(
                                                panel.axis, style))) return;
                                    if (ctx.mounted)
                                      await property(e.key,
                                          v == 'auto' ? null : v == 'true');
                                  }),
                                RdTile(
                                    Icons.restore,
                                    '恢复继承',
                                    () => change((p) => p.style.removeWhere(
                                        (k, _) => const {
                                              'size',
                                              'opacity',
                                              'border',
                                              'color',
                                              'fade',
                                              'movable'
                                            }.contains(k))))
                              ])
                          ]))
                    ]));
              })));
}

Future<void> _layoutOptions(
    BuildContext context, ControlPadSettings pad, bool feedback) async {
  await rdSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
          listenable: pad,
          builder: (ctx, _) {
            Widget toggle(String key, String label, bool fallback) =>
                RdSwitchTile(
                    title: Text(label),
                    value: pad.appearance[key] ?? fallback,
                    onChanged: (v) => pad.updateStyle(key, v));
            Widget distance(String key, String label, int fallback) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: RdSlider(
                    stacked: true,
                    title: label,
                    min: 0,
                    max: 20,
                    unit: 'dp',
                    value: (pad.appearance[key] ?? fallback).toDouble(),
                    onChanged: (v) => pad.updateStyle(key, v.round())));
            return SafeArea(
                top: false,
                child: ListView(shrinkWrap: true, children: [
                  ListTile(
                      title: Text(feedback ? '操作反馈' : '对齐与吸附',
                          style: RdStyle.panelTitle),
                      trailing: const CloseButton()),
                  if (feedback) ...[
                    toggle('pressFeedback', '按下反馈', true),
                    toggle('dragHaptics', '拖动触觉反馈', false),
                    toggle('holdFeedback', '长按状态反馈', true),
                    toggle('holdLabels', '长按显示名称', false)
                  ] else ...[
                    RdSwitchTile(
                        title: const Text('显示对齐辅助线'),
                        value: pad.align,
                        onChanged: pad.setAlign),
                    toggle('magnet', '自动吸附', true),
                    toggle('speedSnap', '快速拖动时减弱吸附', true),
                    toggle('equalSpacing', '等间距对齐', true),
                    toggle('edges', '屏幕边缘吸附', true),
                    distance('snapDistance', '吸附距离', 6),
                    distance('spacing', '最小组件间距', 4),
                    for (final edit in [false, true])
                      ListTile(
                          title: Text(edit ? '编辑时边框' : '拖动边框'),
                          trailing: RdSelect(
                              value: pad.appearance[
                                      edit ? 'editOutline' : 'dragOutline'] ??
                                  (edit ? 'always' : 'contact'),
                              options: const {
                                'off': '关闭',
                                'contact': '仅碰撞时',
                                'snap': '吸附及碰撞时',
                                'always': '始终显示'
                              },
                              onChanged: (v) => pad.updateStyle(
                                  edit ? 'editOutline' : 'dragOutline', v))),
                    RdTile(Icons.line_style_rounded, '边框样式',
                        () => _outlineStyle(ctx, pad))
                  ]
                ]));
          }));
}

Future<void> _outlineStyle(BuildContext context, ControlPadSettings pad) async {
  await rdSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
          listenable: pad,
          builder: (ctx, _) {
            final style = pad.appearance;
            return SafeArea(
                top: false,
                child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      ListTile(
                          title: Text('边框样式', style: RdStyle.panelTitle),
                          trailing: const CloseButton()),
                      ListTile(
                          title: const Text('颜色'),
                          trailing: RdSelect(
                              value:
                                  style['outlineColor']?.toString() ?? 'auto',
                              options: const {
                                'auto': '自动',
                                '4294228319': '琥珀',
                                '4285577727': '浅蓝',
                                '4285127866': '薄荷',
                                '4294967295': '白色'
                              },
                              onChanged: (v) => pad.updateStyle(
                                  'outlineColor', int.tryParse(v)))),
                      RdSlider(
                          stacked: true,
                          title: '透明度',
                          min: 5,
                          max: 100,
                          unit: '%',
                          value: (style['outlineAlpha'] ?? 65).toDouble(),
                          onChanged: (v) => pad.updateStyle('outlineAlpha', v)),
                      RdSlider(
                          stacked: true,
                          title: '宽度',
                          min: .5,
                          max: 4,
                          digits: 1,
                          unit: 'dp',
                          value: (style['outlineWidth'] ?? 1.5).toDouble(),
                          onChanged: (v) => pad.updateStyle('outlineWidth', v)),
                    ]));
          }));
}

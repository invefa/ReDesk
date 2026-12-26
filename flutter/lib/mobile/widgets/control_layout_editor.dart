part of 'session_controls.dart';

String _controlLabel(ControlLayout layout, String command) {
  final id = ControlLayout.target(command);
  if (id == null)
    return stateActions[command] ??
        layoutCommands[command] ??
        _labels[command] ??
        command;
  final verb = const {
    'show': '展开',
    'hide': '收起',
    'toggle': '切换'
  }[command.split(':').first];
  return '$verb · ${layout.panel(id)?.name}';
}

Future<bool> _confirmLayout(
        BuildContext context, String title, String message) async =>
    rdConfirm(context, title, message,
        danger: title.startsWith('清空') || title.startsWith('删除'));
Future<void> restoreControlLayout(
    BuildContext context, ControlPadSettings pad) async {
  if (await _confirmLayout(context, '恢复默认布局？', '当前控制组件将替换为默认工具栏。'))
    await pad.saveLayout(ControlLayout.standard(), reset: true);
}

Future<bool> previewLayoutPreset(BuildContext context,
    ControlPadSettings source, String name, ControlLayout layout,
    {bool readOnly = false}) async {
  final model = _groupDraft(source)..layout = layout.copy();
  final current = _groupDraft(source);
  var wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  var compare = false;
  final result = await rdSheet<bool>(
      context: context,
      kind: RdSheetKind.editor,
      heightId: 'preset-preview',
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            final screen = MediaQuery.sizeOf(ctx);
            final size = wide
                ? Size(screen.longestSide, screen.shortestSide)
                : Size(screen.shortestSide, screen.longestSide);
            return SafeArea(
                top: false,
                child: Column(children: [
                  Row(children: [
                    CloseButton(onPressed: () => Navigator.pop(ctx)),
                    Expanded(
                        child: Text(compare ? '当前布局' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RdStyle.panelTitle)),
                    IconButton(
                        tooltip: rdText('切换预览方向'),
                        onPressed: () => update(() => wide = !wide),
                        icon: const Icon(Icons.screen_rotation_outlined))
                  ]),
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: FittedBox(
                              fit: BoxFit.contain,
                              child: SizedBox.fromSize(
                                  size: size,
                                  child: MediaQuery(
                                      data: MediaQuery.of(ctx).copyWith(
                                          size: size,
                                          padding: EdgeInsets.zero,
                                          viewInsets: EdgeInsets.zero),
                                      child: RdPreviewFrame(
                                          child: Stack(children: [
                                        FloatingControlPad.preview(
                                            key: ValueKey((compare, wide)),
                                            settings: compare ? current : model,
                                            trace: (_) {})
                                      ]))))))),
                  Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Listener(
                                onPointerDown: (_) =>
                                    update(() => compare = true),
                                onPointerUp: (_) =>
                                    update(() => compare = false),
                                onPointerCancel: (_) =>
                                    update(() => compare = false),
                                child: Padding(
                                    padding: EdgeInsets.all(12),
                                    child: Text(rdText('按住对比')))),
                            if (readOnly)
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(rdText('完成')))
                            else
                              FilledButton(
                                  onPressed: compare
                                      ? null
                                      : () => Navigator.pop(ctx, true),
                                  child: Text(rdText('应用布局')))
                          ]))
                ]));
          }));
  return result == true;
}

Widget _libraryItem(BuildContext context, ControlPadSettings pad, String name,
    {required bool component}) {
  final snapshot =
      component ? pad.componentPreset(name) : pad.layoutPreset(name);
  final names = component ? pad.componentPresets : pad.layoutPresets;
  Future<void> use() async {
    if (component) {
      await pad.insertComponent(name);
      if (context.mounted)
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(rdText('已添加到当前布局'))));
    } else if (await previewLayoutPreset(context, pad, name, snapshot)) {
      await pad.applyPreset(name);
    }
  }

  return ListTile(
      dense: true,
      leading: Icon(
          component ? Icons.widgets_outlined : Icons.dashboard_outlined,
          size: 22,
          color: Theme.of(context).colorScheme.primary),
      title: Text(name, overflow: TextOverflow.ellipsis),
      subtitle: Text(_summary(snapshot)),
      onTap: use,
      trailing: RdMenu.button(context,
          itemBuilder: (ctx) => [
                RdMenu.option(ctx, 'use', component ? '添加到布局' : '应用布局'),
                RdMenu.option(ctx, 'share', '查看与分享'),
                RdMenu.option(ctx, 'rename', '重命名'),
                RdMenu.option(ctx, 'copy', '创建副本'),
                if (!component) RdMenu.option(ctx, 'update', '用当前布局更新'),
                RdMenu.option(ctx, 'delete', '删除', danger: true),
              ],
          onSelected: (action) async {
            if (action == 'share')
              return _viewDefinition(
                  context, ControlShare(name, snapshot, component: component));
            if (action == 'use') return use();
            if (action == 'delete') {
              if (await _confirmLayout(context, '删除「$name」？', '当前布局中的组件会保留。')) {
                if (component) {
                  await pad.saveComponent(name, null);
                } else {
                  await pad.storePreset(name, null);
                }
              }
              return;
            }
            if (action == 'update') {
              if (await _confirmLayout(context, '更新「$name」？', '用当前布局覆盖这个预设。'))
                await pad.storePreset(name, pad.layout);
              return;
            }
            final copy = action == 'copy';
            var next = copy ? '$name 副本' : name;
            final target = await showDialog<String>(
                context: context,
                builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
                      final duplicate = names.contains(next);
                      return AlertDialog(
                          scrollable: true,
                          title: Text(copy ? '创建副本' : '重命名'),
                          content: RdInput(
                              initialValue: next,
                              autofocus: true,
                              maxLength: 48,
                              error: duplicate && next != name ? '名称已存在' : null,
                              onChanged: (v) => update(() => next = v.trim())),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(rdText('取消'))),
                            TextButton(
                                onPressed: duplicate || next.isEmpty
                                    ? null
                                    : () => Navigator.pop(ctx, next),
                                child: Text(rdText('保存')))
                          ]);
                    }));
            if (target != null)
              await pad.renamePreset(name, target,
                  component: component, copy: copy);
          }));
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
                  title: Text(rdText('保存为布局预设')),
                  content: RdInput(
                      autofocus: true,
                      maxLength: 32,
                      hint: '预设名称',
                      onChanged: (v) => refresh(() => name = v.trim()),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
                      }),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(rdText('取消'))),
                    FilledButton(
                        onPressed: name.isEmpty
                            ? null
                            : () => Navigator.pop(ctx, name),
                        child: Text(rdText('保存')))
                  ])));
  if (result == null || !context.mounted) return;
  if (pad.layoutPresets.contains(result) &&
      !await _confirmLayout(context, '覆盖同名布局预设？', '已保存的「' + result + '」将被替换。'))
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
              title: Text(rdText('保存为组件预设')),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                    initialValue: name,
                    autofocus: true,
                    maxLength: 40,
                    onChanged: (v) => name = v.trim(),
                    decoration: const InputDecoration(hintText: '预设名称')),
                if (snapshot.panels.length > (source.panel(id) == null ? 0 : 1))
                  Text(rdText('关联的组合将一起保存。'))
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text(rdText('取消'))),
                FilledButton(
                    onPressed: () {
                      if (name.isNotEmpty) Navigator.pop(dialog, name);
                    },
                    child: Text(rdText('保存')))
              ]));
  if (result == null || !context.mounted) return;
  if (pad.componentPresets.contains(result) &&
      !await _confirmLayout(context, '覆盖同名组件预设？', '已保存的「' + result + '」将被替换。'))
    return;
  await pad.saveComponent(result, snapshot);
}

Future<void> _editGroup(
    BuildContext context, ControlPadSettings pad, FFI? ffi, int id) async {
  final draft = _groupDraft(pad);
  await draft.setLocked(false);
  if (!context.mounted) return;
  await _layoutEditor(context, draft, ffi, panelId: id, createInto: pad);
}

ControlPadSettings _groupDraft(ControlPadSettings pad) => ControlPadSettings()
  ..layout = pad.layout.copy()
  ..defaultMovement = pad.defaultMovement
  ..buttonSize = pad.buttonSize
  ..defaultOpacity = pad.defaultOpacity
  ..appearance = {...pad.appearance};

Map<String, String> _inputModes(bool foldable) => {
      'keep': '保持原状',
      if (foldable) 'fold': '临时折叠',
      'hide': '临时隐藏',
      if (foldable) 'separate': '独立记忆',
    };

Future<void> _inputLayout(BuildContext context, ControlPadSettings pad) async {
  await rdSheet<void>(
      context: context,
      kind: RdSheetKind.settings,
      heightId: 'keyboard-avoidance',
      builder: (ctx) => ListenableBuilder(
          listenable: pad,
          builder: (ctx, _) => SafeArea(
              top: false,
              child: SingleChildScrollView(
                  child: Column(children: [
                RdSection('位置与避让', [
                  RdSwitchTile(
                      title: Text(rdText('避让浮动键盘')),
                      value: pad.avoidInput,
                      onChanged: (v) => pad.updateStyle('avoidInput', v)),
                  RdSwitchTile(
                      title: Text(rdText('优先保留未遮挡的位置')),
                      value: pad.appearance['keepOrder'] != false,
                      onChanged: (v) => pad.updateStyle('keepOrder', v)),
                  RdSliderTile(
                      title: '键盘间距',
                      min: 0,
                      max: 40,
                      unit: 'dp',
                      value: pad.inputGap,
                      onChanged: (v) => pad.updateStyle('inputGap', v.round())),
                  for (final item in {
                    'toolbarInput': '工具栏',
                    'groupInput': '其他组合组件'
                  }.entries)
                    RdSelectTile(
                        title: item.value,
                        value: pad.appearance[item.key] ??
                            (item.key == 'toolbarInput' ? 'fold' : 'keep'),
                        options: _inputModes(true),
                        onChanged: (v) => pad.updateStyle(item.key, v)),
                ]),
                RdSection('输入时的布局', [
                  RdSwitchTile(
                      title: Text(rdText('记住键盘打开时的位置')),
                      value: pad.rememberInput,
                      onChanged: (v) => pad.updateStyle('rememberInput', v)),
                  if (pad.rememberInput)
                    RdTile(Icons.open_with, '模拟键盘编辑',
                        () => _simulateInput(ctx, pad)),
                  RdTile(Icons.restore, '重置输入布局', () async {
                    if (await _confirmLayout(
                        ctx, '重置输入布局？', '清除横竖屏的输入位置和展开状态。'))
                      await pad.resetInputPositions();
                  }),
                ])
              ])))));
}

Future<void> _simulateInput(
    BuildContext context, ControlPadSettings pad) async {
  final draft = _groupDraft(pad);
  var wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  var percent = 40.0;
  await draft.setLocked(false);
  if (!context.mounted) return;
  final save = await rdSheet<bool>(
      context: context,
      kind: RdSheetKind.editor,
      heightId: 'typing-layout',
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => ListenableBuilder(
              listenable: draft,
              builder: (ctx, _) {
                final screen = MediaQuery.sizeOf(ctx);
                final size = wide
                    ? Size(screen.longestSide, screen.shortestSide)
                    : Size(screen.shortestSide, screen.longestSide);
                final covered = size.height * percent / 100;
                final inset = EdgeInsets.only(bottom: covered + draft.inputGap);
                return SafeArea(
                    top: false,
                    child: Column(children: [
                      Row(children: [
                        CloseButton(onPressed: () => Navigator.pop(ctx)),
                        IconButton(
                            tooltip: rdText('切换预览方向'),
                            icon: const Icon(Icons.screen_rotation_outlined),
                            onPressed: () => update(() => wide = !wide)),
                        IconButton(
                            tooltip: rdText('撤销'),
                            icon: const Icon(Icons.undo),
                            onPressed:
                                draft.canRewind ? () => draft.rewind() : null),
                        IconButton(
                            tooltip: rdText('重置当前方向'),
                            icon: const Icon(Icons.restore),
                            onPressed: () =>
                                draft.resetInputPositions(wide: wide)),
                        const Spacer(),
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(rdText('保存'))),
                      ]),
                      Expanded(
                          child: FittedBox(
                              child: SizedBox.fromSize(
                                  size: size,
                                  child: MediaQuery(
                                      data: MediaQuery.of(ctx).copyWith(
                                          size: size,
                                          padding: EdgeInsets.zero,
                                          viewInsets: EdgeInsets.zero),
                                      child: RdPreviewFrame(
                                          child: Stack(children: [
                                        Positioned.fill(
                                            bottom: inset.bottom,
                                            child: Stack(children: [
                                              FloatingControlPad.preview(
                                                  settings: draft,
                                                  collapse: true,
                                                  inputInsets: inset,
                                                  onEdit: (id) async {
                                                    if (await _confirmLayout(
                                                        ctx,
                                                        '重置当前位置？',
                                                        '恢复此组件在当前方向的自动避让。'))
                                                      await draft
                                                          .resetInputPositions(
                                                              wide: wide,
                                                              component: draft
                                                                      .layout
                                                                      .owner(id)
                                                                      ?.id ??
                                                                  id);
                                                  })
                                            ])),
                                        Positioned(
                                            bottom: 0,
                                            left: 0,
                                            right: 0,
                                            height: covered,
                                            child: ColoredBox(
                                                color: Theme.of(ctx)
                                                    .colorScheme
                                                    .surfaceContainerHighest,
                                                child: const Center(
                                                    child: Icon(Icons
                                                        .keyboard_outlined))))
                                      ])))))),
                      RdSliderTile(
                          title: '键盘占比',
                          min: 20,
                          max: 65,
                          unit: '%',
                          value: percent,
                          onChanged: (v) => update(() => percent = v))
                    ]));
              })));
  if (save == true) await pad.saveLayout(draft.layout.copy());
}

Future<void> _layoutEditor(
    BuildContext context, ControlPadSettings pad, FFI? ffi,
    {int? panelId, ControlPadSettings? createInto, int initialTab = 0}) async {
  final existing = panelId != null && createInto?.layout.panel(panelId) != null;
  // A slider can notify on every frame. Reuse the encoded layout until it changes.
  ControlLayout? cachedLayout;
  String? encodedLayout;
  String snapshot() {
    if (!identical(cachedLayout, pad.layout)) {
      cachedLayout = pad.layout;
      encodedLayout = jsonEncode(pad.layout);
    }
    return encodedLayout!;
  }

  var tab = initialTab;
  await rdSheet<void>(
      context: context,
      kind: RdSheetKind.settings,
      heightId: panelId == null ? 'control-layout' : 'control-group',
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
                final ids = panel == null
                    ? layout.componentIds
                    : keys.map((k) => k.id).toList();
                final wide =
                    MediaQuery.orientationOf(ctx) == Orientation.landscape;
                Future<void> add() async {
                  final command = await _chooseAction(ctx,
                      keyboard: false, grouped: panel != null, layout: layout);
                  if (command != null && ctx.mounted)
                    await editControlKey(ctx, pad, null,
                        initial: command, panelId: panelId);
                }

                Future<void> change(void Function(ControlPanel) update) {
                  final next = pad.layout.copy();
                  update(next.panel(panelId!)!);
                  return pad.saveLayout(next);
                }

                Future<void> childEditor(BuildContext anchor) async {
                  const kinds = {
                    'horizontal': '条状',
                    'grid': '网格',
                    'fan': '扇形',
                    'ring': '环形',
                    'stack': '堆叠'
                  };
                  final axis =
                      await rdAnchoredChoice(anchor, kinds, selected: '');
                  if (axis == null || !ctx.mounted) return;
                  final draft = _groupDraft(pad);
                  final child =
                      draft.layout.addChild(panelId!, axis, kinds[axis]!);
                  await draft.setLocked(false);
                  if (!ctx.mounted) return;
                  await _layoutEditor(ctx, draft, ffi,
                      panelId: child.id, createInto: pad);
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
                                    child: Text(rdText('取消'))),
                                FilledButton(
                                    onPressed: () {
                                      if (name.trim().isNotEmpty)
                                        Navigator.pop(d, name.trim());
                                    },
                                    child: Text(rdText('确定')))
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
                  if (ctx.mounted) await _editGroup(ctx, pad, ffi, id);
                }

                Future<void> catalog() async {
                  var repeat = false;
                  await rdSheet<void>(
                      context: ctx,
                      kind: RdSheetKind.settings,
                      heightId: 'component-catalog',
                      builder: (sheet) => ListenableBuilder(
                          listenable: pad,
                          builder: (sheet, _) {
                            final layout = pad.layout;
                            Future<void> insert(Future<void> operation) async {
                              await operation;
                              if (!repeat && sheet.mounted)
                                Navigator.pop(sheet);
                            }

                            return SafeArea(
                                child: ListView(children: [
                              ListTile(
                                  title: Text(rdText('添加组件')),
                                  trailing: CloseButton()),
                              StatefulBuilder(
                                  builder: (_, update) => RdSwitchTile(
                                      title: Text(rdText('连续添加')),
                                      value: repeat,
                                      onChanged: (v) =>
                                          update(() => repeat = v))),
                              GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisCount: 3,
                                  childAspectRatio: 1.55,
                                  children: [
                                    for (final item in const [
                                      ('key', '按钮', Icons.touch_app_outlined),
                                      ('slider', '滑轨', Icons.tune),
                                      ('touchArea', '触控区', Icons.touch_app),
                                      (
                                        'horizontal',
                                        '条状',
                                        Icons.view_week_outlined
                                      ),
                                      ('grid', '网格', Icons.grid_view),
                                      ('stack', '堆叠', Icons.layers_outlined),
                                      ('fan', '扇形', Icons.pie_chart_outline),
                                      ('ring', '环形', Icons.donut_large),
                                      ('cross', '方向键', Icons.control_camera),
                                      (
                                        'segments',
                                        '分段',
                                        Icons.view_column_outlined
                                      )
                                    ])
                                      InkWell(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          onTap: () async {
                                            if (standaloneControl(item.$1)) {
                                              if (!repeat) Navigator.pop(sheet);
                                              await editControlKey(
                                                  ctx, pad, null,
                                                  initial: item.$1);
                                              return;
                                            }
                                            if (item.$1 == 'key') {
                                              if (!repeat) Navigator.pop(sheet);
                                              await add();
                                              return;
                                            }
                                            final draft = _groupDraft(pad);
                                            final id = draft.layout.nextId;
                                            if (item.$1 == 'cross') {
                                              draft.layout.addDirectionalPad();
                                            } else {
                                              draft.layout.panels.add(
                                                  ControlPanel(id, item.$2,
                                                      axis: item.$1,
                                                      visible: {
                                                        'stack',
                                                        'cross',
                                                        'segments'
                                                      }.contains(item.$1),
                                                      style: item.$1 == 'stack'
                                                          ? {
                                                              'stackEffect':
                                                                  'shift'
                                                            }
                                                          : {},
                                                      foldable: !{
                                                        'stack',
                                                        'cross',
                                                        'segments'
                                                      }.contains(item.$1),
                                                      keys: []));
                                            }
                                            await draft.setLocked(false);
                                            if (!sheet.mounted) return;
                                            await _layoutEditor(
                                                sheet, draft, null,
                                                panelId: id, createInto: pad);
                                            if (!repeat &&
                                                sheet.mounted &&
                                                pad.layout.panel(id) != null)
                                              Navigator.pop(sheet);
                                          },
                                          child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(item.$3),
                                                Text(item.$2)
                                              ]))
                                  ]),
                              RdSection('内置组件', [
                                RdTile(Icons.swap_vert, '滚轮', () async {
                                  if (!repeat) Navigator.pop(sheet);
                                  await editControlKey(ctx, pad, null,
                                      initial: 'wheel');
                                }),
                                RdTile(
                                    Icons.pie_chart_outline,
                                    '角落快捷菜单',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addCornerFan()))),
                                RdTile(
                                    Icons.control_camera,
                                    '添加方向键',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addDirectionalPad()))),
                                RdTile(Icons.content_paste_outlined,
                                    '复制与粘贴 · 状态联动', () async {
                                  final draft = _groupDraft(pad);
                                  final id = draft.layout.nextId;
                                  draft.layout.addClipboardPair();
                                  await draft.setLocked(false);
                                  if (!sheet.mounted) return;
                                  await _layoutEditor(sheet, draft, null,
                                      panelId: id, createInto: pad);
                                  if (!repeat &&
                                      sheet.mounted &&
                                      pad.layout.panel(id) != null)
                                    Navigator.pop(sheet);
                                }),
                                RdTile(
                                    Icons.layers_outlined,
                                    '添加堆叠编辑键',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addEditingStack()))),
                                RdTile(
                                    Icons.view_column_outlined,
                                    '添加分段鼠标三键',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addMouseGroup()))),
                                RdTile(
                                    Icons.view_week_outlined,
                                    '添加工具栏',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addToolbar()))),
                                RdTile(
                                    Icons.mouse_outlined,
                                    '添加鼠标组件',
                                    () => insert(pad.saveLayout(
                                        layout.copy()..addMouse()))),
                              ]),
                              if (pad.componentPresets.isNotEmpty)
                                RdSection('组件预设', [
                                  for (final name in pad.componentPresets)
                                    ListTile(
                                        leading: TextButton(
                                            onPressed: () => insert(
                                                pad.insertComponent(name)),
                                            child: Text(rdText('添加'))),
                                        subtitle: Text(_summary(
                                            pad.componentPreset(name))),
                                        title: Text(name,
                                            overflow: TextOverflow.ellipsis),
                                        onTap: () =>
                                            insert(pad.insertComponent(name)),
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
                            ]));
                          }));
                }

                Widget slider(String title, double min, double max, num value,
                        ValueChanged<int> write,
                        {String unit = 'dp', VoidCallback? onReset}) =>
                    RdSliderTile(
                        onReset: onReset,
                        title: title,
                        min: min,
                        max: max,
                        unit: unit,
                        value: value.toDouble(),
                        onChanged: (v) => write(v.round()));
                Widget choice(
                        String title,
                        String value,
                        Map<String, String> options,
                        ValueChanged<String> write) =>
                    RdSelectTile(
                        title: title,
                        value: value,
                        options: options,
                        onChanged: write);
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
                Widget previewGroup(ControlPanel group, Widget fields) {
                  // Preview one group in isolation. Other groups are only link targets.
                  final copy = ControlPanel(group.id, group.name,
                      axis: group.axis,
                      foldable: group.foldable,
                      gap: group.gap,
                      visible: true,
                      portrait: group.axis == 'fan'
                          ? group.portrait
                          : const Offset(.5, .5),
                      landscape: group.axis == 'fan'
                          ? group.landscape
                          : const Offset(.5, .5),
                      style: {
                        ...group.style,
                        'movable': false
                      },
                      keys: [
                        for (final k in group.keys)
                          ControlKey(k.id, k.command, style: {...k.style})
                      ]);
                  final model = ControlPadSettings()
                    ..layout = ControlLayout(panels: [
                      copy,
                      for (final p in layout.panels)
                        if (p.id != group.id)
                          ControlPanel(p.id, p.name,
                              visible: false, foldable: false)
                    ])
                    ..appearance = pad.appearance
                    ..buttonSize = pad.buttonSize
                    ..defaultOpacity = pad.defaultOpacity;
                  final height = switch (group.axis) {
                    'stack' => 146.0,
                    'ring' || 'fan' => 260.0,
                    'cross' || 'grid' || 'vertical' => 196.0,
                    _ => 88.0
                  };
                  return _ControlPreview(
                      fields: fields,
                      height: height,
                      trial: group.axis != 'stack' &&
                              group.keys.any((k) => k.style['program'] != null)
                          ? (trace) => Stack(children: [
                                FloatingControlPad.preview(
                                    settings: model, trace: trace)
                              ])
                          : null,
                      child: group.keys.isEmpty
                          ? Center(
                              child: TextButton.icon(
                                  onPressed: add,
                                  icon: const Icon(Icons.add),
                                  label: Text(rdText('添加成员'))))
                          : Stack(children: [
                              Builder(
                                  builder: (previewContext) =>
                                      FloatingControlPad.preview(
                                          key: previewContext
                                              .findAncestorStateOfType<
                                                  _ControlPreviewState>()
                                              ?.player,
                                          settings: model,
                                          onEdit: (id) {
                                            final child =
                                                layout.childOf(layout.key(id));
                                            if (child != null) {
                                              _editGroup(
                                                  ctx, pad, ffi, child.id);
                                            } else {
                                              editControlKey(ctx, pad, id);
                                            }
                                          }))
                            ]));
                }

                return SizedBox(
                    height: double.infinity,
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
                                child: Text(
                                    panel == null
                                        ? rdText('控制布局')
                                        : panel.name == '工具栏' &&
                                                panel.style
                                                    .containsKey('barMask')
                                            ? rdText(panel.name)
                                            : panel.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RdStyle.panelTitle)),
                            if (panel == null)
                              RdRecovery('控制布局', {
                                for (final component in [false, true])
                                  (component ? '组件预设' : '布局预设'): RdSettingValue(
                                      () => pad.presetSnapshot(
                                          component: component),
                                      (v) => pad.restorePresets(v,
                                          component: component),
                                      hasDefault: false),
                                '外观预设': RdSettingValue(
                                    () => jsonEncode(
                                        pad.appearance['appearancePresets']),
                                    (v) => pad.updateStyle(
                                        'appearancePresets', jsonDecode(v)),
                                    hasDefault: false),
                                '组件与位置': RdSettingValue(
                                    snapshot,
                                    (v) => pad.saveLayout(
                                        ControlLayout.decode(v),
                                        reset: true),
                                    hasDefault: false),
                                '大小': RdSettingValue(() => pad.buttonSize,
                                    (v) => pad.setButtonSize(v),
                                    initial:
                                        ControlPadSettings.defaultButtonSize),
                                '不透明度': RdSettingValue(() => pad.defaultOpacity,
                                    (v) => pad.setDefaultOpacity(v),
                                    initial: 100),
                                '默认移动方式': RdSettingValue(
                                    () => pad.defaultMovement,
                                    (v) => pad.setDefaultMovement(v),
                                    initial: 'Y'),
                                '指针经过': RdSettingValue(
                                    () => pad.overlayBehavior,
                                    (v) => pad.setOverlayBehavior(v),
                                    initial: 'fade'),
                                '淡化后不透明度': RdSettingValue.style(pad, 'alpha'),
                                '感应距离': RdSettingValue.style(pad, 'fadeRadius'),
                                '边框': RdSettingValue.effect('pad'),
                              }, sources: [
                                pad,
                                rdEffects
                              ]),
                            if (createInto != null && !pad.locked) ...[
                              IconButton(
                                  tooltip: rdText('撤销'),
                                  icon: const Icon(Icons.undo, size: 18),
                                  onPressed: pad.canRewind
                                      ? () => pad.rewind()
                                      : null),
                              IconButton(
                                  tooltip: rdText('重做'),
                                  icon: const Icon(Icons.redo, size: 18),
                                  onPressed: pad.canRedo
                                      ? () => pad.rewind(redo: true)
                                      : null)
                            ],
                            if (panel != null)
                              IconButton(
                                  tooltip: rdText('重命名'),
                                  onPressed: rename,
                                  icon: const Icon(Icons.edit_outlined,
                                      size: 19)),
                            TextButton(
                                onPressed: panel != null && panel.keys.isEmpty
                                    ? null
                                    : () async {
                                        if (createInto != null) {
                                          await createInto
                                              .saveLayout(layout.copy());
                                        }
                                        if (ctx.mounted) Navigator.pop(ctx);
                                      },
                                child: Text(rdText(createInto == null
                                    ? '完成'
                                    : existing
                                        ? '保存'
                                        : '创建')))
                          ])),
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: RdStyle.pageInset),
                          child: RdSegments(
                              options: (panel == null
                                      ? const ['组件', '默认设置', '预设库']
                                      : const ['成员', '排列与行为', '外观'])
                                  .map(rdText)
                                  .toList(),
                              index: tab,
                              select: (v) => refresh(() => tab = v))),
                      Expanded(child: Builder(builder: (ctx) {
                        final fields = ListView(
                            key: PageStorageKey('layout-$panelId-$tab'),
                            cacheExtent: 900,
                            padding: EdgeInsets.only(
                                top: 6,
                                bottom: MediaQuery.paddingOf(ctx).bottom + 12),
                            children: [
                              if (tab == 0) ...[
                                if (panel == null) ...[
                                  if (ffi != null)
                                    RdSection('当前会话', [
                                      RdTile(Icons.open_with,
                                          pad.locked ? '编辑布局' : '继续编辑布局', () {
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        final route = ModalRoute.of(ctx);
                                        Navigator.pop(ctx);
                                        route?.completed.then((_) {
                                          if (context.mounted)
                                            pad.setLocked(false);
                                        });
                                      }),
                                      RdSwitchTile(
                                          title: Text(rdText('此设备独立设置')),
                                          value: OperationPreferences
                                              .instance.independent,
                                          onChanged: (on) async {
                                            if (on ||
                                                await _confirmLayout(
                                                    ctx,
                                                    '恢复全局设置？',
                                                    '将清除此设备独立保存的布局、键盘和手势设置。'))
                                              await OperationPreferences
                                                  .instance
                                                  .toggle(on);
                                          }),
                                      RdSwitchTile(
                                          title: Text(rdText('触控模式')),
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
                                RdSection(
                                    panel == null
                                        ? rdText('控制组件') +
                                            ' · ' +
                                            ids.length.toString()
                                        : '成员',
                                    [
                                      if (ids.isNotEmpty)
                                        ReorderableListView.builder(
                                            shrinkWrap: true,
                                            physics:
                                                const NeverScrollableScrollPhysics(),
                                            buildDefaultDragHandles: false,
                                            itemCount: ids.length,
                                            onReorder: (from, to) {
                                              final next = layout.copy();
                                              if (panel == null) {
                                                next.reorderComponent(from, to);
                                              } else {
                                                final list =
                                                    next.panel(panel.id)!.keys;
                                                list.insert(
                                                    to > from ? to - 1 : to,
                                                    list.removeAt(from));
                                              }
                                              pad.saveLayout(next);
                                            },
                                            itemBuilder: (ctx, i) {
                                              final group =
                                                  layout.panel(ids[i]);
                                              if (group != null) {
                                                return ListTile(
                                                  key: ValueKey(group.id),
                                                  dense: true,
                                                  leading: Icon(
                                                      switch (group.axis) {
                                                        'stack' =>
                                                          Icons.layers_outlined,
                                                        'fan' => Icons
                                                            .pie_chart_outline,
                                                        'ring' =>
                                                          Icons.donut_large,
                                                        'grid' =>
                                                          Icons.grid_view,
                                                        'cross' =>
                                                          Icons.control_camera,
                                                        _ => Icons
                                                            .view_week_outlined
                                                      },
                                                      size: 20),
                                                  title: Text(group.name ==
                                                              '工具栏' &&
                                                          group.style
                                                              .containsKey(
                                                                  'barMask')
                                                      ? rdText(group.name)
                                                      : group.name),
                                                  subtitle: Text(rdEnglish
                                                      ? (group.axis == 'stack'
                                                              ? 'Stack'
                                                              : 'Group') +
                                                          ' · ' +
                                                          group.keys.length
                                                              .toString()
                                                      : '${group.axis == "stack" ? "堆叠" : "组合"} · ${group.keys.length} 项'),
                                                  trailing:
                                                      ReorderableDragStartListener(
                                                          index: i,
                                                          child: const Padding(
                                                              padding:
                                                                  EdgeInsets
                                                                      .all(8),
                                                              child: Icon(
                                                                  Icons
                                                                      .drag_handle,
                                                                  size: 20))),
                                                  onTap: () => _editGroup(
                                                      ctx, pad, ffi, group.id),
                                                );
                                              }
                                              final k = layout.key(ids[i]);
                                              final child = layout.childOf(k);
                                              if (child != null)
                                                return ListTile(
                                                    key: ValueKey(k.id),
                                                    dense: true,
                                                    leading: const Icon(
                                                        Icons.folder_open,
                                                        size: 20),
                                                    title: Text(child.name),
                                                    subtitle: Text(
                                                        rdText('子组合') +
                                                            ' · ' +
                                                            child.keys.length
                                                                .toString() +
                                                            ' 项'),
                                                    trailing:
                                                        ReorderableDragStartListener(
                                                            index: i,
                                                            child: const Padding(
                                                                padding:
                                                                    EdgeInsets
                                                                        .all(8),
                                                                child: Icon(
                                                                    Icons
                                                                        .drag_handle,
                                                                    size: 20))),
                                                    onTap: () => _editGroup(
                                                        ctx, pad, ffi, child.id));
                                              return ListTile(
                                                  key: ValueKey(k.id),
                                                  dense: true,
                                                  leading: Icon(
                                                      padIcons[k.style['icon']] ??
                                                          layoutIcons[
                                                              k.command] ??
                                                          sessionActions[k.command]
                                                              ?.icon ??
                                                          Icons
                                                              .touch_app_outlined,
                                                      size: 20),
                                                  title: Text(k.style['label'] ?? _controlLabel(layout, k.command),
                                                      style: const TextStyle(
                                                          fontSize: 14)),
                                                  trailing: ReorderableDragStartListener(
                                                      index: i,
                                                      child: const Padding(
                                                          padding:
                                                              EdgeInsets.all(8),
                                                          child: Icon(
                                                              Icons.drag_handle,
                                                              size: 20))),
                                                  onTap: () =>
                                                      editControlKey(ctx, pad, k.id));
                                            }),
                                      if (panel != null)
                                        RdTile(Icons.add, '添加成员', add),
                                      if (panel != null)
                                        Builder(
                                            builder: (anchor) => RdTile(
                                                Icons
                                                    .create_new_folder_outlined,
                                                '添加子组合',
                                                () => childEditor(anchor)))
                                    ],
                                    actions: panel == null
                                        ? IconButton(
                                            tooltip: rdText('添加组件'),
                                            icon: const Icon(Icons.add),
                                            onPressed: catalog)
                                        : null),
                                if (panel == null)
                                  RdSection('位置', [
                                    if (ids.isNotEmpty)
                                      RdTile(
                                          Icons.dashboard_customize_outlined,
                                          '自动排列',
                                          () => showAutoArrange(ctx, pad)),
                                    RdTile(
                                        Icons.align_horizontal_center,
                                        '对齐与吸附',
                                        () => _layoutOptions(ctx, pad, false)),
                                    RdTile(Icons.touch_app_outlined, '操作反馈',
                                        () => _layoutOptions(ctx, pad, true)),
                                    RdTile(
                                        Icons.restart_alt,
                                        wide ? '重置横屏位置' : '重置竖屏位置',
                                        () => pad.resetPositions(wide))
                                  ])
                                else if (existing)
                                  _ComponentActions(
                                      save: layout.childParents
                                              .containsKey(panel.id)
                                          ? null
                                          : () => _saveComponent(ctx,
                                              createInto!, layout, panel.id),
                                      copy: layout.childParents
                                              .containsKey(panel.id)
                                          ? null
                                          : () async {
                                              final next = layout.copy();
                                              next.duplicatePanel(panel.id);
                                              await createInto!
                                                  .saveLayout(next);
                                              if (ctx.mounted)
                                                Navigator.pop(ctx);
                                            },
                                      remove: () async {
                                        if (await _confirmLayout(ctx, '删除组合？',
                                                '组合内的按键和指向此组合的控制组件将一并删除。') &&
                                            ctx.mounted) {
                                          final destination = createInto!;
                                          await destination.saveLayout(
                                              destination.layout.copy()
                                                ..removePanel(panel.id));
                                          if (ctx.mounted) Navigator.pop(ctx);
                                        }
                                      })
                              ],
                              if (tab == 1 && panel == null) ...[
                                RdSection('操作', [
                                  RdTile(Icons.keyboard_outlined, '位置与避让',
                                      () => _inputLayout(ctx, pad)),
                                  RdTile(
                                      Icons.touch_app_outlined,
                                      '画面手势',
                                      () => Navigator.push(
                                          ctx,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  const ScreenBindingsPage())))
                                ]),
                                RdSection('组件默认值', [
                                  slider('大小', 32, 64, pad.buttonSize,
                                      pad.setButtonSize,
                                      onReset: () => pad.setButtonSize(
                                          ControlPadSettings
                                              .defaultButtonSize)),
                                  slider('不透明度', 10, 100, pad.defaultOpacity,
                                      pad.setDefaultOpacity,
                                      onReset: () => pad.setDefaultOpacity(100),
                                      unit: '%'),
                                  ListTile(
                                      title: Text(rdText('边框')),
                                      trailing: RdFrameChoice('pad')),
                                  choice('默认移动方式', pad.defaultMovement,
                                      movementModes, pad.setDefaultMovement)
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
                                        onReset: () =>
                                            pad.updateStyle('alpha', null),
                                        unit: '%'),
                                    slider('感应距离', 0, 64, pad.fadeRadius,
                                        (v) => pad.updateStyle('fadeRadius', v),
                                        onReset: () =>
                                            pad.updateStyle('fadeRadius', null))
                                  ]
                                ])
                              ],
                              if (tab == 1 && panel != null) ...[
                                RdSection('排列', [
                                  RdArrangementPicker(
                                      panel.axis,
                                      (v) => change((p) {
                                            p.rearrange(v,
                                                nested: layout.childParents
                                                    .containsKey(p.id));
                                          })),
                                  AnimatedSize(
                                      duration: rdEffects.time(200),
                                      alignment: Alignment.topCenter,
                                      curve: Curves.easeOutCubic,
                                      child: TweenAnimationBuilder<double>(
                                          key: ValueKey(panel.axis),
                                          tween: Tween(begin: 0, end: 1),
                                          duration: rdEffects.time(180),
                                          builder: (_, v, child) =>
                                              Opacity(opacity: v, child: child),
                                          child: Column(children: [
                                            if (panel.axis == 'stack') ...[
                                              choice(
                                                  '切换动效',
                                                  style['stackEffect'] ??
                                                      'draw',
                                                  const {
                                                    'draw': '抽叠',
                                                    'shift': '抽牌',
                                                    'linear': '平移',
                                                    'flip': '翻转',
                                                    'fade': '淡切'
                                                  },
                                                  (v) => property(
                                                      'stackEffect', v)),
                                              choice(
                                                  '堆叠方向',
                                                  style['stackCorner'] ??
                                                      'auto',
                                                  const {
                                                    'auto': '自动',
                                                    'tr': '右上',
                                                    'tl': '左上',
                                                    'br': '右下',
                                                    'bl': '左下'
                                                  },
                                                  (v) => property(
                                                      'stackCorner', v)),
                                              choice(
                                                  '切换方向',
                                                  style['stackAxis'] ??
                                                      (style['stackVertical'] ==
                                                              true
                                                          ? 'y'
                                                          : style['stackEffect'] ==
                                                                      'shift' &&
                                                                  style['stackVertical'] ==
                                                                      null
                                                              ? 'both'
                                                              : 'x'),
                                                  const {
                                                    'x': '水平',
                                                    'y': '垂直',
                                                    'both': '四向',
                                                    'any': '任意方向抽取'
                                                  },
                                                  (v) =>
                                                      property('stackAxis', v)),
                                              choice(
                                                  '展开形态',
                                                  style['browseShape'] ??
                                                      'auto',
                                                  const {
                                                    'auto': '自动',
                                                    'row': '横排',
                                                    'column': '竖排',
                                                    'grid': '网格',
                                                    'fan': '扇形',
                                                    'ring': '环形',
                                                    'stair': '阶梯'
                                                  },
                                                  (v) => property(
                                                      'browseShape', v)),
                                              choice(
                                                  '长按浏览',
                                                  style['stackBrowse'] ??
                                                      'pick',
                                                  const {
                                                    'off': '关闭',
                                                    'pick': '仅切换',
                                                    'both': '切换并执行',
                                                    'run': '仅执行'
                                                  },
                                                  (v) => property(
                                                      'stackBrowse', v)),
                                              if (style['stackBrowse'] != 'off')
                                                RdSwitchTile(
                                                    title:
                                                        Text(rdText('长按候选边框')),
                                                    value: style[
                                                            'browseHighlight'] !=
                                                        false,
                                                    onChanged: (v) => property(
                                                        'browseHighlight', v)),
                                              RdExpandable('stack-feel',
                                                  title:
                                                      Text(rdText('抽叠与展开手感')),
                                                  children: [
                                                    for (final field in const [
                                                      (
                                                        'drawThreshold',
                                                        '切换判定距离',
                                                        15,
                                                        90,
                                                        35,
                                                        '%'
                                                      ),
                                                      (
                                                        'drawGain',
                                                        '跟手比例',
                                                        50,
                                                        150,
                                                        100,
                                                        '%'
                                                      ),
                                                      (
                                                        'drawLimit',
                                                        '最大距离（0 为不限）',
                                                        0,
                                                        600,
                                                        0,
                                                        ' dp'
                                                      ),
                                                      (
                                                        'returnMs',
                                                        '回收时长',
                                                        120,
                                                        500,
                                                        280,
                                                        ' ms'
                                                      ),
                                                      (
                                                        'drawBend',
                                                        '回收弧度',
                                                        0,
                                                        60,
                                                        20,
                                                        '%'
                                                      ),
                                                      (
                                                        'browseGap',
                                                        '逐张间隔',
                                                        0,
                                                        80,
                                                        30,
                                                        ' ms'
                                                      ),
                                                      (
                                                        'browseOpen',
                                                        '展开时长',
                                                        80,
                                                        500,
                                                        240,
                                                        ' ms'
                                                      ),
                                                      (
                                                        'browseClose',
                                                        '收回时长',
                                                        80,
                                                        500,
                                                        200,
                                                        ' ms'
                                                      ),
                                                    ])
                                                      Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      16),
                                                          child: RdSlider(
                                                              stacked: true,
                                                              title: field.$2,
                                                              min: field
                                                                  .$3
                                                                  .toDouble(),
                                                              max: field
                                                                  .$4
                                                                  .toDouble(),
                                                              value: (style[field
                                                                          .$1] ??
                                                                      field.$5)
                                                                  .toDouble(),
                                                              unit: field.$6,
                                                              onChanged: (v) =>
                                                                  property(
                                                                      field.$1,
                                                                      v.round()))),
                                                    RdSwitchTile(
                                                        title: Text(
                                                            rdText('抽取时轻微旋转')),
                                                        value:
                                                            style['drawTilt'] ==
                                                                true,
                                                        onChanged: (v) =>
                                                            property(
                                                                'drawTilt', v))
                                                  ]),
                                              if (const [
                                                'shift',
                                                'linear'
                                              ].contains(
                                                  style['stackEffect'])) ...[
                                                slider(
                                                    '选中放大',
                                                    0,
                                                    20,
                                                    style['stackZoom'] ?? 5,
                                                    (v) => property(
                                                        'stackZoom', v),
                                                    unit: '%'),
                                                if (style['stackEffect'] ==
                                                    'linear')
                                                  choice(
                                                      '平移展开方式',
                                                      style['spread'] ?? 'auto',
                                                      const {
                                                        'auto': '全部展开后收敛',
                                                        'three': '直接展开三个',
                                                        'all': '保持全部展开'
                                                      },
                                                      (v) => property(
                                                          'spread', v)),
                                                slider(
                                                    '切换距离',
                                                    6,
                                                    40,
                                                    style['stepStart'] ?? 12,
                                                    (v) => property(
                                                        'stepStart', v)),
                                                slider(
                                                    '连续切换距离',
                                                    20,
                                                    96,
                                                    style['stepDistance'] ?? 32,
                                                    (v) => property(
                                                        'stepDistance', v)),
                                                slider(
                                                    '切换时长',
                                                    80,
                                                    500,
                                                    style['stepMs'] ??
                                                        (style['stackEffect'] ==
                                                                'linear'
                                                            ? 150
                                                            : 245),
                                                    (v) =>
                                                        property('stepMs', v),
                                                    unit: ' ms'),
                                                RdSwitchTile(
                                                    title:
                                                        Text(rdText('中心指示条')),
                                                    value: style[
                                                            'stackIndicator'] !=
                                                        false,
                                                    onChanged: (v) => property(
                                                        'stackIndicator', v)),
                                              ],
                                              if (const [
                                                'shift',
                                                'linear',
                                                'draw'
                                              ].contains(style['stackEffect'] ??
                                                  'draw'))
                                                RdSwitchTile(
                                                    title:
                                                        Text(rdText('切换强调边框')),
                                                    value: style[
                                                            'stackHighlight'] ==
                                                        true,
                                                    onChanged: (v) => property(
                                                        'stackHighlight', v)),
                                              for (final field in const [
                                                (
                                                  'stackDepth',
                                                  '可见层数',
                                                  1,
                                                  3,
                                                  3,
                                                  ''
                                                ),
                                                (
                                                  'stackGap',
                                                  '层间偏移',
                                                  0,
                                                  8,
                                                  3,
                                                  ' dp'
                                                ),
                                                (
                                                  'stackScale',
                                                  '后层缩放',
                                                  80,
                                                  100,
                                                  94,
                                                  '%'
                                                )
                                              ])
                                                Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 16),
                                                    child: RdSlider(
                                                        stacked: true,
                                                        title: field.$2,
                                                        min:
                                                            field.$3.toDouble(),
                                                        max:
                                                            field.$4.toDouble(),
                                                        value:
                                                            (style[field.$1] ??
                                                                    field.$5)
                                                                .toDouble(),
                                                        unit: field.$6,
                                                        onChanged: (v) =>
                                                            property(field.$1,
                                                                v.round()))),
                                              for (final field in const {
                                                'stackLoop': '循环切换',
                                                'stackReverse': '反转滑动方向',
                                                'stackMark': '位置指示器',
                                                'stackTick': '切换触觉反馈'
                                              }.entries)
                                                RdSwitchTile(
                                                    title: Text(field.value),
                                                    value: style[field.key] ??
                                                        (field.key ==
                                                            'stackLoop'),
                                                    onChanged: (v) =>
                                                        property(field.key, v)),
                                            ],
                                            if (panel.foldable &&
                                                const {
                                                  'auto',
                                                  'horizontal',
                                                  'vertical'
                                                }.contains(panel.axis)) ...[
                                              ListTile(
                                                  title:
                                                      Text(rdText('允许展开的方向')),
                                                  subtitle: Text(
                                                      rdText('单选固定方向，多选自动选择'))),
                                              Builder(builder: (_) {
                                                final mask = style['barMask']
                                                        as int? ??
                                                    (panel.axis == 'vertical'
                                                        ? 68
                                                        : panel.axis ==
                                                                'horizontal'
                                                            ? 17
                                                            : 85);
                                                return RdDirectionPicker(
                                                    mask: mask,
                                                    diagonal: false,
                                                    onChanged: (v) =>
                                                        property('barMask', v));
                                              })
                                            ],
                                          ]))),
                                  slider('按键间距', 0, 16, panel.gap,
                                      (v) => change((p) => p.gap = v)),
                                  if (!layout.childParents
                                      .containsKey(panel.id))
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
                                    panel.axis == 'ring' ||
                                    (panel.axis == 'stack' &&
                                        const ['fan', 'ring']
                                            .contains(style['browseShape']) &&
                                        style['stackBrowse'] != 'off')) ...[
                                  RdSection('展开范围', [
                                    if (panel.axis != 'stack')
                                      RdSwitchTile(
                                          title: Text(rdText('边缘融合')),
                                          value: style['fuse'] == true,
                                          onChanged: (v) =>
                                              property('fuse', v)),
                                    if (panel.axis == 'fan' ||
                                        (panel.axis == 'stack' &&
                                            style['browseShape'] == 'fan')) ...[
                                      if ((style['heading'] ?? -1) >= 0 &&
                                          style['autoArc'] != true)
                                        FanAngleEditor(
                                            heading: style['heading'],
                                            arc: style['arc'] ??
                                                (panel.axis == 'stack'
                                                    ? style['browseArc'] ?? 120
                                                    : 180),
                                            onChanged: (heading, arc) =>
                                                change((p) {
                                                  p.style['heading'] = heading;
                                                  p.style['arc'] = arc;
                                                })),
                                      RdSwitchTile(
                                          title: Text(rdText('自动朝向')),
                                          value: (style['heading'] ?? -1) == -1,
                                          onChanged: (v) => property(
                                              'heading', v ? -1 : 225)),
                                      if ((style['heading'] ?? -1) == -1)
                                        RdDirectionPicker(
                                            mask: style['directions'] ?? 255,
                                            onChanged: (v) =>
                                                property('directions', v))
                                      else
                                        slider('中心朝向', 0, 359, style['heading'],
                                            (v) => property('heading', v),
                                            unit: '°'),
                                      RdSwitchTile(
                                          title: Text(rdText('自动调整角度')),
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
                                            RdMultiSelect(
                                                label: Text(
                                                    angle.toString() + '°'),
                                                selected: (style['arc'] ??
                                                        (panel.axis == 'stack'
                                                            ? style['browseArc'] ??
                                                                120
                                                            : 180)) ==
                                                    angle,
                                                onSelected: (_) =>
                                                    property('arc', angle))
                                        ]),
                                        slider(
                                            '展开角度',
                                            30,
                                            360,
                                            style['arc'] ??
                                                (panel.axis == 'stack'
                                                    ? style['browseArc'] ?? 120
                                                    : 180),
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
                                      slider(
                                          '每页数量',
                                          1,
                                          12,
                                          style['perPage'] ?? 5,
                                          (v) => property('perPage', v),
                                          unit: '项'),
                                    slider('最小半径', 0, 240, style['radius'] ?? 0,
                                        (v) => property('radius', v)),
                                    if (panel.foldable && panel.axis != 'stack')
                                      RdSwitchTile(
                                          title: Text(rdText('长按滑动选择')),
                                          value: style['slide'] != false,
                                          onChanged: (v) =>
                                              property('slide', v)),
                                  ])
                                ],
                                if (!layout.childParents.containsKey(panel.id))
                                  RdSection('显示与操作', [
                                    choice(
                                        '键盘打开时',
                                        _inputModes(panel.foldable)
                                                .containsKey(style['inputMode'])
                                            ? style['inputMode']
                                            : 'auto',
                                        {
                                          'auto': '跟随默认',
                                          ..._inputModes(panel.foldable)
                                        },
                                        (v) => property('inputMode', v)),
                                    RdSwitchTile(
                                        title: Text(rdText('允许折叠')),
                                        value: panel.foldable,
                                        onChanged: (v) => change((p) {
                                              p.foldable = v;
                                              if (!v) {
                                                if (const ['fold', 'separate']
                                                    .contains(
                                                        p.style['inputMode']))
                                                  p.style = Map.of(p.style)
                                                    ..remove('inputMode');
                                                p.visible = true;
                                                p.dismiss = false;
                                              }
                                            })),
                                    if (panel.foldable)
                                      RdSwitchTile(
                                          title: Text(rdText('连接时展开')),
                                          value: panel.visible,
                                          onChanged: (v) =>
                                              change((p) => p.visible = v)),
                                    if (panel.foldable)
                                      RdSwitchTile(
                                          title: Text(rdText('点按外部收起')),
                                          value: panel.dismiss,
                                          onChanged: (v) =>
                                              change((p) => p.dismiss = v)),
                                    if (panel.dock == 'free')
                                      RdSwitchTile(
                                          title: Text(rdText('自动靠边')),
                                          value: panel.snap,
                                          onChanged: (v) =>
                                              change((p) => p.snap = v))
                                  ])
                              ],
                              if (tab == 2 && panel == null)
                                RdSection('预设管理', [
                                  RdTile(
                                      Icons.content_paste_outlined,
                                      '从剪贴板导入预设',
                                      () => _importDefinition(ctx, pad)),
                                  RdTile(Icons.bookmark_add_outlined, '保存为布局预设',
                                      () => _saveLayoutPreset(ctx, pad)),
                                ]),
                              if (tab == 2 &&
                                  panel == null &&
                                  pad.layoutPresets.isNotEmpty)
                                RdSection('布局预设', [
                                  for (final name in pad.layoutPresets)
                                    _libraryItem(ctx, pad, name,
                                        component: false),
                                ]),
                              if (tab == 2 &&
                                  panel == null &&
                                  pad.componentPresets.isNotEmpty)
                                RdSection('组件预设', [
                                  for (final name in pad.componentPresets)
                                    _libraryItem(ctx, pad, name,
                                        component: true)
                                ]),
                              if (tab == 1 && panel == null)
                                RdSection('外观预设', [
                                  RdTile(Icons.palette_outlined, '批量编辑与外观预设',
                                      () => showBatchControls(ctx, pad)),
                                ]),
                              if (tab == 2 && panel == null)
                                RdSection('内置布局', [
                                  for (final preset in LayoutPreset.values)
                                    ListTile(
                                        title: Text(preset.title),
                                        subtitle: Text(preset.description),
                                        trailing: IconButton(
                                            tooltip: '查看与分享',
                                            icon: const Icon(Icons.code,
                                                size: 19),
                                            onPressed: () => _viewDefinition(
                                                ctx,
                                                ControlShare(preset.title,
                                                    preset.create(),
                                                    component: false))),
                                        onTap: () async {
                                          if (await previewLayoutPreset(
                                              ctx,
                                              pad,
                                              preset.title,
                                              preset.create()))
                                            await pad.saveLayout(
                                                preset.create(),
                                                reset: true);
                                        }),
                                ]),
                              if (tab == 2 && panel == null)
                                RdSection('重置布局', [
                                  RdTile(Icons.restore, '恢复默认布局',
                                      () => restoreControlLayout(ctx, pad)),
                                  ListTile(
                                      leading: const Icon(Icons.clear_all),
                                      title: Text(rdText('清空布局')),
                                      textColor:
                                          Theme.of(ctx).colorScheme.error,
                                      iconColor:
                                          Theme.of(ctx).colorScheme.error,
                                      onTap: () async {
                                        if (await _confirmLayout(ctx, '清空布局？',
                                            '双击系统返回键后，仍可编辑或恢复布局。'))
                                          await pad.saveLayout(ControlLayout(),
                                              reset: true);
                                      })
                                ]),
                              if (tab == 2 && panel != null)
                                RdSection('组合外观', [
                                  slider(
                                      '整体缩放',
                                      60,
                                      150,
                                      style['groupScale'] ?? 100,
                                      (v) => property('groupScale', v),
                                      unit: '%',
                                      onReset: () =>
                                          property('groupScale', null)),
                                  if (panel.foldable &&
                                      !const {'ring', 'fan'}
                                          .contains(panel.axis)) ...[
                                    RdSwitchTile(
                                        title: Text(rdText('折叠按钮跟随组件大小')),
                                        value: style['ballSize'] == null,
                                        onChanged: (v) => property(
                                            'ballSize',
                                            v
                                                ? null
                                                : style['size'] ??
                                                    pad.buttonSize)),
                                    if (style['ballSize'] != null)
                                      slider(
                                          '折叠按钮大小',
                                          32,
                                          64,
                                          style['ballSize'],
                                          (v) => property('ballSize', v)),
                                    slider(
                                        '折叠图标比例',
                                        30,
                                        80,
                                        style['ballIcon'] ?? 52,
                                        (v) => property('ballIcon', v),
                                        unit: '%')
                                  ],
                                  RdSwitchTile(
                                      title: Text(rdText('跟随全局大小')),
                                      value: style['size'] == null,
                                      onChanged: (v) => property(
                                          'size', v ? null : pad.buttonSize)),
                                  _ShapeFields(style: style, write: property),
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
                                      unit: '%',
                                      onReset: () => property('opacity', null)),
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
                                      (v) =>
                                          property('color', int.tryParse(v))),
                                  for (final e in const {
                                    'border': '边框',
                                    'fade': '指针经过时淡化',
                                    'movable': '自由移动'
                                  }.entries)
                                    choice(
                                        e.value,
                                        style[e.key]?.toString() ??
                                            (e.key == 'movable' &&
                                                    movementConflict(panel.axis,
                                                            style) !=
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
                                                'shape',
                                                'cornerRadius',
                                                'opacity',
                                                'border',
                                                'color',
                                                'fade',
                                                'movable'
                                              }.contains(k))))
                                ])
                            ]);
                        return panel != null
                            ? previewGroup(panel, fields)
                            : fields;
                      }))
                    ]));
              })));
}

Future<void> showEditAssistance(BuildContext context, ControlPadSettings pad) =>
    _layoutOptions(context, pad, false);
Future<void> _layoutOptions(
    BuildContext context, ControlPadSettings pad, bool feedback) async {
  var edit = !pad.locked;
  await rdSheet<void>(
      kind: RdSheetKind.settings,
      heightId: feedback ? 'control-feedback' : 'alignment',
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => ListenableBuilder(
              listenable: pad,
              builder: (ctx, _) {
                final style = feedback ? pad.appearance : pad.dragOptions(edit);
                void update(String key, dynamic value) {
                  if (feedback) {
                    pad.updateStyle(key, value);
                  } else {
                    pad.changeDrag(edit, key, value);
                  }
                }

                Widget toggle(String key, String label, bool fallback) =>
                    RdSwitchTile(
                        title: Text(rdText(label)),
                        value: style[key] ?? fallback,
                        onChanged: (v) => update(key, v));
                Widget distance(String key, String label, int fallback) =>
                    RdSliderTile(
                        title: label,
                        min: 0,
                        max: 20,
                        unit: 'dp',
                        value: (style[key] ?? fallback).toDouble(),
                        onChanged: (v) => update(key, v.round()));
                return SafeArea(
                    top: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ListTile(
                          title: Text(feedback ? '操作反馈' : '对齐与吸附',
                              style: RdStyle.panelTitle),
                          trailing:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            RdRecovery(feedback ? '操作反馈' : '对齐与吸附', {
                              for (final item in (feedback
                                      ? const {
                                          'holdMs': '长按触发时长',
                                          'pressFeedback': '按下反馈',
                                          'holdFeedback': '长按状态反馈',
                                          'holdLabels': '长按显示名称'
                                        }
                                      : const {
                                          'dailyDrag': '日常操作',
                                          'editorDrag': '布局编辑',
                                          'barAvoid': '编辑栏避让',
                                          'barFade': '编辑栏淡化',
                                          'barDock': '编辑栏贴边',
                                          'barFold': '编辑栏折叠',
                                          'barRemember': '记忆位置',
                                          'editBarPositions': '编辑栏位置',
                                          'editShade': '画面压暗'
                                        })
                                  .entries)
                                item.value: RdSettingValue.style(pad, item.key)
                            }, sources: [
                              pad
                            ]),
                            const CloseButton()
                          ])),
                      Flexible(
                          child: ListView(shrinkWrap: true, children: [
                        if (feedback)
                          RdSection('', [
                            RdSliderTile(
                                title: '长按触发时长',
                                onReset: () => pad.updateStyle('holdMs', null),
                                min: 150,
                                max: 1200,
                                unit: 'ms',
                                value: pad.holdDelay.inMilliseconds.toDouble(),
                                onChanged: (v) =>
                                    pad.updateStyle('holdMs', v.round())),
                            toggle('pressFeedback', '按下反馈', true),
                            toggle('holdFeedback', '长按状态反馈', true),
                            toggle('holdLabels', '长按显示名称', false)
                          ])
                        else ...[
                          Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              child: RdSegments(
                                  options: const ['日常操作', '布局编辑'],
                                  index: edit ? 1 : 0,
                                  select: (v) => refresh(() => edit = v == 1))),
                          RdSection('辅助与吸附', [
                            toggle('guides', '显示对齐辅助线', edit),
                            toggle('dragHaptics', '拖动触觉反馈', false),
                            toggle('magnet', '自动吸附', true),
                            toggle('speedSnap', '快速拖动时减弱吸附', true),
                            toggle('equalSpacing', '等间距对齐', true),
                            toggle('showGaps', '显示间距数值', true),
                            toggle('edges', '屏幕边缘吸附', true),
                            distance('snapDistance', '吸附距离', 6),
                            distance('spacing', '最小组件间距', 4)
                          ]),
                          RdSection('拖动提示', [
                            ListTile(
                                title: Text(rdText('拖动边框')),
                                trailing: RdSelect(
                                    value: style['dragOutline'] ??
                                        (edit ? 'always' : 'contact'),
                                    options: const {
                                      'off': '关闭',
                                      'contact': '仅碰撞时',
                                      'snap': '吸附及碰撞时',
                                      'always': '始终显示'
                                    },
                                    onChanged: (v) =>
                                        update('dragOutline', v))),
                            ListTile(
                                title: Text(rdText('落点预览')),
                                trailing: RdSelect(
                                    value: style['landing'] ??
                                        (edit ? 'shift' : 'off'),
                                    options: const {
                                      'off': '关闭',
                                      'shift': '位置偏移时',
                                      'blocked': '碰撞避让时',
                                      'always': '始终显示'
                                    },
                                    onChanged: (v) => update('landing', v))),
                            RdTile(Icons.line_style_rounded, '碰撞高亮',
                                () => _outlineStyle(ctx, pad, edit: edit)),
                            RdTile(
                                Icons.layers_outlined,
                                '落点样式',
                                () => _outlineStyle(ctx, pad,
                                    edit: edit, landing: true)),
                          ]),
                          if (edit)
                            RdSection('编辑栏', [
                              for (final field in const {
                                'barAvoid': '编辑栏自动避让',
                                'barFade': '拖动组件时淡化编辑栏',
                                'barDock': '编辑栏自动贴边',
                                'barFold': '允许折叠编辑栏',
                                'barRemember': '记忆编辑栏位置'
                              }.entries)
                                RdSwitchTile(
                                    title: Text(field.value),
                                    value: pad.appearance[field.key] != false,
                                    onChanged: (v) =>
                                        pad.updateStyle(field.key, v)),
                              RdTile(
                                  Icons.restore,
                                  '重置编辑栏位置',
                                  () => pad.updateStyle(
                                      'editBarPositions', null)),
                              RdSliderTile(
                                  title: '画面压暗程度',
                                  min: 0,
                                  max: 60,
                                  unit: '%',
                                  value: (pad.appearance['editShade'] ?? 15)
                                      .toDouble(),
                                  onChanged: (v) =>
                                      pad.updateStyle('editShade', v))
                            ]),
                          RdSection('', [
                            RdTile(Icons.copy_outlined,
                                edit ? '从日常操作复制' : '从布局编辑复制', () async {
                              if (await _confirmLayout(
                                  ctx, '复制辅助设置？', '将覆盖当前模式的辅助设置。'))
                                await pad.saveDrag(
                                    edit, pad.dragOptions(!edit));
                            }),
                            RdTile(Icons.restore, '恢复当前模式默认值', () async {
                              if (await _confirmLayout(
                                  ctx, '恢复辅助设置？', '仅恢复当前模式。'))
                                await pad.saveDrag(edit,
                                    pad.dragOptions(edit, defaults: true));
                            })
                          ])
                        ]
                      ]))
                    ]));
              })));
}

Future<void> _outlineStyle(BuildContext context, ControlPadSettings pad,
    {required bool edit, bool landing = false}) async {
  final prefix = landing ? "landing" : "outline";
  await rdSheet<void>(
      kind: RdSheetKind.settings,
      heightId: landing ? 'drop-outline' : 'contact-outline',
      context: context,
      builder: (ctx) => ListenableBuilder(
          listenable: pad,
          builder: (ctx, _) {
            final style = pad.dragOptions(edit);
            return SafeArea(
                top: false,
                child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      ListTile(
                          title: Text(landing ? '落点样式' : '碰撞高亮',
                              style: RdStyle.panelTitle),
                          trailing: const CloseButton()),
                      RdSection(
                          '',
                          [
                            ListTile(
                                title: Text(rdText('实时预览')),
                                subtitle: Text(rdText('拖动圆形按钮试试'))),
                            _DragPreview(style, landing)
                          ],
                          inset: 8),
                      RdSection(
                          '外观',
                          [
                            if (landing)
                              RdSwitchTile(
                                  title: Text(rdText('虚线')),
                                  value: style['dashed'] != false,
                                  onChanged: (v) =>
                                      pad.changeDrag(edit, 'dashed', v))
                            else ...[
                              ListTile(
                                  title: Text(rdText('高亮样式')),
                                  trailing: RdSelect(
                                      value:
                                          style['highlightShape'] ?? 'follow',
                                      options: const {
                                        'follow': '跟随碰撞',
                                        'fixed': '固定方向',
                                        'full': '完整轮廓'
                                      },
                                      onChanged: (v) => pad.changeDrag(
                                          edit, 'highlightShape', v))),
                              if ((style['highlightShape'] ?? 'follow') ==
                                  'follow') ...[
                                RdSlider(
                                    title: '高亮长度',
                                    stacked: true,
                                    min: 10,
                                    max: 70,
                                    value:
                                        (style['arcLength'] ?? 35).toDouble(),
                                    unit: '%',
                                    onChanged: (v) =>
                                        pad.changeDrag(edit, 'arcLength', v)),
                                RdSwitchTile(
                                    title: Text(rdText('两端渐隐')),
                                    value: style['gradient'] != false,
                                    onChanged: (v) =>
                                        pad.changeDrag(edit, 'gradient', v))
                              ]
                            ],
                            ListTile(
                                title: Text(rdText('颜色')),
                                trailing: RdSelect(
                                    value:
                                        style[prefix + 'Color']?.toString() ??
                                            'auto',
                                    options: const {
                                      'auto': '自动',
                                      '4294228319': '琥珀',
                                      '4285577727': '浅蓝',
                                      '4285127866': '薄荷',
                                      '4294967295': '白色'
                                    },
                                    onChanged: (v) => pad.changeDrag(edit,
                                        prefix + 'Color', int.tryParse(v)))),
                            RdSlider(
                                stacked: true,
                                title: '不透明度',
                                min: 5,
                                max: 100,
                                unit: '%',
                                value: (style[prefix + 'Alpha'] ??
                                        (landing ? 55 : 65))
                                    .toDouble(),
                                onChanged: (v) =>
                                    pad.changeDrag(edit, prefix + 'Alpha', v)),
                            RdSlider(
                                stacked: true,
                                title: '宽度',
                                min: .5,
                                max: 4,
                                digits: 1,
                                unit: 'dp',
                                value:
                                    (style[prefix + 'Width'] ?? 1.5).toDouble(),
                                onChanged: (v) =>
                                    pad.changeDrag(edit, prefix + 'Width', v)),
                          ],
                          inset: 12)
                    ]));
          }));
}

String _summary(ControlLayout layout) {
  final count = layout.componentIds.length;
  if (count == 0) return '空布局';
  if (count > 1)
    return '$count 个组件 · ' + layout.allKeys.length.toString() + ' 个按键';
  if (layout.keys.isNotEmpty)
    return '独立按键 · ' + _controlLabel(layout, layout.keys.first.command);
  final p = layout.panel(layout.componentIds.single)!;
  return p.name + ' · ' + p.keys.length.toString() + ' 个成员';
}

class _DragPreview extends StatefulWidget {
  const _DragPreview(this.style, this.landing);
  final Map<String, dynamic> style;
  final bool landing;
  @override
  State<_DragPreview> createState() => _DragPreviewState();
}

class _DragPreviewState extends State<_DragPreview> {
  Offset? point, previous;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 142,
      child: LayoutBuilder(builder: (ctx, box) {
        final area = (Offset.zero & box.biggest).deflate(4);
        final style = widget.style;
        final others = [
          Rect.fromCenter(
              center: Offset(area.center.dx + 15, 42), width: 44, height: 44),
          Rect.fromCenter(
              center: Offset(area.center.dx, 110), width: 126, height: 36)
        ];
        final rect =
            (point ?? Offset(area.center.dx - 42, 24)) & const Size.square(44);
        final gap = (style['spacing'] ?? 4).toDouble();
        final obstacles = others.map((r) => r.inflate(gap)).toList();
        final contacts =
            others.where((r) => r.inflate(gap).overlaps(rect)).toList();
        final drop = stableControlDrop(
                rect.topLeft, rect.size, area, obstacles, previous) ??
            rect.topLeft;
        return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
                color: Theme.of(ctx).colorScheme.onSurface.withOpacity(.07),
                child: Stack(children: [
                  for (final r in [...others, rect])
                    Positioned.fromRect(
                        rect: r,
                        child: GestureDetector(
                            onPanUpdate: r != rect
                                ? null
                                : (d) => setState(() {
                                      previous = drop;
                                      final p = rect.topLeft + d.delta;
                                      point = Offset(
                                          p.dx.clamp(4.0, area.right - 44),
                                          p.dy.clamp(4.0, area.bottom - 44));
                                    }),
                            onPanEnd: (_) => setState(() {
                                  point = drop;
                                  previous = null;
                                }),
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: const Color(0xff384351),
                                    borderRadius: BorderRadius.circular(
                                        r.width == 44 ? 22 : 12)),
                                child: Icon(
                                    r == rect
                                        ? Icons.open_with
                                        : Icons.more_horiz,
                                    color: Colors.white70,
                                    size: 18)))),
                  Positioned.fill(
                      child: IgnorePointer(
                          child: widget.landing
                              ? ControlLanding(
                                  drop & rect.size,
                                  rect,
                                  contacts.isNotEmpty,
                                  {...style, 'landing': 'always'},
                                  false)
                              : CustomPaint(
                                  painter: ControlOutlinePainter(
                                      drop & rect.size,
                                      rect,
                                      contacts,
                                      Color(style['outlineColor'] ?? 0xfff4b95f)
                                          .withOpacity(
                                              (style['outlineAlpha'] ?? 65) /
                                                  100),
                                      (style['outlineWidth'] ?? 1.5).toDouble(),
                                      4,
                                      false,
                                      style,
                                      const {}))))
                ])));
      }));
}

Future<void> showBatchControls(
    BuildContext context, ControlPadSettings pad) async {
  final layout = pad.layout.copy();
  final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  final ids = <int>{};
  final children = layout.childParents;
  final names = {
    for (final p in layout.panels)
      if (!children.containsKey(p.id)) p.id: p.name,
    for (final k in layout.keys) k.id: _controlLabel(layout, k.command)
  };
  final presets =
      Map<String, dynamic>.from(pad.appearance['appearancePresets'] ?? {});

  Map<String, dynamic> style(int id) =>
      layout.panel(id)?.style ?? layout.key(id).style;
  void apply(Map<String, dynamic> changes) {
    for (final id in ids) {
      final p = layout.panel(id);
      if (p != null) {
        p.style = {...p.style, ...changes};
      } else {
        layout.key(id).style = {...style(id), ...changes};
      }
    }
  }

  final accepted = await rdSheet<bool>(
      kind: RdSheetKind.editor,
      heightId: 'batch-controls',
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
            final first = ids.isEmpty ? <String, dynamic>{} : style(ids.first);
            void change(String key, dynamic value) => refresh(() {
                  apply({key: value});
                });
            return SafeArea(
                child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Expanded(
                            child: Text(rdText('批量编辑'),
                                style: RdStyle.panelTitle)),
                        TextButton(
                            onPressed: () => refresh(() {
                                  if (ids.length == names.length) {
                                    ids.clear();
                                  } else {
                                    ids.addAll(names.keys);
                                  }
                                }),
                            child: Text(rdText(
                                ids.length == names.length ? '取消全选' : '全选'))),
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(rdText('完成')))
                      ])),
                  RdSection(
                      '',
                      [
                        Wrap(spacing: 6, children: [
                          for (final item in names.entries)
                            RdMultiSelect(
                                label: Text(item.value),
                                selected: ids.contains(item.key),
                                onSelected: (v) => refresh(() {
                                      if (v) {
                                        ids.add(item.key);
                                      } else {
                                        ids.remove(item.key);
                                      }
                                    }))
                        ])
                      ],
                      inset: 12),
                  if (ids.isNotEmpty)
                    RdSection(
                        '外观与位置',
                        [
                          ListTile(
                              title: Text(rdText('移动与对齐')),
                              trailing: const Icon(Icons.open_with),
                              onTap: () =>
                                  _arrange(ctx, layout, ids, wide, pad)),
                          RdSlider(
                              stacked: true,
                              title: '大小',
                              min: 32,
                              max: 64,
                              value:
                                  (first['size'] ?? pad.buttonSize).toDouble(),
                              unit: 'dp',
                              onChanged: (v) => change('size', v.round())),
                          RdSlider(
                              stacked: true,
                              title: '不透明度',
                              min: 10,
                              max: 100,
                              value: (first['opacity'] ?? pad.defaultOpacity)
                                  .toDouble(),
                              unit: '%',
                              onChanged: (v) => change('opacity', v.round())),
                          for (final key in ['color', 'ink'])
                            ListTile(
                                title: Text(
                                    rdText(key == 'color' ? '底色' : '图标颜色')),
                                trailing: RdSelect(
                                    value: (first[key] ??
                                            (key == 'color'
                                                ? 0xff20262e
                                                : 0xffffffff))
                                        .toString(),
                                    options: {
                                      for (final color in [
                                        0xff20262e,
                                        0xffffffff,
                                        0xff77bafa,
                                        0xff255743,
                                        0xfff4b95f
                                      ])
                                        color.toString(): const {
                                          0xff20262e: '深灰',
                                          0xffffffff: '白色',
                                          0xff77bafa: '浅蓝',
                                          0xff255743: '松绿',
                                          0xfff4b95f: '琥珀'
                                        }[color]!,
                                      if (first[key] != null)
                                        first[key].toString(): '当前颜色'
                                    },
                                    onChanged: (v) =>
                                        change(key, int.parse(v)))),
                          for (final key in ['border', 'fade'])
                            RdSwitchTile(
                                title: Text(key == 'border' ? '边框' : '指针经过时淡化'),
                                value: first[key] ?? true,
                                onChanged: (v) => change(key, v)),
                          RdTile(Icons.bookmark_add_outlined, '保存首个选中项的外观',
                              () async {
                            var name = '';
                            final result = await showDialog<String>(
                                context: ctx,
                                builder: (dialog) => AlertDialog(
                                        scrollable: true,
                                        title: Text(rdText('保存外观预设')),
                                        content: TextField(
                                            autofocus: true,
                                            maxLength: 32,
                                            onChanged: (v) => name = v.trim()),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialog),
                                              child: Text(rdText('取消'))),
                                          TextButton(
                                              onPressed: () {
                                                if (name.isNotEmpty)
                                                  Navigator.pop(dialog, name);
                                              },
                                              child: Text(rdText('保存')))
                                        ]));
                            if (result == null || !ctx.mounted) return;
                            if (presets.containsKey(result) &&
                                !await _confirmLayout(ctx, '覆盖外观预设？', result))
                              return;
                            if (ctx.mounted)
                              refresh(() {
                                presets[result] = {
                                  'size': pad.buttonSize,
                                  'opacity': pad.defaultOpacity,
                                  'border': rdEffects.frame('pad'),
                                  'fade': pad.overlayBehavior == 'fade',
                                  'color': 0xff20262e,
                                  'ink': 0xffffffff,
                                  for (final k in [
                                    'size',
                                    'opacity',
                                    'border',
                                    'fade',
                                    'color',
                                    'ink'
                                  ])
                                    if (first.containsKey(k)) k: first[k]
                                };
                              });
                          }),
                        ],
                        inset: 12),
                  if (presets.isNotEmpty)
                    RdSection('外观预设', [
                      for (final name in presets.keys.toList())
                        ListTile(
                            title: Text(name),
                            leading: TextButton(
                                onPressed: ids.isEmpty
                                    ? null
                                    : () => refresh(() => apply(
                                        Map<String, dynamic>.from(
                                            presets[name]))),
                                child: Text(rdText('应用'))),
                            trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () =>
                                    refresh(() => presets.remove(name))))
                    ]),
                ]));
          }));
  if (accepted == true) {
    await pad.saveLayout(layout);
    if (jsonEncode(presets) !=
        jsonEncode(pad.appearance['appearancePresets'] ?? {}))
      await pad.updateStyle('appearancePresets', presets);
  }
}

Future<void> _arrange(BuildContext context, ControlLayout layout, Set<int> ids,
    bool wide, ControlPadSettings pad) async {
  final area = MediaQuery.sizeOf(context);
  final origins = <int, Offset>{};
  final sizes = <int, Size>{};
  for (final id in ids) {
    final p = layout.panel(id);
    final rect = pad.editBounds[id];
    final k = p == null ? layout.key(id) : null;
    final v =
        (wide ? p?.landscape ?? k?.landscape : p?.portrait ?? k?.portrait) ??
            const Offset(.5, .5);
    final side =
        (p?.style['size'] ?? k?.style['size'] ?? pad.buttonSize).toDouble();
    sizes[id] = rect?.size ?? Size.square(side);
    origins[id] = rect?.topLeft ??
        Offset((area.width - side) * v.dx, (area.height - side) * v.dy);
  }
  final points = Map<int, Offset>.of(origins);
  void align(bool x, double anchor) {
    double value(int id) => x
        ? points[id]!.dx + sizes[id]!.width * anchor
        : points[id]!.dy + sizes[id]!.height * anchor;
    final target = value(ids.first);
    for (final id in ids) {
      final delta = target - value(id);
      points[id] = points[id]! + (x ? Offset(delta, 0) : Offset(0, delta));
    }
  }

  void distribute(bool x) {
    double pos(int id) => x ? points[id]!.dx : points[id]!.dy;
    double length(int id) => x ? sizes[id]!.width : sizes[id]!.height;
    final order = ids.toList()..sort((a, b) => pos(a).compareTo(pos(b)));
    final gap = ((pos(order.last) +
                length(order.last) -
                pos(order.first) -
                order.fold<double>(0, (s, i) => s + length(i))) /
            (order.length - 1))
        .clamp(0.0, double.infinity);
    var at = pos(order.first);
    for (final id in order) {
      final d = at - pos(id);
      points[id] = points[id]! + (x ? Offset(d, 0) : Offset(0, d));
      at += length(id) + gap;
    }
  }

  final accept = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
                  scrollable: true,
                  title: Text(rdText('移动与对齐')),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                        width: 260,
                        height: 200,
                        child: FittedBox(
                            child: SizedBox.fromSize(
                                size: area,
                                child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanUpdate: (d) => refresh(() {
                                          final bounds = ids
                                              .map(
                                                  (i) => points[i]! & sizes[i]!)
                                              .reduce((a, b) =>
                                                  a.expandToInclude(b));
                                          final delta = Offset(
                                              bounds.width >= area.width
                                                  ? 0.0
                                                  : d.delta.dx.clamp(
                                                      -bounds.left,
                                                      area.width -
                                                          bounds.right),
                                              bounds.height >= area.height
                                                  ? 0.0
                                                  : d.delta.dy.clamp(
                                                      -bounds.top,
                                                      area.height -
                                                          bounds.bottom));
                                          for (final i in ids) {
                                            points[i] = points[i]! + delta;
                                          }
                                        }),
                                    child: ColoredBox(
                                        color: Theme.of(ctx)
                                            .colorScheme
                                            .surfaceContainerHighest,
                                        child: Stack(children: [
                                          for (final i in ids)
                                            Positioned.fromRect(
                                                rect: points[i]! & sizes[i]!,
                                                child: Container(
                                                    decoration: BoxDecoration(
                                                        color: Theme.of(ctx)
                                                            .colorScheme
                                                            .primary
                                                            .withOpacity(.7),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12)),
                                                    alignment: Alignment.center,
                                                    child: Text((ids
                                                                .toList()
                                                                .indexOf(i) +
                                                            1)
                                                        .toString())))
                                        ])))))),
                    if (ids.length > 1)
                      Wrap(children: [
                        for (final x in [true, false])
                          for (final a in [0.0, .5, 1.0])
                            IconButton(
                                icon: Icon((x
                                    ? [
                                        Icons.align_horizontal_left,
                                        Icons.align_horizontal_center,
                                        Icons.align_horizontal_right
                                      ]
                                    : [
                                        Icons.align_vertical_top,
                                        Icons.align_vertical_center,
                                        Icons.align_vertical_bottom
                                      ])[(a * 2).round()]),
                                onPressed: () => refresh(() => align(x, a))),
                        if (ids.length > 2)
                          for (final x in [true, false])
                            TextButton(
                                onPressed: () => refresh(() => distribute(x)),
                                child: Text(rdText(x ? '水平等距' : '垂直等距')))
                      ])
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(rdText('取消'))),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(rdText('应用')))
                  ])));
  if (accept != true) return;
  for (final id in ids) {
    final p = layout.panel(id);
    const margin = ControlGeometry.edgeMargin;
    final pos = points[id]!, size = sizes[id]!;
    double fraction(double v, double extent) =>
        extent <= 0 ? 0.0 : ((v - margin) / extent).clamp(0.0, 1.0);
    final v = Offset(fraction(pos.dx, area.width - size.width - 2 * margin),
        fraction(pos.dy, area.height - size.height - 2 * margin));
    if (p != null) {
      p.dock = 'free';
      if (wide) {
        p.landscape = v;
      } else {
        p.portrait = v;
      }
    } else {
      final k = layout.key(id);
      if (wide) {
        k.landscape = v;
      } else {
        k.portrait = v;
      }
    }
  }
}

Future<void> showAutoArrange(
    BuildContext context, ControlPadSettings pad) async {
  var mode = 'right';
  double gap = 6, center = 43;
  final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
  final size = MediaQuery.sizeOf(context);
  final bounds = Map<int, Rect>.of(pad.editBounds);
  final ids = pad.layout.componentIds.where(bounds.containsKey).toList();
  final wheel = pad.layout.keys.where((k) => k.command == 'wheel').firstOrNull;
  if (!pad.layout.hasCustomOrder && wheel != null && ids.remove(wheel.id))
    ids.insert(ids.length ~/ 2, wheel.id);
  bool fits(String arrangement) {
    final horizontal = arrangement == 'top' || arrangement == 'bottom';
    final span = horizontal ? size.width : size.height;
    final crossSpan = horizontal ? size.height : size.width;
    const margins = ControlGeometry.edgeMargin;
    for (final id in ids) {
      final rect = bounds[id]!;
      if ((horizontal ? rect.height : rect.width) > crossSpan - 2 * margins)
        return false;
    }
    final parts = arrangement == 'split' ? 2 : 1;
    for (var part = 0; part < parts; part++) {
      final list = arrangement == 'split'
          ? ids.where((id) => ids.indexOf(id) % 2 == part).toList()
          : ids;
      final total = list.fold<double>(
              0,
              (sum, id) =>
                  sum + (horizontal ? bounds[id]!.width : bounds[id]!.height)) +
          gap * (list.length > 1 ? list.length - 1 : 0);
      if (total > span - 2 * margins) return false;
    }
    return ids.isNotEmpty;
  }

  final ok = await rdSheet<bool>(
      kind: RdSheetKind.editor,
      heightId: 'auto-arrange',
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => SafeArea(
                  child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 12),
                      children: [
                    ListTile(
                        title: Text(rdText('自动排列'), style: RdStyle.panelTitle),
                        trailing: TextButton(
                            onPressed: fits(mode)
                                ? () => Navigator.pop(ctx, true)
                                : null,
                            child: Text(rdText('应用')))),
                    if (!fits(mode))
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                              rdText('当前组件无法按此方式完整排入屏幕，请调整组件尺寸或选择其他排列方式。'))),
                    RdSection('', [
                      for (final item in const {
                        'right': '右侧单列',
                        'left': '左侧单列',
                        'split': '左右分布',
                        'top': '顶部横排',
                        'bottom': '底部横排'
                      }.entries)
                        RdChoice<String>(Text(item.value), item.key, mode,
                            (v) => refresh(() => mode = v!))
                    ]),
                    RdSection(
                        '',
                        [
                          RdSlider(
                              stacked: true,
                              title: '排列间距',
                              min: 0,
                              max: 20,
                              value: gap,
                              unit: ' dp',
                              onChanged: (v) => refresh(() => gap = v)),
                          RdSlider(
                              stacked: true,
                              title: '整体位置',
                              min: 0,
                              max: 100,
                              value: center,
                              unit: '%',
                              onChanged: (v) => refresh(() => center = v))
                        ],
                        inset: 16),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(rdText('取消')))
                  ]))));
  if (ok != true) return;
  final positions = <int, Offset>{};
  final horizontal = mode == 'top' || mode == 'bottom';
  for (final part in [0, if (mode == 'split') 1]) {
    final list = mode == 'split'
        ? ids.where((id) => ids.indexOf(id) % 2 == part).toList()
        : ids;
    double length(int id) =>
        horizontal ? bounds[id]!.width : bounds[id]!.height;
    final total = list.fold<double>(0, (v, id) => v + length(id)) +
        gap * (list.length - 1);
    final span = horizontal ? size.width : size.height;
    const margin = ControlGeometry.edgeMargin;
    var start = (span * center / 100 - total / 2)
        .clamp(margin, (span - total - margin).clamp(margin, span));
    for (final id in list) {
      final range = span - length(id) - 2 * margin;
      final value =
          range <= 0 ? 0.0 : ((start - margin) / range).clamp(0.0, 1.0);
      positions[id] = horizontal
          ? Offset(value, mode == 'top' ? 0 : 1)
          : Offset(
              mode == 'left' || mode == 'split' && part == 0 ? 0 : 1, value);
      start += length(id) + gap;
    }
  }
  await pad.arrange(wide, positions);
}

class _ControlPreview extends StatefulWidget {
  const _ControlPreview(
      {required this.height,
      required this.child,
      required this.fields,
      this.trial,
      this.caption});
  final Widget fields;
  final String? caption;
  final Widget Function(ValueChanged<String>)? trial;
  final double height;
  final Widget child;
  @override
  State<_ControlPreview> createState() => _ControlPreviewState();
}

class _ControlPreviewState extends State<_ControlPreview> {
  final player = GlobalKey<FloatingControlPadState>();
  bool collapsed = rdEffects.option('previewPlacement') == 'collapsed';
  bool testing = false;
  String trace = '';
  double? height;
  double? sideHeight;
  double? sideWidth;

  Widget _grip({
    required bool vertical,
    required ValueChanged<double> resize,
    required VoidCallback reset,
  }) {
    final label = vertical ? '调整预览宽度' : '调整预览高度';
    return Semantics(
        label: label,
        onIncrease: () => resize(12),
        onDecrease: () => resize(-12),
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: reset,
            onHorizontalDragUpdate: vertical ? (d) => resize(d.delta.dx) : null,
            onVerticalDragUpdate: vertical ? null : (d) => resize(d.delta.dy),
            child: SizedBox(
                width: vertical ? 24 : double.infinity,
                height: vertical ? double.infinity : 24,
                child: Center(
                    child: Container(
                        width: vertical ? 3 : 34,
                        height: vertical ? 34 : 3,
                        decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(.3),
                            borderRadius: BorderRadius.circular(2)))))));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, box) {
        final placement = rdEffects.option('previewPlacement') ?? 'auto';
        final side = (placement == 'left' ||
                placement == 'right' ||
                (placement == 'auto' &&
                    box.maxWidth >= 600 &&
                    box.maxWidth > box.maxHeight)) &&
            box.maxWidth >= 540;
        final maxHeight = (side ? box.maxHeight - 72 : box.maxHeight * .52)
            .clamp(60.0, double.infinity);
        final compact = box.maxHeight < (side ? 136 : 220);
        final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
        final current =
            (typing ? 60.0 : (side ? sideHeight : height) ?? widget.height)
                .clamp(60.0, maxHeight);
        final maxWidth = (box.maxWidth - 324).clamp(190.0, double.infinity);
        final width = (sideWidth ?? (box.maxWidth * .38).clamp(206.0, 400.0))
            .clamp(190.0, maxWidth);
        void resizeHeight(double delta) => setState(() {
              final start = (side ? sideHeight : height) ?? current;
              final next =
                  (start.clamp(60.0, maxHeight) + delta).clamp(60.0, maxHeight);
              if (side) {
                sideHeight = next;
              } else {
                height = next;
              }
              collapsed = false;
            });
        final trial = widget.trial;
        final active = testing && trial != null;
        final content = active
            ? KeyedSubtree(
                key: const ValueKey('trial'),
                child: trial((result) {
                  if (mounted) setState(() => trace = result);
                }))
            : widget.child;
        final preview = Padding(
            padding: const EdgeInsets.symmetric(horizontal: RdStyle.pageInset),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate:
                      typing ? null : (d) => resizeHeight(d.delta.dy),
                  onTap: compact
                      ? null
                      : () => setState(() => collapsed = !collapsed),
                  child: SizedBox(
                      height: 34,
                      child: Row(children: [
                        Expanded(
                            child: Text(
                                active
                                    ? (trace.isEmpty ? '仅记录动作' : trace)
                                    : widget.caption ?? '预览',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    Theme.of(context).textTheme.labelMedium)),
                        if (!compact &&
                            !active &&
                            !collapsed &&
                            widget.caption == null &&
                            widget.child is! Center)
                          IconButton(
                              tooltip: '播放预览',
                              icon: const Icon(Icons.play_arrow_rounded,
                                  size: 20),
                              onPressed: () =>
                                  player.currentState?.playPreview()),
                        if (trial != null)
                          TextButton(
                              onPressed: () => setState(() {
                                    testing = !active;
                                    collapsed = false;
                                    trace = '';
                                  }),
                              child: Text(active ? '结束试用' : '试用联动')),
                        IconButton(
                            tooltip: '全屏预览',
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.fullscreen, size: 19),
                            onPressed: () => showDialog<void>(
                                context: context,
                                builder: (ctx) => Dialog.fullscreen(
                                        child: SafeArea(
                                            child: Column(children: [
                                      Align(
                                          alignment: Alignment.centerRight,
                                          child: CloseButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx))),
                                      Expanded(
                                          child:
                                              SizedBox.expand(child: content))
                                    ]))))),
                        if (!compact)
                          Icon(
                              collapsed ? Icons.expand_more : Icons.expand_less,
                              size: 18)
                      ]))),
              if (!collapsed && !compact) ...[
                RdPreviewFrame(
                    child: SizedBox(
                        width: double.infinity,
                        height: current,
                        child: content)),
                if (!typing)
                  _grip(
                      vertical: false,
                      resize: resizeHeight,
                      reset: () => setState(() {
                            if (side) {
                              sideHeight = null;
                            } else {
                              height = null;
                            }
                          }))
                else
                  const SizedBox(height: 6),
              ]
            ]));
        final horizontal = side && !collapsed && !compact;
        final panel = box.maxHeight < 85
            ? const SizedBox.shrink()
            : SizedBox(width: horizontal ? width : null, child: preview);
        final right = placement == 'right';
        final divider = _grip(
            vertical: true,
            resize: (delta) => setState(() {
                  final start = (sideWidth ?? width).clamp(190.0, maxWidth);
                  sideWidth =
                      (start + (right ? -delta : delta)).clamp(190.0, maxWidth);
                }),
            reset: () => setState(() => sideWidth = null));
        final form = Expanded(
            key: const ValueKey('editor-fields'), child: widget.fields);
        return Flex(
            direction: horizontal ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: horizontal
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.stretch,
            children: horizontal && right
                ? [form, divider, panel]
                : [panel, if (horizontal) divider, form]);
      });
}

class _ShapeFields extends StatelessWidget {
  const _ShapeFields(
      {required this.style,
      required this.write,
      this.resize = false,
      this.wheel = false});
  final Map<String, dynamic> style;
  final void Function(String, dynamic) write;
  final bool resize, wheel;
  @override
  Widget build(BuildContext context) {
    final shape = style['shape'] ?? 'auto';
    Widget slider(String key, String title, int min, int max, int fallback,
            String unit) =>
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: RdSlider(
                stacked: true,
                title: title,
                unit: unit,
                min: min.toDouble(),
                max: max.toDouble(),
                value: (style[key] ?? fallback).toDouble(),
                onChanged: (v) => write(key, v.round())));
    return Column(children: [
      ListTile(
          title: Text(rdText('形状')),
          trailing: RdSelect(
              value: shape,
              options: {
                for (final item in ControlGeometry.shapes.entries)
                  if (!wheel || !['circle', 'square'].contains(item.key))
                    item.key: item.value
              },
              onChanged: (v) => write('shape', v == 'auto' ? null : v))),
      if (shape == 'round') slider('cornerRadius', '圆角', 0, 64, 10, 'dp'),
      if (resize && !['circle', 'square'].contains(shape)) ...[
        slider('widthPct', '相对宽度', 75, 300, 100, '%'),
        slider('heightPct', '相对高度', 75, 300, 100, '%')
      ],
      if (wheel) ...[
        RdSwitchTile(
            title: Text(rdText('横向滑动')),
            value: style['horizontal'] == true,
            onChanged: (v) => write('horizontal', v)),
        RdSwitchTile(
            title: Text(rdText('两端按键')),
            value: style['ends'] != false,
            onChanged: (v) => write('ends', v)),
        slider('length', '滑轨长度', 260, 500, 320, '%'),
        slider('trackSpeed', '最大速度', 1, 40, 25, ' 次/秒'),
        slider('trackDeadZone', '中央死区', 0, 15, 3, ' dp')
      ]
    ]);
  }
}

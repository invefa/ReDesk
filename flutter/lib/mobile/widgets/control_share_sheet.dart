part of 'session_controls.dart';

Future<void> _viewDefinition(BuildContext context, ControlShare share,
    {ControlPadSettings? saveTo}) async {
  final source = share.encode();
  final scripts =
      share.layout.allKeys.where((k) => k.style['program']?['lua'] != null);
  final names = saveTo == null
      ? const <String>[]
      : share.component
          ? saveTo.componentPresets
          : saveTo.layoutPresets;
  var name = share.name;
  final accepted = await rdSheet<bool>(
      context: context,
      kind: RdSheetKind.editor,
      heightId: 'control-share',
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
            final duplicate = names.contains(name);
            return SafeArea(
                top: false,
                child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        0, 0, 0, MediaQuery.viewInsetsOf(ctx).bottom),
                    child: SizedBox(
                        height: double.infinity,
                        child: Column(children: [
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Row(children: [
                                Expanded(
                                    child: Text(
                                        share.component ? '组件预设' : '布局预设',
                                        style: RdStyle.panelTitle)),
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: Text(rdText('关闭'))),
                                if (saveTo != null)
                                  TextButton(
                                      onPressed: name.isEmpty || duplicate
                                          ? null
                                          : () => Navigator.pop(ctx, true),
                                      child: Text(rdText('保存预设')))
                                else
                                  TextButton(
                                      onPressed: () async {
                                        await Clipboard.setData(
                                            ClipboardData(text: source));
                                        if (ctx.mounted)
                                          Navigator.pop(ctx, true);
                                      },
                                      child: Text(rdText('复制分享')))
                              ])),
                          Expanded(
                              child: ListView(children: [
                            RdSection(
                                '',
                                [
                                  if (saveTo != null)
                                    RdInput(
                                        initialValue: name,
                                        maxLength: 48,
                                        error: duplicate ? '已有同名预设' : null,
                                        onChanged: (value) =>
                                            refresh(() => name = value.trim()))
                                  else
                                    Text(name, style: RdStyle.rowTitle),
                                  Text(_summary(share.layout),
                                      style: Theme.of(ctx)
                                          .listTileTheme
                                          .subtitleTextStyle),
                                  if (saveTo != null && !share.component)
                                    Align(
                                        alignment: Alignment.centerLeft,
                                        child: TextButton.icon(
                                            icon: const Icon(
                                                Icons.preview_outlined),
                                            label: Text(rdText('预览布局')),
                                            onPressed: () {
                                              FocusScope.of(ctx).unfocus();
                                              previewLayoutPreset(
                                                  ctx,
                                                  saveTo,
                                                  name.isEmpty
                                                      ? share.name
                                                      : name,
                                                  share.layout,
                                                  readOnly: true);
                                            })),
                                  if (saveTo != null)
                                    Text(rdText('保存后可在预设中手动应用。'),
                                        style: RdStyle.hint(ctx)),
                                  if (scripts.isNotEmpty)
                                    Text(rdEnglish ? 'Review the actions and code in ${scripts.length} Lua scripts before applying.' : '含 ' +
                                        scripts.length.toString() +
                                        ' 个 Lua 脚本，应用前请核对动作与源码。'),
                                ],
                                inset: 12),
                            for (final group in [null, ...share.layout.panels])
                              if (group != null || share.layout.keys.isNotEmpty)
                                RdSection(
                                    group?.name ?? '独立按键',
                                    [
                                      for (final key in group?.keys ??
                                          share.layout.keys) ...[
                                        Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 6),
                                            child: Text(_controlLabel(
                                                share.layout, key.command))),
                                        if (key.style['program'] != null) ...[
                                          if (key.style['program']
                                                  ['variable'] !=
                                              null)
                                            Text(rdText('共享变量') + ' · ' +
                                                key.style['program']
                                                    ['variable']),
                                          for (final step
                                              in key.style['program']['steps'])
                                            Text('· ' +
                                                _controlLabel(share.layout,
                                                    step['command'])),
                                          if (key.style['program']['lua'] !=
                                              null)
                                            SelectableText(
                                                key.style['program']['lua'],
                                                style: const TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 12))
                                        ]
                                      ],
                                    ],
                                    inset: 12),
                            RdSection('', [
                              RdExpandable('definition',
                                  title: Text(rdText('完整定义')),
                                  children: [
                                    SelectableText(source,
                                        style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12))
                                  ])
                            ])
                          ]))
                        ]))));
          }));
  if (accepted != true) return;
  if (saveTo != null) {
    if (share.component) {
      await saveTo.saveComponent(name, share.layout);
    } else {
      await saveTo.storePreset(name, share.layout);
    }
  }
  if (context.mounted)
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(saveTo == null ? '已复制预设' : '已保存预设')));
}

Future<void> _importDefinition(
    BuildContext context, ControlPadSettings pad) async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  if (!context.mounted) return;
  try {
    final share = ControlShare.decode(data?.text ?? '');
    await _viewDefinition(context, share, saveTo: pad);
  } on FormatException {
    if (context.mounted)
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(rdText('剪贴板中没有可用的 ReDesk 预设'))));
  }
}

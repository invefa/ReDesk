part of 'code_editor.dart';

extension _CodeTools on _CodeState {
  void insert(String s, {int? start, int? end, int? cursor}) {
    if (!doc.insert(s, start: start, end: end, cursor: cursor))
      message('脚本最多 8192 个字符');
    focus.requestFocus();
  }

  void symbol(String s) {
    final closer = LuaTyping.brackets[s] ?? '';
    final selected =
        doc.selection.isValid ? doc.selection.textInside(doc.text) : '';
    insert(s + selected + closer, cursor: s.length + selected.length);
  }

  void suggestions() {
    if (!doc.selection.isValid ||
        !doc.selection.isCollapsed ||
        !doc.value.composing.isCollapsed) return;
    final before = doc.text.substring(0, doc.caret);
    final line = before.split('\n').last;
    final after = doc.text.substring(doc.caret);
    final suffix = RegExp(r'^\w*').firstMatch(after)![0]!;
    final end = doc.caret + suffix.length;
    final rest = doc.text.substring(end);

    void offer(String title, String text, int length, {int? cursor}) {
      final snapshot = doc.value;
      final start = doc.caret - length;
      void apply() {
        if (doc.value == snapshot)
          insert(text, start: start, end: end, cursor: cursor);
      }

      _offers[title] = apply;
    }

    final event =
        RegExp(r'''\bevent\s*[=~]=\s*(["'])(\w*)$''').firstMatch(line);
    final code = luaCodeOnly(before);
    if (event != null &&
        code.startsWith('event', before.length - line.length + event.start)) {
      final prefix = event[2]!;
      for (final key in {...widget.events, ...controlEvents.keys}) {
        if (key.startsWith(prefix))
          offer(
              key + ' · ' + controlEvents[key]!,
              key + (rest.startsWith(event[1]!) ? '' : event[1]!),
              prefix.length);
      }
      return;
    }
    if (code.isNotEmpty && code.endsWith(' ') && !before.endsWith(' ')) return;
    // Ignore commas in strings and completed nested expressions.
    final calls = <(int, int)>[];
    for (final match in RegExp(r'[(),{}\[\]]').allMatches(code)) {
      final token = match[0]!;
      if ('({['.contains(token)) {
        calls.add((match.start, 0));
      } else if (calls.isNotEmpty) {
        final last = calls.removeLast();
        if (token == ',') calls.add((last.$1, last.$2 + 1));
      }
    }
    if (calls.isNotEmpty) {
      final (open, position) = calls.last;
      final name =
          RegExp(r'([\w.]+)\s*$').firstMatch(code.substring(0, open))?[1];
      final entry = luaReference
          .where((e) => e.name == name && e.signature.contains('('))
          .firstOrNull;
      if (entry != null) {
        final parameters =
            entry.signature.split('(').last.replaceAll(')', '').split(', ');
        if (position < parameters.length) {
          final hints = luaParameterHints[name];
          final field = parameters[position];
          final hint = hints != null && position < hints.length
              ? hints[position]
              : entry.description;
          final type = field == 'text' || field == 'name'
              ? 'string'
              : field == 'curve'
                  ? 'Curve'
                  : field == 'color' ||
                          name == 'param.color' && field == 'value'
                      ? 'ARGB'
                      : name == 'param.boolean' && field == 'value'
                          ? 'boolean'
                          : 'number';
          _signature = _Signature(entry.name, parameters, position, type, hint);
        }
      }
      final args = code.substring(open + 1).split(',');
      final typed = args.last.trimLeft();
      if (RegExp(r'^\d*$').hasMatch(typed + suffix)) {
        if (name == 'action' && position == 0) {
          for (int i = 0; i < widget.actions.length; i++)
            offer((i + 1).toString() + ' · ' + widget.actions[i],
                (i + 1).toString(), typed.length);
        }
        if (name == 'animate' && position == 1) {
          for (final e in const ['线性', '减速', '缓入缓出'].asMap().entries)
            offer(
                'Curve.' + const ['Linear', 'EaseOut', 'EaseInOut'][e.key],
                'Curve.' + const ['Linear', 'EaseOut', 'EaseInOut'][e.key],
                typed.length);
        }
      }
    }
    final member =
        RegExp(r'\b(Event|Curve|Action|param)\.(\w*)$').firstMatch(code);
    if (member != null) {
      final typed = member[2]!;
      final values = switch (member[1]) {
        'Event' => [
            for (final key in controlEvents.keys)
              key[0].toUpperCase() + key.substring(1)
          ],
        'Curve' => ['Linear', 'EaseOut', 'EaseInOut'],
        'Action' => [
            for (final step in widget.steps ?? const [])
              actionAlias(step['command'])
          ],
        _ => ['number', 'boolean', 'color']
      };
      for (final value in values.toSet()) {
        if (value == typed && suffix.isEmpty && member[1] != 'param' ||
            !value.startsWith(typed) ||
            !RegExp(r'^[A-Za-z_]\w*$').hasMatch(value)) continue;
        final call = member[1] == 'param' && !rest.startsWith('(');
        offer('${member[1]}.$value', call ? '$value()' : value, typed.length,
            cursor: call ? value.length + 1 : null);
      }
      return;
    }
    final mathPrefix = RegExp(r'\bmath\.(\w*)$').firstMatch(code)?[1];
    if (mathPrefix != null) {
      for (final name in luaMath.where((s) => s.startsWith(mathPrefix))) {
        final fn =
            !const {'pi', 'huge', 'maxinteger', 'mininteger'}.contains(name) &&
                !rest.startsWith('(');
        offer('math.' + name, name + (fn ? '()' : ''), mathPrefix.length,
            cursor: name.length + (fn ? 1 : 0));
      }
      return;
    }
    if (_signature?.type == 'ARGB') {
      final literal =
          RegExp(r'0[xX][0-9a-fA-F]*$').firstMatch(before)?[0] ?? '';
      if (literal.isNotEmpty || RegExp(r'[(,]\s*$').hasMatch(before)) {
        final value = int.tryParse(literal + suffix) ?? 0xff65daab;
        final snapshot = doc.value;
        _swatch = Color(value);
        _offers['选择颜色'] = () async {
          hideHints();
          final next = await showColorPickerDialog(context, Color(value),
              enableOpacity: true);
          if (mounted && snapshot == doc.value)
            insert('0x' + next.value.toRadixString(16).padLeft(8, '0'),
                start: doc.caret - literal.length, end: end);
        };
      }
    }
    final prefix = RegExp(r'[a-zA-Z_]\w*$').firstMatch(code)?[0];
    if (prefix != null) {
      final names = <String, bool>{};
      for (final m in RegExp(r'\b(local|function)\s+([a-zA-Z_]\w*)')
          .allMatches(code.substring(0, code.length - prefix.length))) {
        names[m[2]!] = m[1] == 'function';
      }
      for (final name
          in names.keys.where((n) => n.startsWith(prefix) && n != prefix)) {
        final fn = names[name]! && !rest.startsWith('(');
        offer(name + (fn ? '()' : ''), name + (fn ? '()' : ''), prefix.length,
            cursor: name.length + (fn ? 1 : 0));
      }
      if (prefix == 'if' || prefix == 'for' || prefix == 'function') {
        final spaces = RegExp(r'^\s*').firstMatch(line)![0]!;
        final head = {
          'if': 'if  then',
          'for': 'for i = 1,  do',
          'function': 'function ()'
        }[prefix]!;
        offer(
            prefix + ' … end',
            head + '\n' + spaces + doc.indent + '\n' + spaces + 'end',
            prefix.length,
            cursor: prefix == 'for' ? 11 : prefix.length + 1);
      }
      for (final e in luaReference
          .where((e) => e.section != '事件' && e.name.startsWith(prefix))) {
        final fn = e.signature.contains('(') && !rest.startsWith('(');
        offer(e.signature, e.name + (fn ? '()' : ''), prefix.length,
            cursor: e.name.length + (fn ? 1 : 0));
      }
      for (final keyword
          in luaKeywords.where((s) => s.startsWith(prefix) && s != prefix))
        offer(keyword, keyword, prefix.length);
    }
    return;
  }

  List<String> get defaultSymbols => [
        ...LuaTyping.brackets.keys,
        '=',
        '==',
        '~=',
        '--',
        ',',
        '+',
        '-',
        '*',
        '/',
        '<',
        '>'
      ];
  List<String> get symbols =>
      (rdEffects.option('codeSymbols') as List?)
          ?.whereType<String>()
          .where(defaultSymbols.contains)
          .toList() ??
      defaultSymbols;
  Future<void> editSymbols() async {
    final order = symbols;
    final remaining = defaultSymbols.where((s) => !order.contains(s)).toList();
    await rdSheet<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (_, update) => SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    const SizedBox(width: 16),
                    Expanded(child: Text(rdText('快捷符号 · 长按排序'))),
                    TextButton(
                        onPressed: () {
                          rdEffects.set('codeSymbols', null);
                          Navigator.pop(ctx);
                        },
                        child: Text(rdText('重置'))),
                    TextButton(
                        onPressed: () {
                          rdEffects.set('codeSymbols', order);
                          Navigator.pop(ctx);
                        },
                        child: Text(rdText('完成')))
                  ]),
                  if (remaining.isNotEmpty)
                    Wrap(children: [
                      for (final s in remaining)
                        TextButton(
                            onPressed: () => update(() {
                                  order.add(s);
                                  remaining.remove(s);
                                }),
                            child: Text('+ ' + s))
                    ]),
                  Flexible(
                      child: ReorderableListView.builder(
                          shrinkWrap: true,
                          itemCount: order.length,
                          onReorder: (a, b) => update(() {
                                order.insert(
                                    a < b ? b - 1 : b, order.removeAt(a));
                              }),
                          itemBuilder: (_, i) => ListTile(
                              key: ValueKey(order[i]),
                              dense: true,
                              leading: const Icon(Icons.drag_indicator),
                              title: Text(order[i] +
                                  (LuaTyping.brackets[order[i]] ?? '')),
                              trailing: IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => update(() =>
                                      remaining.add(order.removeAt(i)))))))
                ]))));
    refresh();
  }

  List<Widget> tools() {
    final colors = RegExp(r'0[xX][0-9a-fA-F]{8}\b').allMatches(
        doc.text.substring(0, doc.caret).split('\n').last +
            doc.text.substring(doc.caret).split('\n').first);
    final start = doc.caret - doc.column + 1;
    return [
      if (widget.full)
        button('返回编辑页', Icons.fullscreen_exit, () => Navigator.pop(context)),
      if (doc.text.contains('param.'))
        button('脚本参数', Icons.tune_rounded, editParameters),
      button('撤销', Icons.undo, doc.canUndo ? () => doc.undo() : null),
      button('重做', Icons.redo, doc.canRedo ? () => doc.undo(redo: true) : null),
      button('缩进', Icons.keyboard_tab, () => doc.lines('缩进')),
      button('取消缩进', Icons.format_indent_decrease, () => doc.lines('取消缩进')),
      button('注释', Icons.code, () => doc.lines('注释')),
      button('插入片段', Icons.add_box_outlined, () => reference(snippets: true)),
      Builder(
          builder: (anchor) =>
              button('编辑工具', Icons.more_horiz, () => menu(anchor))),
      for (final match in colors)
        IconButton(
            tooltip: (rdEnglish ? 'Edit ' : '修改 ') + match[0]!,
            icon: Icon(Icons.circle, color: Color(int.parse(match[0]!))),
            onPressed: () async {
              final old = doc.text;
              final value = await showColorPickerDialog(
                  context, Color(int.parse(match[0]!)),
                  enableOpacity: true,
                  pickersEnabled: const {
                    ColorPickerType.wheel: true,
                    ColorPickerType.accent: false
                  });
              if (mounted && doc.text == old)
                insert('0x' + value.value.toRadixString(16).padLeft(8, '0'),
                    start: start + match.start, end: start + match.end);
            }),
      for (final s in symbols)
        TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(38, 38)),
            onPressed: () => symbol(s),
            child: Text(s + (LuaTyping.brackets[s] ?? ''))),
    ];
  }

  Future<void> menu(BuildContext anchor) async {
    final op = await rdAnchoredChoice(anchor, {
      for (final title in const [
        '检查代码',
        '整理缩进',
        '查找替换',
        '跳转行',
        '复制行',
        '删除行',
        '上移',
        '下移',
        '脚本接口',
        '收藏选区',
        '编辑设置'
      ])
        title: title
    });
    if (!mounted || op == null) return;
    switch (op) {
      case '整理缩进':
        if (!doc.formatIndent()) message('整理后超过脚本长度限制');
      case '检查代码':
        validate(report: true);
      case '脚本接口':
        await reference();
      case '查找替换':
      case '跳转行':
        await search(op == '跳转行');
      case '收藏选区':
        final text =
            doc.selection.isValid ? doc.selection.textInside(doc.text) : '';
        if (text.isEmpty) {
          message('请先选择要收藏的代码');
          return;
        }
        rdEffects.set('luaSnippets', {text, ...favorites}.take(20).toList());
        message('已保存到个人片段');
      case '编辑设置':
        await settings();
      default:
        doc.lines(op);
    }
  }

  List<String> get favorites => (rdEffects.option('luaSnippets') as List? ?? [])
      .whereType<String>()
      .toList();
  Future<void> settings() async {
    await rdSheet<void>(
        context: context,
        builder: (ctx) => ListenableBuilder(
            listenable: rdEffects,
            builder: (_, __) => SafeArea(
                    child: SingleChildScrollView(
                        child: RdSection('编辑设置', [
                  RdSlider(
                      title: '字号',
                      min: 11,
                      max: 20,
                      value: font,
                      onChanged: (v) => rdEffects.set('codeFont', v.round())),
                  ListTile(
                      title: Text(rdText('快捷符号')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: editSymbols),
                  ListTile(
                      title: Text(rdText('缩进')),
                      trailing: RdSelect(
                          value: rdEffects.option('codeTab') as String? ?? '2',
                          options: const {
                            '2': '2 空格',
                            '4': '4 空格',
                            'tab': 'Tab'
                          },
                          onChanged: (v) {
                            rdEffects.set('codeTab', v);
                            doc.indent = v == 'tab' ? '\t' : ' ' * int.parse(v);
                          })),
                  for (final e in const {
                    'codeLines': '显示行号',
                    'codeWrap': '自动换行',
                    'codePairs': '括号与引号配对',
                    'codeIndent': '自动缩进',
                    'codeHints': '代码提示'
                  }.entries)
                    RdSwitchTile(
                        title: Text(e.value),
                        value: rdEffects.enabled(e.key),
                        onChanged: (v) => rdEffects.set(e.key, v)),
                ])))));
    refresh();
  }

  Future<void> search(bool jump) async {
    String term = '', replacement = '';
    String? hint;
    await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (_, update) {
              void run(String op) {
                if (jump) {
                  final n = int.tryParse(term);
                  if (n == null || n < 1 || n > doc.text.split('\n').length) {
                    update(() => hint = '行号超出范围');
                    return;
                  }
                  doc.jump(n);
                  Navigator.pop(ctx);
                  return;
                }
                if (term.isEmpty) return;
                if (op == '全部替换') {
                  if (!doc.text.contains(term)) {
                    update(() => hint = '没有匹配项');
                    return;
                  }
                  if (!doc.insert(doc.text.replaceAll(term, replacement),
                      start: 0, end: doc.text.length)) {
                    update(() => hint = '超出长度限制');
                    return;
                  }
                  Navigator.pop(ctx);
                  return;
                }
                if (op == '替换' &&
                    doc.selection.isValid &&
                    doc.selection.textInside(doc.text) == term) {
                  if (!doc.insert(replacement)) {
                    update(() => hint = '超出长度限制');
                    return;
                  }
                }
                final previous = op == '上一个';
                var pos = previous
                    ? doc.text
                        .substring(
                            0,
                            doc.selection.isValid
                                ? doc.selection.start
                                : doc.caret)
                        .lastIndexOf(term)
                    : doc.text.indexOf(term, doc.caret);
                if (pos < 0)
                  pos = previous
                      ? doc.text.lastIndexOf(term)
                      : doc.text.indexOf(term);
                if (pos < 0) {
                  update(() => hint = '没有匹配项');
                  return;
                }
                doc.selection = TextSelection(
                    baseOffset: pos, extentOffset: pos + term.length);
                update(() => hint = '第 ' +
                    doc.line.toString() +
                    ' 行 · ' +
                    doc.text.split('\n')[doc.line - 1]);
              }

              return AlertDialog(
                  scrollable: true,
                  title: Text(jump ? '跳转行' : '查找替换'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        autofocus: true,
                        keyboardType:
                            jump ? TextInputType.number : TextInputType.text,
                        decoration:
                            InputDecoration(hintText: jump ? '行号' : '查找'),
                        onChanged: (v) => term = v),
                    if (!jump)
                      TextField(
                          decoration: const InputDecoration(hintText: '替换为'),
                          onChanged: (v) => replacement = v),
                    if (hint != null) Text(hint!, maxLines: 2)
                  ]),
                  actions: [
                    for (final op
                        in (jump ? ['跳转'] : ['上一个', '下一个', '替换', '全部替换']))
                      TextButton(onPressed: () => run(op), child: Text(op)),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(rdText('完成')))
                  ]);
            }));
    if (mounted) {
      focus.requestFocus();
      _revealCaret();
    }
  }

  Future<void> reference({bool snippets = false}) async {
    var filter = '全部', query = '';
    final code = await rdSheet<String>(
        context: context,
        kind: RdSheetKind.editor,
        heightId: snippets ? 'code-snippets' : 'code-reference',
        builder: (ctx) => StatefulBuilder(builder: (_, update) {
              final entries = [
                if (snippets) ...[
                  for (final s in favorites)
                    LuaEntry('收藏', s.split('\n').first, '个人片段', s),
                  const LuaEntry(
                      '常用', '条件判断', '根据条件执行代码', 'if state == 1 then\n  \nend'),
                  const LuaEntry('常用', '按压动画', '缩小后减速过渡',
                      'transform(0, 0, 0.9, 0)\nanimate(160, 1)'),
                  for (final action in widget.actions.asMap().entries)
                    LuaEntry(
                        '动作',
                        action.value,
                        '调用动作 ' + (action.key + 1).toString(),
                        'action(' + (action.key + 1).toString() + ')'),
                ],
                ...luaReference
              ];
              final sections = entries.map((e) => e.section).toSet();
              final visible = entries
                  .where((e) =>
                      (filter == '全部' || e.section == filter) &&
                      (e.signature + e.description + e.example)
                          .toLowerCase()
                          .contains(query))
                  .toList();
              return Padding(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(ctx).bottom),
                  child: SafeArea(
                      child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                        Row(children: [
                          Expanded(
                              child: Text(snippets ? '插入代码片段' : '脚本接口',
                                  style: RdStyle.panelTitle)),
                          CloseButton(onPressed: () => Navigator.pop(ctx))
                        ]),
                        TextField(
                            decoration: const InputDecoration(
                                hintText: '搜索名称或用法',
                                prefixIcon: Icon(Icons.search)),
                            onChanged: (v) =>
                                update(() => query = v.toLowerCase())),
                        SizedBox(
                            height: 48,
                            child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final s in ['全部', ...sections])
                                    Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: Center(
                                            child: RdMultiSelect(
                                                label: Text(s),
                                                selected: filter == s,
                                                onSelected: (_) =>
                                                    update(() => filter = s))))
                                ])),
                        if (visible.isEmpty) Center(child: Text(rdText('没有匹配项'))),
                        for (final section in sections)
                          if (visible.any((e) => e.section == section))
                            RdSection(section, [
                              for (final e
                                  in visible.where((e) => e.section == section))
                                RdExpandable((section, e.signature, e.example),
                                    leading: IconButton(
                                        tooltip: (rdEnglish ? 'Insert ' : '插入 ') + e.signature,
                                        icon: const Icon(Icons.add_rounded,
                                            size: 20),
                                        onPressed: () =>
                                            Navigator.pop(ctx, e.example)),
                                    title: Text(e.signature,
                                        style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 13),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    subtitle: Text(e.description,
                                        style: RdStyle.caption.copyWith(
                                            color: Theme.of(ctx)
                                                .colorScheme
                                                .onSurfaceVariant)),
                                    children: [
                                      Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: SelectableText(e.example,
                                              style: const TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 13))),
                                      Wrap(children: [
                                        if (section == '绘制' || section == '动画')
                                          TextButton(
                                              onPressed: () async {
                                                final source =
                                                    await rdSheet<String>(
                                                        context: ctx,
                                                        kind:
                                                            RdSheetKind.editor,
                                                        heightId: 'code-arguments',
                                                        builder: (_) =>
                                                            _CodeParameters(e));
                                                if (source != null &&
                                                    ctx.mounted)
                                                  Navigator.pop(ctx, source);
                                              },
                                              child: Text(rdText('调整参数'))),
                                        if (section == '收藏')
                                          TextButton(
                                              onPressed: () => update(() {
                                                    rdEffects.set(
                                                        'luaSnippets',
                                                        favorites
                                                          ..remove(e.example));
                                                    if (favorites.isEmpty)
                                                      filter = '全部';
                                                  }),
                                              child: Text(rdText('移除'))),
                                        TextButton(
                                            onPressed: () => Clipboard.setData(
                                                ClipboardData(text: e.example)),
                                            child: Text(rdText('复制'))),
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, e.example),
                                            child: Text(rdText('插入')))
                                      ])
                                    ])
                            ])
                      ])));
            }));
    if (!mounted || code == null) return;
    final spaces = RegExp(r'^\s*')
        .firstMatch(doc.text.substring(0, doc.caret).split('\n').last)![0]!;
    final text = code.replaceAll('\n', '\n' + spaces);
    insert(text,
        cursor: text.endsWith('\n' + spaces + 'end')
            ? text.lastIndexOf('\n')
            : null);
  }
}

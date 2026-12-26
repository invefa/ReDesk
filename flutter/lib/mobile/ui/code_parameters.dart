part of 'code_editor.dart';

class _CodeParameters extends StatefulWidget {
  const _CodeParameters(this.entry);
  final LuaEntry entry;
  @override
  State<_CodeParameters> createState() => _CodeParametersState();
}

class _CodeParametersState extends State<_CodeParameters> {
  String get name => widget.entry.name;
  late final values = widget.entry.example
      .split('(')
      .last
      .split(')')
      .first
      .split(',')
      .map((v) => num.parse(v.trim()).toDouble())
      .toList();
  bool playing = true;
  String get source {
    final args = <String>[];
    for (final pair in values.asMap().entries) {
      final v = pair.value;
      args.add(isColor(pair.key)
          ? '0x' + v.toInt().toRadixString(16).padLeft(8, '0')
          : num.parse(v.toStringAsFixed(2)).toString());
    }
    return name + '(' + args.join(', ') + ')';
  }

  bool isColor(int i) =>
      const {'rect', 'circle', 'arc', 'line'}.contains(name) &&
      i == values.length - 1;
  @override
  Widget build(BuildContext context) {
    final hints = luaParameterHints[name]!;
    final preview = name == 'animate' && playing
        ? 'transform(0, 0, 0.65, 0.5) ' + source
        : source;
    final frame =
        ControlFrame.evaluate({'lua': preview, 'steps': []}, 'tap', 0);
    return SafeArea(
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(name, style: RdStyle.panelTitle)),
                TextButton(
                    onPressed: () => Navigator.pop(context, source),
                    child: Text(rdText('插入代码')))
              ]),
              ClipRect(child: Center(child: _SampleFace(frame))),
              if (name == 'animate')
                TextButton(
                    onPressed: () => setState(() => playing = !playing),
                    child: Text(rdText('播放过渡'))),
              SelectableText(source,
                  style:
                      const TextStyle(fontFamily: 'monospace', fontSize: 13)),
              for (final i in values.asMap().keys)
                if (isColor(i))
                  ListTile(
                      title: Text(rdText('颜色')),
                      trailing:
                          Icon(Icons.circle, color: Color(values[i].toInt())),
                      onTap: () async {
                        final c = await showColorPickerDialog(
                            context, Color(values[i].toInt()),
                            enableOpacity: true);
                        if (mounted)
                          setState(() => values[i] = c.value.toDouble());
                      })
                else if (name == 'animate' && i == 1)
                  ListTile(
                      title: Text(rdText('曲线')),
                      trailing: RdSelect(
                          value: values[i].toInt().toString(),
                          options: const {'0': '线性', '1': '减速', '2': '缓入缓出'},
                          onChanged: (v) =>
                              setState(() => values[i] = double.parse(v))))
                else
                  RdSlider(
                      title: hints[i].split(' · ').first,
                      value: values[i],
                      min: name == 'transform' ? [-1.0, -1.0, .1, -6.29][i] : 0,
                      max: name == 'transform'
                          ? [1.0, 1.0, 3.0, 6.29][i]
                          : name == 'animate'
                              ? 2000
                              : 1,
                      digits: name == 'animate' ? 0 : 2,
                      onChanged: (v) => setState(() => values[i] = v))
            ])));
  }
}

// Only literal declarations are editable. Expressions and comments stay intact.
extension _ParameterEditor on _CodeState {
  Future<void> editParameters() async {
    final source = doc.text;
    final code = luaCodeOnly(source);
    final declaration = RegExp(
        r'''\bparam\.(number|boolean|color)\(\s*(["'])([^"'\n]+)\2\s*,\s*((?:0[xX][0-9a-fA-F]{1,8}|true|false|-?\d+(?:\.\d+)?))(?:\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?))?\s*\)''');
    final fields = <(String, String, int, int, double, double)>[];
    final values = <String>[];
    for (final match in declaration.allMatches(source)) {
      if (!code.startsWith('param.', match.start)) continue;
      final kind = match[1]!;
      final value = match[4]!;
      final min = double.tryParse(match[5] ?? '');
      final max = double.tryParse(match[6] ?? '');
      if (kind == 'number') {
        final v = double.tryParse(value);
        if (v == null ||
            min == null ||
            max == null ||
            !min.isFinite ||
            !max.isFinite ||
            max <= min ||
            !(max - min).isFinite ||
            v < min ||
            v > max) continue;
      } else if (kind == 'color') {
        final color = int.tryParse(value);
        if (color == null || color < 0 || color > 0xffffffff) continue;
      } else if (value != 'true' && value != 'false') {
        continue;
      }
      final quoted = match[2]! + match[3]! + match[2]!;
      final start = source.indexOf(
          value, source.indexOf(quoted, match.start) + quoted.length);
      fields.add(
          (kind, match[3]!, start, start + value.length, min ?? 0, max ?? 1));
      values.add(value);
    }
    if (fields.isEmpty) {
      message('请先插入参数示例，使用固定的初始值和范围');
      return;
    }
    final apply = await rdSheet<bool>(
        context: context,
        kind: RdSheetKind.settings,
        heightId: 'code-fields',
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
              Widget field(int i) {
                final (kind, title, _, _, min, max) = fields[i];
                void change(String next) => refresh(() => values[i] = next);
                if (kind == 'boolean')
                  return RdSwitchTile(
                      title: Text(title),
                      value: values[i] == 'true',
                      onChanged: (v) => change(v.toString()));
                if (kind == 'color') {
                  final color = Color(int.parse(values[i]));
                  return ListTile(
                      title: Text(title),
                      trailing: Icon(Icons.circle, color: color),
                      onTap: () async {
                        final next = await showColorPickerDialog(ctx, color,
                            enableOpacity: true);
                        if (ctx.mounted)
                          change('0x' +
                              next.value.toRadixString(16).padLeft(8, '0'));
                      });
                }
                return RdSlider(
                    stacked: true,
                    title: title,
                    value: double.parse(values[i]),
                    min: min,
                    max: max,
                    digits: max - min <= 10 ? 2 : 0,
                    onChanged: (v) => change(v.toString()));
              }

              return SafeArea(
                  top: false,
                  child: Column(children: [
                    Row(children: [
                      CloseButton(onPressed: () => Navigator.pop(ctx)),
                      Expanded(
                          child: Text(rdText('脚本参数'), style: RdStyle.panelTitle)),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(rdText('应用')))
                    ]),
                    Expanded(
                        child: ListView(children: [
                      RdSection('',
                          [for (int i = 0; i < fields.length; i++) field(i)],
                          inset: 12)
                    ]))
                  ]));
            }));
    if (!mounted || apply != true || doc.text != source) return;
    var next = source;
    for (int i = fields.length - 1; i >= 0; i--) {
      next = next.replaceRange(fields[i].$3, fields[i].$4, values[i]);
    }
    if (next != source) insert(next, start: 0, end: source.length);
  }
}

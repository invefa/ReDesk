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
      (name == 'rect' || name == 'circle') && i == values.length - 1;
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
                    child: const Text('插入代码'))
              ]),
              ClipRect(child: Center(child: _SampleFace(frame))),
              if (name == 'animate')
                TextButton(
                    onPressed: () => setState(() => playing = !playing),
                    child: const Text('播放过渡')),
              SelectableText(source,
                  style:
                      const TextStyle(fontFamily: 'monospace', fontSize: 13)),
              for (final i in values.asMap().keys)
                if (isColor(i))
                  ListTile(
                      title: const Text('颜色'),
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
                      title: const Text('曲线'),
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

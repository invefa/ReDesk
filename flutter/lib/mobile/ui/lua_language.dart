import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/control_program.dart';

class LuaEntry {
  const LuaEntry(this.section, this.signature, this.description, this.example);
  final String section, signature, description, example;
  String get name => signature.split('(').first;
}

final luaReference = [
  const LuaEntry('变量', 'Event', '手势常量，兼容事件名称。',
      'if event == Event.Tap then action(1) end'),
  const LuaEntry('变量', 'Curve', '过渡曲线常量。', 'animate(160, Curve.EaseOut)'),
  const LuaEntry('变量', 'Action', '按已绑定的动作名称执行。', 'action(Action.Copy)'),
  const LuaEntry('参数', 'param.number(name, value, min, max)', '数字滑动条。',
      'local speed = param.number("速度", 12, 1, 40)'),
  const LuaEntry('参数', 'param.boolean(name, value)', '开关。',
      'local reverse = param.boolean("反向", false)'),
  const LuaEntry('参数', 'param.color(name, value)', 'ARGB 颜色。',
      'local ink = param.color("颜色", 0xff65daab)'),
  const LuaEntry('变量', 'dx', '本次移动的水平距离，单位 dp。', 'dx'),
  const LuaEntry('变量', 'dy', '本次移动的垂直距离，单位 dp。', 'dy'),
  const LuaEntry('变量', 'elapsed', '按下后经过的毫秒数。', 'elapsed'),
  const LuaEntry('变量', 'width', '组件宽度，单位 dp。', 'width'),
  const LuaEntry('变量', 'height', '组件高度，单位 dp。', 'height'),
  const LuaEntry('动作', 'memory(name, value)', '按名称读写最多 16 个组件数值。省略第二个参数时读取。',
      'memory("count", memory("count") + 1)'),
  const LuaEntry('动作', 'after(ms)', '按住期间预约一次定时事件，需启用定时触发。', 'after(100)'),
  const LuaEntry('绘制', 'line(x1, y1, x2, y2, stroke, color)', '按比例绘制线段。',
      'line(0.1, 0.5, 0.9, 0.5, 0.04, 0xff65daab)'),
  const LuaEntry('绘制', 'arc(x, y, radius, progress, stroke, color)',
      '从顶部顺时针绘制进度弧。', 'arc(0.5, 0.5, 0.4, 0.75, 0.04, 0xff65daab)'),
  const LuaEntry('文字', 'label(x, y, size, color, text)', '绘制文字，最多 96 字节。',
      'label(0.1, 0.2, 12, 0xffffffff, "A")'),
  const LuaEntry('变量', 'event', '当前手势的名称。', 'event'),
  const LuaEntry('变量', 'x', '触点横坐标，从左到右为 0 到 1。', 'x'),
  const LuaEntry('变量', 'y', '触点纵坐标，从上到下为 0 到 1。', 'y'),
  const LuaEntry('变量', 'state', '初值为 0，可通过状态联动与其他组件共享。', 'state'),
  for (final e in controlEvents.entries)
    LuaEntry('事件', e.key, e.value, 'if event == "' + e.key + '" then\n  \nend'),
  const LuaEntry('调试', 'print(...)', '在本地试用和事件模拟中输出，单次上限 2047 字节。',
      'print(event, x, y, state)'),
  const LuaEntry('动作', 'action(n)', '执行动作列表中的第 n 项，编号从 1 开始。', 'action(1)'),
  const LuaEntry(
      '动作', 'remember(value)', '将数值保存到 state。', 'remember(1 - state)'),
  const LuaEntry(
      '绘制',
      'circle(x, y, r, color)',
      '圆心坐标与半径使用 0 到 1 的比例。半径相对短边，颜色使用 ARGB。',
      'circle(0.5, 0.5, 0.2, 0xff65daab)'),
  const LuaEntry(
      '绘制',
      'rect(x, y, w, h, radius, color)',
      '左上角坐标、宽高和圆角均为比例值。颜色使用 ARGB。',
      'rect(0.1, 0.2, 0.8, 0.6, 0.1, 0xff80baff)'),
  const LuaEntry('动画', 'transform(x, y, scale, radians)',
      '平移范围为 −1 到 1，缩放范围为 0.1 到 3，旋转角度使用弧度。', 'transform(0, 0, 0.9, 0)'),
  const LuaEntry('动画', 'animate(ms, curve)',
      '时长 0～2000 毫秒。曲线 0 线性，1 减速，2 缓入缓出。', 'animate(160, 1)'),
];
const luaKeywords = {
  'and',
  'break',
  'do',
  'else',
  'elseif',
  'end',
  'false',
  'for',
  'function',
  'goto',
  'if',
  'in',
  'local',
  'nil',
  'not',
  'or',
  'repeat',
  'return',
  'then',
  'true',
  'until',
  'while'
};
final _functions = {
  for (final entry in luaReference)
    if (entry.signature.contains('(')) entry.name
};
final _token = RegExp(
    r'''(?:--)?\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|"(?:\\(?:\r\n|[\s\S])|[^"\\\n])*"?|'(?:\\(?:\r\n|[\s\S])|[^'\\\n])*'?|0[xX][\da-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[Ee][+-]?\d+)?|[a-zA-Z_]\w*|[(){}\[\]]''');

/// Keep string and comment offsets intact for completion and reference edits.
String luaCodeOnly(String text) => text.replaceAllMapped(_token, (m) {
      final v = m[0]!;
      return v.startsWith('--') ||
              v.startsWith('"') ||
              v.startsWith("'") ||
              m[1] != null
          ? ' ' * v.length
          : v;
    });

const luaMath = [
  'abs',
  'acos',
  'asin',
  'atan',
  'ceil',
  'cos',
  'deg',
  'exp',
  'floor',
  'fmod',
  'huge',
  'log',
  'max',
  'maxinteger',
  'min',
  'mininteger',
  'modf',
  'pi',
  'rad',
  'random',
  'randomseed',
  'sin',
  'sqrt',
  'tan',
  'tointeger',
  'type',
  'ult'
];
const luaParameterHints = {
  'line': ['起点 x', '起点 y', '终点 x', '终点 y', '线宽比例', '颜色'],
  'arc': ['圆心 x', '圆心 y', '半径', '进度', '线宽比例', '颜色'],
  'label': ['起点 x', '起点 y', '字号', '颜色', '文本'],
  'after': ['延迟 · 16～60000 ms'],
  'action': ['动作编号，从 1 开始'],
  'remember': ['新的状态值'],
  'circle': ['圆心 x · 0～1', '圆心 y · 0～1', '半径 · 0～1', '颜色 · ARGB'],
  'rect': [
    '左侧 · 0～1',
    '顶部 · 0～1',
    '宽度 · 0～1',
    '高度 · 0～1',
    '圆角 · 0～1',
    '颜色 · ARGB'
  ],
  'transform': ['水平位移 · −1～1', '垂直位移 · −1～1', '缩放 · 0.1～3', '旋转 · 弧度'],
  'animate': ['时长 · 0～2000 ms', '曲线 · 0～2']
};

List<(int, String)> luaIssues(String text, int actions, Set<String> events) {
  final issues = <(int, String)>[];
  final code = luaCodeOnly(text);
  int line(int pos) => '\n'.allMatches(text.substring(0, pos)).length + 1;
  for (final m
      in RegExp(r'(?<![.:\w])(\w+)\s*\(([^()\n]*)\)').allMatches(code)) {
    final name = m[1]!;
    final parameters = luaParameterHints[name];
    if (parameters == null) continue;
    final args = text.substring(m.end - 1 - m[2]!.length, m.end - 1).trim();
    if (args.contains(RegExp(r'''["'{}\[\]]'''))) continue;
    if ((args.isEmpty ? 0 : args.split(',').length) != parameters.length) {
      issues.add(
          (line(m.start), '$name 需要 ' + parameters.length.toString() + ' 个参数'));
    } else if (name == 'action') {
      final slot = int.tryParse(args);
      if (slot != null && (slot < 1 || slot > actions))
        issues.add((line(m.start), '动作 $slot 未绑定，当前共 $actions 项'));
    }
  }
  for (final m
      in RegExp(r'''\bevent\s*==\s*["'](\w+)["']''').allMatches(text)) {
    if (!code.startsWith('event', m.start)) continue;
    final name = m[1]!;
    if (!events.contains(name))
      issues.add((line(m.start), '未启用手势 · ' + (controlEvents[name] ?? name)));
  }
  return issues;
}

String remapLuaActions(String text, List<int> numbers) {
  final matches = RegExp(r'(?<![.\w:])action\s*\(\s*(\d+)\s*\)')
      .allMatches(luaCodeOnly(text));
  for (final m in matches.toList().reversed) {
    final n = int.tryParse(m[1]!);
    if (n == null || n < 1 || n > numbers.length) continue;
    final start = m.start + luaCodeOnly(m[0]!).indexOf(m[1]!);
    text = text.replaceRange(
        start, start + m[1]!.length, numbers[n - 1].toString());
  }
  return text;
}

class LuaDocument extends TextEditingController {
  LuaDocument(String source) : super(text: source);
  final _past = <(TextEditingValue, Set<String>?)>[];
  final _future = <(TextEditingValue, Set<String>?)>[];
  Set<String>? Function()? readEvents;
  ValueChanged<Set<String>>? restoreEvents;

  void checkpoint({bool includeEvents = false}) {
    _past.add((
      value.copyWith(composing: TextRange.empty),
      includeEvents ? readEvents?.call() : null
    ));
    if (_past.length > 120) _past.removeAt(0);
    _future.clear();
  }

  void replaceExample(String code, Set<String> events) {
    if (code.length > 8192 || code.contains('\x00')) return;
    checkpoint(includeEvents: true);
    _replaying = true;
    try {
      insert(code, start: 0, end: text.length);
      restoreEvents?.call(events);
    } finally {
      _replaying = false;
    }
  }

  bool _replaying = false;
  String indent = '  ';
  int? errorLine;
  void refreshHighlight() => notifyListeners();
  bool get canUndo => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;
  int get caret => selection.isValid ? selection.extentOffset : text.length;
  int get line => '\n'.allMatches(text.substring(0, caret)).length + 1;
  int get column => caret - text.substring(0, caret).lastIndexOf('\n');
  @override
  set value(TextEditingValue next) {
    if (next.text != text) {
      if (!_replaying && value.composing.isCollapsed) {
        checkpoint();
      }
      errorLine = null;
    }
    super.value = next;
  }

  void undo({bool redo = false}) {
    final from = redo ? _future : _past;
    if (from.isEmpty) return;
    final (edit, events) = from.removeLast();
    (redo ? _past : _future).add((
      value.copyWith(composing: TextRange.empty),
      events == null ? null : readEvents?.call()
    ));
    _replaying = true;
    try {
      value = edit;
      if (events != null) restoreEvents?.call(events);
    } finally {
      _replaying = false;
    }
  }

  bool insert(String source,
      {int? start, int? end, int? cursor, bool select = false}) {
    start ??= selection.isValid ? selection.start : text.length;
    end ??= selection.isValid ? selection.end : text.length;
    final result = text.replaceRange(start, end, source);
    if (result.length > 8192 || result.contains('\x00')) return false;
    value = TextEditingValue(
        text: result,
        selection: TextSelection(
            baseOffset: start + (select ? 0 : cursor ?? source.length),
            extentOffset: start + (cursor ?? source.length)));
    return true;
  }

  bool formatIndent() {
    final rows = text.split('\n');
    final masked = luaCodeOnly(text);
    final blocks =
        RegExp(r'\b(then|do|function|repeat|end|until|elseif|else)\b|[{}]');
    int depth = 0, offset = 0;
    final output = <String>[];
    for (final row in rows) {
      final visible = masked.substring(offset, offset + row.length);
      // Newlines hidden by the lexer are inside a long literal or comment.
      final inside = offset > 0 && masked[offset - 1] != '\n';
      final outdent =
          RegExp(r'^\s*(?:(?:end|else|elseif|until)\b|\})').hasMatch(visible);
      final level = (depth - (outdent ? 1 : 0)).clamp(0, 64);
      output.add(
          inside || row.trim().isEmpty ? row : indent * level + row.trimLeft());
      for (final token in blocks.allMatches(visible)) {
        switch (token[0]) {
          case 'else':
            break;
          case 'elseif':
          case 'end':
          case 'until':
          case '}':
            if (depth > 0) depth--;
          default:
            depth++;
        }
      }
      offset += row.length + 1;
    }
    final formatted = output.join('\n');
    if (formatted == text) return true;
    final row = line;
    if (!insert(formatted, start: 0, end: text.length)) return false;
    jump(row);
    return true;
  }

  void jump(int row) {
    final rows = text.split('\n');
    final pos = rows
        .take((row - 1).clamp(0, rows.length - 1))
        .fold<int>(0, (sum, v) => sum + v.length + 1);
    selection = TextSelection.collapsed(offset: pos);
  }

  void lines(String op) {
    final a = selection.isValid ? selection.start : caret;
    final b = selection.isValid ? selection.end : caret;
    var start = text.substring(0, a).lastIndexOf('\n') + 1;
    var end = text.indexOf('\n', b > a && text[b - 1] == '\n' ? b - 1 : b);
    if (end < 0) end = text.length;
    final block = text.substring(start, end);
    final rows = block.split('\n');
    String out = block;
    int? newStart;
    final relative = a - start;
    switch (op) {
      case '缩进':
        out = rows.map((s) => indent + s).join('\n');
      case '取消缩进':
        out = rows
            .map((s) => s.startsWith(indent)
                ? s.substring(indent.length)
                : s.replaceFirst(RegExp(r'^(  ?|\t)'), ''))
            .join('\n');
      case '注释':
        final remove = rows.every((s) => s.trimLeft().startsWith('--'));
        out = rows
            .map(
                (s) => remove ? s.replaceFirst(RegExp(r'-- ?'), '') : '-- ' + s)
            .join('\n');
      case '复制行':
        out = block + '\n' + block;
      case '删除行':
        out = '';
        if (end < text.length) {
          end++;
        } else if (start > 0) {
          start--;
        }
      case '上移':
        if (start == 0) return;
        final prev = text.substring(0, start - 1).lastIndexOf('\n') + 1;
        out = block + '\n' + text.substring(prev, start - 1);
        start = prev;
        newStart = start;
      case '下移':
        if (end == text.length) return;
        var next = text.indexOf('\n', end + 1);
        if (next < 0) next = text.length;
        out = text.substring(end + 1, next) + '\n' + block;
        newStart = start + next - end;
        end = next;
    }
    if (insert(out, start: start, end: end, select: a != b) &&
        newStart != null) {
      selection = TextSelection(
          baseOffset: newStart + relative,
          extentOffset: (newStart + relative + b - a).clamp(0, text.length));
    }
  }

  String? _tokenSource;
  List<RegExpMatch> _tokens = [];
  @override
  TextSpan buildTextSpan(
      {required BuildContext context,
      TextStyle? style,
      required bool withComposing}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_tokenSource != text) {
      _tokenSource = text;
      _tokens = _token.allMatches(text).toList();
    }
    final tokens = _tokens;
    final stack = <int>[];
    final pair = <int>{};
    for (final m in tokens) {
      final t = m[0]!;
      if ('([{'.contains(t)) stack.add(m.start);
      if (')]}'.contains(t) && stack.isNotEmpty) {
        final open = stack.removeLast();
        if ('([{'.indexOf(text[open]) == ')]}'.indexOf(t) &&
            (caret == open || caret == m.end)) pair.addAll([open, m.start]);
      }
    }
    final spans = <TextSpan>[];
    int offset = 0;
    final composing = value.composing;
    final invalid = errorLine == null ? -1 : errorLine! - 1;
    final lines = invalid < 0 ? const <String>[] : text.split('\n');
    final errorStart = invalid < 0 || invalid >= lines.length
        ? -1
        : lines.take(invalid).fold<int>(0, (n, v) => n + v.length + 1);
    final errorEnd = errorStart < 0 ? -1 : errorStart + lines[invalid].length;
    void add(int end, [Color? color]) {
      if (end <= offset) return;
      final bad = errorStart >= 0 && offset < errorEnd && end > errorStart;
      final mark = withComposing &&
          composing.isValid &&
          !composing.isCollapsed &&
          composing.start < end &&
          composing.end > offset;
      spans.add(TextSpan(
          text: text.substring(offset, end),
          style: TextStyle(
              color: color,
              backgroundColor: pair.contains(offset)
                  ? Theme.of(context).colorScheme.primary.withOpacity(.23)
                  : null,
              decoration: mark || bad ? TextDecoration.underline : null,
              decorationStyle: bad ? TextDecorationStyle.wavy : null,
              decorationColor:
                  bad ? Theme.of(context).colorScheme.error : null)));
      offset = end;
    }

    for (final m in tokens) {
      add(m.start);
      final v = m[0]!;
      final color = v.startsWith('--')
          ? (dark ? 0xff91a59a : 0xff57745c)
          : m[1] != null || v.startsWith('"') || v.startsWith("'")
              ? (dark ? 0xffa7dca4 : 0xff26733c)
              : luaKeywords.contains(v)
                  ? (dark ? 0xffd9b3ff : 0xff8138a2)
                  : _functions.contains(v) || v == 'math'
                      ? (dark ? 0xff92c5ff : 0xff145cb7)
                      : const {
                          'x',
                          'y',
                          'dx',
                          'dy',
                          'elapsed',
                          'width',
                          'height',
                          'Event',
                          'Action',
                          'Curve',
                          'param',
                          'state',
                          'event'
                        }.contains(v)
                          ? (dark ? 0xff7bd7dc : 0xff006c75)
                          : double.tryParse(v) != null ||
                                  v.toLowerCase().startsWith('0x')
                              ? (dark ? 0xffffc18e : 0xffae4b12)
                              : null;
      add(m.end, color == null ? null : Color(color));
    }
    add(text.length);
    return TextSpan(style: style, children: spans);
  }
}

class LuaTyping extends TextInputFormatter {
  LuaTyping({required this.pairs, required this.indent, this.unit = '  '});
  final String unit;
  final bool pairs, indent;
  static const brackets = {'(': ')', '[': ']', '{': '}', '"': '"', "'": "'"};
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue old, TextEditingValue next) {
    if (!next.composing.isCollapsed ||
        !old.selection.isValid ||
        !next.selection.isCollapsed) return next;
    final i = old.selection.start;
    if (next.selection.start != i + 1 ||
        next.text.length != old.text.length - old.selection.end + i + 1)
      return next;
    final ch = next.text[i];
    final before = old.text.substring(0, i);
    final after = old.text.substring(old.selection.end);
    if (next.text != before + ch + after) return next;
    TextEditingValue make(String s, int cursor) => TextEditingValue(
        text: s, selection: TextSelection.collapsed(offset: cursor));
    if (pairs &&
        brackets.containsValue(ch) &&
        after.startsWith(ch) &&
        old.selection.isCollapsed) return make(old.text, i + 1);
    if (pairs && brackets.containsKey(ch) && !before.endsWith('\\'))
      return make(
          before +
              ch +
              old.selection.textInside(old.text) +
              brackets[ch]! +
              after,
          i + 1);
    if (indent) {
      final line = before.split('\n').last;
      if (ch == '\n') {
        final extra = RegExp(r'(\b(then|do|else|repeat)|\bfunction\b.*\))\s*$')
                .hasMatch(line)
            ? unit
            : '';
        final spaces = RegExp(r'^\s*').firstMatch(line)![0]! + extra;
        return make(before + '\n' + spaces + after, i + 1 + spaces.length);
      }
      if (line.startsWith(unit) &&
          RegExp(r'^\s+(?:end|else|until)$').hasMatch(line + ch))
        return make(
            next.text.replaceRange(
                i - line.length, i - line.length + unit.length, ''),
            i + 1 - unit.length);
    }
    return next;
  }
}

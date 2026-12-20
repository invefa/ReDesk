import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/control_program.dart';

class LuaEntry {
  const LuaEntry(this.section, this.signature, this.description, this.example);
  final String section, signature, description, example;
  String get name => signature.split('(').first;
}

final luaReference = [
  const LuaEntry('变量', 'event', '当前手势的名称。', 'event'),
  const LuaEntry('变量', 'x', '触点横坐标，从左到右为 0 到 1。', 'x'),
  const LuaEntry('变量', 'y', '触点纵坐标，从上到下为 0 到 1。', 'y'),
  const LuaEntry('变量', 'state', '初值为 0，可通过状态联动与其他组件共享。', 'state'),
  for (final e in controlEvents.entries)
    LuaEntry('事件', e.key, e.value, 'if event == "' + e.key + '" then\n  \nend'),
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
    r'''(?:--)?\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|"(?:\\.|[^"\\\n])*"?|'(?:\\.|[^'\\\n])*'?|0[xX][\da-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[Ee][+-]?\d+)?|[a-zA-Z_]\w*|[(){}\[\]]''');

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
  final _past = <TextEditingValue>[];
  final _future = <TextEditingValue>[];
  bool _replaying = false;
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
        _past.add(value.copyWith(composing: TextRange.empty));
        if (_past.length > 120) _past.removeAt(0);
        _future.clear();
      }
      errorLine = null;
    }
    super.value = next;
  }

  void undo({bool redo = false}) {
    final from = redo ? _future : _past;
    if (from.isEmpty) return;
    (redo ? _past : _future).add(value.copyWith(composing: TextRange.empty));
    _replaying = true;
    try {
      value = from.removeLast();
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
    switch (op) {
      case '缩进':
        out = rows.map((s) => '  ' + s).join('\n');
      case '取消缩进':
        out = rows
            .map((s) => s.replaceFirst(RegExp(r'^(  ?|\t)'), ''))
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
      case '下移':
        if (end == text.length) return;
        var next = text.indexOf('\n', end + 1);
        if (next < 0) next = text.length;
        out = text.substring(end + 1, next) + '\n' + block;
        end = next;
    }
    insert(out, start: start, end: end, select: a != b);
  }

  @override
  TextSpan buildTextSpan(
      {required BuildContext context,
      TextStyle? style,
      required bool withComposing}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = _token.allMatches(text).toList();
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
                      : const {'x', 'y', 'state', 'event'}.contains(v)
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
  LuaTyping({required this.pairs, required this.indent});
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
            ? '  '
            : '';
        final spaces = RegExp(r'^\s*').firstMatch(line)![0]! + extra;
        return make(before + '\n' + spaces + after, i + 1 + spaces.length);
      }
      if (RegExp(r'^  +(?:end|else|until)$').hasMatch(line + ch))
        return make(
            next.text.replaceRange(i - line.length, i - line.length + 2, ''),
            i - 1);
    }
    return next;
  }
}

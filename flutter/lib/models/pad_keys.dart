const padKeyNames = {
  'Esc': 'VK_ESCAPE',
  'PgUp': 'VK_PRIOR',
  'PgDn': 'VK_NEXT',
  'Del': 'VK_DELETE',
  'Ins': 'VK_INSERT',
  'Space': 'VK_SPACE',
  'PrtScr': 'VK_SNAPSHOT',
  'ScrollLock': 'VK_SCROLL',
  'CapsLock': 'VK_CAPITAL',
  'Backspace': 'VK_BACK',
  'Menu': 'Apps',
  'RAlt': 'RAlt',
  'RCtrl': 'RControl',
  'RShift': 'RShift',
  'RWin': 'RWin',
  'NumAdd': 'VK_ADD',
  'NumSub': 'VK_SUBTRACT',
  'NumMul': 'VK_MULTIPLY',
  'NumDiv': 'VK_DIVIDE',
  'NumDot': 'VK_DECIMAL',
  'NumSep': 'VK_SEPARATOR',
  '/': 'VK_SLASH',
  ';': 'VK_SEMICOLON',
  '[': 'VK_LBRACKET',
  ']': 'VK_RBRACKET',
  ',': 'VK_COMMA',
  "'": 'VK_QUOTE',
  '\\': 'VK_BACKSLASH',
  '-': 'VK_MINUS',
  '=': 'VK_PLUS',
};
const shiftedKeys = {
  '{': '[',
  '}': ']',
  '+': '=',
  '_': '-',
  '?': '/',
  ':': ';',
  '"': "'",
  '|': '\\',
  '<': ',',
  '!': '1',
  '@': '2',
  '#': '3',
  r'$': '4',
  '%': '5',
  '^': '6',
  '&': '7',
  '*': '8',
  '(': '9',
  ')': '0'
};
final padKeyCatalog = <String>[
  'Esc',
  'Tab',
  'Enter',
  'Space',
  'Backspace',
  'Del',
  'Ins',
  'Home',
  'End',
  'PgUp',
  'PgDn',
  'Left',
  'Up',
  'Down',
  'Right',
  'Pause',
  'Clear',
  'Help',
  'Convert',
  'Kana',
  ...padKeyNames.keys,
  ...shiftedKeys.keys,
  for (var i = 1; i <= 12; i++) 'F$i',
  for (var i = 0; i <= 9; i++) 'Numpad$i',
  ...'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'.split('')
].toSet().toList();
const keyAliases = {
  'Enter': '回车',
  'Space': '空格',
  'Backspace': '退格',
  'Del': '删除',
  'Tab': '制表',
  'Esc': '退出',
  'CapsLock': '大写锁定',
  'PrtScr': '截图',
  'Menu': '菜单',
  'Left': '左',
  'Right': '右',
  'Up': '上',
  'Down': '下',
  'NumAdd': '小键盘加',
  'NumSub': '小键盘减',
  'NumMul': '小键盘乘',
  'NumDiv': '小键盘除',
  'NumDot': '小数点',
  'Convert': '转换'
};
({String name, Set<String> modifiers}) decodePadKey(String chord) {
  final mods = <String>{};
  for (final m in RegExp(r'^(?:(?:Ctrl|Alt|Shift|Win)\+)+').allMatches(chord)) {
    mods.addAll(m.group(0)!.split('+').where((e) => e.isNotEmpty));
    chord = chord.substring(m.end);
  }
  if (shiftedKeys.containsKey(chord)) {
    mods.add('Shift');
    chord = shiftedKeys[chord]!;
  }
  return (
    name: padKeyNames[chord] ?? 'VK_' + chord.toUpperCase(),
    modifiers: mods
  );
}

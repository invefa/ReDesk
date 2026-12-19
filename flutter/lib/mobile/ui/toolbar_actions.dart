// Legacy labels are read only when opening an older saved toolbar order.
const toolbarActions = {
  'disconnect': '断开连接',
  'display': '画面设置',
  'keyboard': '键盘',
  'controls': '控制键',
  'chat': '聊天与通话',
  'rotate': '切换屏幕方向',
  'more': '更多操作'
};
List<String> toolbarOrder(Object? saved) {
  const legacy = {
    '退出': 'disconnect',
    '画面': 'display',
    '键盘': 'keyboard',
    '控制': 'controls',
    '聊天': 'chat',
    '旋转': 'rotate',
    '更多': 'more'
  };
  final ids = <String>{};
  if (saved is List) {
    for (final value in saved.whereType<String>()) {
      final id = legacy[value] ?? value;
      if (toolbarActions.containsKey(id)) ids.add(id);
    }
  }
  ids.addAll(toolbarActions.keys);
  return ids.toList();
}

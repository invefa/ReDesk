import 'dart:io';

import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';

const _zhGestureLabels = <String, String>{
  'Touch and gestures': '触控与手势',
  'Scrolling': '滚动',
  'Scroll gesture': '滚动手势',
  'Choose how many fingers swipe to send the mouse wheel. Pick a finger count your phone does not reserve for system gestures.':
      '选择用几根手指滑动来发送鼠标滚轮。请选一个手机没有保留给系统手势的指法。',
  'Two-Finger Swipe': '两指滑动',
  'Three-Finger Swipe': '三指滑动',
  'Four-Finger Swipe': '四指滑动',
  'Scroll direction': '滚动方向',
  'Standard': '标准',
  'Reverse': '反向',
  'Scroll axis': '滚动轴向',
  'Vertical': '垂直',
  'Horizontal': '水平',
  'Both axes': '双轴',
  'Scroll speed': '滚动速度',
  'Slow': '慢',
  'Normal': '标准',
  'Fast': '快',
  'Touch actions': '触控操作',
  'Long press': '长按',
  'Middle Mouse': '鼠标中键',
  'Canvas gestures': '画布手势',
  'Two-finger move and zoom': '双指移动和缩放',
  'Two-finger canvas gestures are paused while two fingers are used for scrolling.':
      '两指用于滚动时，双指画布手势会暂停。',
  'Long press applies when controlling a desktop. Android devices keep native long-press dragging.':
      '长按操作仅在控制桌面端时生效，安卓被控端保留原生长按拖动。',
  'Restore defaults': '恢复默认',
  'Two fingers': '两指',
  'Three fingers': '三指',
  'Four fingers': '四指',
  'Switch to landscape': '切换到横屏',
  'Switch to portrait': '切换到竖屏',
  'Developer': '开发者',
  'Remote toolbar': '远程工具栏',
  'Display and quality': '画质与显示',
  'Keyboard button': '键盘按钮',
  'Input mode button': '输入模式按钮',
  'Orientation button': '横竖屏按钮',
  'Chat button': '聊天按钮',
  'With two-finger scrolling selected, parallel movement scrolls while a pinch zooms the canvas.': '选择双指滚动时，双指同向移动用于滚动，双指捏合用于缩放画布。',
  'Floating toolbar': '悬浮工具栏',
  'Show the blue remote toolbar as a floating panel over the session.': '将蓝色远程工具栏以悬浮面板显示在会话画面上方。',
  'Not generated yet': '尚未生成',
  'Control pad': '悬浮控制盘',
  'Floating control pad': '悬浮控制盘开关',
  'Drag the panel header to reposition it; it snaps to the nearest screen edge.': '拖动面板标题栏可调整位置，松手后吸附到最近的屏幕边缘。',
  'Left click button': '左键按钮',
  'Right click button': '右键按钮',
  'Middle click button': '中键按钮',
  'Scroll buttons': '滚轮按钮',
  'Hold-to-drag button': '按住拖动按钮',
  'Pointer following': '指针跟随',
  'Pointer follow range': '跟随死区范围',
  'Keep the pointer inside the central area before the view pans. Set 0% to restore immediate follow behavior.': '指针在中央区域内移动时保持画面不动，接近区域边缘才平移画面。设为 0% 恢复即时跟随。',
  'ReDesk customization': 'ReDesk定制',
  'Toolbar background': '工具栏背景',
  'Theme blue': '主题蓝',
  'Ink': '墨黑',
  'Ocean': '海蓝',
  'Forest': '松绿',
  'Plum': '梅紫',
  'Graphite': '石墨',
  'Icon tint': '图标着色',
  'White': '白色',
  'Warm white': '暖白',
  'Cyan': '青蓝',
  'Gold': '金色',
  'Dark': '深色',
  'Background opacity': '背景透明度',
  'Advanced gesture settings': '高级手势参数',
  'Scroll start distance': '滚动触发距离',
  'Scroll mismatch tolerance': '双指偏差容限',
  'Higher tolerance accepts more uneven finger movement before deciding that a pinch is zoom.': '容限越高，双指移动越不一致也会优先判定为滚动；偏差较小且双指捏合时才进入缩放。',
  'Velocity scrolling': '惯性滚动',
  'Scroll faster with quicker drags and coast briefly after release.': '快速滑动时适当加快滚动，松手后保留一小段减速惯性。',
  'Pointer edge inset': '指针边缘内缩',
  'Move the view when the pointer crosses this inset from any edge. The pointer keeps an additional 8 dp margin.': '指针跨过距屏幕边缘的内缩距离后平移画面，指针位置另外保留 8 dp 余量。',
};

String translateGesture(String key) {
  final translated = translate(key);
  if (translated != key) return translated;
  if ((Platform.isAndroid || Platform.isIOS) &&
      localeName.toLowerCase().startsWith('zh')) {
    return _zhGestureLabels[key] ?? translated;
  }
  return translated;
}

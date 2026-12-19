import 'package:flutter/material.dart';
import '../common/widgets/keyboard_shortcuts/shortcut_constants.dart';

// Preserve the command names already stored in keyboard and control layouts.
const sessionActions =
    <String, ({String id, String label, IconData icon, String group})>{
  'session:keyboard': (
    id: 'mobile_keyboard',
    label: '切换键盘',
    icon: Icons.keyboard_outlined,
    group: '工具栏'
  ),
  'session:panel': (
    id: 'mobile_panel',
    label: '切换扩展键盘',
    icon: Icons.keyboard_alt_outlined,
    group: '工具栏'
  ),
  'session:nextLayout': (
    id: 'mobile_layout',
    label: '切换键盘布局',
    icon: Icons.swap_horiz,
    group: '工具栏'
  ),
  'chat': (
    id: kShortcutActionToggleChat,
    label: '聊天',
    icon: Icons.chat,
    group: '会话'
  ),
  'resetCanvas': (
    id: kShortcutActionResetCanvas,
    label: '重置画面',
    icon: Icons.fit_screen,
    group: '画面'
  ),
  'session:' + kShortcutActionRefresh: (
    id: kShortcutActionRefresh,
    label: '刷新画面',
    icon: Icons.refresh,
    group: '画面'
  ),
  'session:' + kShortcutActionViewModeAdaptive: (
    id: kShortcutActionViewModeAdaptive,
    label: '自适应',
    icon: Icons.aspect_ratio,
    group: '画面'
  ),
  'session:' + kShortcutActionViewModeOriginal: (
    id: kShortcutActionViewModeOriginal,
    label: '原始尺寸',
    icon: Icons.crop_original,
    group: '画面'
  ),
  'session:' + kShortcutActionToggleShowRemoteCursor: (
    id: kShortcutActionToggleShowRemoteCursor,
    label: '显示或隐藏远程指针',
    icon: Icons.mouse_outlined,
    group: '画面'
  ),
  'session:' + kShortcutActionSwitchDisplayPrev: (
    id: kShortcutActionSwitchDisplayPrev,
    label: '上一台显示器',
    icon: Icons.skip_previous,
    group: '显示器'
  ),
  'session:' + kShortcutActionSwitchDisplayNext: (
    id: kShortcutActionSwitchDisplayNext,
    label: '下一台显示器',
    icon: Icons.skip_next,
    group: '显示器'
  ),
  'session:' + kShortcutActionToggleQualityMonitor: (
    id: kShortcutActionToggleQualityMonitor,
    label: '开关连接监测',
    icon: Icons.monitor_heart_outlined,
    group: '会话'
  ),
  'session:' + kShortcutActionToggleMute: (
    id: kShortcutActionToggleMute,
    label: '静音或恢复声音',
    icon: Icons.volume_off,
    group: '会话'
  ),
  'session:' + kShortcutActionToggleRecording: (
    id: kShortcutActionToggleRecording,
    label: '开始或停止录制',
    icon: Icons.fiber_manual_record,
    group: '会话'
  ),
  'session:' + kShortcutActionSendCtrlAltDel: (
    id: kShortcutActionSendCtrlAltDel,
    label: '发送 Ctrl+Alt+Del',
    icon: Icons.keyboard_command_key,
    group: '会话'
  ),
  'session:' + kShortcutActionToggleToolbar: (
    id: kShortcutActionToggleToolbar,
    label: '展开或收起工具栏',
    icon: Icons.view_week_outlined,
    group: '工具栏'
  ),
};

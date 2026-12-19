import 'package:flutter/material.dart';
import 'rd_ui.dart';
import '../ui/effects.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('外观与动效')),
      body: ListenableBuilder(
          listenable: rdEffects,
          builder: (context, _) {
            Widget toggle(String key, String label) => RdSwitchTile(
                title: Text(label),
                value: rdEffects.enabled(key),
                onChanged: (v) => rdEffects.set(key, v));
            return ListView(children: [
              RdSection('界面动效', [
                toggle('motion', '开启动效'),
                ListTile(
                    title: const Text('动效程度'),
                    trailing: RdSelect(
                        value: rdEffects.level,
                        options: const {
                          'lite': '精简',
                          'normal': '标准',
                          'full': '细腻'
                        },
                        onChanged: (v) => rdEffects.set('level', v))),
                toggle('system', '跟随系统减少动态效果')
              ]),
              RdSection('悬浮控件', [
                toggle('frames', '显示边框'),
                ExpansionTile(title: const Text('单独设置边框'), children: [
                  for (final item in const {
                    'pad': '控制按钮',
                    'float': '悬浮工具栏',
                    'fixed': '固定工具栏',
                    'quality': '质量监测',
                    'chat': '聊天浮窗',
                    'keyboard': '电脑键盘面板'
                  }.entries)
                    ListTile(
                        title: Text(item.value),
                        trailing: RdSelect(
                            value: rdEffects.mode(item.key),
                            options: const {
                              'auto': '跟随全局',
                              'on': '开启',
                              'off': '关闭'
                            },
                            onChanged: (v) => rdEffects.set(
                                item.key, v == 'auto' ? null : v == 'on')))
                ])
              ])
            ]);
          }));
}

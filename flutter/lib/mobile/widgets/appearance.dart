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
              RdSection('远控启动', [toggle('focusStart', '竖屏自适应时放大横向桌面')]),
              RdSection('悬浮控件', [
                toggle('frames', '显示边框'),
              ])
            ]);
          }));
}

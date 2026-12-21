import '../ui/strings.dart';
import '../../models/control_pad_settings.dart';
import 'package:flutter/material.dart';
import 'rd_ui.dart';
import '../ui/effects.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key, required this.onTheme});
  final VoidCallback onTheme;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(rdText('外观与动效')), actions: [
        RdRecovery('外观与动效', {
          '主题色': RdSettingValue.style(ControlPadSettings.instance, 'accent'),
          for (final e in const {
            'motion': '开启动效',
            'level': '动效程度',
            'system': '跟随系统',
            'focusStart': '启动缩放',
            'frames': '悬浮边框',
            'previewPlacement': '预览位置'
          }.entries)
            e.value: RdSettingValue.effect(e.key),
        }, sources: [
          ControlPadSettings.instance,
          rdEffects
        ])
      ]),
      body: ListenableBuilder(
          listenable:
              Listenable.merge([rdEffects, ControlPadSettings.instance]),
          builder: (context, _) {
            Widget toggle(String key, String label) => RdSwitchTile(
                title: Text(rdText(label)),
                value: rdEffects.enabled(key),
                onChanged: (v) => rdEffects.set(key, v));
            final pad = ControlPadSettings.instance;
            return ListView(children: [
              RdSection('主题', [
                RdTile(Icons.brightness_6_outlined, '主题模式', onTheme),
                ListTile(
                    leading: Icon(Icons.color_lens_outlined,
                        size: 21, color: Theme.of(context).colorScheme.primary),
                    title: Text(rdText('主题色')),
                    trailing: RdSelect(
                        value: (pad.appearance['accent'] ?? 0).toString(),
                        options: const {
                          '0': '默认蓝',
                          '4278218099': '青绿',
                          '4284437943': '紫罗兰',
                          '4289618944': '琥珀',
                          '4289734520': '玫红'
                        },
                        onChanged: (v) => pad.updateStyle(
                            'accent', v == '0' ? null : int.parse(v)))),
              ]),
              RdSection('界面动效', [
                toggle('motion', '开启动效'),
                ListTile(
                    title: Text(rdText('动效程度')),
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
              RdSection('组件编辑', [
                ListTile(
                    title: Text(rdText('预览位置')),
                    trailing: RdSelect(
                        value:
                            rdEffects.option('previewPlacement') as String? ??
                                'auto',
                        options: const {
                          'auto': '自动',
                          'top': '固定顶部',
                          'left': '固定左侧',
                          'right': '固定右侧',
                          'collapsed': '默认折叠'
                        },
                        onChanged: (v) => rdEffects.set(
                            'previewPlacement', v == 'auto' ? null : v)))
              ]),
              RdSection('远控启动', [toggle('focusStart', '竖屏自适应时放大横向桌面')]),
              RdSection('悬浮控件', [
                toggle('frames', '显示边框'),
              ])
            ]);
          }));
}

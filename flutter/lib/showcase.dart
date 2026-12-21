import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'mobile/widgets/component_gallery.dart' show LuaExample;
import 'mobile/widgets/floating_control_pad.dart';
import 'mobile/widgets/quality_float.dart';
import 'mobile/widgets/rd_ui.dart';
import 'mobile/widgets/session_controls.dart';
import 'mobile/widgets/session_recovery.dart';
import 'models/control_pad_settings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  ControlPadSettings.instance.layout = ControlLayout()
    ..addEditingStack()
    ..addMouse();
  runApp(const Showcase());
}

class Showcase extends StatefulWidget {
  const Showcase({super.key, this.fontFamily});
  final String? fontFamily;
  @override
  State<Showcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends State<Showcase> with MonitorOptions {
  bool dark = true;
  final deck = ControlPadSettings()
    ..buttonSize = 50
    ..layout = (ControlLayout()..addEditingStack());
  @override
  void initState() {
    super.initState();
    final p = deck.layout.panels.first;
    p.landscape = p.portrait = const Offset(.5, .64);
  }

  @override
  void dispose() {
    deck.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: rdMobileTheme(ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
          fontFamily: widget.fontFamily)),
      home: Builder(builder: (ctx) {
        void open(Widget page) =>
            Navigator.push(ctx, MaterialPageRoute(builder: (_) => page));
        return Scaffold(
            appBar: AppBar(
                title: Row(children: [
                  Image.asset('assets/redesk_mark.png', width: 32),
                  const SizedBox(width: 10),
                  const Text('ReDesk')
                ]),
                actions: [
                  IconButton(
                      tooltip: '切换主题',
                      onPressed: () => setState(() => dark = !dark),
                      icon: Icon(dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined))
                ]),
            body: ListView(children: [
              Container(
                  height: 224,
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xff2254ac), Color(0xff0d2250)])),
                  child: Stack(children: [
                    const Positioned(
                        top: 15,
                        left: 18,
                        child: Text('编辑快捷键',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600))),
                    FloatingControlPad.preview(settings: deck, trace: (_) {}),
                    const Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Text('滑动切换  ·  长按展开',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13)))
                  ])),
              RdSection('远程控制', [
                RdTile(Icons.layers_outlined, '控制布局',
                    () => showSessionControls(ctx, null)),
                RdTile(
                    Icons.mouse_outlined,
                    '编辑左键',
                    () => editControlKey(
                        ctx,
                        pad,
                        pad.layout.keys
                            .where((k) => k.command == 'left')
                            .firstOrNull
                            ?.id,
                        initial: 'left')),
                RdTile(Icons.touch_app_outlined, '画面手势',
                    () => open(const ScreenBindingsPage())),
                RdTile(
                    Icons.monitor_heart_outlined, '连接监测', () => settings(ctx)),
                RdTile(Icons.sync_rounded, '连接与恢复',
                    () => open(const RecoverySettings()))
              ]),
              RdSection('开发与试用', [
                RdTile(Icons.code_rounded, 'Lua 脚本',
                    () => open(const LuaExample())),
                RdTile(Icons.widgets_outlined, '组件库',
                    () => open(const RdPreview()))
              ]),
              const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('本地演示 · 操作仅在当前进程中生效',
                      textAlign: TextAlign.center, style: RdStyle.caption))
            ]));
      }));
}

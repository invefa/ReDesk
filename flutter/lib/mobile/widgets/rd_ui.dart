import 'package:flutter/material.dart';

class RdSection extends StatelessWidget {
  const RdSection(this.title, this.children, {super.key, this.inset = 0});
  final String title;
  final List<Widget> children;
  final double inset;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(left: 3, bottom: 9),
                child: Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: dark
                            ? const Color(0xffa4afbf)
                            : const Color(0xff626f83)))),
          Material(
              color: dark ? const Color(0xff1f232b) : Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                      color: dark
                          ? const Color(0xff303641)
                          : const Color(0xffe4e8ef))),
              child: Padding(
                  padding: EdgeInsets.all(inset),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < children.length; i++) ...[
                          if (i > 0)
                            const Divider(
                                height: 1,
                                indent: 54,
                                endIndent: 16,
                                thickness: .4),
                          children[i]
                        ]
                      ])))
        ]));
  }
}

class RdTile extends StatelessWidget {
  const RdTile(this.icon, this.label, this.tap, {super.key, this.value = ''});
  final IconData icon;
  final String label, value;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: tap,
      leading: Icon(icon, size: 21),
      minLeadingWidth: 22,
      title: Text(label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value.isNotEmpty)
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 5),
        const Icon(Icons.chevron_right, size: 18)
      ]));
}

class RdPreview extends StatefulWidget {
  const RdPreview({super.key});
  @override
  State<RdPreview> createState() => _PreviewState();
}

class _PreviewState extends State<RdPreview> {
  bool dark = false, enabled = true;
  double speed = 1;
  @override
  Widget build(BuildContext context) => Theme(
      data: ThemeData(
          useMaterial3: true,
          brightness: dark ? Brightness.dark : Brightness.light,
          colorSchemeSeed: const Color(0xff093eb0)),
      child: Builder(
          builder: (context) => Scaffold(
              backgroundColor:
                  dark ? const Color(0xff15181e) : const Color(0xfff8f9fc),
              appBar: AppBar(title: const Text('界面预览')),
              body: ListView(children: [
                RdSection('外观', [
                  SwitchListTile(
                      title: const Text('深色模式'),
                      value: dark,
                      onChanged: (v) => setState(() => dark = v))
                ]),
                RdSection('设备与操作', [
                  RdTile(
                      Icons.desktop_windows_outlined,
                      '工作站',
                      () => showModalBottomSheet<void>(
                          context: context,
                          builder: (c) => SafeArea(
                                  child: RdSection('设备操作', [
                                RdTile(
                                    Icons.close, '取消', () => Navigator.pop(c))
                              ]))),
                      value: '在线'),
                  SwitchListTile(
                      title: const Text('指针跟随'),
                      value: enabled,
                      onChanged: (v) => setState(() => enabled = v)),
                  ListTile(
                      title: Text('移动速度  ${speed.toStringAsFixed(1)} 倍'),
                      subtitle: Slider(
                          value: speed,
                          min: .5,
                          max: 2,
                          onChanged: (v) => setState(() => speed = v)))
                ]),
                RdSection(
                    '操作反馈',
                    [
                      FilledButton(
                          onPressed: () => showDialog<void>(
                              context: context,
                              builder: (c) => AlertDialog(
                                      title: const Text('断开当前连接？'),
                                      actions: [
                                        TextButton(
                                            onPressed: () => Navigator.pop(c),
                                            child: const Text('取消')),
                                        FilledButton(
                                            onPressed: () {
                                              Navigator.pop(c);
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(const SnackBar(
                                                      content: Text('预览完成')));
                                            },
                                            child: const Text('确认'))
                                      ])),
                          child: const Text('预览确认弹窗'))
                    ],
                    inset: 16)
              ]))));
}

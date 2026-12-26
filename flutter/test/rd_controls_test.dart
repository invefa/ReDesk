import 'dart:io';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart'
    show ScreenBindingsPage;
import 'package:flutter_hbb/mobile/widgets/display_panel.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/mobile/widgets/rd_ui.dart';
import 'package:flutter_hbb/mobile/pages/redesk_about.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';

void main() {
  testWidgets(
      'gesture canvas keeps hold and two-finger drags out of parent scroll',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 550);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ScreenBindingsPage()));
    final canvas = find.byType(RdTrialCanvas);
    final pos = tester.getCenter(canvas);
    final first = await tester.startGesture(pos);
    await tester.pump(const Duration(milliseconds: 450));
    await first.moveBy(const Offset(0, -95));
    await first.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(canvas), pos);
    final left = await tester.startGesture(pos);
    final right = await tester.startGesture(pos + const Offset(30, 0));
    await left.moveBy(const Offset(0, -130));
    await right.moveBy(const Offset(0, -130));
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(canvas), pos);
    await tester.dragFrom(const Offset(140, 425), const Offset(0, -190));
    await tester.pumpAndSettle();
    expect(tester.getCenter(canvas).dy, lessThan(pos.dy));
  });

  testWidgets('nested sheets remember separate heights and track a drag each frame',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    for (final name in ['parent', 'child']) {
      addTearDown(() => rdEffects.set('sheet-$name-portrait', null));
    }
    final navigator = GlobalKey<NavigatorState>();
    Widget button(String name, Widget content) => Builder(
        builder: (ctx) => TextButton(
            onPressed: () => rdSheet<void>(
                context: ctx, kind: RdSheetKind.settings, heightId: name,
                builder: (_) => Center(child: content)),
            child: Text(name)));
    await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(body: button('parent', button('child', const Text('detail'))))));
    Future<void> open(String name) async {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }
    final grip = find.byKey(const ValueKey('sheet-grip')).last;
    double top() => tester.getTopLeft(grip).dy;
    await open('parent');
    final original = top();
    await open('child');
    final childTop = top();
    expect(childTop, greaterThan(original));
    final drag = await tester.startGesture(tester.getCenter(grip));
    for (final distance in [24.0, 40.0, 60.0]) {
      await drag.moveTo(Offset(195, childTop + 12 + distance));
      await tester.pump(const Duration(milliseconds: 80));
      expect(top(), closeTo(childTop + distance, 1));
    }
    await drag.up();
    await tester.pumpAndSettle();
    final saved = top();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(top(), closeTo(original, 1));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await open('parent');
    expect(top(), closeTo(original, 1));
    await open('child');
    expect(top(), closeTo(saved, 1));
    tester.view.physicalSize = const Size(800, 390);
    await tester.pumpAndSettle();
    expect(top(), closeTo(390 * .04, 1));
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    expect(top(), closeTo(saved, 1));
  });

  testWidgets('sheet grip resizes and toggles fullscreen without losing state',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    addTearDown(() => rdEffects.set('sheet-test-resize-portrait', null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => rdSheet<void>(
                        context: ctx,
                        kind: RdSheetKind.settings,
                        heightId: 'test-resize',
                        builder: (_) => const Column(children: [TextField()])),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final grip = find.byKey(const ValueKey('sheet-grip'));
    final y = tester.getTopLeft(grip).dy;
    final drag = await tester.startGesture(tester.getCenter(grip));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveBy(const Offset(0, -26));
    await tester.pump();
    await drag.moveBy(const Offset(0, -54));
    await drag.up();
    await tester.pumpAndSettle();
    final changed = tester.getTopLeft(grip).dy;
    expect(changed, lessThan(y));
    Future<void> twice() async {
      await tester.tap(grip);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(grip);
      await tester.pumpAndSettle();
    }

    await twice();
    expect(tester.getTopLeft(grip).dy, closeTo(0, 1));
    await twice();
    expect(tester.getTopLeft(grip).dy, closeTo(changed, 1));
    await tester.fling(grip, const Offset(0, -60), 1200);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(grip).dy, closeTo(0, 1));
    await tester.fling(grip, const Offset(0, 120), 1500);
    await tester.pump();
    final released = tester.getTopLeft(grip).dy;
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.getTopLeft(grip).dy, greaterThanOrEqualTo(released));
    await tester.pumpAndSettle();
    expect(grip, findsNothing);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(grip).dy, closeTo(changed, 1));
  });

  testWidgets('seven logo taps reveal a reusable and hideable gallery',
      (tester) async {
    const page = MaterialApp(home: Scaffold(body: AboutBrand('test')));
    addTearDown(() => rdEffects.set('componentGallery', null));
    await tester.pumpWidget(page);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byType(Image));
    }
    await tester.pump();
    expect(find.text('UI 组件库'), findsNothing);
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.text('UI 组件库'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page);
    await tester.tap(find.text('UI 组件库'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('组件库选项'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('隐藏关于页入口'));
    await tester.pumpAndSettle();
    expect(find.text('UI 组件库'), findsNothing);
    expect(rdEffects.option('componentGallery'), isNull);
  });
  testWidgets('settings history survives reopening and ignores stale values',
      (tester) async {
    final test = ValueNotifier<int>(24);
    Widget page() => MaterialApp(
            home: Scaffold(
                body: RdRecovery('reopen', {
          '宽度': RdSettingValue(() => test.value, (v) async {
            test.value = v;
          }, initial: 20)
        }, sources: [
          test
        ])));
    await tester.pumpWidget(page());
    test.value = 38;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page());
    await tester.tap(find.byTooltip('撤销与恢复'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本页设置历史'));
    await tester.pumpAndSettle();
    test.value = 52;
    await tester.tap(find.text('宽度'));
    await tester.pumpAndSettle();
    expect(test.value, 52);
  });
  testWidgets('preview supports large type at narrow width in both themes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: RdPreview()));
    for (final label in ['窄屏预览', '放大文字', '深色', '浅色']) {
      if (label == '窄屏预览' || label == '放大文字') {
        await tester.tap(find.byTooltip('组件库选项'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
  for (final narrow in [false, true]) {
    testWidgets(
        'gallery opens all local examples without connecting, narrow: $narrow',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: RdPreview()));
      if (narrow) {
        for (final choice in ['窄屏预览', '放大文字']) {
          await tester.tap(find.byTooltip('组件库选项'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(choice));
          await tester.pumpAndSettle();
        }
      }
      for (final label in [
        '按钮',
        '开关',
        '单选',
        '多选',
        '滑动条',
        '输入框',
        '搜索框',
        '自适应表单',
        '精确数值',
        '代码编辑器',
        '布局预览',
        '排列形态',
        '选项菜单',
        '设置恢复',
        '底部导航',
        '设置选择行',
        '分段选择',
        '列表与分组',
        '折叠区域',
        '菜单',
        '抽屉',
        '弹窗',
        '控制按键',
        '堆叠',
        '扇形与环形',
        '方向键',
        '网格与条状',
        '分段组合',
        '滚轮与摇杆',
        '连接监测'
      ]) {
        final item = find.text(label);
        if (item.evaluate().isEmpty)
          await tester.scrollUntilVisible(item, 180,
              scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(find.byType(RdPreviewFrame), findsOneWidget, reason: label);
        if (label == '布局预览') {
          await tester.tap(find.text('预览鼠标布局'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('切换预览方向'));
          await tester.pumpAndSettle();
          final hold =
              await tester.startGesture(tester.getCenter(find.text('按住对比')));
          await tester.pump();
          expect(find.text('当前布局'), findsOneWidget);
          await hold.up();
          await tester.pumpAndSettle();
          await tester.tap(find.text('应用布局'));
          await tester.pumpAndSettle();
          expect(find.text('已应用到当前示例'), findsOneWidget);
        }
        if (label == '代码编辑器' &&
            Platform.environment.containsKey('REDESK_CONTROL_LIB')) {
          await tester.tap(find.byTooltip('全屏编辑'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('试用'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('模拟'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('执行一次'));
          await tester.pumpAndSettle();
          expect(find.textContaining('状态 0.0 → 1.0'), findsOneWidget);
          await tester.tap(find.byTooltip('返回编辑页'));
          await tester.pumpAndSettle();
        }
        if (label == '堆叠') {
          await tester.dragFrom(tester.getCenter(find.byType(RdPreviewFrame)),
              const Offset(-32, 0));
          await tester.pumpAndSettle();
          expect(find.textContaining('选中 · '), findsOneWidget);
          await tester.ensureVisible(find.text('抽牌'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('抽牌'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('平移').last);
          await tester.pumpAndSettle();
          expect(find.textContaining('选中 · '), findsNothing);
          expect(find.text('滑动切换，长按展开，轻触试用'), findsOneWidget);
        }
        if (label == '滚轮与摇杆') {
          await tester.drag(
              find.bySemanticsLabel('Scroll').first, const Offset(0, -28));
          await tester.pumpAndSettle();
          await tester.tap(find.text('摇杆'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: label);
      }
    });
  }
  testWidgets('recovery groups slider changes and restores only owned settings',
      (tester) async {
    final size = ValueNotifier<int>(38);
    final other = ValueNotifier<int>(10);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdRecovery('test', {
      '大小': RdSettingValue(() => size.value, (v) async {
        size.value = v;
      }, initial: 40)
    }, sources: [
      size,
      other
    ]))));
    Future<void> choose(String label) async {
      await tester.tap(find.byTooltip('撤销与恢复'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final drag = Object();
    for (final value in [42, 45, 54]) {
      RdRecovery.duringDrag(drag, () => size.value = value);
    }
    other.value = 25;
    await choose('撤销上次修改');
    expect(size.value, 38);
    await choose('重做');
    expect(size.value, 54);
    await choose('恢复本页默认设置');
    await tester.tap(find.text('恢复'));
    await tester.pumpAndSettle();
    expect(size.value, 40);
    await choose('恢复到打开时');
    await tester.tap(find.text('恢复'));
    await tester.pumpAndSettle();
    expect(size.value, 38);
    expect(other.value, 25);
  });
  testWidgets(
      'settings search respects visible routes and opens matching shortcuts',
      (tester) async {
    var opened = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdSettingsIndex(groups: [
      RdSection('远程控制', [RdTile(Icons.widgets, '控制布局', () {})])
    ], shortcuts: [
      RdTile(Icons.tune, '组件默认值', () => opened = true)
    ]))));
    expect(find.text('组件默认值'), findsNothing);
    final field = find.byType(TextField);
    await tester.enterText(field, 'Lua');
    await tester.pumpAndSettle();
    expect(find.text('控制布局'), findsOneWidget);
    await tester.enterText(field, '服务器');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的设置'), findsOneWidget);
    await tester.enterText(field, '长按移动');
    await tester.pumpAndSettle();
    await tester.tap(find.text('组件默认值'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse);
    expect(opened, isTrue);
    await tester.tap(find.byTooltip('清除搜索'));
    await tester.pumpAndSettle();
    expect(find.text('控制布局'), findsOneWidget);
    expect(find.text('组件默认值'), findsNothing);
  });

  testWidgets('segment highlight fills the selected tab after switching',
      (tester) async {
    var index = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, update) => RdSegments(
                    options: const ['组件', '默认设置', '预设库'],
                    index: index,
                    select: (value) => update(() => index = value))))));
    final indicator = find.byWidgetPredicate((w) => w is RdPress && w.selected);
    expect(tester.getSize(indicator).height, greaterThanOrEqualTo(36));
    await tester.tap(find.text('预设库'));
    await tester.pumpAndSettle();
    expect(
        tester.getRect(indicator).contains(tester.getCenter(find.text('预设库'))),
        isTrue);
    expect(
        tester.getRect(indicator).contains(tester.getCenter(find.text('组件'))),
        isFalse);
  });

  testWidgets('selector near bottom edge keeps scaled choices actionable',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 240);
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!),
        home: Scaffold(
            body: Align(
                alignment: Alignment.bottomRight,
                child: RdSelect(
                    value: 'a',
                    options: const {'a': '默认', 'b': '跟随当前主题颜色'},
                    onChanged: (v) => picked = v)))));
    await tester.tap(find.text('默认'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('跟随当前主题颜色'));
    await tester.pumpAndSettle();
    expect(picked, 'b');
    expect(tester.takeException(), isNull);
  });
  testWidgets('display choice expands inline and closes after selection',
      (tester) async {
    String? choice;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdDisplayGroup('缩放模式', [
      for (final v in ['适应窗口', '原始尺寸'])
        TRadioMenu<String>(
            child: Text(v),
            value: v,
            groupValue: '适应窗口',
            onChanged: (v) => choice = v)
    ]))));
    expect(find.text('原始尺寸'), findsNothing);
    await tester.tap(find.text('缩放模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原始尺寸'));
    await tester.pumpAndSettle();
    expect(choice, '原始尺寸');
    expect(find.text('适应窗口'), findsNothing);
  });
  testWidgets('display settings use one sheet and preserve the parent on back',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in [const Size(360, 780), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      String? picked;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => rdDisplaySheet(
                          ctx,
                          (close, open, back) => RdSheetPage(
                                  title: '画面设置',
                                  close: close,
                                  status: const Text('TCP'),
                                  children: [
                                    ListTile(
                                        title: const Text('分辨率'),
                                        onTap: () => open(RdSheetPage(
                                                title: '选择分辨率',
                                                onBack: back,
                                                close: close,
                                                children: [
                                                  RdChoice<String>(
                                                      const Text('高清'),
                                                      '高清',
                                                      '均衡', (v) {
                                                    picked = v;
                                                    back();
                                                  })
                                                ]))),
                                    for (var i = 0; i < 30; i++)
                                      ListTile(title: Text('选项 $i'))
                                  ])),
                      child: const Text('打开'))))));
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.text('分辨率'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('高清'));
      await tester.pumpAndSettle();
      expect(picked, '高清');
      await tester.tap(find.text('分辨率'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('画面设置'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('landscape number entry fits above the IME', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 320);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdNumberButton(
                title: '控制按钮大小',
                min: 32,
                max: 64,
                value: 40,
                unit: 'dp',
                onChanged: (_) {}))));
    await tester.tap(find.text('40 dp'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.text('确定')).dy, lessThan(120));
    expect(tester.takeException(), isNull);
  });
  testWidgets('switch hides state text and accepts taps and drags',
      (tester) async {
    var value = false;
    await tester.pumpWidget(MaterialApp(
        theme: rdMobileTheme(ThemeData.dark()),
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, update) => RdSwitchTile(
                    title: const Text('控制按钮'),
                    value: value,
                    onChanged: (next) => update(() => value = next))))));
    expect(find.text('关'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(find.text('开'), findsNothing);
    await tester.drag(find.byType(Switch), const Offset(-45, 0));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });
  testWidgets('coordinate sliders and nudges both use hundredths',
      (tester) async {
    final writes = <double>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdSlider(
                title: 'x',
                value: .5,
                min: 0,
                max: 1,
                digits: 2,
                onChanged: writes.add))));
    expect(tester.widget<Slider>(find.byType(Slider)).divisions, 100);
    await tester.tap(find.text('0.50'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(writes, [.51]);
  });
  testWidgets('numeric entry validates, steps and cancels without writing',
      (tester) async {
    final writes = <double>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RdSlider(
                title: '留边',
                value: 12,
                min: 0,
                max: 80,
                unit: 'dp',
                onChanged: writes.add))));
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('12 dp');
    for (final invalid in ['81', '-1', '7.5', '']) {
      await tester.enterText(find.byType(TextField), invalid);
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
    }
    await tap('取消');
    expect(writes, isEmpty);
    await tap('12 dp');
    await tester.enterText(find.byType(TextField), '16');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tap('确定');
    expect(writes, [17.0]);
  });
  testWidgets('icon menu selects an action and marks the current choice',
      (tester) async {
    String? choice;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListTile(
                title: const Text('键面'),
                trailing: RdSelect(
                    value: '',
                    options: const {'': '显示文字', 'copy': '复制'},
                    icons: const {'copy': Icons.copy},
                    onChanged: (v) => choice = v)))));
    await tester.tap(find.text('显示文字'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('复制'));
    await tester.pumpAndSettle();
    expect(choice, 'copy');
  });
}

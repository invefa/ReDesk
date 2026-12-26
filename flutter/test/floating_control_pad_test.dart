import 'package:flutter_hbb/mobile/widgets/rd_ui.dart' show RdPreviewFrame;
import 'package:flutter_hbb/mobile/widgets/radial_layout.dart';
import 'package:flutter_hbb/mobile/widgets/quality_float.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'package:flutter_hbb/mobile/widgets/floating_control_pad.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Store {
  final values = <String, String>{};
  String read(String key) => values[key] ?? '';
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Input extends Fake implements InputModel {
  @override
  bool get keyboardPerm => true;
  @override
  Future<void> releasePadButton(MouseButtons button) => sendMouse('up', button);
  final taps = <MouseButtons>[];
  final relativeMoves = <Offset>[];
  @override
  final relativeMouseMode = false.obs;
  final mouseEvents = <(String, MouseButtons)>[];
  final scrolls = <int>[];
  final keys = <String>[];
  @override
  void sendPadKey(String chord) => keys.add(chord);

  @override
  Future<void> tap(MouseButtons button) async => taps.add(button);

  @override
  Future<void> sendMouse(String type, MouseButtons button) async =>
      mouseEvents.add((type, button));

  @override
  Future<void> scroll(int y, {int x = 0}) async => scrolls.add(y);

  @override
  Future<void> sendMobileRelativeMouseMove(double dx, double dy) async =>
      relativeMoves.add(Offset(dx, dy));
}

class _VisibleMonitor extends QualityMonitorModel {
  _VisibleMonitor(FFI ffi) : super(WeakReference(ffi));
  @override
  bool get show => true;
}

class _FfiModel extends Fake implements FfiModel {
  @override
  Never? get rect => null;
  @override
  bool get isPeerAndroid => false;
  @override
  bool get isPeerWindows => false;
}

class _Canvas extends Fake with ChangeNotifier implements CanvasModel {
  @override
  double get x => 0;
  @override
  double get y => 0;
  @override
  double getAdjustY() => 0;
}

class _Cursor extends Fake with ChangeNotifier implements CursorModel {
  @override
  Offset getCursorViewportPosition(double x, double y) =>
      const Offset(-100, -100);
  final moves = <Offset>[];
  @override
  Future<void> updatePan(
      Offset delta, Offset localPosition, bool touchMode) async {
    moves.add(delta);
  }

  final rects = <Rect>[];

  @override
  void addBlockedRect(Rect rect) => rects.add(rect);

  @override
  void removeBlockedRect(Rect rect) => rects.remove(rect);
}

class _Ffi extends Fake implements FFI {
  _Ffi() {
    inputModel = input;
  }

  final input = _Input();
  late final InputModel inputModel;
  final FfiModel ffiModel = _FfiModel();
  final CursorModel cursorModel = _Cursor();
  final CanvasModel canvasModel = _Canvas();
}

void main() {
  testWidgets('keyboard shortcut, locked key and toolbar align after edge drops',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings();
    final ffi = _Ffi();
    final layout = ControlLayout.standard();
    layout.panels.single
      ..visible = false
      ..portrait = const Offset(1, .15)
      ..landscape = const Offset(1, .15)
      ..style = {'barMask': 17, 'size': 48};
    final keyboard = layout.nextId;
    layout.keys.add(ControlKey(keyboard, 'session:keyboard',
        portrait: const Offset(.5, .5), landscape: const Offset(.5, .5),
        style: {'size': 32, 'movable': true}));
    final fixed = layout.nextId;
    layout.keys.add(ControlKey(fixed, 'left',
        portrait: const Offset(1, .85), landscape: const Offset(1, .85),
        style: {'movable': false}));
    await pad.saveLayout(layout);
    for (final size in [const Size(390, 800), const Size(800, 390)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Stack(children: [
        FloatingControlPad(ffi: ffi, settings: pad),
      ]))));
      await tester.pumpAndSettle();
      final shortcut = find.byKey(ValueKey(keyboard));
      await tester.drag(shortcut, Offset(size.width, 0));
      await tester.pumpAndSettle();
      for (final item in [shortcut, find.byKey(ValueKey(fixed)),
          find.byKey(ValueKey('panel-${layout.panels.single.id}'))]) {
        expect(tester.getRect(item).right, closeTo(size.width - 10, .01));
      }
      await tester.tap(find.byIcon(Icons.widgets_outlined));
      await tester.pumpAndSettle();
      final bar = find.byKey(ValueKey('panel-${layout.panels.single.id}'));
      expect(tester.getRect(bar).right, closeTo(size.width - 10, .01));
      await tester.tap(find.byIcon(Icons.expand_more));
      await tester.pumpAndSettle();
      await tester.drag(shortcut, Offset(-size.width, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(shortcut).left, closeTo(10, .01));
    }
  });

  testWidgets('group opacity covers icons, handles, borders and stacked cards',
      (tester) async {
    final boundaryKey = GlobalKey();
    final pad = ControlPadSettings()..defaultOpacity = 40;
    final ffi = _Ffi();
    Future<int> maxAlpha() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final alpha = await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final bytes = data!.buffer.asUint8List();
        var maximum = 0;
        for (var i = 3; i < bytes.length; i += 4) {
          if (bytes[i] > maximum) maximum = bytes[i];
        }
        return maximum;
      });
      return alpha!;
    }

    for (final axis in ['horizontal', 'fan', 'ring', 'grid', 'segments', 'stack']) {
      final group = ControlPanel(0, 'Group',
          axis: axis, foldable: axis != 'stack',
          landscape: const Offset(.5, .5),
          keys: [ControlKey(1, 'left'), ControlKey(2, 'right')]);
      await pad.saveLayout(ControlLayout(panels: [group]), reset: true);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body:
          RepaintBoundary(key: boundaryKey, child: Stack(children: [
        FloatingControlPad(ffi: ffi, settings: pad)
      ])))));
      await tester.pumpAndSettle();
      expect(await maxAlpha(), closeTo(102, 1), reason: axis);
      group.style = {'opacity': 60};
      await pad.saveLayout(ControlLayout(panels: [group]));
      await tester.pumpAndSettle();
      expect(await maxAlpha(), closeTo(153, 1), reason: axis);
      if (group.foldable) {
        await tester.tap(find.byIcon(Icons.expand_more));
        await tester.pumpAndSettle();
        expect(await maxAlpha(), closeTo(153, 1), reason: 'folded $axis');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('session input layer preserves control and canvas taps with keyboard padding',
      (tester) async {
    final pad = ControlPadSettings()
      ..layout = ControlLayout(keys: [ControlKey(0, 'left')]);
    final ffi = _Ffi();
    var canvasTaps = 0;
    for (final bottom in [0.0, 90.0, 0.0]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: Stack(children: [
        Positioned.fill(
            child: GestureDetector(
                behavior: HitTestBehavior.opaque, onTap: () => canvasTaps++)),
        inputControlLayer(pad, EdgeInsets.only(bottom: bottom), null, bottom > 0,
            (insets, obstacle, typing) => FloatingControlPad(
                ffi: ffi, settings: pad, inputInsets: insets, collapse: typing))
      ]))));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(50, 50));
      await tester.tap(find.byKey(const ValueKey(0)));
      await tester.pumpAndSettle();
    }
    expect(canvasTaps, 3);
    expect(ffi.input.mouseEvents, [
      for (var i = 0; i < 3; i++) ...[
        ('down', MouseButtons.left),
        ('up', MouseButtons.left),
      ]
    ]);
  });

  testWidgets('simulated keyboard edits commit only on save', (tester) async {
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(390,800);
    addTearDown(tester.view.reset);
    final pad=ControlPadSettings.instance;
    final previous=pad.layout;
    addTearDown(()=>pad.layout=previous);
    pad.layout=ControlLayout(keys:[ControlKey(0,'left',portrait:const Offset(.25,.2))]);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(ctx)=>TextButton(
      onPressed:()=>showSessionControls(ctx,null,initialTab:1),child:const Text('open'))))));
    for(final text in ['open','位置与避让','模拟键盘编辑']){
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }
    final key=find.descendant(of:find.byType(FloatingControlPad),matching:find.byKey(const ValueKey(0)));
    await tester.drag(key,const Offset(55,40));
    await tester.pumpAndSettle();
    expect(pad.layout.key(0).style,isEmpty);
    await tester.tap(find.text('保存').last);
    await tester.pumpAndSettle();
    expect(pad.layout.key(0).style['inputTall'],isNotNull);
    expect(pad.layout.key(0).portrait,const Offset(.25,.2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('IME moves only covered controls and restores edge distances', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390,800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()..layout=ControlLayout(keys:[
      ControlKey(0,'left',portrait:const Offset(.25,.2)),
      ControlKey(1,'right',portrait:const Offset(.7,.95))
    ]);
    final ffi = _Ffi();
    Future<void> render(double inset,{bool typing=true}) async {
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:SizedBox(
        width:390,height:800-inset,child:Stack(children:[
          FloatingControlPad(ffi:ffi,settings:pad,collapse:typing,inputInsets:EdgeInsets.only(bottom:inset))
        ])))));
      await tester.pumpAndSettle();
    }
    Offset origin(int id)=>tester.getTopLeft(find.byKey(ValueKey(id)));
    await render(0,typing:false);
    final top=origin(0), bottom=origin(1);
    await render(300);
    expect(origin(0),top);
    expect(origin(1).dy,lessThan(460));
    await pad.rememberPosition(1,false,const Offset(210,400),const Offset(330,440));
    await render(330);
    expect(origin(1),const Offset(220,380));
    await render(40,typing:false);
    expect(origin(1).dy,greaterThan(640));
    await render(0,typing:false);
    expect(origin(1),bottom);
    await pad.resetInputPositions(wide:false);
    expect(pad.inputPosition(1,false,const Offset(330,440)),isNull);
  });

  test('typing positions and scale survive serialization and undo', () async {
    final pad=ControlPadSettings()..layout=ControlLayout.standard();
    final group=pad.layout.panels.first;
    await pad.setLocked(false);
    await pad.setInputProperty(group.id,'groupScale',125);
    await pad.rememberPosition(group.id,true,const Offset(295,17),const Offset(300,200));
    expect(pad.groupSide(pad.layout.panels.first),50);
    expect(pad.inputPosition(group.id,true,const Offset(400,180)),const Offset(395,17));
    expect(pad.inputPosition(group.id,false,Offset.zero),isNull);
    pad.rewind();
    expect(pad.inputPosition(group.id,true,Offset.zero),isNull);
  });

  testWidgets('moving a key keeps the folded toolbar at its painted origin', (tester) async {
    final pad = ControlPadSettings();
    final layout = ControlLayout.standard(mouse:true);
    layout.panels.single.visible = false;
    layout.keys.first.style = {'movable':true};
    await pad.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Stack(children:[
      FloatingControlPad(ffi:_Ffi(),settings:pad)
    ]))));
    await tester.pumpAndSettle();
    final ball = find.byIcon(Icons.widgets_outlined);
    final origin = tester.getCenter(ball);
    final key = find.byKey(ValueKey(layout.keys.first.id));
    final start = tester.getCenter(key);
    final gesture = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_indicator).first));
    await gesture.moveBy(const Offset(-38,0));
    await gesture.moveBy(const Offset(-40,0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(key),isNot(start));
    expect(tester.getCenter(ball),origin);
    await gesture.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('a manually folded toolbar survives keyboard transitions', (tester) async {
    final pad = ControlPadSettings();
    await pad.saveLayout(ControlLayout.standard());
    final ffi = _Ffi();
    final toggle = ValueNotifier(0);
    addTearDown(toggle.dispose);
    Future<void> render(bool keyboard) async {
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Stack(children:[
        FloatingControlPad(ffi:ffi,settings:pad,collapse:keyboard,toggle:toggle)
      ]))));
      await tester.pumpAndSettle();
    }
    await render(false);
    toggle.value++;
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    await render(true);
    await render(false);
    expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    await render(true);
    toggle.value++;
    await render(false);
    expect(find.byIcon(Icons.widgets_outlined), findsNothing);
  });

  testWidgets(
      'single editor previews accept scaled track drags, ends and joystick input',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()
      ..layout = ControlLayout(keys: [
        ControlKey(0, 'wheel', style: {'length': 480}),
        ControlKey(1, 'slider',
            style: {'horizontal': true, 'positiveAction': 'Down'}),
        ControlKey(2, 'touchArea', style: {
          'touchMode': 'joystick',
          'widthPct': 250,
          'heightPct': 250
        }),
        ControlKey(3, 'touchArea', style: {'widthPct': 250, 'heightPct': 250}),
      ]);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => Column(children: [
                      for (final k in pad.layout.keys)
                        TextButton(
                            onPressed: () => editControlKey(ctx, pad, k.id),
                            child: Text('edit-${k.id}'))
                    ])))));
    for (final k in pad.layout.keys) {
      await tester.tap(find.text('edit-${k.id}'));
      await tester.pumpAndSettle();
      final frame = find.byType(RdPreviewFrame);
      final origin = tester.getCenter(frame);
      final drag = await tester.startGesture(origin);
      await drag.moveBy(k.id == 0 ? const Offset(0, 24) : const Offset(42, 0));
      await tester.pump();
      final label = ['向下 · ', 'Down · ', '摇杆 · ', '触控板 · '][k.id];
      expect(find.textContaining(label), findsOneWidget);
      await drag.cancel();
      await tester.pumpAndSettle();
      if (k.id == 0) {
        await tester.tapAt(origin - const Offset(0, 52));
        await tester.pumpAndSettle();
        expect(find.text('向上滚动'), findsOneWidget);
      }
      await tester.tap(find.text('取消').first);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('group trial traces shared state without remote input',
      (tester) async {
    final settings = ControlPadSettings()
      ..layout = (ControlLayout()..addClipboardPair());
    final log = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
      FloatingControlPad.preview(settings: settings, trace: log.add)
    ])));
    await tester.tap(find.text('切换'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.paste));
    await tester.pumpAndSettle();
    expect(log.last, contains('Ctrl+V'));
  });

  testWidgets('clipboard pairs switch independently inside groups',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    await settings.saveLayout(ControlLayout()
      ..addClipboardPair()
      ..addClipboardPair());
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    await tester.tap(find.text('切换').first);
    await tester.pumpAndSettle();
    expect(ffi.input.keys, isEmpty);
    await tester.tap(find.byIcon(Icons.paste));
    await tester.tap(find.byIcon(Icons.copy));
    await tester.pumpAndSettle();
    expect(ffi.input.keys, ['Ctrl+V', 'Ctrl+C']);
  });

  testWidgets(
      'linked controls switch icons, visibility and actions only in their session',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    Map step(String command, [int? when]) => {
          'event': 'tap',
          'command': command,
          'delay': 0,
          if (when != null) 'when': when
        };
    final layout = ControlLayout(keys: [
      ControlKey(0, 'Enter', style: {
        'program': {
          'variable': '编辑',
          'steps': [step('state:toggle')]
        }
      }),
      ControlKey(1, 'Ctrl+C', style: {
        'icon': '复制',
        'program': {
          'variable': '编辑',
          'steps': [step('Ctrl+C', 0), step('Ctrl+V', 1)],
          'indicator': {'value': 1, 'icon': '粘贴', 'color': 0xff255743}
        }
      }),
      ControlKey(2, 'Esc', style: {
        'program': {
          'variable': '编辑',
          'steps': [step('Esc')],
          'indicator': {'value': 1, 'hide': true}
        }
      })
    ]);
    await settings.saveLayout(layout);
    Widget pad(int session) => MaterialApp(
            home: Stack(children: [
          FloatingControlPad(
              key: ValueKey('session-$session'), ffi: ffi, settings: settings)
        ]));
    await tester.pumpWidget(pad(1));
    Future<void> press(int id) async {
      await tester.tap(find.byKey(ValueKey(id)).last);
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const ValueKey(2)), findsNothing);
    await press(1);
    await press(0);
    expect(ffi.input.keys, ['Ctrl+C']);
    expect(find.byIcon(Icons.paste), findsOneWidget);
    await press(1);
    await press(2);
    expect(ffi.input.keys, ['Ctrl+C', 'Ctrl+V', 'Esc']);
    await press(0);
    expect(find.byKey(const ValueKey(2)), findsNothing);
    await press(0);
    await tester.pumpWidget(pad(2));
    expect(find.byIcon(Icons.copy), findsOneWidget);
    expect(find.byKey(const ValueKey(2)), findsNothing);
  });

  test('allowed directions and layered quarter circles preserve target spacing',
      () {
    expect(expansionDirection(const Offset(1, 1), 255), 225);
    expect(expansionDirection(const Offset(1, .97), 17), 180);
    expect(expansionDirection(const Offset(0, .97), 17), 0);
    final layout = RadialLayout.fit(
        count: 8,
        side: 40,
        gap: 6,
        viewport: const Size(340, 340),
        degrees: 90,
        heading: 225,
        mode: 'layers',
        perPage: 4,
        page: 0,
        radius: 0)!;
    expect(layout.offsets, hasLength(8));
    expect(layout.offsets.last.distance,
        greaterThan(layout.offsets.first.distance));
    for (final a in layout.offsets) {
      expect(a.dx, lessThanOrEqualTo(.001));
      expect(a.dy, lessThanOrEqualTo(.001));
      for (final b in layout.offsets.where((b) => b != a)) {
        expect((a - b).distance, greaterThanOrEqualTo(45.99));
      }
    }
  });

  testWidgets(
      'dragging a folded group over a fixed mouse key leaves that key in place',
      (tester) async {
    final layout = ControlLayout.standard();
    layout.panels.single
      ..visible = false
      ..landscape = const Offset(.2, .5);
    layout.keys.add(ControlKey(layout.nextId, 'left',
        style: {'movable': false}, landscape: const Offset(.6, .5)));
    final settings = ControlPadSettings()..layout = layout;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final fixed = find.byKey(const ValueKey('mouse-left'));
    final origin = tester.getCenter(fixed);
    final handle = find.byIcon(Icons.widgets_outlined);
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(30, 0));
    await tester.pump();
    final outline = find.byKey(const ValueKey('drag-outline'));
    expect(outline, findsNothing);
    await drag.moveBy(origin - tester.getCenter(handle));
    await tester.pump();
    expect(outline, findsOneWidget);
    expect(tester.getCenter(handle).dx, closeTo(origin.dx, 1));
    await drag.moveBy(const Offset(70, 20));
    await tester.pump();
    expect(tester.getCenter(handle).dx, closeTo(origin.dx + 70, 1));
    expect(tester.getCenter(handle).dy, closeTo(origin.dy + 20, 1));
    await drag.moveBy(const Offset(-70, -20));
    await tester.pump();
    expect(tester.getCenter(fixed), origin);
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(fixed), origin);
    expect(outline, findsNothing);
    expect((tester.getCenter(handle) - origin).distance, greaterThan(35));
    final hold = await tester.startGesture(origin);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Left click'), findsNothing);
    await hold.up();
    await tester.pumpAndSettle();
  });

  testWidgets('moving a group cannot displace any fixed control',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 420);
    addTearDown(tester.view.reset);
    final layout = ControlLayout.standard();
    layout.panels.single
      ..visible = false
      ..landscape = const Offset(.15, .5);
    layout.keys.add(ControlKey(layout.nextId, 'left',
        style: {'movable': false}, landscape: const Offset(.5, .5)));
    final settings = ControlPadSettings()..layout = layout;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final fixed = find.byKey(const ValueKey('mouse-left'));
    final fixedOrigin = tester.getCenter(fixed);
    final handle = find.byIcon(Icons.widgets_outlined);
    final origin = tester.getCenter(handle);
    final drag = await tester.startGesture(origin);
    await drag.moveBy(fixedOrigin - origin);
    await tester.pump();
    expect(tester.getCenter(fixed), fixedOrigin);
    expect(tester.getCenter(handle), isNot(fixedOrigin));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(fixed), fixedOrigin);
  });

  testWidgets(
      'mouse pairs share the right edge in portrait and split in landscape',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings();
    await pad.saveLayout(ControlLayout()..addMouse());
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(
                children: [FloatingControlPad(ffi: _Ffi(), settings: pad)]))));
    for (final wide in [false, true]) {
      tester.view.physicalSize =
          wide ? const Size(800, 390) : const Size(390, 800);
      await tester.pumpAndSettle();
      final wheel = tester.getRect(find.bySemanticsLabel('Scroll'));
      Rect mouse(String name) =>
          tester.getRect(find.byKey(ValueKey('mouse-' + name)));
      expect(mouse('left').center.dx, mouse('right').center.dx);
      expect(mouse('left').bottom, lessThan(mouse('right').top));
      expect(mouse('middle').center.dx, wheel.center.dx);
      expect(mouse('middle').top, greaterThanOrEqualTo(wheel.bottom));
      expect(wheel.center.dx, wide ? lessThan(80) : greaterThan(300));
    }
  });
  testWidgets('holding a mouse button requires confirmation to enable moving',
      (tester) async {
    final pad = ControlPadSettings()..layout = (ControlLayout()..addMouse());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 0),
                    child: const Text('edit'))))));
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    await tap('自由移动');
    expect(find.textContaining('可在编辑布局中调整位置。'), findsOneWidget);
    await tap('开启');
    expect(find.text('允许自由移动？'), findsOneWidget);
    await tap('取消');
    await tap('保存');
    expect(pad.layout.key(0).style['movable'], isNot(true));
  });

  testWidgets(
      'right dock opens left even at the bottom with horizontal directions only',
      (tester) async {
    final pad = ControlPadSettings();
    final layout = ControlLayout.standard();
    layout.panels.single
      ..visible = false
      ..landscape = const Offset(1, 1)
      ..style = {'barMask': 17};
    await pad.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(
                children: [FloatingControlPad(ffi: _Ffi(), settings: pad)]))));
    await tester.pumpAndSettle();
    final handle = tester.getCenter(find.byIcon(Icons.widgets_outlined));
    expect(handle.dx, greaterThan(750));
    await tester.tapAt(handle);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byIcon(Icons.expand_more)), handle);
    final first = tester.getCenter(find.byIcon(Icons.logout_rounded));
    expect(first.dx, lessThan(handle.dx));
    expect(first.dy, handle.dy);
    await tester.tapAt(handle);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byIcon(Icons.widgets_outlined)), handle);
  });

  testWidgets(
      'inherited long press moves a collapsed toolbar by incremental deltas',
      (tester) async {
    final pad = ControlPadSettings()..defaultMovement = 'hold';
    final layout = ControlLayout.standard();
    layout.panels.single
      ..visible = false
      ..snap = false
      ..landscape = const Offset(.5, .5)
      ..style = {};
    await pad.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(
                children: [FloatingControlPad(ffi: _Ffi(), settings: pad)]))));
    await tester.pumpAndSettle();
    final ball = find.byIcon(Icons.widgets_outlined);
    final start = tester.getCenter(ball);
    await tester.drag(ball, const Offset(70, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(ball), start);
    final interrupted = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 400));
    await interrupted.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(tester.getCenter(ball).dx, greaterThan(start.dx));
    await interrupted.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(ball), start);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(ball).dx - start.dx, closeTo(75, 2));
  });

  testWidgets('corner fan supports paging, folding and restoring the edge',
      (tester) async {
    final pad = ControlPadSettings();
    final layout = ControlLayout()..addCornerFan();
    layout.panels.single.style.addAll({'distribution': 'pages', 'perPage': 2});
    await pad.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(
                children: [FloatingControlPad(ffi: _Ffi(), settings: pad)]))));
    await tester.pumpAndSettle();
    final handle = find.byIcon(Icons.widgets_outlined);
    final origin = tester.getCenter(handle);
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    await tester.fling(
        find.byIcon(Icons.expand_more), const Offset(-100, 0), 600);
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle), origin);
  });

  for (final compact in [true, false]) {
    testWidgets('locked monitor passes through pointers except its buttons, compact=$compact',
        (tester) async {
      final pad = ControlPadSettings.instance;
      final before = Map<String, dynamic>.of(pad.appearance);
      addTearDown(() => pad.appearance = before);
      pad.appearance = {'monitor': {'compact': compact, 'lock': true}};
      final ffi = _Ffi();
      final monitor = _VisibleMonitor(ffi);
      final down = <int>[];
      var moves = 0;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Stack(children: [
        Positioned.fill(child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => down.add(e.pointer),
            onPointerMove: (_) => moves++)),
        Positioned.fill(child: QualityFloat(monitor)),
      ]))));
      await tester.pumpAndSettle();
      final window = find.byType(QualityPanel);
      final bounds = tester.getRect(window);
      final lockCenter = bounds.topRight + const Offset(-16, 16);
      expect(tester.getCenter(find.byIcon(Icons.lock_outline)), lockCenter);
      expect(find.byIcon(Icons.tune), compact ? findsNothing : findsOneWidget);
      expect(find.text('等待采样'), compact ? findsNothing : findsOneWidget);
      final point = bounds.bottomLeft + const Offset(35, -12);
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 90));
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(down.length, 2);
      expect(find.text('紧凑模式'), findsNothing);
      final first = await tester.startGesture(point);
      final other = await tester.startGesture(bounds.topLeft + const Offset(16, 12));
      await first.moveBy(const Offset(0, -20));
      await other.moveBy(const Offset(20, 0));
      await first.up();
      await other.up();
      await tester.pumpAndSettle();
      expect(moves, 2);
      expect(down.length, 4);
      expect(tester.getRect(window), bounds);
      if (!compact) {
        await tester.tap(find.byIcon(Icons.tune));
        await tester.pumpAndSettle();
        expect(find.text('紧凑模式'), findsOneWidget);
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.lock_outline));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_open_rounded), findsOneWidget);
      expect(tester.getCenter(find.byIcon(Icons.lock_open_rounded)), lockCenter);
      expect(down.length, 4);
      await tester.dragFrom(point, const Offset(-45, 70));
      await tester.pumpAndSettle();
      expect(tester.getRect(window), isNot(bounds));
      final target = tester.getRect(window).bottomLeft + const Offset(35, -12);
      await tester.tapAt(target);
      await tester.pump(const Duration(milliseconds: 90));
      await tester.tapAt(target);
      await tester.pumpAndSettle();
      expect(find.text('紧凑模式'), findsOneWidget);
      expect(down.length, 4);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('short monitor keeps timeline controls above scrolling rows',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
        width: 150, height: 120,
        child: QualityPanel(compact: false, locked: false,
            config:MonitorConfig({}), charts:const [14], onLock: () {}, onSettings: () {},
            samples: const [VideoSample(timeMs: 1000, latency: 20, videoFps: 50,
              renderFps: 45, queueMs: 2.5, conversionMs: 4.0)],
            rows: [for (var i = 0; i < 14; i++) QualityMetric(i, null)])))));
    await tester.pumpAndSettle();
    final lock = tester.getRect(find.byIcon(Icons.lock_open_rounded));
    expect(find.textContaining('2.5 ms',findRichText:true), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byIcon(Icons.lock_open_rounded)), lock);
    expect(tester.getRect(find.byType(ListView)).top, greaterThanOrEqualTo(lock.bottom));
    expect(find.textContaining('2.5 ms',findRichText:true), findsOneWidget);
    expect(find.text('绘制间隔').hitTestable(), findsOneWidget);
  });

  testWidgets(
      'monitor clears two real groups and restores its corner when removed',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ffi = _Ffi();
    final monitor = _VisibleMonitor(ffi);
    final settings = ControlPadSettings();
    final layout = ControlLayout.standard();
    layout.panels.single
      ..dock = 'top'
      ..axis = 'horizontal';
    layout.addDirectionalPad();
    layout.panels.last
      ..portrait = const Offset(1, .12)
      ..landscape = const Offset(1, .12);
    final bounds = ValueNotifier<List<Rect>>(const []);
    addTearDown(bounds.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(
          ffi: ffi,
          settings: settings,
          onBounds: (rects, _) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => bounds.value = rects);
          }),
      Positioned.fill(
          child: ValueListenableBuilder<List<Rect>>(
              valueListenable: bounds,
              builder: (_, controls, __) =>
                  QualityFloat(monitor, controls: controls)))
    ]))));
    final window = find
        .descendant(
            of: find.byType(QualityFloat), matching: find.byType(Material))
        .first;
    for (final size in [const Size(360, 780), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      await settings.saveLayout(layout.copy(), reset: true);
      await tester.pumpAndSettle();
      expect(bounds.value, hasLength(2));
      final rect = tester.getRect(window);
      expect(bounds.value.any(rect.overlaps), isFalse);
      expect(rect.right, lessThanOrEqualTo(size.width));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      await settings.saveLayout(ControlLayout(), reset: true);
      await tester.pumpAndSettle();
      expect(tester.getRect(window).topRight, Offset(size.width - 8, 8));
      final pad = ControlPadSettings.instance;
      pad.togglePan();
      try {
        await tester.pumpAndSettle();
        final exit = Rect.fromCenter(
            center: Offset(size.width / 2, 24), width: 160, height: 48);
        expect(tester.getRect(window).overlaps(exit), isFalse);
      } finally {
        pad.togglePan();
        await tester.pumpAndSettle();
      }
      expect(tester.getRect(window).topRight, Offset(size.width - 8, 8));
    }
  });

  testWidgets('directional preset positions four arrows around Enter',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout()..addDirectionalPad());
    final ffi = _Ffi();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final group = settings.layout.panels.single;
    final centers = [
      for (final key in group.keys)
        tester.getCenter(find.byKey(ValueKey(key.id)))
    ];
    expect(centers[0].dx, centers[2].dx);
    expect(centers[4].dx, centers[2].dx);
    expect(centers[0].dy, lessThan(centers[2].dy));
    expect(centers[4].dy, greaterThan(centers[2].dy));
    expect(centers[1].dx, lessThan(centers[2].dx));
    expect(centers[3].dx, greaterThan(centers[2].dx));
    final up = await tester.startGesture(centers[0]);
    expect(ffi.input.keys, ['Up']);
    await tester.pump(const Duration(milliseconds: 340));
    expect(ffi.input.keys, ['Up']);
    await tester.pump(const Duration(milliseconds: 100));
    expect(ffi.input.keys, ['Up', 'Up', 'Up']);
    await up.cancel();
    await tester.pump(const Duration(milliseconds: 500));
    expect(ffi.input.keys, hasLength(3));
  });

  testWidgets('touch area moves the pointer and a slider stops on cancel',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout(keys: [
      ControlKey(1, 'touchArea',
          style: {'widthPct': 300, 'heightPct': 200, 'touchSpeed': 150}),
      ControlKey(2, 'slider', style: {
        'positiveAction': 'Down',
        'trackSpeed': 20,
        'trackDeadZone': 5
      })
    ]));
    final ffi = _Ffi();
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final touch = find.byIcon(Icons.touch_app);
    await tester.tap(touch);
    expect(ffi.input.taps, [MouseButtons.left]);
    await tester.drag(touch, const Offset(36, 0));
    expect((ffi.cursorModel as _Cursor).moves, isNotEmpty);
    final drag = await tester
        .startGesture(tester.getCenter(find.byKey(const ValueKey(2))));
    await drag.moveBy(const Offset(0, 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ffi.input.keys, isEmpty);
    await drag.moveBy(const Offset(0, 45));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ffi.input.keys, contains('Down'));
    await drag.cancel();
    final sent = ffi.input.keys.length;
    await tester.pump(const Duration(milliseconds: 300));
    expect(ffi.input.keys, hasLength(sent));
  });

  testWidgets('joystick ignores its dead zone and stops after release',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout(keys: [
      ControlKey(1, 'touchArea', style: {
        'widthPct': 300,
        'heightPct': 300,
        'touchMode': 'joystick',
        'joystickSpeed': 100,
        'joystickDeadZone': 14,
        'touchTap': true
      })
    ]));
    final ffi = _Ffi();
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final target = find.byKey(const ValueKey(1));
    final gesture = await tester.startGesture(tester.getCenter(target));
    await gesture.moveBy(const Offset(4, 0));
    await tester.pump(const Duration(milliseconds: 96));
    expect((ffi.cursorModel as _Cursor).moves, isEmpty);
    await gesture.moveBy(const Offset(32, 0));
    await tester.pump(const Duration(milliseconds: 96));
    final moves = (ffi.cursorModel as _Cursor).moves;
    expect(moves, isNotEmpty);
    expect(moves.every((delta) => delta.dx > 0), isTrue);
    final center = tester.getCenter(target);
    final radius = tester.getSize(target).shortestSide / 2;
    await gesture.moveTo(center + Offset(radius, 0));
    await tester.pump(const Duration(milliseconds: 64));
    final maxSpeed = moves.last.dx;
    await gesture.moveTo(center + Offset(3 * radius, 0));
    await tester.pump(const Duration(milliseconds: 64));
    expect(moves.last.dx, closeTo(maxSpeed, .001));
    await gesture.moveTo(center);
    await tester.pump(const Duration(milliseconds: 64));
    await gesture.up();
    final sent = moves.length;
    await tester.pump(const Duration(milliseconds: 96));
    expect(moves, hasLength(sent));
    expect(ffi.input.taps, isEmpty);
  });

  testWidgets(
      'joystick uses relative mouse mode and taps left on a short press',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout(keys: [
      ControlKey(1, 'touchArea', style: {
        'widthPct': 300,
        'heightPct': 300,
        'touchMode': 'joystick',
        'joystickDeadZone': 10
      })
    ]));
    final ffi = _Ffi();
    ffi.input.relativeMouseMode.value = true;
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final target = find.byKey(const ValueKey(1));
    final gesture = await tester.startGesture(tester.getCenter(target));
    await gesture.moveBy(const Offset(36, -12));
    await tester.pump(const Duration(milliseconds: 96));
    expect(ffi.input.relativeMoves, isNotEmpty);
    expect(
        ffi.input.relativeMoves.every((delta) => delta.dx > 0 && delta.dy < 0),
        isTrue);
    await gesture.cancel();
    final sent = ffi.input.relativeMoves.length;
    await tester.pump(const Duration(milliseconds: 96));
    expect(ffi.input.relativeMoves, hasLength(sent));

    final tap = await tester.startGesture(tester.getCenter(target));
    await tap.up();
    await tester.pump();
    expect(ffi.input.taps, [MouseButtons.left]);
  });
  testWidgets('independent scroll keys stop only their own pointer',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout()
      ..keys.addAll([ControlKey(1, 'scrollUp'), ControlKey(2, 'scrollDown')]));
    final ffi = _Ffi();
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final up = await tester
        .startGesture(tester.getCenter(find.byIcon(Icons.keyboard_arrow_up)));
    final down = await tester
        .startGesture(tester.getCenter(find.byIcon(Icons.keyboard_arrow_down)));
    await down.up();
    await tester.pump(const Duration(milliseconds: 210));
    expect(ffi.input.scrolls, [1, -1, 1, 1]);
    await up.cancel();
    await tester.pump(const Duration(milliseconds: 300));
    expect(ffi.input.scrolls, hasLength(4));
  });

  testWidgets(
      'preview stack opens the selected key and cancellation preserves the group',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    final original = pad.layout;
    addTearDown(() async {
      await pad.saveLayout(original, reset: true);
    });
    await pad.saveLayout(
        ControlLayout.standard()
          ..addEditingStack()
          ..addMouse(),
        reset: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => showSessionControls(ctx, null),
                    child: const Text('open'))))));
    Future<void> tap(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.text(label), 130,
            scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(find.text(label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('open');
    await tap('编辑快捷键');
    final preview = find.byType(FloatingControlPad);
    Finder icon(IconData data) =>
        find.descendant(of: preview, matching: find.byIcon(data));
    expect(icon(Icons.copy), findsOneWidget);
    await tester.tap(find.byTooltip('播放预览'));
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(icon(Icons.paste), findsOneWidget);
    await tester.dragFrom(
        tester.getCenter(icon(Icons.paste)), const Offset(35, 0));
    await tester.pumpAndSettle();
    final startPoint = tester.getCenter(icon(Icons.copy));
    final hold = await tester.startGesture(startPoint);
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    final option = find.byKey(const ValueKey('browse-card-1'));
    expect(option, findsOneWidget);
    final frame = tester.getRect(preview);
    expect(find.byKey(const ValueKey('browse-card-0')), findsNothing);
    for (var i = 1; i < 4; i++) {
      final tile = tester.getRect(find.byKey(ValueKey('browse-card-$i')));
      expect(frame.contains(tile.topLeft), isTrue);
      expect(frame.contains(tile.bottomRight), isTrue);
      expect(tile.contains(startPoint), isFalse);
    }
    await hold.moveTo(tester.getCenter(option));
    await tester.pump();
    await hold.up();
    await tester.pumpAndSettle();
    expect(icon(Icons.paste), findsOneWidget);
    final secondHold =
        await tester.startGesture(tester.getCenter(icon(Icons.paste)));
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('browse-card-1')), findsNothing);
    expect(find.byKey(const ValueKey('browse-card-0')), findsOneWidget);
    await secondHold.up();
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getCenter(icon(Icons.paste)), const Offset(40, 0));
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getCenter(icon(Icons.copy)), const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(icon(Icons.paste), findsOneWidget);
    await tester.tapAt(tester.getCenter(icon(Icons.paste)));
    await tester.pumpAndSettle();
    expect(find.text('编辑控制组件'), findsOneWidget);
    await tap('图标');
    await tap('文字');
    await tester.enterText(find.byType(EditableText), '测试');
    await tester.pumpAndSettle();
    await tap('取消');
    expect(pad.layout.panels.last.keys[1].style['label'], isNull);
    expect(icon(Icons.paste), findsOneWidget);
    tester.view.physicalSize = const Size(800, 390);
    await tester.pumpAndSettle();
    expect(icon(Icons.paste), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('stack fans open inward at corners and honor restricted headings', () {
    const area = Rect.fromLTRB(28, 28, 372, 672);
    for (final origin in [
      area.topLeft,
      area.topRight,
      area.bottomLeft,
      area.bottomRight
    ]) {
      final placement = RadialLayout.place(
          origin: origin,
          area: area,
          side: 48,
          count: 4,
          ring: false,
          style: const {'autoArc': true})!;
      expect((placement.center - origin).distance, lessThan(.001));
      expect(placement.points, hasLength(4));
      for (final point in placement.points) {
        expect(area.inflate(.001).contains(point), isTrue);
      }
    }
    final fixed = RadialLayout.place(
        origin: area.centerRight,
        area: area,
        side: 48,
        count: 3,
        ring: false,
        style: const {'directions': 1, 'arc': 90})!;
    expect(fixed.center.dx, lessThan(area.right));
    expect(fixed.points.every((p) => p.dx > fixed.center.dx), isTrue);
  });

  test(
      'changing shape restores previous options across save and undo snapshots',
      () {
    final layout = ControlLayout()..addEditingStack();
    final p = layout.panels.single;
    p.rearrange('fan', nested: false);
    expect(p.foldable, isTrue);
    expect(p.visible, isFalse);
    p.style['arc'] = 120;
    p.foldable = false;
    p.visible = true;
    p.rearrange('ring', nested: false);
    expect(p.foldable, isTrue);
    expect(p.style['arc'], isNull);
    final restored = layout.copy().panels.single
      ..rearrange('fan', nested: false);
    expect(restored.foldable, isFalse);
    expect(restored.style['arc'], 120);
    restored.rearrange('stack', nested: false);
    expect(restored.foldable, isFalse);
    expect(restored.visible, isTrue);
  });

  testWidgets('undo to an empty group keeps the preview and redo available',
      (tester) async {
    final pad = ControlPadSettings.instance;
    final original = pad.layout;
    addTearDown(() => pad.saveLayout(original, reset: true));
    await pad.saveLayout(
        ControlLayout(panels: [ControlPanel(1, 'empty', axis: 'grid')]),
        reset: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => showSessionControls(ctx, null),
                    child: const Text('open'))))));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder.last);
      await tester.pumpAndSettle();
    }

    await tap(find.text('open'));
    await tap(find.text('empty'));
    await tap(find.byTooltip('重命名'));
    await tester.enterText(find.byType(EditableText), 'changed');
    await tap(find.text('确定'));
    await tap(find.byTooltip('撤销'));
    expect(find.byType(RdPreviewFrame), findsOneWidget);
    await tap(find.byTooltip('重做'));
    expect(find.text('changed'), findsOneWidget);
  });

  testWidgets('editing nested groups stages changes until the outer save',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    final original = pad.layout;
    addTearDown(() => pad.saveLayout(original, reset: true));
    final layout = ControlLayout(panels: [ControlPanel(0, 'root')]);
    final child = layout.addChild(0, 'grid', 'nested');
    child.keys.add(ControlKey(layout.nextId, 'Ctrl+C'));
    await pad.saveLayout(layout, reset: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => showSessionControls(ctx, null),
                    child: const Text('open'))))));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder.last);
      await tester.pumpAndSettle();
    }

    await tap(find.text('open'));
    await tap(find.text('root'));
    final preview = find.byType(RdPreviewFrame);
    expect(preview, findsOneWidget);
    for (final save in [false, true]) {
      await tap(find.text('nested'));
      await tap(find.byTooltip('重命名'));
      await tester.enterText(find.byType(EditableText), 'renamed');
      await tap(find.text('确定'));
      await tap(find.byTooltip('撤销'));
      expect(find.text('nested'), findsNWidgets(2));
      expect(find.text('renamed'), findsNothing);
      expect(preview, findsNWidgets(2));
      await tap(find.byTooltip('重做'));
      await tap(find.text('保存'));
      expect(find.text('renamed'), findsOneWidget);
      expect(pad.layout.panels.last.name, 'nested');
      await tap(save ? find.text('保存') : find.byTooltip('返回'));
      if (!save) await tap(find.text('root'));
    }
    expect(pad.layout.panels.last.name, 'renamed');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('opening a sibling closes its branch without moving fixed keys',
      (tester) async {
    final settings = ControlPadSettings();
    final root = ControlPanel(0, 'root',
        foldable: false, landscape: const Offset(.5, .5));
    final layout = ControlLayout(panels: [root]);
    final first = layout.addChild(0, 'grid', 'one');
    final second = layout.addChild(0, 'grid', 'two');
    final leaf = layout.addChild(first.id, 'grid', 'leaf');
    leaf.keys.add(ControlKey(layout.nextId, 'Ctrl+C', style: {'icon': '复制'}));
    second.keys.add(ControlKey(layout.nextId, 'Ctrl+V', style: {'icon': '粘贴'}));
    final fixed = ControlKey(layout.nextId, 'Enter',
        landscape: const Offset(.47, .405), style: {'movable': false});
    layout.keys.add(fixed);
    await settings.saveLayout(layout);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final key = find.byKey(ValueKey(fixed.id));
    final origin = tester.getCenter(key);
    Future<void> open(String name) async {
      await tester.tap(find.byTooltip('打开' + name));
      await tester.pumpAndSettle();
      expect(tester.getCenter(key), origin);
    }

    await open('one');
    await open('leaf');
    expect(find.byIcon(Icons.copy), findsOneWidget);
    await open('two');
    expect(find.byIcon(Icons.copy), findsNothing);
    expect(find.byIcon(Icons.paste), findsOneWidget);
    await open('one');
    expect(find.byIcon(Icons.paste), findsNothing);
    expect(find.byIcon(Icons.copy), findsNothing);
  });
  for (final axis in ['grid', 'stack', 'fan', 'ring', 'horizontal']) {
    testWidgets('nested $axis opens, sends input and closes outside',
        (tester) async {
      final settings = ControlPadSettings();
      final ffi = _Ffi();
      final layout = ControlLayout(panels: [
        ControlPanel(0, 'root',
            foldable: false, landscape: const Offset(.5, .5))
      ]);
      final child = layout.addChild(0, axis, 'nested');
      child.keys
          .add(ControlKey(layout.nextId, 'Ctrl+C', style: {'icon': '复制'}));
      if (axis == 'stack') {
        child.keys
            .add(ControlKey(layout.nextId, 'Ctrl+V', style: {'icon': '粘贴'}));
      }
      await settings.saveLayout(layout);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Stack(children: [
        FloatingControlPad(ffi: ffi, settings: settings)
      ]))));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.copy), findsNothing);
      await tester.tap(find.byIcon(Icons.widgets_outlined));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.byIcon(Icons.copy)));
      await tester.pumpAndSettle();
      expect(ffi.input.keys, ['Ctrl+C']);
      expect(find.byIcon(Icons.copy), findsOneWidget);
      await tester.tapAt(const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.copy), findsNothing);
    });
  }
  testWidgets(
      'long press opens above the thumb in the upper half and sideways at the top',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    for (final y in [.4, .12, 0.0]) {
      final settings = ControlPadSettings();
      final layout = ControlLayout()..addEditingStack();
      layout.panels.single.portrait = Offset(.98, y);
      await settings.saveLayout(layout);
      await tester.pumpWidget(MaterialApp(
          home: Stack(children: [
        FloatingControlPad.preview(key: ValueKey(y), settings: settings)
      ])));
      await tester.pumpAndSettle();
      final origin = tester.getCenter(find.byIcon(Icons.copy));
      final hold = await tester.startGesture(origin);
      await tester.pump(const Duration(milliseconds: 750));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('browse-card-0')), findsNothing);
      for (var i = 1; i < 4; i++) {
        final tile = tester.getRect(find.byKey(ValueKey('browse-card-$i')));
        expect(tile.top, greaterThanOrEqualTo(0));
        expect(tile.right, lessThanOrEqualTo(360));
        if (y > 0) {
          expect(tile.bottom, lessThan(origin.dy - 15));
        } else {
          expect(tile.right, lessThan(origin.dx - 15));
        }
      }
      final target = find.byKey(const ValueKey('browse-card-1'));
      await hold.moveTo(tester.getCenter(target));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: target,
              matching: find.byWidgetPredicate((w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration)
                          .border
                          ?.dimensions
                          .resolve(TextDirection.ltr)
                          .left ==
                      1.5)),
          findsOneWidget);
      await hold.up();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.paste), findsOneWidget);
    }
  });
  for (final effect in ['flip', 'fade', 'draw']) {
    testWidgets(
        '$effect retains backing slots through drag, reversal and release',
        (tester) async {
      final layout = ControlLayout()..addEditingStack();
      layout.panels.single
        ..landscape = const Offset(.5, .5)
        ..style = {'stackEffect': effect};
      final pad = ControlPadSettings()..layout = layout;
      await tester.pumpWidget(MaterialApp(
          home: Stack(children: [FloatingControlPad.preview(settings: pad)])));
      await tester.pumpAndSettle();
      final origin = tester.getCenter(find.byIcon(Icons.copy));
      final slots = [
        for (int i = 1; i < 3; i++) find.byKey(ValueKey('deck-back-$i'))
      ];
      final positions = slots.map(tester.getCenter).toList();
      final drag = await tester.startGesture(origin);
      for (final x in [30.0, 15.0, -3.0, -32.0]) {
        await drag.moveTo(origin + Offset(x, 0));
        await tester.pump();
        expect(slots.map(tester.getCenter), positions);
        expect(
            find.byWidgetPredicate((w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                ((w.decoration as BoxDecoration)
                            .border
                            ?.dimensions
                            .resolve(TextDirection.ltr)
                            .left ??
                        0) >
                    1),
            findsNothing);
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(slots.map(tester.getCenter), positions);
      expect(find.byIcon(Icons.paste), findsOneWidget);
    });
  }

  testWidgets('draw highlights the incoming card only past the threshold',
      (tester) async {
    final settings = ControlPadSettings();
    final layout = ControlLayout()..addEditingStack();
    layout.panels.single
      ..landscape = const Offset(.5, .5)
      ..style = {
        'stackEffect': 'draw',
        'drawThreshold': 80,
        'stackHighlight': true
      };
    await settings.saveLayout(layout);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(
                children: [FloatingControlPad.preview(settings: settings)]))));
    await tester.pumpAndSettle();
    final origin = tester.getCenter(find.byIcon(Icons.copy));
    final drag = await tester.startGesture(origin);
    final highlight = find.byWidgetPredicate((w) {
      if (w is! DecoratedBox || w.decoration is! BoxDecoration) return false;
      final border = (w.decoration as BoxDecoration).border;
      return border is Border && border.top.width == 2;
    });
    await drag.moveTo(origin - const Offset(60, 0));
    await tester.pump();
    expect(highlight, findsOneWidget);
    await drag.moveTo(origin - const Offset(12, 0));
    await tester.pump();
    expect(highlight, findsNothing);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.copy), findsOneWidget);
  });

  for (final effect in ['linear', 'shift']) {
    testWidgets(
        '$effect commits one full step while still held, supports reversal',
        (tester) async {
      final settings = ControlPadSettings();
      final layout = ControlLayout()..addEditingStack();
      layout.panels.single
        ..style = {'stackEffect': effect}
        ..landscape = const Offset(.5, .5);
      await settings.saveLayout(layout);
      await tester.pumpWidget(MaterialApp(
          home: Stack(
              children: [FloatingControlPad.preview(settings: settings)])));
      await tester.pumpAndSettle();
      final origin = tester.getCenter(find.byIcon(Icons.copy));
      final drag = await tester.startGesture(origin);
      await drag.moveBy(const Offset(-27, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      if (effect == 'shift') {
        expect(find.byKey(const ValueKey('drawn-card')), findsOneWidget);
      } else {
        expect(tester.getCenter(find.byIcon(Icons.copy)).dy,
            closeTo(origin.dy, .1));
      }
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byIcon(Icons.paste)), origin);
      if (effect == 'shift') {
        expect(find.byKey(const ValueKey('deck-back-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('deck-back-2')), findsNothing);
        expect(
            tester.getCenter(find.byIcon(Icons.copy)).dx, lessThan(origin.dx));
        expect(tester.getCenter(find.byIcon(Icons.cut)).dx,
            greaterThan(origin.dx));
        expect(find.byIcon(Icons.undo), findsNothing);
      }
      if (effect == 'linear') {
        expect(find.byIcon(Icons.copy), findsOneWidget);
        expect(find.byIcon(Icons.cut), findsOneWidget);
        expect(find.byIcon(Icons.undo), findsNothing);
      }
      await drag.moveTo(origin - const Offset(50, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byIcon(Icons.cut)), origin);
      if (effect == 'shift') {
        expect(find.byIcon(Icons.copy), findsNothing);
        expect(find.byIcon(Icons.undo), findsOneWidget);
        expect(
            tester.getCenter(find.byIcon(Icons.paste)).dx, lessThan(origin.dx));
      }
      await drag.moveTo(origin - const Offset(8, 0));
      await tester.pumpAndSettle();
      await drag.up();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.paste), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsNothing);
    });
  }

  testWidgets('hold to move commits only on release and keeps short taps',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    final layout = ControlLayout(keys: [
      ControlKey(1, 'Ctrl+C',
          style: {'hold': moveControl}, landscape: const Offset(.5, .5))
    ]);
    await settings.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final key = find.byKey(const ValueKey(1));
    final origin = tester.getCenter(key);
    await tester.tap(key);
    await tester.pumpAndSettle();
    await tester.drag(key, const Offset(85, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(key), origin);
    for (final cancel in [true, false]) {
      final press = await tester.startGesture(origin);
      await tester.pump(const Duration(milliseconds: 400));
      await press.moveBy(const Offset(85, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(key).dx, greaterThan(origin.dx + 60));
      if (cancel) {
        await press.cancel();
      } else {
        await press.up();
      }
      await tester.pumpAndSettle();
      expect(tester.getCenter(key) == origin, cancel);
      expect(settings.layout.key(1).landscape == const Offset(.5, .5), cancel);
    }
    expect(ffi.input.keys, ['Ctrl+C']);
    expect(ffi.input.mouseEvents, isEmpty);
  });

  testWidgets(
      'custom control gestures release mouse holds and isolate the second finger',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    final layout = ControlLayout(keys: [
      ControlKey(1, 'Ctrl+C', style: {
        'doubleTap': 'Ctrl+V',
        'hold': 'left',
        'secondDrag': 'left',
        'release': 'Esc',
        'shape': 'round',
        'widthPct': 200,
        'heightPct': 125
      })
    ]);
    await settings.saveLayout(layout.copy());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final key = find.byKey(const ValueKey(1));
    expect(tester.getSize(key), const Size(80, 50));
    await tester.tap(key);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(key);
    await tester.pumpAndSettle();
    expect(ffi.input.keys, ['Ctrl+V']);
    final press = await tester.startGesture(tester.getCenter(key));
    await tester.pump(const Duration(milliseconds: 400));
    final extra = await tester.startGesture(const Offset(200, 200));
    await extra.moveBy(const Offset(12, 5));
    await tester.pump();
    expect((ffi.cursorModel as _Cursor).moves, [const Offset(12, 5)]);
    await extra.up();
    await press.cancel();
    await tester.pumpAndSettle();
    expect(ffi.input.mouseEvents,
        [('down', MouseButtons.left), ('up', MouseButtons.left)]);
    expect(ffi.input.keys, ['Ctrl+V']);
  });

  testWidgets('linear spreads from the stack and retracts on cancellation',
      (tester) async {
    final settings = ControlPadSettings();
    final layout = ControlLayout()..addMouseGroup();
    layout.panels.single
      ..axis = 'stack'
      ..style = {'stackEffect': 'linear'};
    await settings.saveLayout(layout);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final current = find.byKey(const ValueKey('mouse-left'));
    final neighbor = find.byKey(const ValueKey('mouse-middle'));
    final origin = tester.getCenter(current);
    final drag = await tester.startGesture(origin);
    await drag.moveBy(const Offset(-23, 0));
    await tester.pump();
    final initial =
        (tester.getCenter(current) - tester.getCenter(neighbor)).distance;
    await tester.pump(const Duration(milliseconds: 180));
    expect((tester.getCenter(current) - tester.getCenter(neighbor)).distance,
        greaterThan(initial + 10));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(current), origin);
    expect(neighbor, findsNothing);
  });

  testWidgets(
      'swiping a stack changes the active key without pressing the mouse',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    final layout = ControlLayout()..addMouseGroup();
    layout.panels.single.axis = 'stack';
    await settings.saveLayout(layout);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getCenter(find.byKey(const ValueKey('mouse-left'))),
        const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(ffi.input.mouseEvents, isEmpty);
    expect(ffi.input.taps, isEmpty);
    expect(find.byKey(const ValueKey('mouse-middle')), findsOneWidget);
    await tester
        .tapAt(tester.getCenter(find.byKey(const ValueKey('mouse-middle'))));
    await tester.pumpAndSettle();
    expect(ffi.input.taps, [MouseButtons.wheel]);
  });

  testWidgets('radial long press commits once and sliding back cancels',
      (tester) async {
    final settings = ControlPadSettings();
    final actions = <String>[];
    final layout = ControlLayout.standard();
    layout.panels.single
      ..axis = 'ring'
      ..visible = false;
    await settings.saveLayout(layout);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(
          ffi: _Ffi(), settings: settings, onAction: (k, _) => actions.add(k))
    ]))));
    for (final cancel in [true, false]) {
      final center = tester.getCenter(find.byIcon(Icons.widgets_outlined));
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump();
      await gesture.moveTo(
          tester.getCenter(find.byIcon(Icons.desktop_windows_outlined)));
      await tester.pump();
      if (cancel) await gesture.moveTo(center);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(actions, cancel ? <String>[] : ['display']);
      expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    }
  });

  testWidgets('radial transitions absorb taps and reverse at the handle',
      (tester) async {
    final settings = ControlPadSettings();
    final layout = ControlLayout.standard();
    layout.panels.single
      ..axis = 'fan'
      ..visible = false;
    await settings.saveLayout(layout);
    final actions = <String>[];
    var canvasHits = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      Positioned.fill(
          child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => canvasHits++)),
      FloatingControlPad(
          ffi: _Ffi(), settings: settings, onAction: (k, _) => actions.add(k))
    ]))));
    final display = find.byIcon(Icons.desktop_windows_outlined);
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    final midway = tester.getCenter(display);
    await tester.tapAt(midway);
    expect(actions, isEmpty);
    expect(canvasHits, 0);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    expect(display, findsNothing);
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pumpAndSettle();
    expect(tester.getCenter(display), isNot(midway));
    await tester.tap(display);
    expect(actions, ['display']);
  });

  testWidgets('motion disabled makes radial keys immediately actionable',
      (tester) async {
    rdEffects.set('motion', false);
    addTearDown(() => rdEffects.set('motion', null));
    final settings = ControlPadSettings();
    final layout = ControlLayout.standard();
    layout.panels.single
      ..axis = 'ring'
      ..visible = false;
    await settings.saveLayout(layout);
    final actions = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(
          ffi: _Ffi(), settings: settings, onAction: (k, _) => actions.add(k))
    ]))));
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.desktop_windows_outlined));
    expect(actions, ['display']);
  });

  testWidgets(
      'coincident radial groups leave both handles reachable after rotation',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = ControlPadSettings();
    final layout = ControlLayout.standard();
    final first = layout.panels.single..axis = 'ring';
    layout.addDirectionalPad();
    final second = layout.panels.last
      ..axis = 'fan'
      ..foldable = true
      ..portrait = first.portrait
      ..landscape = first.landscape;
    await settings.saveLayout(layout);
    final ffi = _Ffi();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    for (final size in [const Size(360, 780), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final rects = (ffi.cursorModel as _Cursor).rects;
      final split = first.keys.length + 1;
      expect(rects, hasLength(split + second.keys.length + 1));
      for (final rect in rects.take(split)) {
        expect(rects.skip(split).any(rect.overlaps), isFalse);
      }
      expect(find.byIcon(Icons.expand_more).hitTestable(), findsNWidgets(2));
    }
  });

  testWidgets('radial groups fit the corners and leave the canvas reachable',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    var hits = 0;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      Positioned.fill(
          child: Listener(
              behavior: HitTestBehavior.opaque, onPointerDown: (_) => hits++)),
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    for (final size in [const Size(360, 740), const Size(740, 360)]) {
      tester.view.physicalSize = size;
      for (final axis in ['ring', 'fan']) {
        for (final corner in [
          Offset.zero,
          const Offset(0, 1),
          const Offset(1, 0),
          const Offset(1, 1)
        ]) {
          final layout = ControlLayout.standard();
          final group = layout.panels.single
            ..axis = axis
            ..portrait = corner
            ..landscape = corner;
          await settings.saveLayout(layout, reset: true);
          await tester.pumpAndSettle();
          final rects = (ffi.cursorModel as _Cursor).rects;
          expect(rects.length, group.keys.length + 1);
          for (final r in rects) {
            expect((Offset.zero & size).contains(r.center), isTrue);
            expect(r.left, greaterThanOrEqualTo(0));
            expect(r.right, lessThanOrEqualTo(size.width));
            expect(r.top, greaterThanOrEqualTo(0));
            expect(r.bottom, lessThanOrEqualTo(size.height));
          }
          final before = hits;
          await tester.tapAt(const Offset(1, 1));
          expect(hits, before + 1);
          await tester
              .tapAt(Offset.lerp(rects[0].center, rects[1].center, .5)!);
          await tester
              .tapAt(Offset.lerp(rects[1].center, rects[2].center, .5)!);
          expect(hits, before + 3);
          await tester.tap(find.byIcon(Icons.expand_more));
          await tester.pumpAndSettle();
          expect((ffi.cursorModel as _Cursor).rects.length, 1);
          await tester.tap(find.byIcon(Icons.widgets_outlined));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
        }
      }
    }
  });

  testWidgets(
      'segmented mouse holds the left key while another finger moves on the canvas',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout()..addMouseGroup());
    final ffi = _Ffi();
    int moves = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      Positioned.fill(
          child: Listener(
              behavior: HitTestBehavior.opaque, onPointerMove: (_) => moves++)),
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final centers = [
      for (final button in ['left', 'middle', 'right'])
        tester.getCenter(find.byKey(ValueKey('mouse-' + button)))
    ];
    expect(centers[0].dx, lessThan(centers[1].dx));
    expect(centers[1].dx, lessThan(centers[2].dx));
    final hold = await tester.startGesture(centers.first, pointer: 1);
    await tester.pump(const Duration(milliseconds: 400));
    final drag = await tester.startGesture(const Offset(40, 40), pointer: 2);
    await drag.moveBy(const Offset(40, 40));
    await drag.up();
    expect(moves, greaterThan(0));
    expect(ffi.input.mouseEvents, [('down', MouseButtons.left)]);
    await hold.up();
    await tester.pumpAndSettle();
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.left));
    final next = settings.layout.copy();
    next.panels.single.axis = 'grid';
    await settings.saveLayout(next);
    await tester.pumpAndSettle();
    expect(settings.layout.panels.single.keys.map((k) => k.command),
        ['left', 'middle', 'right']);
  });

  testWidgets('dragging a displaced group starts from its displayed position',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final settings = ControlPadSettings()
      ..layout = (ControlLayout()
        ..addToolbar()
        ..addToolbar());
    for (final panel in settings.layout.panels) {
      panel.portrait = const Offset(1, 1);
    }
    final second = settings.layout.panels.last..snap = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: settings)
    ]))));
    await tester.pumpAndSettle();
    final handles = find.byIcon(Icons.expand_more);
    final origin = tester.getCenter(handles.last);
    expect(origin.dy, lessThan(tester.getCenter(handles.first).dy));
    final gesture = await tester.startGesture(origin);
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -10));
    await tester.pump();
    expect(tester.getCenter(handles.last).dy, lessThan(origin.dy));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(settings.layout.panel(second.id)!.portrait!.dy, lessThan(.95));
  });

  testWidgets(
      'key editor keeps common fields and isolates preview edits across modes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()..layout = (ControlLayout()..addMouse());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 0),
                    child: const Text('edit'))))));
    Future<void> tap(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.text(label), 130,
            scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(find.text(label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    final frame = find.byType(RdPreviewFrame);
    final top = tester.getRect(frame);
    final feedback =
        find.descendant(of: frame, matching: find.byType(AnimatedScale));
    final press = await tester.startGesture(tester.getCenter(feedback));
    await tester.pump();
    expect(tester.widget<AnimatedScale>(feedback).scale, .88);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
    expect(tester.widget<AnimatedScale>(feedback).scale, 1.05);
    await press.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(feedback).scale, 1);
    expect(top.bottom, lessThan(tester.getRect(find.text('绑定动作')).top));
    final heightGrip = find.bySemanticsLabel('调整预览高度');
    await tester.drag(heightGrip, const Offset(0, 86));
    await tester.pumpAndSettle();
    expect(tester.getRect(frame).height, greaterThan(top.height + 35));
    await tester.tap(heightGrip);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(heightGrip);
    await tester.pumpAndSettle();
    expect(tester.getRect(frame), top);
    await tester.ensureVisible(find.text('显示边框'));
    await tester.pumpAndSettle();
    expect(tester.getRect(frame), top);
    await tester.ensureVisible(find.text('绑定动作'));
    await tester.pumpAndSettle();
    var currentMode = '自动';
    for (final mode in ['图标', '自动', '文字']) {
      await tap(currentMode);
      await tap(mode);
      currentMode = mode;
      expect(find.text('绑定动作'), findsOneWidget);
      expect(find.text('显示边框'), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(4));
      expect(find.text('相对宽度'), findsOneWidget);
      expect(find.text('相对高度'), findsOneWidget);
    }
    await tester.enterText(find.byType(EditableText), '自定义');
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(FloatingControlPad), matching: find.text('自定义')),
        findsOneWidget);
    tester.view.physicalSize = const Size(740, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 190);
    await tester.pumpAndSettle();
    expect(find.text('保存').hitTestable(), findsOneWidget);
    await tap('取消');
    expect(pad.layout.key(0).style, isEmpty);
    tester.view.resetViewInsets();
    await tap('edit');
    expect(tester.getRect(frame).right,
        lessThan(tester.getRect(find.text('绑定动作')).left));
    final initialWidth = tester.getRect(frame).width;
    await tester.drag(find.bySemanticsLabel('调整预览宽度'), const Offset(78, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(frame).width, greaterThan(initialWidth + 30));
    await tap('自动');
    await tap('文字');
    await tester.enterText(find.byType(EditableText), '移动');
    await tester.pumpAndSettle();
    await tap('保存');
    expect(pad.layout.key(0).style['label'], '移动');
  });

  testWidgets('touch area editor keeps its shared tap option in both modes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()
      ..layout = ControlLayout(keys: [ControlKey(1, 'touchArea')]);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 1),
                    child: const Text('edit'))))));
    await tester.tap(find.text('edit'));
    await tester.pumpAndSettle();
    expect(find.text('轻触左键'), findsOneWidget);
    expect(find.text('指针速度'), findsOneWidget);
    final modeRow =
        find.ancestor(of: find.text('操作方式'), matching: find.byType(ListTile));
    await tester.tap(find.descendant(
        of: modeRow, matching: find.byType(PopupMenuButton<String>)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('摇杆').last);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.text('轻触左键'), findsOneWidget);
    expect(find.text('摇杆速度'), findsOneWidget);
    expect(find.text('中心死区'), findsOneWidget);
    await tester.tap(find.text('保存'));
    expect(pad.layout.keys.single.style['touchMode'], 'joystick');
  });

  testWidgets('preset can collapse, reopen and dispatch from a panel',
      (tester) async {
    final settings = ControlPadSettings();
    final ffi = _Ffi();
    final actions = <String>[];
    int canvasHits = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      Positioned.fill(
          child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => canvasHits++)),
      FloatingControlPad(
          ffi: ffi,
          settings: settings,
          available: (k) => k != 'android',
          onAction: (k, _) => actions.add(k))
    ]))));
    await tester.pumpAndSettle();
    for (final size in [const Size(390, 800), const Size(800, 390)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final handle = tester.getCenter(find.byIcon(Icons.expand_more));
      final released =
          tester.getCenter(find.byIcon(Icons.desktop_windows_outlined));
      final before = canvasHits;
      await tester.tapAt(handle);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.logout_rounded), findsNothing);
      expect(tester.getCenter(find.byIcon(Icons.widgets_outlined)), handle);
      await tester.tapAt(released);
      expect(canvasHits, before + 1);
      await tester.tapAt(handle);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.desktop_windows_outlined));
      await tester.pumpAndSettle();
      expect(actions.last, 'display');
    }
    await settings.saveLayout(ControlLayout());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.logout_rounded), findsNothing);
    expect((ffi.cursorModel as _Cursor).rects, isEmpty);
  });
  testWidgets('layout editor clears, restores and opens panel settings',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => showSessionControls(ctx, null),
                    child: const Text('open'))))));
    Future<void> tap(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.text(label), 130,
            scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(find.text(label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('open');
    await tap('预设库');
    await tap('极简');
    expect(find.text('按住对比'), findsOneWidget);
    await tester.tap(find.byTooltip('切换预览方向'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton).last);
    await tester.pumpAndSettle();
    await tap('清空布局');
    await tap('确认');
    expect(pad.layout.keys, isEmpty);
    await tap('恢复默认布局');
    await tap('确认');
    await tap('组件');
    await tap('工具栏');
    await tap('排列与行为');
    expect(find.text('排列形态'), findsOneWidget);
    await tester.drag(find.text('排列形态'), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tap('排列形态');
    await tap('堆叠');
    await tap('抽叠与展开手感');
    await tap('成员');
    await tap('排列与行为');
    expect(tester.takeException(), isNull);
    await tap('堆叠');
    await tap('网格');
    await tap('网格');
    await tap('堆叠');
    expect(tester.takeException(), isNull);
    await tap('外观');
    expect(find.text('按键大小'), findsOneWidget);
    tester.view.physicalSize = const Size(740, 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('layout editor opens and applies automatic arrangement',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await pad.saveLayout(
        ControlLayout(keys: [ControlKey(0, 'left'), ControlKey(1, 'right')]));
    await pad.setLocked(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(
          ffi: _Ffi(),
          settings: pad,
          onAction: (_, context) {
            showSessionControls(context, null);
          }),
      Builder(
          builder: (context) => TextButton(
              onPressed: () => showSessionControls(context, null),
              child: const Text('open')))
    ]))));
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      if (item.evaluate().isEmpty) return;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('open');
    pad.editBounds.addAll({
      0: const Rect.fromLTWH(20, 300, 40, 40),
      1: const Rect.fromLTWH(80, 300, 40, 40)
    });
    await tap('组件');
    await tap('自动排列');
    expect(find.text('右侧单列'), findsOneWidget);
    await tap('顶部横排');
    await tap('应用');
    expect(pad.layout.key(0).portrait, isNotNull);
    expect(pad.layout.key(1).portrait, isNotNull);
    expect(pad.layout.key(0).portrait!.dy, 0);
    expect(pad.layout.key(0).landscape, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('automatic arrangement disables layouts that cannot fit',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await pad.saveLayout(ControlLayout(keys: [
      ControlKey(0, 'left', style: {'widthPct': 300, 'heightPct': 300}),
      ControlKey(1, 'right', style: {'widthPct': 300, 'heightPct': 300})
    ]));
    await pad.setLocked(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: pad),
      Builder(
          builder: (context) => TextButton(
              onPressed: () => showSessionControls(context, null),
              child: const Text('open')))
    ]))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    pad.editBounds.addAll({
      0: const Rect.fromLTWH(0, 0, 120, 500),
      1: const Rect.fromLTWH(120, 0, 120, 500)
    });
    await tester.tap(find.text('组件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自动排列'));
    await tester.pumpAndSettle();
    expect(find.textContaining('无法按此方式完整排入屏幕'), findsOneWidget);
    final apply =
        tester.widget<TextButton>(find.widgetWithText(TextButton, '应用').last);
    expect(apply.onPressed, isNull);
    expect(pad.layout.key(0).portrait, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('split arrangement keeps the first column on the left',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await pad.saveLayout(ControlLayout(
        keys: [for (var id = 0; id < 4; id++) ControlKey(id, 'left')]));
    await pad.setLocked(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: pad),
      Builder(
          builder: (context) => TextButton(
              onPressed: () => showSessionControls(context, null),
              child: const Text('open')))
    ]))));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('open');
    pad.editBounds.addAll({
      for (var id = 0; id < 4; id++)
        id: Rect.fromLTWH(20 + id * 48, 250, 40, 40)
    });
    await tap('组件');
    await tap('自动排列');
    await tap('左右分布');
    await tap('应用');
    expect(pad.layout.key(0).portrait!.dx, 0);
    expect(pad.layout.key(1).portrait!.dx, 1);
    expect(pad.layout.key(0).portrait!.dy,
        lessThan(pad.layout.key(2).portrait!.dy));
    expect(pad.layout.key(1).portrait!.dy,
        lessThan(pad.layout.key(3).portrait!.dy));
  });

  testWidgets('automatic arrangement at the edge preserves every component gap',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await pad.saveLayout(ControlLayout(
        keys: [for (var id = 0; id < 5; id++) ControlKey(id, 'left')]));
    await pad.setLocked(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: pad),
      Builder(
          builder: (context) => TextButton(
              onPressed: () => showSessionControls(context, null),
              child: const Text('open')))
    ]))));
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('open');
    pad.editBounds.addAll({
      for (var id = 0; id < 5; id++)
        id: Rect.fromLTWH(20 + id * 48, 200, 40, 40)
    });
    await tap('组件');
    await tap('自动排列');
    await tester.drag(find.byType(Slider).last, const Offset(500, 0));
    await tester.pumpAndSettle();
    await tap('应用');
    final values = pad.layout.keys.map((key) => key.portrait!.dy).toList();
    expect(values, orderedEquals(values.toList()..sort()));
    expect(values.toSet(), hasLength(5));
    expect(values.last, lessThanOrEqualTo(1));
    for (var index = 1; index < values.length; index++) {
      expect((values[index] - values[index - 1]) * 740, closeTo(46, 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('automatic arrangement stores landscape positions separately',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 390);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    await pad.saveLayout(ControlLayout(keys: [
      ControlKey(0, 'left', portrait: const Offset(.2, .3)),
      ControlKey(1, 'right', portrait: const Offset(.7, .6))
    ]));
    await pad.setLocked(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: _Ffi(), settings: pad),
      Builder(
          builder: (context) => TextButton(
              onPressed: () => showSessionControls(context, null),
              child: const Text('open')))
    ]))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    pad.editBounds.addAll({
      0: const Rect.fromLTWH(20, 120, 40, 40),
      1: const Rect.fromLTWH(80, 120, 40, 40)
    });
    await tester.tap(find.text('组件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自动排列'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('顶部横排'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(pad.layout.key(0).landscape!.dy, 0);
    expect(pad.layout.key(1).landscape!.dy, 0);
    expect(pad.layout.key(0).portrait, const Offset(.2, .3));
    expect(pad.layout.key(1).portrait, const Offset(.7, .6));
  });

  testWidgets('pad size persists and reflows hits on rotation', (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.saveLayout(ControlLayout()..addMouse());
    await settings.setButtonSize(53);
    settings.load();
    expect(settings.buttonSize, 53);
    final ffi = _Ffi();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      FloatingControlPad(ffi: ffi, settings: settings)
    ]))));
    for (final size in [const Size(320, 640), const Size(640, 320)]) {
      tester.view.physicalSize = size;
      for (final width in [32, 53, 64]) {
        await settings.setButtonSize(width);
        await tester.pumpAndSettle();
        final rects = (ffi.cursorModel as _Cursor).rects;
        expect(rects.length, 5);
        for (final rect in rects) {
          expect(rect.width, closeTo(width, 0.001));
          expect((Offset.zero & size).contains(rect.bottomRight), isTrue);
          expect(rects.where(rect.overlaps).length, 1);
        }
      }
    }
    final layout = settings.layout.copy();
    layout.key(0).style = {'size': 47, 'label': '保存'};
    await settings.saveLayout(layout);
    settings.load();
    await tester.pumpAndSettle();
    expect(settings.diameter(0), 47);
    expect(find.text('保存'), findsOneWidget);
    await settings.restoreDefaults();
    expect(settings.layout.panels.single.name, '工具栏');
    expect(settings.buttonSize, 40);
  });
  testWidgets('control pad buttons send clicks, wheel and drag lock',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.saveLayout(ControlLayout()..addMouse());
    await settings.restoreDefaults();
    await settings.saveLayout(ControlLayout()..addMouse());
    final ffi = _Ffi();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body:
            Stack(children: [FloatingControlPad(ffi: ffi, settings: settings)]),
      ),
    ));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('mouse-left')));
    await tester.tap(find.byKey(const ValueKey('mouse-right')));
    await tester.tap(find.byKey(const ValueKey('mouse-middle')));
    await tester.pump();
    expect(ffi.input.mouseEvents, [
      for (final button in [
        MouseButtons.left,
        MouseButtons.right,
        MouseButtons.wheel
      ]) ...[("down", button), ("up", button)]
    ]);
    final hold = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('mouse-right'))));
    await tester.pump(const Duration(milliseconds: 450));
    expect(ffi.input.mouseEvents.last, ('down', MouseButtons.right));
    await hold.cancel();
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.right));

    final scrollPress = await tester
        .startGesture(tester.getCenter(find.byIcon(Icons.keyboard_arrow_up)));
    await tester.pump(const Duration(milliseconds: 230));
    await scrollPress.up();
    await tester.pump();
    expect(ffi.input.scrolls.length, greaterThanOrEqualTo(3));
    expect(ffi.input.scrolls.every((value) => value > 0), isTrue);

    await tester.tap(find.byIcon(Icons.pan_tool_alt));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('down', MouseButtons.left));
    await tester.tap(find.byIcon(Icons.pan_tool_alt));
    await tester.pump();
    expect(ffi.input.mouseEvents.last, ('up', MouseButtons.left));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each icon button moves and persists independently',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.saveLayout(ControlLayout()..addMouse());
    final ffi = _Ffi();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body:
            Stack(children: [FloatingControlPad(ffi: ffi, settings: settings)]),
      ),
    ));
    await tester.pump();

    expect(find.byKey(const ValueKey('mouse-left')), findsOneWidget);
    await settings.setLocked(false);
    await tester.pump();
    final otherBefore = settings.savedPosition(1, false);
    final before = tester.getTopLeft(find.byKey(const ValueKey('mouse-left')));
    await tester.dragFrom(
        tester.getCenter(find.byKey(const ValueKey('mouse-left'))),
        const Offset(-150, 35));
    await tester.pump();
    final after = tester.getTopLeft(find.byKey(const ValueKey('mouse-left')));
    expect(after.dx, lessThan(before.dx));
    expect(after.dy, greaterThan(before.dy));
    expect(settings.savedPosition(0, false)!.dx, lessThan(1));
    expect(settings.savedPosition(1, false), otherBefore);
    expect(store.values.containsKey('control-layout'), isTrue);
    await settings.restoreDefaults();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('control pad button does not leak taps to the canvas below',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout()..addMouse());
    final ffi = _Ffi();
    var canvasPointerDown = 0;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => canvasPointerDown++,
              child: const ColoredBox(color: Colors.white),
            ),
          ),
          FloatingControlPad(ffi: ffi, settings: settings),
        ]),
      ),
    ));
    await tester.pump();
    expect((ffi.cursorModel as _Cursor).rects, isNotEmpty);
    await tester.tap(find.byKey(const ValueKey('mouse-left')));
    await tester.pump();
    expect(canvasPointerDown, 0);
    expect(ffi.input.mouseEvents,
        [('down', MouseButtons.left), ('up', MouseButtons.left)]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'rotation separates the wheel, preserves positions and scrolls both ways',
      (tester) async {
    final store = _Store();
    final settings = ControlPadSettings()
      ..configureStorage(reader: store.read, writer: store.write);
    await settings.saveLayout(ControlLayout()..addMouse());
    await settings.setButtonPosition(0, 0.8, 0.45);
    await settings.setButtonPosition(1, 0.8, 0.45);
    final ffi = _Ffi();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(MaterialApp(
        home: Stack(
            children: [FloatingControlPad(ffi: ffi, settings: settings)])));
    final left = find.byKey(const ValueKey('mouse-left'));
    final initial = tester.getCenter(left);
    for (final size in [
      const Size(360, 780),
      const Size(780, 360),
      const Size(600, 260)
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final rects = (ffi.cursorModel as _Cursor).rects;
      expect(rects, hasLength(5));
      for (final r in rects) {
        expect(r.intersect(Offset.zero & size), r);
        expect(
            rects.where((other) => other != r && r.overlaps(other)), isEmpty);
      }
    }
    final wheel = find.bySemanticsLabel('Scroll');
    expect(tester.getCenter(wheel).dx, lessThan(100));
    for (final direction in [-1, 1]) {
      final leftBeforeScroll = tester.widget(left);
      final drag = await tester.startGesture(tester.getCenter(wheel));
      await drag.moveBy(Offset(0, 40.0 * direction));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget(left), same(leftBeforeScroll));
      expect(ffi.input.scrolls.last.sign, -direction);
      final count = ffi.input.scrolls.length;
      await tester.pump(const Duration(milliseconds: 200));
      expect(ffi.input.scrolls.length, greaterThan(count));
      await drag.up();
      final stopped = ffi.input.scrolls.length;
      await tester.pump(const Duration(milliseconds: 200));
      expect(ffi.input.scrolls.length, stopped);
    }
    await settings.setLocked(false);
    await tester.pump();
    await tester.dragFrom(tester.getCenter(left), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(store.values.containsKey('control-layout'), isTrue);
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpAndSettle();
    expect(tester.getCenter(left), initial);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('independent floating buttons leave the canvas pixels unchanged',
      (tester) async {
    final settings = ControlPadSettings();
    await settings.saveLayout(ControlLayout()..addMouse());
    final ffi = _Ffi();
    final boundaryKey = GlobalKey();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFFF4F7FB))),
            FloatingControlPad(ffi: ffi, settings: settings),
          ]),
        ),
      ),
    ));
    await tester.pump();
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    int redAt(int x, int y) => bytes![(y * 400 + x) * 4];
    expect(redAt(4, 4), 0xF4);
    expect(redAt(200, 700), 0xF4);
    final center = tester.getCenter(find.byKey(const ValueKey('mouse-left')));
    final buttonRed = redAt(center.dx.round(), center.dy.round() + 5);
    expect(buttonRed, lessThan(80));
    await tester.pumpWidget(const SizedBox());
  });
}

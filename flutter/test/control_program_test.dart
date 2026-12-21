import 'package:flutter_hbb/mobile/widgets/floating_control_pad.dart';
import 'package:flutter_hbb/mobile/widgets/session_controls.dart';
import 'package:flutter_hbb/models/control_share.dart';
import 'package:flutter_hbb/models/control_pad_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/control_surface.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/models/control_program.dart';

void main() {
  final steps = [
    {'command': 'left', 'delay': 0, 'event': 'tap', 'set': 1},
    {'command': 'right', 'event': 'tap', 'delay': 150, 'when': 1}
  ];
  test('shared definitions preserve scripts and reject invalid actions', () {
    final layout = ControlLayout.standard();
    layout.keys.add(ControlKey(layout.nextId, 'left', style: {
      'program': {'steps': steps, 'lua': 'action(1)'}
    }));
    final text = ControlShare('demo', layout, component: false).encode();
    expect(ControlShare.decode(text).encode(), text);
    expect(
        () => ControlShare.decode(text.replaceAll('"left"', '"bad command"')),
        throwsFormatException);
    for (final preset in LayoutPreset.values) {
      final source =
          ControlShare(preset.title, preset.create(), component: false)
              .encode();
      expect(ControlShare.decode(source).encode(), source);
    }
  });
  test('import rejects unknown formats and malformed control positions', () {
    final layout = ControlLayout(keys: [ControlKey(0, 'left')]);
    final data =
        jsonDecode(ControlShare('demo', layout, component: true).encode());
    void reject() => expect(
        () => ControlShare.decode(jsonEncode(data)), throwsFormatException);
    data['format'] = 'ReDesk/2';
    reject();
    data['format'] = 'ReDesk/1';
    for (final value in [
      true,
      [],
      [0],
      [0, 0, 1],
      [0, 2]
    ]) {
      data['layout']['keys'][0]['portrait'] = value;
      reject();
    }
    data['layout']['keys'] = [false];
    data['layout']['panels'] = [];
    reject();
    data['layout']['keys'] = [
      {'id': 0, 'command': 'left', 'style': []}
    ];
    reject();
    data['layout']['keys'] = [
      {
        'id': 0,
        'command': 'left',
        'style': {},
        'portrait': [0, 'bad']
      }
    ];
    reject();
    data['layout']['panels'] = [false];
    data['layout']['keys'] = [];
    reject();
  });
  test('import rejects unknown Lua program, indicator and step fields', () {
    final program = {
      'variable': 'shared',
      'indicator': {'value': 1, 'color': 0xff255743},
      'steps': [
        {'command': 'left', 'event': 'tap', 'delay': 0}
      ]
    };
    bool valid(Map value) =>
        validProgram(value, ControlPadSettings.validCommand);
    expect(valid(program), isTrue);
    expect(valid({...program, 'future': true}), isFalse);
    expect(
        valid({
          ...program,
          'indicator': {...program['indicator'] as Map, 'future': true}
        }),
        isFalse);
    expect(
        valid({
          ...program,
          'steps': [
            {...(program['steps'] as List).single as Map, 'future': true}
          ]
        }),
        isFalse);
  });
  test('a shared variable survives export, but its live value does not', () {
    final program = {
      'variable': '编辑',
      'indicator': {'value': 1, 'icon': '粘贴', 'color': 0xff255743},
      'steps': [
        {'command': 'state:toggle', 'event': 'tap', 'delay': 0}
      ]
    };
    final layout = ControlLayout(keys: [
      ControlKey(0, 'Enter', style: {'program': program})
    ]);
    final encoded = ControlShare('编辑', layout, component: true).encode();
    final copy = ControlShare.decode(encoded).layout.key(0).style['program'];
    final frame = ControlFrame.evaluate(copy, 'tap', 0);
    expect(frame.actions, isEmpty);
    expect(frame.state, 1);
    expect(ControlFrame.evaluate(copy, 'tap', 1).state, 0);
    expect(copy, program);
    for (final invalid in [
      {'variable': ' '},
      {'variable': 5},
      {
        'indicator': {'value': 10}
      },
      {
        'indicator': {'value': 1, 'hide': 'yes'}
      }
    ]) {
      expect(
          validProgram(
              {...program, ...invalid}, ControlPadSettings.validCommand),
          isFalse);
    }
  });
  test('conditional actions use ordered state', () {
    expect(ControlFrame.evaluate({'steps': steps}, 'tap', 0).actions, [0, 1]);
    expect(validProgram({'steps': steps}, (s) => s == 'left'), isFalse);
  });
  test('Lua action indices follow the reordered step sequence', () {
    final program = {
      'steps': [
        {'command': 'left', 'event': 'tap', 'delay': 0},
        {'command': 'right', 'event': 'tap', 'delay': 0}
      ]
    };
    final before = ControlFrame.evaluate(program, 'tap', 0);
    expect(before.actions.map((i) => program['steps']![i]['command']),
        ['left', 'right']);
    final moved = program['steps']![1];
    program['steps']!
      ..removeAt(1)
      ..insert(0, moved);
    final after = ControlFrame.evaluate(program, 'tap', 0);
    expect(after.actions.map((i) => program['steps']![i]['command']),
        ['right', 'left']);
  });
  testWidgets('dismissal stops a waiting sequence', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: ControlSurface(
            program: {'steps': steps},
            delay: const Duration(milliseconds: 500),
            dispatch: log.add,
            child: const SizedBox.expand())));
    await tester.tap(find.byType(ControlSurface));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    expect(log, ['left']);
  });
  testWidgets('second finger drag is dispatched only after a long press',
      (tester) async {
    final log = <String>[];
    final surface = find.byType(ControlSurface);
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
                width: 120,
                height: 120,
                child: ControlSurface(
                    program: {
                      'steps': [
                        {'command': 'left', 'event': 'hold', 'delay': 0},
                        {'command': 'right', 'event': 'secondDrag', 'delay': 0}
                      ]
                    },
                    delay: const Duration(milliseconds: 400),
                    dispatch: log.add,
                    child: const ColoredBox(color: Colors.blue))))));

    final primary =
        await tester.startGesture(tester.getCenter(surface), pointer: 10);
    final secondary = await tester.startGesture(
        tester.getCenter(surface) + const Offset(15, 15),
        pointer: 2);
    await secondary.moveBy(const Offset(12, 0));
    await tester.pump();
    expect(log, isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(log, ['left']);
    await secondary.moveBy(const Offset(16, 0));
    await secondary.moveBy(const Offset(8, 0));
    await tester.pump();
    expect(log, ['left', 'right', 'right']);
    await secondary.up();
    await primary.up();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('cancelling the secondary finger leaves the primary press active',
      (tester) async {
    final log = <String>[];
    final surface = find.byType(ControlSurface);
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
                width: 120,
                height: 120,
                child: ControlSurface(
                    program: {
                      'steps': [
                        {'command': 'left', 'event': 'hold', 'delay': 0},
                        {'command': 'right', 'event': 'secondDrag', 'delay': 0}
                      ]
                    },
                    delay: const Duration(milliseconds: 200),
                    dispatch: log.add,
                    child: const ColoredBox(color: Colors.blue))))));
    final primary =
        await tester.startGesture(tester.getCenter(surface), pointer: 11);
    final secondary = await tester.startGesture(
        tester.getCenter(surface) + const Offset(15, 15),
        pointer: 3);
    await tester.pump(const Duration(milliseconds: 200));
    expect(log, ['left']);
    await secondary.cancel();
    await tester.pump();
    await secondary.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(log, ['left']);
    final replacement = await tester.startGesture(
        tester.getCenter(surface) + const Offset(18, 18),
        pointer: 4);
    await replacement.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(log, ['left', 'right']);
    await replacement.up();
    await tester.pump();
    await primary.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(log, ['left', 'right']);
    await primary.up();
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('cancelling a held primary pointer dispatches release once',
      (tester) async {
    final log = <String>[];
    final surface = find.byType(ControlSurface);
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
                width: 120,
                height: 120,
                child: ControlSurface(
                    program: {
                      'steps': [
                        {'command': 'left', 'event': 'hold', 'delay': 0},
                        {'command': 'right', 'event': 'release', 'delay': 0}
                      ]
                    },
                    delay: const Duration(milliseconds: 200),
                    dispatch: log.add,
                    child: const ColoredBox(color: Colors.blue))))));
    final primary = await tester.startGesture(tester.getCenter(surface));
    await tester.pump(const Duration(milliseconds: 200));
    expect(log, ['left']);
    await primary.cancel();
    await tester.pump();
    expect(log, ['left', 'right']);
    await tester.pump(const Duration(milliseconds: 100));
    expect(log, ['left', 'right']);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('configure a shared variable and preview a local toggle',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()
      ..layout = (ControlLayout()..addClipboardPair());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 1),
                    child: const Text('edit'))))));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    await tester.tap(find.byType(ControlSurface));
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 1.0'), findsOneWidget);
    await tap('自定义行为');
    await tap('状态联动');
    await tester.enterText(find.byType(EditableText).last, '新模式');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ControlSurface).hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 1.0'), findsNWidgets(2));
    await tap('完成');
    await tap('保存');
    expect(pad.layout.copy().key(1).style['program']['variable'], '新模式');
  });
  testWidgets('clipboard preset trial can be discarded before creation',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings.instance;
    final original = pad.layout;
    addTearDown(() => pad.saveLayout(original, reset: true));
    await pad.saveLayout(ControlLayout.standard(), reset: true);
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
    await tap(find.byTooltip('添加组件'));
    final preset = find.text('复制与粘贴 · 状态联动');
    await tester.ensureVisible(preset);
    await tester.pumpAndSettle();
    await tap(preset);
    await tap(find.text('试用联动'));
    final preview = find.byType(FloatingControlPad);
    await tap(find.descendant(of: preview, matching: find.text('切换')));
    await tap(find.descendant(of: preview, matching: find.byIcon(Icons.paste)));
    expect(find.textContaining('Ctrl+V · state = 1.0'), findsOneWidget);
    await tap(find.text('结束试用'));
    await tap(find.byTooltip('返回'));
    expect(pad.layout.panels, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('editor previews Lua without dispatch and saves both layers',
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
    Future<void> tap(String title) async {
      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    await tap('自定义行为');
    await tap('Lua 脚本');
    await tester.tap(find.byType(ControlSurface));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 1.0'), findsOneWidget);
    await tester.tap(find.byType(ControlSurface));
    await tester.pumpAndSettle();
    expect(find.textContaining('state = 0.0'), findsOneWidget);
    await tap('载入脚本示例');
    await tap('长按缩小，松开复原');
    final editor = find.byType(EditableText).last;
    await tester.enterText(editor, 'print("draft")');
    await tester.pump(const Duration(milliseconds: 650));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap('自定义行为');
    await tap('恢复草稿');
    expect(
        tester.widget<EditableText>(editor).controller.text, 'print("draft")');
    await tester.enterText(editor, 'if event == "hold" then action(9) end');
    await tester.pumpAndSettle();
    await tap('完成');
    expect(find.textContaining('长按 · 动作编号未绑定'), findsWidgets);
    await tester.enterText(editor, 'if event == "hold" then action(1) end');
    await tester.pumpAndSettle();
    await tap('完成');
    await tap('保存');
    final saved = pad.layout.copy().key(0).style['program'];
    expect(saved['lua'], contains('action(1)'));
    expect(saved['events'], ['hold', 'release']);
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
  testWidgets('Lua editor saves the order changed by the move control',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 820);
    addTearDown(tester.view.reset);
    final pad = ControlPadSettings()
      ..layout = ControlLayout(keys: [
        ControlKey(0, 'Enter', style: {
          'program': {
            'lua': 'action(1) action(2)',
            'events': ['tap'],
            'steps': [
              {'command': 'left', 'event': 'tap', 'delay': 0},
              {'command': 'right', 'event': 'tap', 'delay': 0}
            ]
          }
        })
      ]);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => editControlKey(ctx, pad, 0),
                    child: const Text('edit'))))));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('edit');
    await tap('自定义行为');
    await tester.drag(find.text('载入脚本示例'), const Offset(0, -410));
    await tester.pumpAndSettle();
    final title = find.text('1  左键');
    final firstTile =
        find.ancestor(of: title, matching: find.byType(ExpansionTile));
    await tester.ensureVisible(title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    final moveDown =
        find.descendant(of: firstTile, matching: find.byTooltip('下移'));
    expect(moveDown, findsOneWidget);
    await tester.ensureVisible(moveDown);
    await tester.tap(moveDown);
    await tester.pumpAndSettle();
    await tap('保留编号');
    await tap('完成');
    final save = find.text('保存').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final steps = pad.layout.key(0).style['program']['steps'] as List;
    expect(steps.map((step) => step['command']), ['right', 'left']);
    final frame =
        ControlFrame.evaluate(pad.layout.key(0).style['program'], 'tap', 0);
    expect(frame.actions.map((i) => steps[i]['command']), ['right', 'left']);
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
  test(
      'cached scripts isolate globals and receive motion, memory, timers and named actions',
      () {
    final program = {
      'steps': steps,
      'lua': '''
      if leaked then action(999) end
      leaked = true
      if event == Event.Move then
        memory("距离",memory("距离")+dx)
        remember(memory("距离"))
        action(Action.Left)
        animate(120,Curve.EaseOut)
        line(0,0,1,1,.05,0xff123456)
        arc(.5,.5,.3,.8,.06,0xff123456)
        label(0,0,14,0xffffffff,"你好")
        after(60)
      end
    '''
    };
    final first = ControlFrame.evaluate(program, 'move', 0, dx: 8);
    expect(first.state, 8);
    expect(first.timerMs, 60);
    expect(first.labels.values.single, '你好');
    expect(first.shapes, hasLength(3));
    expect(first.actions, [0]);
    expect(first.curve, 1);
    expect(
        ControlFrame.evaluate(program, 'move', 0, dx: 2, memory: first.memory)
            .state,
        10);
    expect(ControlFrame.evaluate(program, 'move', 0, dx: 3).state, 3);
    expect(
        () => ControlFrame.evaluate(
            {'steps': steps, 'lua': 'Event.Tap=1'}, 'tap', 0),
        throwsFormatException);
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));

  testWidgets('held timers stop after release and cancel', (tester) async {
    final output = <String>[];
    final program = {
      'events': ['down', 'timer', 'cancel'],
      'steps': steps,
      'lua': 'if event == Event.Down or event == Event.Timer then after(50) end'
    };
    await tester.pumpWidget(MaterialApp(
        home: ControlSurface(
            program: program,
            delay: const Duration(milliseconds: 300),
            trace: output.add,
            child: const SizedBox.expand())));
    for (final cancel in [false, true]) {
      final gesture = await tester.startGesture(const Offset(80, 80));
      await tester.pump(const Duration(milliseconds: 125));
      expect(output.where((s) => s.contains('定时触发')), hasLength(2));
      if (cancel) {
        await gesture.cancel();
      } else {
        await gesture.up();
      }
      await tester.pump(const Duration(milliseconds: 200));
      expect(output.where((s) => s.contains('定时触发')), hasLength(2));
      output.clear();
    }
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
  test('native Lua bounds and drawing', () {
    ControlFrame run(String lua) =>
        ControlFrame.evaluate({'steps': steps, 'lua': lua}, 'tap', 0);
    final frame = run(
        'if event=="tap" then remember(state+1) action(state+1) circle(x,y,.2,0xffffffff) transform(0,0,1,0) animate(100,1) end');
    expect(frame.state, 1);
    expect(frame.actions, [1]);
    expect(frame.shapes.single[1], .5);
    expect(frame.duration, 100);
    for (final code in [
      'while true do end',
      'local t={} for i=1,10000 do t[i]={} end',
      'io.open("x")',
      'action(3)',
      'action(1) remember(0/0)',
      'for i=1,65 do action(1) end'
    ]) {
      expect(() => run(code), throwsFormatException, reason: code);
    }
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
  test('preview output is bounded and print is silent during normal actions',
      () {
    final logs = <String>[];
    final program = {'steps': steps, 'lua': 'print(event, true, 42) action(1)'};
    expect(
        ControlFrame.evaluate(program, 'tap', 0, log: logs.add).actions, [0]);
    expect(logs.single.trim(), 'tap true 42');
    expect(ControlFrame.evaluate(program, 'tap', 0).actions, [0]);
    ControlFrame.evaluate({
      'steps': steps,
      'lua': 'for i=1,500 do print("123456789") end'
    }, 'tap', 0, log: logs.add);
    expect(logs.last.length, 2047);
  }, skip: !Platform.environment.containsKey('REDESK_CONTROL_LIB'));
}

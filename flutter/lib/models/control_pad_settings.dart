import 'control_program.dart';
import 'dart:ui' show Rect;
import 'package:flutter_hbb/models/session_actions.dart';
import 'pad_keys.dart';
import 'dart:convert';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

const List<String> kPadCommands = [
  'left',
  'right',
  'middle',
  'doubleClick',
  'scrollUp',
  'scrollDown',
  'scrollLeft',
  'scrollRight',
  'dragLock',
];

const layoutCommands = <String, String>{
  'disconnect': '断开连接',
  'display': '画面设置',
  'controls': '编辑布局',
  'rotate': '切换屏幕方向',
  'more': '更多操作',
  'conversation': '聊天与通话',
  'wheel': '滚轮',
  'slider': '滑轨',
  'touchArea': '触控区',
  'android': '安卓控制',
  'pan': '移动画面',
};

bool isTrack(String command) => command == 'wheel' || command == 'slider';
bool standaloneControl(String command) =>
    isTrack(command) || command == 'touchArea';

const moveControl = 'moveControl';
const movementModes = {'Y': '直接拖动', 'hold': '长按移动', 'N': '仅编辑时移动'};
const holdCompanions = ['drag', 'secondDrag', 'release'];

bool movesOnHold(Map<String, dynamic> style) =>
    style['hold'] == moveControl && style['program'] == null;

String? movementConflict(String action, Map<String, dynamic> style) {
  if (style.containsKey('program')) return '自定义行为';
  if (style.containsKey('hold') || holdCompanions.any(style.containsKey))
    return '长按手势';
  if (action == 'touchArea') return '触控区移动指针';
  if (action == 'slider') return '拖动滑轨';
  if (action == 'wheel') return '拖动滚轮';
  if (const {'left', 'middle', 'right'}.contains(action)) return '长按保持';
  if (action.startsWith('scroll') ||
      (const {'Up', 'Down', 'Left', 'Right'}.contains(action) &&
          style['repeat'] != false)) return '长按连发';
  if (action == 'stack') return '滑动切换';
  if (action == 'fan' || action == 'ring') {
    if (style['distribution'] == 'pages') return '滑动翻页';
    if (style['slide'] != false) return '长按滑动选择';
  }
  if (action == 'cross' || action == 'segments') return '连续按压';
  return null;
}

class ControlKey {
  ControlKey(this.id, this.command,
      {this.style = const {}, this.portrait, this.landscape});
  final int id;
  String command;
  Map<String, dynamic> style;
  Offset? portrait, landscape;
  Map<String, dynamic> toJson() => {
        'id': id,
        'command': command,
        'style': style,
        if (portrait != null) 'portrait': [portrait!.dx, portrait!.dy],
        if (landscape != null) 'landscape': [landscape!.dx, landscape!.dy]
      };
}

class ControlPanel {
  ControlPanel(this.id, this.name,
      {this.keys = const [],
      this.axis = 'auto',
      this.arrangements = const {},
      this.dock = 'free',
      this.visible = true,
      this.foldable = true,
      this.dismiss = false,
      this.snap = false,
      this.gap = 0,
      this.style = const {},
      this.portrait,
      this.landscape});
  final int id;
  String name, axis, dock;
  Map<String, dynamic> arrangements;
  static const modes = {
    'auto',
    'horizontal',
    'vertical',
    'grid',
    'cross',
    'segments',
    'ring',
    'fan',
    'stack'
  };
  static const placementOptions = {
    'heading',
    'directions',
    'arc',
    'radius',
    'perPage',
    'distribution',
    'autoArc',
    'barMask',
    'slide',
    'fuse',
    'movable'
  };

  void rearrange(String next, {required bool nested}) {
    if (next == axis) return;
    final old = Map.of(style)
      ..removeWhere((k, _) => !placementOptions.contains(k));
    arrangements = {
      ...arrangements,
      axis: {
        'foldable': foldable,
        'visible': visible,
        'dismiss': dismiss,
        'gap': gap,
        'style': old
      }
    };
    axis = next;
    final saved = arrangements.remove(next) as Map?;
    style = Map.of(style)..removeWhere((k, _) => placementOptions.contains(k));
    if (saved != null) style.addAll(Map<String, dynamic>.from(saved['style']));
    gap = saved?['gap'] ?? gap;
    if (!nested) {
      foldable =
          saved?['foldable'] ?? !{'stack', 'segments', 'cross'}.contains(next);
      visible = saved?['visible'] ?? !foldable;
      dismiss = saved?['dismiss'] ?? false;
    }
    if (axis == 'stack') style.putIfAbsent('stackEffect', () => 'shift');
    if (saved == null && movementConflict(axis, style) != null)
      style.remove('movable');
  }

  List<ControlKey> keys;
  bool visible, dismiss, snap, foldable;
  int gap;
  Map<String, dynamic> style;
  Offset? portrait, landscape;
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'axis': axis,
        if (arrangements.isNotEmpty) 'arrangements': arrangements,
        'dock': dock,
        'visible': visible,
        'foldable': foldable,
        'dismiss': dismiss,
        'snap': snap,
        'gap': gap,
        'style': style,
        'keys': keys,
        if (portrait != null) 'portrait': [portrait!.dx, portrait!.dy],
        if (landscape != null) 'landscape': [landscape!.dx, landscape!.dy]
      };
}

enum LayoutPreset {
  minimal('极简', '环形工具栏'),
  mouse('鼠标操作', '工具栏、鼠标三键和滚轮'),
  office('办公', '工具栏、鼠标三键和编辑快捷键'),
  leftHand('左手操作', '左侧扇形快捷键和鼠标三键'),
  rightHand('右手操作', '右侧扇形快捷键和鼠标三键');

  const LayoutPreset(this.title, this.description);
  final String title, description;
  ControlLayout create() {
    final layout = ControlLayout.standard();
    final toolbar = layout.panels.single;
    switch (this) {
      case minimal:
        toolbar
          ..axis = 'ring'
          ..visible = false;
        break;
      case mouse:
        layout.addMouseGroup();
        layout.keys.add(ControlKey(layout.nextId, 'wheel',
            portrait: const Offset(0, .5), landscape: const Offset(0, .5)));
        break;
      case office:
        layout
          ..addMouseGroup()
          ..addEditingStack();
        break;
      case leftHand:
      case rightHand:
        final x = this == leftHand ? 0.0 : 1.0;
        toolbar
          ..axis = 'fan'
          ..visible = false
          ..portrait = Offset(x, .55)
          ..landscape = Offset(x, .48);
        layout.addMouseGroup();
        layout.panels.last
          ..portrait = Offset(x, .86)
          ..landscape = Offset(x, .9);
        break;
    }
    return layout;
  }
}

class ControlLayout {
  ControlLayout({List<ControlKey>? keys, List<ControlPanel>? panels})
      : keys = keys ?? [],
        panels = panels ?? [];
  final List<ControlKey> keys;
  final List<ControlPanel> panels;
  Iterable<ControlKey> get allKeys =>
      keys.followedBy(panels.expand((p) => p.keys));
  int get nextId =>
      [...allKeys.map((k) => k.id), ...panels.map((p) => p.id)]
          .fold<int>(-1, (n, id) => id > n ? id : n) +
      1;
  ControlPanel? panel(int id) => panels.where((p) => p.id == id).firstOrNull;
  ControlKey key(int id) => allKeys.firstWhere((k) => k.id == id);
  ControlPanel? owner(int id) =>
      panels.where((p) => p.keys.any((k) => k.id == id)).firstOrNull;
  final List<int> _order = [];
  bool get hasCustomOrder => _order.isNotEmpty;
  Map<int, int> get childParents => {
        for (final p in panels)
          for (final key in p.keys)
            if (key.style['child'] == true) target(key.command)!: p.id
      };
  List<int> get componentIds {
    final remaining = {...panels.map((p) => p.id), ...keys.map((k) => k.id)};
    remaining.removeAll(childParents.keys);
    return [
      for (final id in _order)
        if (remaining.remove(id)) id,
      ...remaining
    ];
  }

  void reorderComponent(int from, int to) {
    final ids = componentIds;
    ids.insert(to > from ? to - 1 : to, ids.removeAt(from));
    _order
      ..clear()
      ..addAll(ids);
  }

  Map<String, dynamic> toJson() => {
        'keys': keys,
        'panels': panels,
        if (_order.isNotEmpty) 'order': componentIds
      };
  ControlLayout copy() => decode(jsonEncode(this));
  static ControlLayout standard({bool mouse = false}) {
    final layout = ControlLayout();
    if (mouse) layout.addMouse();
    layout.addToolbar();
    return layout;
  }

  void addMouse() {
    for (final command in ['left', 'right', 'middle', 'wheel', 'dragLock']) {
      keys.add(ControlKey(nextId, command));
    }
  }

  void addCornerFan() {
    final group = ControlPanel(nextId, '角落快捷菜单',
        axis: 'fan',
        keys: [],
        visible: false,
        snap: true,
        portrait: const Offset(1, 1),
        landscape: const Offset(1, 1),
        style: {'arc': 90, 'fuse': true});
    panels.add(group);
    for (final action in [
      'display',
      'session:keyboard',
      'conversation',
      'controls'
    ]) {
      group.keys.add(ControlKey(nextId, action));
    }
  }

  void addDirectionalPad() {
    final group = ControlPanel(nextId, '方向键',
        axis: 'cross',
        foldable: false,
        keys: [],
        portrait: const Offset(.18, .68),
        landscape: const Offset(.15, .55));
    panels.add(group);
    for (final entry in const {
      'Up': '上',
      'Left': '左',
      'Enter': '确认',
      'Right': '右',
      'Down': '下'
    }.entries) {
      group.keys
          .add(ControlKey(nextId, entry.key, style: {'icon': entry.value}));
    }
  }

  void addClipboardPair() {
    final used =
        allKeys.map((key) => key.style['program']?['variable']).toSet();
    var name = '剪贴板';
    for (int n = 2; used.contains(name); n++) {
      name = '剪贴板 $n';
    }
    final pair = ControlPanel(nextId, '复制与粘贴',
        axis: 'horizontal', foldable: false, keys: []);
    panels.add(pair);
    pair.keys.add(ControlKey(nextId, 'Ctrl+C', style: {
      'label': '切换',
      'program': {
        'variable': name,
        'steps': [
          {'event': 'tap', 'command': 'state:toggle', 'delay': 0}
        ],
        'indicator': {'value': 1, 'color': 0xff305885}
      }
    }));
    pair.keys.add(ControlKey(nextId, 'Ctrl+C', style: {
      'icon': '复制',
      'program': {
        'variable': name,
        'steps': [
          {'event': 'tap', 'command': 'Ctrl+C', 'delay': 0, 'when': 0},
          {'event': 'tap', 'command': 'Ctrl+V', 'delay': 0, 'when': 1}
        ],
        'indicator': {'value': 1, 'icon': '粘贴', 'color': 0xff255743}
      }
    }));
  }

  void addEditingStack() {
    final group = ControlPanel(nextId, '编辑快捷键',
        axis: 'stack',
        style: {'stackEffect': 'shift'},
        foldable: false,
        keys: [],
        landscape: const Offset(.12, .5));
    panels.add(group);
    for (final entry in const {
      'Ctrl+C': '复制',
      'Ctrl+V': '粘贴',
      'Ctrl+X': '剪切',
      'Ctrl+Z': '撤销'
    }.entries) {
      group.keys
          .add(ControlKey(nextId, entry.key, style: {'icon': entry.value}));
    }
  }

  void addMouseGroup() {
    final group = ControlPanel(nextId, '鼠标三键',
        axis: 'segments',
        foldable: false,
        keys: [],
        portrait: const Offset(.5, .8),
        landscape: const Offset(.8, .8));
    panels.add(group);
    for (final action in ['left', 'middle', 'right']) {
      group.keys.add(ControlKey(nextId, action));
    }
  }

  void addToolbar() {
    final id = nextId;
    final panel =
        ControlPanel(id, '工具栏', snap: true, keys: [], style: {'barMask': 17});
    panels.add(panel);
    for (final command in [
      'disconnect',
      'display',
      'session:keyboard',
      'controls',
      'android',
      'conversation',
      'rotate',
      'more'
    ]) {
      panel.keys.add(ControlKey(nextId, command));
    }
  }

  ControlPanel addChild(int parentId, String axis, String name) {
    final parent = panel(parentId)!;
    final child = ControlPanel(nextId, name,
        keys: [],
        axis: axis,
        dock: 'anchor',
        foldable: false,
        visible: false,
        dismiss: true,
        style: axis == 'stack' ? {'stackEffect': 'shift'} : {});
    panels.add(child);
    parent.keys = [
      ...parent.keys,
      ControlKey(nextId, 'toggle:' + child.id.toString(),
          style: {'child': true})
    ];
    return child;
  }

  ControlPanel? childOf(ControlKey key) {
    if (key.style['child'] != true) return null;
    final id = target(key.command);
    return id == null ? null : panel(id);
  }

  ControlPanel duplicatePanel(int sourceId) {
    final source = panel(sourceId)!;
    if (source.keys.any((key) => childOf(key) != null)) {
      final snapshot = component(sourceId);
      final position = snapshot.panels.indexWhere((p) => p.id == sourceId);
      final start = panels.length;
      appendComponent(snapshot);
      final clone = panels[start + position];
      clone.name += ' 副本';
      return clone;
    }
    final clone = ControlPanel(nextId, source.name + ' 副本',
        keys: [],
        axis: source.axis,
        arrangements: source.arrangements,
        dock: 'free',
        foldable: source.foldable,
        visible: source.visible,
        style: Map.of(source.style),
        gap: source.gap,
        snap: source.snap,
        dismiss: source.dismiss,
        portrait: const Offset(.5, .45),
        landscape: const Offset(.5, .45));
    panels.add(clone);
    for (final key in source.keys) {
      final command = target(key.command) == sourceId
          ? key.command.split(':').first + ':' + clone.id.toString()
          : key.command;
      clone.keys.add(ControlKey(nextId, command, style: Map.of(key.style)));
    }
    return clone;
  }

  ControlLayout component(int id) {
    final snapshot = copy();
    final wanted = <int>{id};
    snapshot.keys.removeWhere((key) => key.id != id);
    void includeTargets(Iterable<ControlKey> keys) {
      for (final key in keys) {
        final ref = target(key.command);
        if (ref != null && wanted.add(ref))
          includeTargets(snapshot.panel(ref)!.keys);
      }
    }

    includeTargets(snapshot.panel(id)?.keys ?? snapshot.keys);
    snapshot.panels.removeWhere((group) => !wanted.contains(group.id));
    if (snapshot.panels.isEmpty && snapshot.keys.isEmpty)
      throw ArgumentError.value(id);
    return snapshot;
  }

  void appendComponent(ControlLayout component) {
    final snapshot = component.copy();
    var serial = nextId;
    final ids = {for (final group in snapshot.panels) group.id: serial++};
    ControlKey clone(ControlKey source) {
      final targetId = target(source.command);
      final command = targetId == null
          ? source.command
          : source.command.split(':').first + ':' + ids[targetId]!.toString();
      return ControlKey(serial++, command,
          style: source.style,
          portrait: source.portrait,
          landscape: source.landscape);
    }

    for (final p in snapshot.panels) {
      panels.add(ControlPanel(ids[p.id]!, p.name,
          keys: p.keys.map(clone).toList(),
          axis: p.axis,
          arrangements: p.arrangements,
          dock: p.dock,
          foldable: p.foldable,
          visible: p.visible,
          dismiss: p.dismiss,
          snap: p.snap,
          gap: p.gap,
          style: p.style,
          portrait: p.portrait,
          landscape: p.landscape));
    }
    keys.addAll(snapshot.keys.map(clone));
  }

  void removePanel(int id) {
    final children =
        panel(id)?.keys.map(childOf).whereType<ControlPanel>().toList() ?? [];
    panels.removeWhere((p) => p.id == id);
    for (final child in children) {
      removePanel(child.id);
    }
    for (final list in [keys, ...panels.map((p) => p.keys)]) {
      list.removeWhere((k) => target(k.command) == id);
    }
  }

  static int? target(String command) =>
      RegExp(r'^(show|hide|toggle):[0-9]+$').hasMatch(command)
          ? int.tryParse(command.split(':').last)
          : null;
  static ControlLayout decode(String source) {
    try {
      final data = jsonDecode(source) as Map;
      final ids = <int>{};
      int id(Map item) {
        final v = item['id'] as int;
        if (v < 0 || v > 2147483647 || !ids.add(v))
          throw const FormatException();
        return v;
      }

      Offset? point(dynamic v) {
        if (v == null) return null;
        if (v is! List || v.length != 2) throw const FormatException();
        final p = Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
        if (!p.isFinite || p.dx < 0 || p.dx > 1 || p.dy < 0 || p.dy > 1)
          throw const FormatException();
        return p;
      }

      Map<String, dynamic> style(Map item) {
        final values = item['style'] as Map<String, dynamic>;
        for (final e in values.entries) {
          final valid = switch (e.key) {
            'program' => validProgram(e.value, ControlPadSettings.validCommand),
            'hold' when e.value == moveControl => item['command'] is String &&
                !standaloneControl(item['command']) &&
                !holdCompanions.any(values.containsKey),
            'startAction' ||
            'endAction' ||
            'negativeAction' ||
            'positiveAction' ||
            'doubleTap' ||
            'hold' ||
            'drag' ||
            'secondDrag' ||
            'release' =>
              e.value is String &&
                  (ControlPadSettings.validCommand(e.value) ||
                      (layoutCommands.containsKey(e.value) &&
                          !standaloneControl(e.value))),
            'shape' =>
              const ['circle', 'square', 'round', 'capsule'].contains(e.value),
            'widthPct' ||
            'heightPct' =>
              e.value is int && e.value >= 75 && e.value <= 300,
            'cornerRadius' => e.value is int && e.value >= 0 && e.value <= 64,
            'length' => e.value is int && e.value >= 260 && e.value <= 500,
            'trackSpeed' => e.value is int && e.value >= 1 && e.value <= 40,
            'trackDeadZone' => e.value is int && e.value >= 0 && e.value <= 15,
            'touchSpeed' ||
            'joystickSpeed' =>
              e.value is int && e.value >= 25 && e.value <= 300,
            'joystickDeadZone' =>
              e.value is int && e.value >= 0 && e.value <= 60,
            'touchMode' => const ['touchpad', 'joystick'].contains(e.value),
            'child' || 'touchTap' || 'horizontal' || 'ends' => e.value is bool,
            'stackEffect' => const ['draw', 'shift', 'linear', 'flip', 'fade']
                .contains(e.value),
            'stackCorner' =>
              const ['auto', 'tr', 'tl', 'br', 'bl'].contains(e.value),
            'stackBrowse' =>
              const ['off', 'pick', 'run', 'both'].contains(e.value),
            'inputWide' || 'inputTall' => e.value is List &&
                e.value.length == 4 &&
                e.value[0] is bool &&
                e.value[1] is bool &&
                e.value.skip(2).every(
                    (n) => n is num && n.isFinite && n >= 0 && n <= 20000),
            'inputMode' => const ['auto', 'keep', 'fold', 'hide', 'separate']
                .contains(e.value),
            'inputOpenWide' || 'inputOpenTall' => e.value is bool,
            'groupScale' => e.value is int && e.value >= 60 && e.value <= 150,
            'ballSize' => e.value is int && e.value >= 32 && e.value <= 64,
            'ballIcon' => e.value is int && e.value >= 30 && e.value <= 80,
            'drawThreshold' ||
            'drawGain' ||
            'drawLimit' ||
            'returnMs' ||
            'drawBend' ||
            'browseGap' ||
            'browseOpen' ||
            'browseClose' ||
            'browseArc' =>
              e.value is int && e.value >= 0 && e.value <= 1000,
            'drawTilt' => e.value is bool,
            'stackDepth' => e.value is int && e.value >= 1 && e.value <= 3,
            'stackGap' => e.value is int && e.value >= 0 && e.value <= 8,
            'stackScale' => e.value is int && e.value >= 80 && e.value <= 100,
            'browseShape' => const [
                'auto',
                'row',
                'column',
                'grid',
                'ring',
                'fan',
                'stair'
              ].contains(e.value),
            'stackAxis' => const ['x', 'y', 'both', 'any'].contains(e.value),
            'stackZoom' => e.value is int && e.value >= 0 && e.value <= 20,
            'stepStart' => e.value is int && e.value >= 6 && e.value <= 40,
            'stepDistance' => e.value is int && e.value >= 20 && e.value <= 96,
            'stepMs' => e.value is int && e.value >= 80 && e.value <= 500,
            'spread' => const ['all', 'three', 'auto'].contains(e.value),
            'stackSnap' => e.value is int && e.value >= 0 && e.value <= 60,
            'stackIndicator' ||
            'stackHighlight' ||
            'browseHighlight' ||
            'stackVertical' ||
            'stackReverse' ||
            'stackLoop' ||
            'stackTick' ||
            'stackMark' =>
              e.value is bool,
            'heading' => e.value is int && e.value >= -1 && e.value < 360,
            'barMask' =>
              e.value is int && e.value > 0 && (e.value & 85) == e.value,
            'directions' => e.value is int && e.value > 0 && e.value <= 255,
            'arc' => e.value is int && e.value >= 30 && e.value <= 360,
            'radius' => e.value is int && e.value >= 0 && e.value <= 240,
            'perPage' => e.value is int && e.value >= 1 && e.value <= 12,
            'distribution' =>
              const ['single', 'layers', 'pages'].contains(e.value),
            'autoArc' || 'repeat' || 'fuse' || 'slide' => e.value is bool,
            'size' => e.value is int && e.value >= 32 && e.value <= 64,
            'opacity' => e.value is int && e.value >= 10 && e.value <= 100,
            'label' || 'icon' => e.value is String,
            'color' || 'ink' => e.value is int,
            'fade' ||
            'border' ||
            'movable' ||
            'snap' ||
            'replace' =>
              e.value is bool,
            _ => false
          };
          if (!valid) throw const FormatException();
        }
        return values;
      }

      List<ControlKey> parseKeys(List list) => [
            for (final item in list.cast<Map>())
              ControlKey(id(item), item['command'],
                  style: style(item),
                  portrait: point(item['portrait']),
                  landscape: point(item['landscape']))
          ];
      final result = ControlLayout(keys: parseKeys(data['keys']));
      for (final item in (data['panels'] as List).cast<Map>()) {
        final p = ControlPanel(id(item), item['name'],
            keys: parseKeys(item['keys']),
            axis: item['axis'],
            arrangements: item['arrangements'] ?? const {},
            dock: item['dock'],
            visible: item['visible'],
            foldable: item['foldable'] ?? false,
            dismiss: item['dismiss'],
            snap: item['snap'],
            gap: item['gap'],
            style: style(item),
            portrait: point(item['portrait']),
            landscape: point(item['landscape']));
        for (final entry in p.arrangements.entries) {
          final mode = entry.value as Map;
          if (!ControlPanel.modes.contains(entry.key) ||
              mode['visible'] is! bool ||
              mode['foldable'] is! bool ||
              mode['dismiss'] is! bool ||
              mode['gap'] is! int ||
              mode['gap'] < 0 ||
              mode['gap'] > 16 ||
              !style(mode).keys.every(ControlPanel.placementOptions.contains)) {
            throw const FormatException();
          }
        }
        if (p.style.containsKey('program') ||
            p.name.trim().isEmpty ||
            !ControlPanel.modes.contains(p.axis) ||
            !['free', 'anchor', 'bottom', 'top', 'left', 'right']
                .contains(p.dock) ||
            p.gap < 0 ||
            p.gap > 16 ||
            p.keys.any((k) =>
                standaloneControl(k.command) || k.style['hold'] == moveControl))
          throw const FormatException();
        if (!item.containsKey('foldable')) {
          final handle = result.keys
              .where((k) =>
                  k.command == 'toggle:${p.id}' && k.style['replace'] == true)
              .firstOrNull;
          if (handle != null && p.dock == 'anchor') {
            p.foldable = true;
            p.dock = 'free';
            p.snap = handle.style['snap'] == true;
            p.portrait = handle.portrait;
            p.landscape = handle.landscape;
            result.keys.remove(handle);
            p.keys.removeWhere((k) => k.command == 'hide:${p.id}');
          }
        }
        result.panels.add(p);
      }
      final parents = <int, int>{};
      for (final group in result.panels) {
        for (final key
            in group.keys.where((key) => key.style['child'] == true)) {
          final child = result.childOf(key);
          if (child == null ||
              parents.containsKey(child.id) ||
              child.visible ||
              child.foldable ||
              child.dock != 'anchor' ||
              !child.dismiss ||
              key.command != 'toggle:' + child.id.toString())
            throw const FormatException();
          parents[child.id] = group.id;
          int? ancestor = group.id;
          while (ancestor != null) {
            if (ancestor == child.id) throw const FormatException();
            ancestor = parents[ancestor];
          }
        }
      }
      if (result.keys.any((k) => k.style['child'] == true))
        throw const FormatException();
      for (final k in result.allKeys) {
        final ref = target(k.command);
        if (ref != null
            ? result.panel(ref) == null ||
                (parents.containsKey(ref) && k.style['child'] != true)
            : !layoutCommands.containsKey(k.command) &&
                !ControlPadSettings.validCommand(k.command))
          throw const FormatException();
      }
      if (data['order'] != null) {
        result._order.addAll((data['order'] as List).cast<int>());
      }
      return result;
    } on TypeError {
      throw const FormatException();
    } on RangeError {
      throw const FormatException();
    } on ArgumentError {
      throw const FormatException();
    }
  }
}

class ControlPadSettings extends ChangeNotifier {
  static final ControlPadSettings instance = ControlPadSettings();

  String Function(String key)? _reader;
  Future<void> Function(String key, String value)? _writer;

  String freePan = 'keyboard';
  String overlayBehavior = 'fade';
  double get fadeOpacity =>
      ((appearance['alpha'] as num? ?? 25) / 100).clamp(.1, 1.0);
  double get fadeRadius =>
      (appearance['fadeRadius'] as num? ?? 24).toDouble().clamp(0.0, 64.0);
  bool panMode = false;
  void togglePan() {
    panMode = !panMode;
    notifyListeners();
  }

  Future<void> setOverlayBehavior(String mode) =>
      _apply('pad-overlay-behavior', mode, () => overlayBehavior = mode);
  static const minButtonSize = 32;
  static const maxButtonSize = 64;
  static const defaultButtonSize = 40;
  Duration get holdDelay => Duration(
      milliseconds:
          ((appearance['holdMs'] as num?)?.round() ?? 350).clamp(150, 1200));
  int buttonSize = defaultButtonSize;
  Future<void> setButtonSize(int value) {
    final size = value.clamp(minButtonSize, maxButtonSize);
    return _apply('pad-button-size', size.toString(), () => buttonSize = size);
  }

  int keyboardMargin = 12;
  Future<void> setKeyboardMargin(int value) => _apply('keyboard-margin',
      value.clamp(0, 80).toString(), () => keyboardMargin = value.clamp(0, 80));

  bool focusInput = true;
  Future<void> setFreePan(String v) =>
      _apply('canvas-free-pan', v, () => freePan = v);
  Future<void> setFocusInput(bool v) =>
      _apply('focus-input', v ? 'Y' : 'N', () => focusInput = v);
  Map<String, dynamic> layouts = {};
  Future<void> saveLayouts(Map<String, dynamic> data) =>
      _apply('keyboard-layouts', jsonEncode(data), () => layouts = data);
  bool locked = true;
  bool align = false;
  static const _dragFields = {
    'magnet',
    'speedSnap',
    'equalSpacing',
    'showGaps',
    'edges',
    'snapDistance',
    'spacing',
    'dragHaptics',
    'outlineColor',
    'outlineAlpha',
    'outlineWidth',
    'landingColor',
    'landingAlpha',
    'landingWidth',
    'dashed',
    'highlightShape',
    'arcLength',
    'gradient'
  };
  Map<String, dynamic> dragOptions(bool edit, {bool defaults = false}) {
    final base = <String, dynamic>{
      'guides': edit,
      'speedSnap': !edit,
      'snapDistance': edit ? 8 : 4,
      'showGaps': edit,
      'dragOutline': edit ? 'always' : 'contact',
      'landing': edit ? 'shift' : 'off'
    };
    if (defaults) return base;
    final saved = appearance[edit ? 'editorDrag' : 'dailyDrag'];
    if (saved is Map<String, dynamic>) return {...base, ...saved};
    return {
      ...base,
      if (!edit || _storedAlign) 'guides': align,
      for (final k in _dragFields)
        if (appearance.containsKey(k) && (edit || k != 'showGaps'))
          k: appearance[k],
      if (appearance[edit ? 'editOutline' : 'dragOutline'] != null)
        'dragOutline': appearance[edit ? 'editOutline' : 'dragOutline'],
      if (appearance[edit ? 'editLanding' : 'landing'] != null)
        'landing': appearance[edit ? 'editLanding' : 'landing']
    };
  }

  bool _storedAlign = false;
  Future<void> saveDrag(bool edit, Map<String, dynamic> options) =>
      updateStyle(edit ? 'editorDrag' : 'dailyDrag', options);
  Future<void> changeDrag(bool edit, String key, dynamic value) =>
      saveDrag(edit, {...dragOptions(edit), key: value});
  Map<String, dynamic> appearance = {};
  ControlLayout layout = ControlLayout.standard();
  final editDrag = ValueNotifier<Rect?>(null);
  final editBounds = <int, Rect>{};
  int generation = 0;
  ControlLayout? _original;
  final _past = <ControlLayout>[];
  final _future = <ControlLayout>[];
  bool get canRewind => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;
  void _remember(ControlLayout next) {
    if (_original == null || jsonEncode(next) == jsonEncode(layout)) return;
    _past.add(layout.copy());
    if (_past.length > 60) _past.removeAt(0);
    _future.clear();
  }

  void rewind({bool redo = false}) {
    final source = redo ? _future : _past;
    if (source.isEmpty || locked) return;
    (redo ? _past : _future).add(layout.copy());
    layout = source.removeLast();
    _history.clear();
    generation++;
    notifyListeners();
  }

  void cancelEdit() {
    if (_original == null) return;
    layout = _original!;
    generation++;
    _endEdit();
    notifyListeners();
  }

  void _endEdit() {
    locked = true;
    editDrag.value = null;
    editBounds.clear();
    _original = null;
    _past.clear();
    _future.clear();
    _history.clear();
  }

  Future<void> saveLayout(ControlLayout next, {bool reset = false}) async {
    final text = jsonEncode(next);
    final checked = ControlLayout.decode(text);
    if (_original != null) {
      _remember(checked);
      layout = checked;
      _history.clear();
      generation++;
      notifyListeners();
      return;
    }
    await _apply('control-layout', text, () {
      layout = checked;
      if (reset) {
        generation++;
        locked = true;
      }
      _history.clear();
    });
  }

  Map<String, dynamic> styleFor(int id) =>
      {...?layout.owner(id)?.style, ...layout.key(id).style};
  String commandAt(int id) => layout.key(id).command;
  Iterable<int> get slots => layout.keys.map((k) => k.id);
  Offset? savedPosition(int id, bool wide) {
    final key = layout.key(id);
    return wide ? key.landscape : key.portrait;
  }

  int defaultOpacity = 100;
  String defaultMovement = 'Y';
  bool get defaultMovable => defaultMovement != 'N';

  bool inheritsHold(String action, Map<String, dynamic> style) =>
      defaultMovement == 'hold' &&
      !style.containsKey('movable') &&
      movementConflict(action, style) == null;
  Future<void> setDefaultOpacity(int value) {
    final next = value.clamp(10, 100);
    return _apply(
        'pad-default-opacity', next.toString(), () => defaultOpacity = next);
  }

  Future<void> setDefaultMovement(String value) {
    if (!movementModes.containsKey(value)) throw ArgumentError.value(value);
    return _apply('pad-default-movable', value, () => defaultMovement = value);
  }

  bool flag(int id, String name, bool fallback) {
    final value = styleFor(id)[name];
    return value is bool ? value : fallback;
  }

  bool movable(int id) =>
      movesOnHold(styleFor(id)) || flag(id, 'movable', defaultMovable);
  int opacityFor(int id) {
    final style = layout.panel(id)?.style ?? styleFor(id);
    final value = style['opacity'];
    return value is int ? value.clamp(10, 100) : defaultOpacity;
  }

  double groupSide(ControlPanel group) =>
      ((group.style['size'] ?? buttonSize) as num).toDouble() *
      (group.style['groupScale'] ?? 100) /
      100;

  bool get rememberInput => appearance['rememberInput'] != false;
  bool get avoidInput => appearance['avoidInput'] != false;
  double get inputGap => appearance['inputGap'] is num
      ? (appearance['inputGap'] as num).toDouble().clamp(0, 40)
      : 8;

  String inputMode(ControlPanel panel) {
    final value = panel.style['inputMode'];
    if (value is String && value != 'auto') return value;
    if (panel.style.containsKey('barMask') || panel.name == '工具栏') {
      final mode = appearance['toolbarInput'];
      return mode is String ? mode : 'fold';
    }
    return appearance['groupInput'] as String? ?? 'keep';
  }

  static String inputKey(bool wide) => wide ? 'inputWide' : 'inputTall';
  static String openKey(bool wide) => wide ? 'inputOpenWide' : 'inputOpenTall';

  Map<String, dynamic> _itemStyle(ControlLayout source, int id) =>
      source.panel(id)?.style ?? source.key(id).style;
  Future<void> setInputProperty(int id, String key, dynamic value) {
    final next = layout.copy();
    _itemStyle(next, id)[key] = value;
    return saveLayout(next);
  }

  Future<void> resetInputPositions({bool? wide, int? component}) {
    final next = layout.copy();
    for (final id in next.componentIds) {
      if (component != null && id != component) continue;
      final style = _itemStyle(next, id);
      for (final direction in wide == null ? [true, false] : [wide]) {
        style.remove(inputKey(direction));
        style.remove(openKey(direction));
      }
    }
    return saveLayout(next);
  }

  // Distances are measured from the nearest visible edge, in logical pixels.
  Future<void> rememberPosition(
      int id, bool wide, Offset point, Offset extent) {
    final right = point.dx > extent.dx / 2;
    final bottom = point.dy > extent.dy / 2;
    return setInputProperty(id, inputKey(wide), [
      right,
      bottom,
      (right ? extent.dx - point.dx : point.dx).clamp(0.0, 20000.0),
      (bottom ? extent.dy - point.dy : point.dy).clamp(0.0, 20000.0)
    ]);
  }

  Offset? inputPosition(int id, bool wide, Offset extent) {
    if (!rememberInput) return null;
    final v = _itemStyle(layout, id)[inputKey(wide)];
    if (v is! List) return null;
    final x = (v[2] as num).toDouble(), y = (v[3] as num).toDouble();
    return Offset(v[0] ? extent.dx - x : x, v[1] ? extent.dy - y : y);
  }

  double diameter(int id) {
    final owner = layout.owner(id);
    if (owner != null && layout.key(id).style['size'] == null)
      return groupSide(owner);
    final size = styleFor(id)['size'];
    return (size is num ? size : buttonSize)
        .clamp(minButtonSize, maxButtonSize)
        .toDouble();
  }

  Future<void> updateStyle(String key, dynamic value) {
    final next = Map<String, dynamic>.of(appearance);
    if (value == null) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    return _apply('pad-appearance', jsonEncode(next), () => appearance = next);
  }

  List<String> keys = List.of(defaultKeys);
  static const defaultKeys = [
    'Esc',
    'Tab',
    'Ctrl+C',
    'Ctrl+V',
    'Ctrl+Z',
    'Enter'
  ];
  String keyboardMode = 'both';
  Future<void> setLocked(bool value) async {
    if (locked == value) return;
    if (value) {
      final snapshot = layout;
      await _writer?.call('control-layout', jsonEncode(snapshot));
      if (layout != snapshot) return;
      _endEdit();
    } else {
      _original = layout.copy();
      locked = false;
    }
    notifyListeners();
  }

  Future<void> setAlign(bool value) =>
      _apply('pad-align', value ? 'Y' : 'N', () => align = value);
  Future<void> setKeyboardMode(String value) =>
      _apply('pad-keyboard', value, () => keyboardMode = value);
  Future<void> setKeys(List<String> value) =>
      _apply('pad-keys', jsonEncode(value), () => keys = List.of(value));
  final _history = <bool, List<Map<int, Offset?>>>{};
  bool _placing = false;
  bool canUndo(bool wide) => !_placing && (_history[wide]?.isNotEmpty ?? false);

  Future<void> undoPosition(bool wide) async {
    if (!canUndo(wide)) return;
    await _place(wide, _history[wide]!.last, undo: true);
  }

  Future<void> arrange(bool wide, Map<int, Offset> changes) =>
      _place(wide, changes);
  Future<void> resetPositions(bool wide) => _place(wide, {
        for (final id in slots) id: null,
        for (final p in layout.panels) p.id: null
      });

  Future<void> _place(bool wide, Map<int, Offset?> changes,
      {bool undo = false}) async {
    if (_placing) return;
    final next = layout.copy();
    final before = <int, Offset?>{};
    for (final e in changes.entries) {
      final panel = next.panel(e.key);
      if (panel != null) {
        before[e.key] = wide ? panel.landscape : panel.portrait;
        if (wide) {
          panel.landscape = e.value;
        } else {
          panel.portrait = e.value;
        }
      } else {
        final key = next.key(e.key);
        before[e.key] = savedPosition(e.key, wide);
        if (wide) {
          key.landscape = e.value;
        } else {
          key.portrait = e.value;
        }
      }
    }
    _placing = true;
    try {
      final current = layout;
      if (_original == null)
        await _writer?.call('control-layout', jsonEncode(next));
      if (current != layout) return;
      _remember(next);
      layout = next;
      final stack = _history.putIfAbsent(wide, () => []);
      if (undo) {
        stack.removeLast();
      } else if (!locked) {
        stack.add(before);
        if (stack.length > 30) stack.removeAt(0);
      }
    } finally {
      _placing = false;
      notifyListeners();
    }
  }

  Future<void> position(int id, bool wide, Offset point) =>
      _place(wide, {id: point});
  void configureStorage({
    required String Function(String key) reader,
    required Future<void> Function(String key, String value) writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  static bool validCommand(String value) =>
      (value.startsWith('text:') && value.length > 5 && value.length <= 133) ||
      kPadCommands.contains(value) ||
      sessionActions.containsKey(value) ||
      padKeyCatalog.contains(
          value.replaceFirst(RegExp(r'^(?:(?:Ctrl|Shift|Win|Alt)\+)+'), '')) ||
      RegExp(r'^(?:(?:Ctrl|Shift|Win|Alt)\+)*F(1[3-9]|2[0-4])$')
          .hasMatch(value);
  Map<String, String> _presets = {};
  Iterable<String> get layoutPresets => _presets.keys;
  static Map<String, String> decodePresets(String raw) {
    if (raw.isEmpty) return {};
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic>) throw const FormatException();
    final result = <String, String>{};
    for (final entry in data.entries) {
      if (entry.key.trim().isEmpty || entry.value is! String)
        throw const FormatException();
      ControlLayout.decode(entry.value);
      result[entry.key] = entry.value;
    }
    return result;
  }

  Future<void> storePreset(String name, ControlLayout? snapshot) {
    final key = name.trim();
    if (key.isEmpty) throw const FormatException();
    final next = Map.of(_presets);
    if (snapshot == null) {
      next.remove(key);
    } else {
      next[key] = jsonEncode(snapshot.copy());
    }
    return _apply('control-presets', jsonEncode(next), () => _presets = next);
  }

  ControlLayout layoutPreset(String name) =>
      ControlLayout.decode(_presets[name]!);

  Future<void> renamePreset(String name, String target,
      {required bool component, required bool copy}) {
    final items = Map.of(component ? _components : _presets);
    final key = target.trim();
    if (key.isEmpty || items.containsKey(key) || !items.containsKey(name))
      throw const FormatException();
    items[key] = items[name]!;
    if (!copy) items.remove(name);
    if (component)
      return _apply(
          'control-components', jsonEncode(items), () => _components = items);
    return _apply('control-presets', jsonEncode(items), () => _presets = items);
  }

  Future<void> applyPreset(String name) =>
      saveLayout(ControlLayout.decode(_presets[name]!), reset: true);

  Map<String, String> _components = {};
  Iterable<String> get componentPresets => _components.keys;

  final _presetSnapshots = Expando<String>();
  String presetSnapshot({required bool component}) {
    final data = component ? _components : _presets;
    return _presetSnapshots[data] ??= jsonEncode(data);
  }

  Future<void> restorePresets(String snapshot, {required bool component}) {
    final checked = decodePresets(snapshot);
    return _apply(
        component ? 'control-components' : 'control-presets', snapshot, () {
      if (component) {
        _components = checked;
      } else {
        _presets = checked;
      }
    });
  }

  Future<void> saveComponent(String name, ControlLayout? component) {
    final key = name.trim();
    if (key.isEmpty) throw const FormatException();
    final next = Map.of(_components);
    if (component == null) {
      next.remove(key);
    } else {
      next[key] = jsonEncode(component.copy());
    }
    return _apply(
        'control-components', jsonEncode(next), () => _components = next);
  }

  ControlLayout componentPreset(String name) =>
      ControlLayout.decode(_components[name]!);
  Future<void> insertComponent(String name) => saveLayout(
      layout.copy()..appendComponent(ControlLayout.decode(_components[name]!)));

  void load() {
    try {
      _components = decodePresets(_reader?.call('control-components') ?? '');
    } on FormatException {
      _components = {};
    }
    try {
      _presets = decodePresets(_reader?.call('control-presets') ?? '');
    } on FormatException {
      _presets = {};
    }
    _endEdit();
    String read(String key) => _reader?.call(key) ?? '';
    overlayBehavior = read('pad-overlay-behavior');
    if (!['normal', 'fade', 'avoid'].contains(overlayBehavior)) {
      overlayBehavior = 'fade';
    }
    defaultOpacity =
        (int.tryParse(read('pad-default-opacity')) ?? 100).clamp(10, 100);
    final movement = read('pad-default-movable');
    defaultMovement = movementModes.containsKey(movement) ? movement : 'Y';
    buttonSize = (int.tryParse(read('pad-button-size')) ?? defaultButtonSize)
        .clamp(minButtonSize, maxButtonSize);
    keyboardMargin = (int.tryParse(read('keyboard-margin')) ?? 12).clamp(0, 80);

    focusInput = read('focus-input') != 'N';
    final policy = read('canvas-free-pan');
    freePan = ['off', 'always'].contains(policy) ? policy : 'keyboard';
    locked = true;
    generation++;
    try {
      layout = ControlLayout.decode(read('control-layout'));
    } on FormatException {
      layout = ControlLayout.standard();
    }
    _storedAlign = read('pad-align').isNotEmpty;
    align = read('pad-align') == 'Y';
    final mode = read('pad-keyboard');
    keyboardMode = ['panel', 'ime'].contains(mode) ? mode : 'both';
    keys = List.of(defaultKeys);
    dynamic decode(String key) {
      try {
        return jsonDecode(read(key));
      } on FormatException {
        return null;
      }
    }

    final styles = decode('pad-appearance');
    appearance = styles is Map<String, dynamic> ? styles : {};
    final stored = decode('keyboard-layouts');
    layouts = stored is Map<String, dynamic> ? stored : {};
    final savedKeys = decode('pad-keys');
    if (savedKeys is List)
      keys = savedKeys.whereType<String>().where(validCommand).toList();
  }

  void reloadPreferences() {
    load();
    notifyListeners();
  }

  Future<void> _apply(String key, String value, VoidCallback update) async {
    await _writer?.call(key, value);
    update();
    notifyListeners();
  }

  Future<void> setButtonPosition(int slot, double x, double y,
          {bool landscape = false}) =>
      position(slot, landscape, Offset(x.clamp(0, 1), y.clamp(0, 1)));
  Future<void> restoreDefaults() async {
    await setDefaultOpacity(100);
    await setDefaultMovement('Y');
    await _apply('pad-appearance', '{}', () => appearance = {});
    await setButtonSize(defaultButtonSize);
    await setKeyboardMargin(12);
    await setOverlayBehavior('normal');
    await setFreePan('keyboard');
    await setAlign(true);
    await saveLayout(ControlLayout.standard(), reset: true);
  }
}

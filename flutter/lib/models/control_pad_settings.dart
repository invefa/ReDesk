import 'package:flutter_hbb/models/session_actions.dart';
import 'pad_keys.dart';
import 'dart:convert';
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

const _kPadEnabled = 'pad-enabled';
const _kPadLeft = 'pad-show-left';
const _kPadRight = 'pad-show-right';
const _kPadMiddle = 'pad-show-middle';
const _kPadScroll = 'pad-show-scroll';
const _kPadDrag = 'pad-show-drag';
const _kPadX = 'pad-x-fraction';
const _kPadY = 'pad-y-fraction';
const _kPadPositionPrefix = 'pad-button-position-';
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
const List<String> kDefaultPadCommands = [
  'left',
  'right',
  'middle',
  'scrollUp',
  'scrollDown',
  'dragLock',
];
List<Offset> defaultPadButtonPositions() => const [
      Offset(1, 0.34),
      Offset(1, 0.43),
      Offset(1, 0.52),
      Offset(1, 0.61),
      Offset(1, 0.70),
      Offset(1, 0.79),
    ];

Offset snapControlPad({
  required Offset position,
  required Size padSize,
  required Size viewport,
}) {
  const margin = 10.0;
  final maxX =
      (viewport.width - padSize.width - margin).clamp(margin, double.infinity);
  final maxY = (viewport.height - padSize.height - margin)
      .clamp(margin, double.infinity);
  final snappedX =
      position.dx + padSize.width / 2 < viewport.width / 2 ? margin : maxX;
  return Offset(snappedX, position.dy.clamp(margin, maxY));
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
  int buttonSize = defaultButtonSize;
  Future<void> setButtonSize(int value) {
    final size = value.clamp(minButtonSize, maxButtonSize);
    return _apply('pad-button-size', size.toString(), () => buttonSize = size);
  }

  int keyboardMargin = 12;
  Future<void> setKeyboardMargin(int value) => _apply('keyboard-margin',
      value.clamp(0, 80).toString(), () => keyboardMargin = value.clamp(0, 80));
  bool compact = true;
  bool focusInput = true;
  Future<void> setFreePan(String v) =>
      _apply('canvas-free-pan', v, () => freePan = v);
  Future<void> setCompact(bool v) =>
      _apply('toolbar-compact', v ? 'Y' : 'N', () => compact = v);
  Future<void> setFocusInput(bool v) =>
      _apply('focus-input', v ? 'Y' : 'N', () => focusInput = v);
  final toolbarPositions = <bool, Offset>{};
  Future<void> saveToolbar(bool wide, Offset p) => _apply('toolbar-point-$wide',
      '${p.dx},${p.dy}', () => toolbarPositions[wide] = p);
  Map<String, dynamic> layouts = {};
  Future<void> saveLayouts(Map<String, dynamic> data) =>
      _apply('keyboard-layouts', jsonEncode(data), () => layouts = data);
  bool locked = true;
  bool align = true;
  Map<String, dynamic> appearance = {};
  Map<String, dynamic> styleFor(int id) {
    final value = appearance[id.toString()];
    return value is Map<String, dynamic> ? value : {};
  }

  int defaultOpacity = 100;
  bool defaultMovable = true;
  Future<void> setDefaultOpacity(int value) {
    final next = value.clamp(10, 100);
    return _apply(
        'pad-default-opacity', next.toString(), () => defaultOpacity = next);
  }

  Future<void> setDefaultMovable(bool value) => _apply(
      'pad-default-movable', value ? 'Y' : 'N', () => defaultMovable = value);
  bool flag(int id, String name, bool fallback) {
    final value = styleFor(id)[name];
    return value is bool ? value : fallback;
  }

  bool movable(int id) => flag(id, 'movable', defaultMovable);
  int opacityFor(int id) {
    final value = styleFor(id)['opacity'];
    return value is int ? value.clamp(10, 100) : defaultOpacity;
  }

  double diameter(int id) {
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

  final custom = <int, String>{};
  final _portrait = <int, Offset>{};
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
  Iterable<int> get slots => [...List.generate(6, (i) => i), ...custom.keys];
  Future<void> setLocked(bool value) =>
      _apply('pad-locked', value ? 'Y' : 'N', () {
        locked = value;
        if (value) _history.clear();
      });
  Future<void> setAlign(bool value) =>
      _apply('pad-align', value ? 'Y' : 'N', () => align = value);
  Future<void> setKeyboardMode(String value) =>
      _apply('pad-keyboard', value, () => keyboardMode = value);
  Future<void> setKeys(List<String> value) =>
      _apply('pad-keys', jsonEncode(value), () => keys = List.of(value));
  Future<void> editButton(int? slot, String? command) async {
    final id = slot ??
        (custom.isEmpty ? 6 : custom.keys.reduce((a, b) => a > b ? a : b) + 1);
    if (command == null) {
      await updateStyle(id.toString(), null);
      _history.clear();
      custom.remove(id);
      _portrait.remove(id);
      _landscapePositions.remove(id);
      for (final wide in [true, false]) {
        await _writer?.call(_positionKey(id, wide), '');
      }
    } else {
      custom[id] = command;
    }
    await _writer?.call('pad-custom',
        jsonEncode(custom.map((id, c) => MapEntry(id.toString(), c))));
    notifyListeners();
  }

  final _history = <bool, List<Map<int, Offset?>>>{};
  bool _placing = false;
  bool canUndo(bool wide) => !_placing && (_history[wide]?.isNotEmpty ?? false);

  Future<void> undoPosition(bool wide) async {
    if (!canUndo(wide)) return;
    await _place(wide, _history[wide]!.last, undo: true);
  }

  Future<void> resetPositions(bool wide) =>
      _place(wide, {for (final id in slots) id: null});

  void _assign(int id, bool wide, Offset? position) {
    if (!wide && id < 6) {
      _buttonPositions[id] = position ?? defaultPadButtonPositions()[id];
      return;
    }
    final positions = wide ? _landscapePositions : _portrait;
    if (position == null) {
      positions.remove(id);
    } else {
      positions[id] = position;
    }
  }

  Future<void> _place(bool wide, Map<int, Offset?> changes,
      {bool undo = false}) async {
    if (_placing) return;
    final before = {
      for (final id in changes.keys)
        if (savedPosition(id, wide) != changes[id]) id: savedPosition(id, wide)
    };
    if (before.isEmpty) return;
    final stack = _history.putIfAbsent(wide, () => []);
    final written = <int>[];
    Future<void> persist(int id, Offset? p) async {
      await _writer?.call(
          _positionKey(id, wide), p == null ? '' : '${p.dx},${p.dy}');
    }

    _placing = true;
    try {
      for (final id in before.keys) {
        if (_history[wide] != stack) return;
        await persist(id, changes[id]);
        written.add(id);
      }
      if (_history[wide] != stack) return;
      for (final id in before.keys) {
        _assign(id, wide, changes[id]);
      }
      if (undo) {
        stack.removeLast();
      } else if (!locked) {
        stack.add(before);
        if (stack.length > 30) stack.removeAt(0);
      }
    } catch (_) {
      if (_history[wide] == stack) {
        for (final id in written.reversed) {
          await persist(id, before[id]);
        }
      }
      rethrow;
    } finally {
      _placing = false;
      notifyListeners();
    }
  }

  bool _enabled = false;
  bool _showLeft = true;
  bool _showRight = true;
  bool _showMiddle = true;
  bool _showScroll = true;
  bool _showDrag = true;
  double _xFraction = 1;
  double _yFraction = 0.52;
  List<String> _commands = List<String>.from(kDefaultPadCommands);
  List<Offset> _buttonPositions = List.of(defaultPadButtonPositions());

  bool get enabled => _enabled;
  bool get showLeft => _showLeft;
  bool get showRight => _showRight;
  bool get showMiddle => _showMiddle;
  bool get showScroll => _showScroll;
  bool get showDrag => _showDrag;
  double get xFraction => _xFraction;
  double get yFraction => _yFraction;
  String commandAt(int slot) => custom[slot] ?? _commands[slot];
  final _landscapePositions = <int, Offset>{};
  Offset buttonPositionAt(int slot) => _buttonPositions[slot];
  Offset? savedPosition(int slot, bool landscape) {
    if (landscape) return _landscapePositions[slot];
    if (slot >= 6) return _portrait[slot];
    final pos = _buttonPositions[slot];
    return pos == defaultPadButtonPositions()[slot] ? null : pos;
  }

  String _positionKey(int slot, bool landscape) =>
      landscape ? 'pad-landscape-position-$slot' : '$_kPadPositionPrefix$slot';

  void configureStorage({
    required String Function(String key) reader,
    required Future<void> Function(String key, String value) writer,
  }) {
    _reader = reader;
    _writer = writer;
  }

  static bool validCommand(String value) =>
      kPadCommands.contains(value) ||
      sessionActions.containsKey(value) ||
      padKeyCatalog.contains(
          value.replaceFirst(RegExp(r'^(?:(?:Ctrl|Shift|Win|Alt)\+)+'), '')) ||
      RegExp(r'^(?:(?:Ctrl|Shift|Win|Alt)\+)*F(1[3-9]|2[0-4])$')
          .hasMatch(value);
  void load() {
    _history.clear();
    String read(String key) => _reader?.call(key) ?? '';
    overlayBehavior = read('pad-overlay-behavior');
    if (!['normal', 'fade', 'avoid'].contains(overlayBehavior)) {
      overlayBehavior = 'fade';
    }
    defaultOpacity =
        (int.tryParse(read('pad-default-opacity')) ?? 100).clamp(10, 100);
    defaultMovable = read('pad-default-movable') != 'N';
    buttonSize = (int.tryParse(read('pad-button-size')) ?? defaultButtonSize)
        .clamp(minButtonSize, maxButtonSize);
    keyboardMargin = (int.tryParse(read('keyboard-margin')) ?? 12).clamp(0, 80);
    compact = read('toolbar-compact') != 'N';
    focusInput = read('focus-input') != 'N';
    final policy = read('canvas-free-pan');
    freePan = ['off', 'always'].contains(policy) ? policy : 'keyboard';
    toolbarPositions.clear();
    for (final wide in [true, false]) {
      final parts = read('toolbar-point-$wide').split(',');
      if (parts.length != 2) continue;
      final x = double.tryParse(parts.first);
      final y = double.tryParse(parts.last);
      if (x != null && y != null && x.isFinite && y.isFinite)
        toolbarPositions[wide] = Offset(x.clamp(0, 1), y.clamp(0, 1));
    }
    locked = read('pad-locked') != 'N';
    align = read('pad-align') != 'N';
    final mode = read('pad-keyboard');
    keyboardMode = ['panel', 'ime'].contains(mode) ? mode : 'both';
    custom.clear();
    _portrait.clear();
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
    final saved = decode('pad-custom');
    if (saved is Map) {
      for (final entry in saved.entries) {
        final id = int.tryParse(entry.key.toString());
        if (id != null &&
            id >= 6 &&
            entry.value is String &&
            validCommand(entry.value)) custom[id] = entry.value;
      }
    }
    final savedKeys = decode('pad-keys');
    if (savedKeys is List)
      keys = savedKeys.whereType<String>().where(validCommand).toList();
    _enabled = read(_kPadEnabled) == 'Y';
    _showLeft = read(_kPadLeft) != 'N';
    _showRight = read(_kPadRight) != 'N';
    _showMiddle = read(_kPadMiddle) != 'N';
    _showScroll = read(_kPadScroll) != 'N';
    _showDrag = read(_kPadDrag) != 'N';
    _xFraction = (double.tryParse(read(_kPadX)) ?? 1).clamp(0, 1);
    _yFraction = (double.tryParse(read(_kPadY)) ?? 0.52).clamp(0, 1);
    _commands = List<String>.from(kDefaultPadCommands);
    for (var i = 0; i < _commands.length; i++) {
      final value = read('pad-command-$i');
      if (validCommand(value)) _commands[i] = value;
    }
    _buttonPositions = List.of(defaultPadButtonPositions());
    _landscapePositions.clear();
    for (final i in slots) {
      for (final landscape in [false, true]) {
        final parts = read(_positionKey(i, landscape)).split(',');
        if (parts.length != 2) continue;
        final x = double.tryParse(parts.first);
        final y = double.tryParse(parts.last);
        if (x == null || y == null || !x.isFinite || !y.isFinite) continue;
        final pos = Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
        if (landscape) {
          _landscapePositions[i] = pos;
        } else {
          if (i >= 6) {
            _portrait[i] = pos;
          } else {
            _buttonPositions[i] = pos;
          }
        }
      }
    }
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

  Future<void> setEnabled(bool value) =>
      _apply(_kPadEnabled, value ? 'Y' : 'N', () => _enabled = value);
  Future<void> setShowLeft(bool value) =>
      _apply(_kPadLeft, value ? 'Y' : 'N', () => _showLeft = value);
  Future<void> setShowRight(bool value) =>
      _apply(_kPadRight, value ? 'Y' : 'N', () => _showRight = value);
  Future<void> setShowMiddle(bool value) =>
      _apply(_kPadMiddle, value ? 'Y' : 'N', () => _showMiddle = value);
  Future<void> setShowScroll(bool value) =>
      _apply(_kPadScroll, value ? 'Y' : 'N', () => _showScroll = value);
  Future<void> setShowDrag(bool value) =>
      _apply(_kPadDrag, value ? 'Y' : 'N', () => _showDrag = value);

  Future<void> setPosition(double xFraction, double yFraction) async {
    final x = xFraction.clamp(0.0, 1.0).toDouble();
    final y = yFraction.clamp(0.0, 1.0).toDouble();
    await _writer?.call(_kPadX, x.toStringAsFixed(4));
    await _writer?.call(_kPadY, y.toStringAsFixed(4));
    _xFraction = x;
    _yFraction = y;
    notifyListeners();
  }

  Future<void> setCommand(int slot, String command) async {
    if (slot < 0 || slot >= _commands.length || !validCommand(command)) {
      return;
    }
    await _writer?.call('pad-command-$slot', command);
    _commands[slot] = command;
    notifyListeners();
  }

  Future<void> setButtonPosition(int slot, double xFraction, double yFraction,
      {bool landscape = false}) async {
    if (slot < 0 || !slots.contains(slot)) return;
    final position = Offset(
      xFraction.clamp(0.0, 1.0).toDouble(),
      yFraction.clamp(0.0, 1.0).toDouble(),
    );
    await _place(landscape, {slot: position});
  }

  Future<void> restoreDefaults() async {
    await setDefaultOpacity(100);
    await setDefaultMovable(true);
    await _apply('pad-appearance', '{}', () => appearance = {});
    await setButtonSize(defaultButtonSize);
    await setKeyboardMargin(12);
    await setOverlayBehavior('normal');
    await setFreePan('keyboard');
    await setCompact(true);
    await setEnabled(false);
    for (final id in custom.keys.toList()) {
      await editButton(id, null);
    }
    await setLocked(true);
    await setAlign(true);
    await setShowLeft(true);
    await setShowRight(true);
    await setShowMiddle(true);
    await setShowScroll(true);
    await setShowDrag(true);
    await setPosition(1, 0.52);
    for (var i = 0; i < _commands.length; i++) {
      await setCommand(i, kDefaultPadCommands[i]);
      await setButtonPosition(i, defaultPadButtonPositions()[i].dx,
          defaultPadButtonPositions()[i].dy);
      await _writer?.call(_positionKey(i, true), '');
      _landscapePositions.remove(i);
    }
  }
}

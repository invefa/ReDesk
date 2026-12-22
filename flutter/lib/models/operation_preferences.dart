import 'dart:convert';
import 'control_pad_settings.dart';
import 'gesture_model.dart';
import 'pointer_follow_settings.dart';

class OperationPreferences {
  static final instance = OperationPreferences();
  late String Function(String) _read;
  late Future<void> Function(String, String) _write;
  String? _peer;
  Map<String, String> _values = {};
  bool get independent => _peer != null && _read(_peer!) != '';
  void configure(String Function(String) read,
      Future<void> Function(String, String) write) {
    _read = read;
    _write = write;
    ControlPadSettings.instance.configureStorage(reader: value, writer: save);
    TouchGestureSettings.instance.configureStorage(reader: value, writer: save);
    PointerFollowSettings.instance
        .configureStorage(reader: value, writer: save);
    reload();
  }

  int revision = 0;
  void reload() {
    revision++;
    ControlPadSettings.instance.reloadPreferences();
    TouchGestureSettings.instance.load();
    PointerFollowSettings.instance.load();
  }

  static const libraries = {'control-components', 'control-presets'};
  String value(String key) {
    if (!libraries.contains(key)) return _values[key] ?? _read(key);
    final shared = _read(key);
    final legacy = _values[key];
    if (legacy == null || legacy.isEmpty) return shared;
    final merged = ControlPadSettings.decodePresets(shared);
    for (final item in ControlPadSettings.decodePresets(legacy).entries) {
      var name = item.key;
      var suffix = 1;
      while (merged.containsKey(name) && merged[name] != item.value) {
        name = '${item.key} (设备 ${suffix++})';
      }
      merged[name] = item.value;
    }
    return jsonEncode(merged);
  }

  Future<void> save(String key, String text) async {
    final peer = _peer;
    if (libraries.contains(key)) {
      await _write(key, text);
      if (peer == null || peer != _peer || !_values.containsKey(key)) return;
      final cleaned = Map.of(_values)..remove(key);
      await _write(peer, jsonEncode(cleaned));
      if (_peer == peer) _values = cleaned;
      return;
    }
    if (peer == null || !independent) {
      await _write(key, text);
      return;
    }
    final previous = _values;
    final updated = {...previous, key: text};
    if (text == _read(key)) updated.remove(key);
    _values = updated;
    try {
      await _write(peer, jsonEncode(updated));
    } catch (_) {
      if (identical(updated, _values)) _values = previous;
      rethrow;
    }
  }

  void enter(String id) {
    _peer = 'rd-device-' + base64Url.encode(utf8.encode(id));
    try {
      _values = Map<String, String>.from(jsonDecode(_read(_peer!)));
    } catch (_) {
      _values = {};
    }
    reload();
  }

  void leave() {
    _peer = null;
    _values = {};
    reload();
  }

  Future<void> toggle(bool on) async {
    final peer = _peer;
    if (peer == null) return;
    for (final key in libraries) {
      if (_values.containsKey(key)) await save(key, value(key));
    }
    await _write(peer, on ? '{}' : '');
    if (peer == _peer) {
      _values = {};
      reload();
    }
  }

  Map<String, String> snapshot() {
    final result = <String, String>{};
    String capture(String key) {
      return result[key] = value(key);
    }

    Future<void> ignore(String key, String value) async {}
    ControlPadSettings()
      ..configureStorage(reader: capture, writer: ignore)
      ..load();
    TouchGestureSettings()
      ..configureStorage(reader: capture, writer: ignore)
      ..load();
    PointerFollowSettings()
      ..configureStorage(reader: capture, writer: ignore)
      ..load();
    return result;
  }

  static const _backupKey = 'redesk-previous-preferences';
  static const maxCharacters = 524288;
  String get backup => _read(_backupKey);
  String export() => _encode(snapshot());

  String _encode(Map<String, String> values) {
    final text = jsonEncode({'redesk': 1, 'options': values});
    if (text.length > maxCharacters) throw const FormatException();
    return text;
  }

  Map<String, String> changes(String text) {
    final old = snapshot();
    final next = _validate(text, old);
    return {
      for (final e in next.entries)
        if (old[e.key] != e.value) e.key: e.value
    };
  }

  bool _restoring = false;
  Future<void> restore(String text) async {
    if (_restoring) throw StateError('配置正在导入');
    _restoring = true;
    try {
      await _restore(text);
    } finally {
      _restoring = false;
    }
  }

  Map<String, String> _validate(String text, Map<String, String> old) {
    if (text.length > maxCharacters || _peer != null)
      throw const FormatException();
    final data = jsonDecode(text);
    if (data is! Map || data['redesk'] != 1 || data['options'] is! Map)
      throw const FormatException();
    final next = Map<String, String>.from(data['options']);
    if (next.isEmpty) throw const FormatException();
    for (final e in next.entries) {
      if (!old.containsKey(e.key)) throw const FormatException();
      if (e.value.isEmpty) continue;
      if (e.key == 'control-presets' || e.key == 'control-components')
        ControlPadSettings.decodePresets(e.value);
      if (e.key == 'control-layout') ControlLayout.decode(e.value);
      if (e.key == 'pad-keys') {
        final keys = jsonDecode(e.value);
        if (keys is! List ||
            keys.any(
                (k) => k is! String || !ControlPadSettings.validCommand(k)))
          throw const FormatException();
      }
      if (double.tryParse(e.value)?.isFinite == false)
        throw const FormatException();
    }
    for (final key in ['pad-appearance', 'keyboard-layouts']) {
      if (next[key]?.isNotEmpty != true) continue;
      final map = jsonDecode(next[key]!) as Map;
      if (key == 'pad-appearance') {
        for (final item in map.entries) {
          final v = item.value;
          if (['border', 'fade'].contains(item.key) && v is! bool)
            throw const FormatException();
          if (item.key == 'axis' &&
              !['auto', 'vertical', 'horizontal'].contains(v))
            throw const FormatException();
          if (['order', 'recent'].contains(item.key)) {
            List<String>.from(v);
          } else if (['alpha', 'fadeRadius', 'accent'].contains(item.key) &&
              v is! int) {
            throw const FormatException();
          } else if (int.tryParse(item.key) != null &&
              (v is! Map ||
                  (v['size'] != null && v['size'] is! num) ||
                  (v['opacity'] != null && v['opacity'] is! int) ||
                  ['movable', 'border', 'fade']
                      .any((key) => v[key] != null && v[key] is! bool))) {
            throw const FormatException();
          }
        }
      } else if (map.isNotEmpty) {
        final profiles = map['profiles'] as List;
        if (map['shared'] is! bool || profiles.isEmpty || profiles.length > 100)
          throw const FormatException();
        for (final k in ['portrait', 'landscape']) {
          if (map[k] is! int || map[k] < 0 || map[k] >= profiles.length)
            throw const FormatException();
        }
        for (final p in profiles) {
          if (p['name'] is! String ||
              !['top', 'bottom', 'left', 'right', 'float']
                  .contains(p['dock']) ||
              !(p['size'] >= 28 &&
                  p['size'] <= 56 &&
                  p['gap'] >= 0 &&
                  p['gap'] <= 12 &&
                  p['opacity'] >= .3 &&
                  p['opacity'] <= 1)) throw const FormatException();
          for (final row in p['rows'] as List) {
            for (final button in row as List) {
              if (button['key'] is! String ||
                  button['label'] is! String ||
                  button['repeat'] is! bool ||
                  !(button['width'] > 0 && button['width'] <= 10))
                throw const FormatException();
            }
          }
        }
      }
    }
    return next;
  }

  Future<void> _restore(String text) async {
    final old = snapshot();
    final next = _validate(text, old);
    next.removeWhere((key, value) => old[key] == value);
    if (next.isEmpty) return;
    final previous = backup;
    final undo = _encode({for (final key in next.keys) key: old[key]!});
    await _write(_backupKey, undo);
    final written = <String>[];
    try {
      for (final e in next.entries) {
        await _write(e.key, e.value);
        written.add(e.key);
      }
      reload();
    } catch (_) {
      for (final key in written.reversed) {
        await _write(key, old[key]!);
      }
      await _write(_backupKey, previous);
      reload();
      rethrow;
    }
  }
}

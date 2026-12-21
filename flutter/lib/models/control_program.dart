import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

const controlEvents = {
  'tap': '单击',
  'double': '双击',
  'hold': '长按',
  'move': '拖动',
  'secondDrag': '长按后副指拖动',
  'release': '松开'
};

const stateActions = {'state:toggle': '切换状态 0 / 1', 'state:set': '仅更新状态'};

bool validProgram(dynamic data, bool Function(String) allowed) {
  if (data is! Map ||
      data['steps'] is! List ||
      data.keys.any((key) => !const {
            'lua',
            'steps',
            'events',
            'variable',
            'indicator'
          }.contains(key))) return false;
  final variable = data['variable'];
  if (variable != null &&
      (variable is! String ||
          variable.trim().isEmpty ||
          variable.trim() != variable ||
          variable.length > 32)) return false;
  final indicator = data['indicator'];
  if (indicator != null) {
    if (indicator is! Map ||
        indicator.keys.any(
            (key) => !const {'value', 'icon', 'color', 'hide'}.contains(key)) ||
        indicator['value'] is! int ||
        indicator['value'] < 0 ||
        indicator['value'] > 9 ||
        (indicator['icon'] != null &&
            (indicator['icon'] is! String || indicator['icon'].length > 32)) ||
        (indicator['color'] != null &&
            (indicator['color'] is! int ||
                indicator['color'] < 0 ||
                indicator['color'] > 0xffffffff)) ||
        (indicator['hide'] != null && indicator['hide'] is! bool)) return false;
  }
  final events = data['events'];
  if (events != null &&
      (events is! List ||
          events.isEmpty ||
          events.length > controlEvents.length ||
          !events.every(controlEvents.containsKey))) return false;
  final code = data['lua'];
  if (data.containsKey('lua') &&
      (code is! String || code.contains('\x00') || code.length > 8192))
    return false;
  final steps = data['steps'] as List;
  if (steps.length > 16 || (steps.isEmpty && code == null)) return false;
  for (final step in steps) {
    if (step is! Map ||
        step.keys.any((key) => !const {
              'command',
              'event',
              'delay',
              'when',
              'set'
            }.contains(key)) ||
        step['command'] is! String ||
        (!stateActions.containsKey(step['command']) &&
            !allowed(step['command'])) ||
        !controlEvents.containsKey(step['event'])) return false;
    final delay = step['delay'];
    if (delay is! int || delay < 0 || delay > 5000) return false;
    if (stateActions.containsKey(step['command']) && delay != 0) return false;
    if (step['command'] == 'state:set' && step['set'] == null) return false;
    for (final field in ['when', 'set']) {
      final value = step[field];
      if (value != null && (value is! int || value < 0 || value > 9))
        return false;
    }
  }
  return true;
}

typedef _Run = Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Double, Double,
    Double, Pointer<Double>, Pointer<Uint8>);
typedef _Invoke = int Function(Pointer<Utf8>, Pointer<Utf8>, double, double,
    double, Pointer<Double>, Pointer<Uint8>);
final _library = DynamicLibrary.open(
    Platform.environment['REDESK_CONTROL_LIB'] ?? 'libredesk_control.so');
final _invoke = _library.lookupFunction<_Run, _Invoke>('control_run');
final _preview = _library.lookupFunction<
    Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Double, Double, Double,
        Pointer<Double>, Pointer<Uint8>, Pointer<Uint8>),
    int Function(Pointer<Utf8>, Pointer<Utf8>, double, double, double,
        Pointer<Double>, Pointer<Uint8>, Pointer<Uint8>)>('control_preview');

class ControlFrame {
  ControlFrame(this.state);
  double state;
  final actions = <int>[];
  final shapes = <List<double>>[];
  double dx = 0, dy = 0, scale = 1, rotation = 0;
  int duration = 0, curve = 0;

  static ControlFrame evaluate(Map program, String event, double state,
      {double x = 0.5, double y = 0.5, void Function(String)? log}) {
    final result = ControlFrame(state);
    final steps = program['steps'] as List;
    final String? code = program['lua'];
    if (code == null) {
      for (int i = 0; i < steps.length; i++) {
        final step = steps[i];
        if (step['event'] != event ||
            (step['when'] != null && step['when'] != result.state)) continue;
        if (step['command'] == 'state:toggle') {
          result.state = result.state == 0 ? 1 : 0;
          continue;
        }
        if (step['command'] != 'state:set') result.actions.add(i);
        if (step['set'] != null) result.state = (step['set'] as int).toDouble();
      }
      return result;
    }
    if (code.length > 8192 ||
        code.contains('\x00') ||
        !x.isFinite ||
        !y.isFinite ||
        !state.isFinite) throw const FormatException('无效的脚本输入');
    return using((arena) {
      final buffer = arena<Double>(64 * 7);
      final error = arena<Uint8>(512);
      final script = code.toNativeUtf8(allocator: arena);
      final name = event.toNativeUtf8(allocator: arena);
      final int count;
      if (log == null) {
        count = _invoke(script, name, x, y, state, buffer, error);
      } else {
        final output = arena<Uint8>(2048);
        count = _preview(script, name, x, y, state, buffer, error, output);
        final text = utf8.decode(
            output.asTypedList(2048).takeWhile((b) => b != 0).toList(),
            allowMalformed: true);
        if (text.isNotEmpty) log(text.trimRight());
      }
      if (count < 0) {
        final message = utf8.decode(
            error.asTypedList(512).takeWhile((b) => b != 0).toList(),
            allowMalformed: true);
        throw FormatException(message);
      }
      for (int i = 0; i < count; i++) {
        final values = List.generate(7, (j) => buffer[i * 7 + j]);
        switch (values.first.toInt()) {
          case 0:
            final slot = values[1];
            if (slot < 1 || slot > steps.length || slot != slot.truncate())
              throw const FormatException('动作编号未绑定');
            final index = slot.toInt() - 1;
            final step = steps[index];
            if (step['command'] == 'state:toggle') {
              result.state = result.state == 0 ? 1 : 0;
            } else if (step['command'] == 'state:set') {
              result.state = (step['set'] as int? ?? 0).toDouble();
            } else {
              result.actions.add(index);
            }
          case 1:
            result.state = values[1];
          case 2:
          case 3:
            result.shapes.add(values);
          case 4:
            result.dx = values[1].clamp(-1.0, 1.0);
            result.dy = values[2].clamp(-1.0, 1.0);
            result.scale = values[3].clamp(0.1, 3.0);
            result.rotation = values[4].clamp(-6.29, 6.29);
          case 5:
            result.duration = values[1].clamp(0, 2000).toInt();
            result.curve = values[2].clamp(0, 2).toInt();
        }
      }
      return result;
    });
  }
}

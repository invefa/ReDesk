import 'dart:convert';
import 'control_pad_settings.dart';

class ControlShare {
  const ControlShare(this.name, this.layout, {required this.component});
  final String name;
  final ControlLayout layout;
  final bool component;
  String encode() => const JsonEncoder.withIndent('  ').convert({
        'format': 'ReDesk/1',
        'name': name,
        'type': component ? 'component' : 'layout',
        'layout': layout,
      });
  static ControlShare decode(String text) {
    if (text.length > 512 * 1024) throw const FormatException();
    final data = jsonDecode(text);
    if (data is! Map ||
        data['format'] != 'ReDesk/1' ||
        !['component', 'layout'].contains(data['type']))
      throw const FormatException();
    final name = data['name'];
    if (name is! String || name.trim().isEmpty || name.length > 48)
      throw const FormatException();
    final layout = ControlLayout.decode(jsonEncode(data['layout']));
    final component = data['type'] == 'component';
    if (layout.panels.length > 64 ||
        layout.allKeys.length > 256 ||
        (component && layout.keys.isEmpty && layout.panels.isEmpty))
      throw const FormatException();
    return ControlShare(name.trim(), layout, component: component);
  }
}

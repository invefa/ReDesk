import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';

/// Only framework types and source locations are retained. Exception messages
/// and widget descriptions can contain peer names, text input or script data.
class UiFailures {
  static final records = ValueNotifier<List<String>>([]);
  static Future<void> Function(String)? _write;
  static Future<void> _pending = Future.value();
  static bool _installed = false;
  static void install(String raw, Future<void> Function(String) write) {
    if (_installed) return;
    _installed = true;
    _write = write;
    try {
      if (raw.isNotEmpty) {
        final data = jsonDecode(raw);
        if (data is List)
          records.value = data.whereType<String>().take(20).toList();
      }
    } on FormatException {
      records.value = [];
    }
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      original?.call(details);
      if (!details.silent) capture(details);
    };
    ErrorWidget.builder = (details) => const _FailedRegion();
  }

  static void capture(FlutterErrorDetails details) {
    final type = details.exception.runtimeType.toString();
    final stack = details.stack?.toString() ?? '';
    final frames = RegExp(
            r'#\d+\s+([\w.<>]+).*?\(package:(?:flutter_hbb|flutter)/([\w/]+\.dart:\d+(?::\d+)?)\)')
        .allMatches(stack);
    final lines = frames.map((m) => m[1]! + ' · ' + m[2]!).toList();
    final origin = lines
        .where((s) => s.contains('mobile/') || s.contains('common/'))
        .firstOrNull;
    final title = origin ?? lines.firstOrNull ?? 'Flutter';
    final entry = [
      DateTime.now().toLocal().toString().substring(0, 19) + '  ' + type,
      title,
      ...lines.where((s) => s != title).take(9)
    ].join('\n');
    scheduleMicrotask(() {
      if (records.value.firstOrNull == entry) return;
      _save([entry, ...records.value.take(19)]);
    });
  }

  static void clear() => _save([]);
  static void _save(List<String> data) {
    records.value = data;
    final encoded = jsonEncode(data);
    _pending = _pending.then((_) async {
      await _write?.call(encoded);
    }).catchError((Object error) {
      debugPrint('UI diagnostics unavailable: ' + error.runtimeType.toString());
    });
  }
}

class _FailedRegion extends StatelessWidget {
  const _FailedRegion();
  @override
  Widget build(BuildContext context) {
    Element? owner;
    context.visitAncestorElements((element) {
      owner = element;
      return false;
    });
    if (owner is! ComponentElement || Directionality.maybeOf(context) == null)
      return ErrorWidget('');
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (owner?.mounted == true) owner!.markNeedsBuild();
        },
        child: ColoredBox(
            color: Color(0xff34383e),
            child: LimitedBox(
                maxWidth: 280,
                maxHeight: 56,
                child: Center(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(rdText('显示异常 · 点击重试'),
                                style: TextStyle(
                                    color: Color(0xffd4d8df),
                                    fontSize: 13,
                                    decoration: TextDecoration.none))))))));
  }
}

class UiFailurePage extends StatelessWidget {
  const UiFailurePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(rdText('界面异常记录')), actions: [
        TextButton(onPressed: UiFailures.clear, child: Text(rdText('清空')))
      ]),
      body: ValueListenableBuilder<List<String>>(
          valueListenable: UiFailures.records,
          builder: (_, items, __) => items.isEmpty
              ? Center(child: Text(rdText('暂无记录')))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 28),
                  itemBuilder: (_, i) => SelectableText(items[i],
                      style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.6)))));
}

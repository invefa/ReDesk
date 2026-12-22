import 'strings.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/control_pad_settings.dart';
import '../../models/operation_preferences.dart';
import 'effects.dart';
import 'menu.dart';

class RdSettingValue {
  RdSettingValue(this.read, this.write, {this.initial, this.hasDefault = true});
  final Object? Function() read;
  final Future<void> Function(dynamic) write;
  final Object? initial;
  final bool hasDefault;
  factory RdSettingValue.effect(String id) => RdSettingValue(
      () => rdEffects.option(id), (v) async => rdEffects.set(id, v));
  factory RdSettingValue.style(ControlPadSettings pad, String key) =>
      RdSettingValue(() => jsonEncode(pad.appearance[key]),
          (v) => pad.updateStyle(key, jsonDecode(v)),
          initial: 'null');
}

typedef _Values = Map<String, Object?>;

class _Change {
  _Change(this.page, this.before, this.after, this.drag);
  final String page;
  final _Values before, after;
  final Object? drag;
  final time = DateTime.now();
}

// Keep values only. A history entry must never retain a dismissed editor.
class RdRecovery extends StatefulWidget {
  const RdRecovery(this.page, this.fields,
      {super.key, required this.sources, this.onRestored, this.draft = false});
  final bool draft;
  final String page;
  final Map<String, RdSettingValue> fields;
  final List<Listenable> sources;
  final VoidCallback? onRestored;
  static final _changes = <_Change>[];
  static final _dragKey = Object();
  static Object? get currentDrag => Zone.current[_dragKey];
  static void duringDrag(Object? drag, VoidCallback change) {
    runZoned(change, zoneValues: {_dragKey: drag});
  }

  @override
  State<RdRecovery> createState() => _RdRecoveryState();
}

class _RdRecoveryState extends State<RdRecovery> {
  late _Values opened, last;
  final past = <_Change>[], future = <_Change>[], draftChanges = <_Change>[];
  bool busy = false;
  late int scope;
  String get page => '$scope:${widget.page}';
  _Values read() =>
      {for (final item in widget.fields.entries) item.key: item.value.read()};
  void reset() {
    scope = OperationPreferences.instance.revision;
    past.clear();
    future.clear();
    opened = last = read();
  }

  @override
  void initState() {
    super.initState();
    reset();
    for (final source in widget.sources) {
      source.addListener(record);
    }
  }

  @override
  void didUpdateWidget(RdRecovery old) {
    super.didUpdateWidget(old);
    for (final source in old.sources) {
      source.removeListener(record);
    }
    for (final source in widget.sources) {
      source.addListener(record);
    }
    if (old.page != widget.page ||
        scope != OperationPreferences.instance.revision) reset();
  }

  @override
  void dispose() {
    for (final source in widget.sources) {
      source.removeListener(record);
    }
    super.dispose();
  }

  void record() {
    if (scope != OperationPreferences.instance.revision) {
      reset();
      return;
    }
    if (busy) return;
    final now = read();
    final keys = now.keys.where((key) => now[key] != last[key]).toList();
    if (keys.isEmpty) return;
    final drag = RdRecovery.currentDrag;
    final changes = widget.draft ? draftChanges : RdRecovery._changes;
    final previous = past.lastOrNull;
    final before = {for (final key in keys) key: last[key]};
    final after = {for (final key in keys) key: now[key]};
    if (drag != null &&
        previous?.drag == drag &&
        changes.lastOrNull == previous) {
      past.removeLast();
      changes.removeLast();
      before.addAll(previous!.before);
      for (final item in previous.after.entries) {
        after.putIfAbsent(item.key, () => item.value);
      }
    }
    last = now;
    future.clear();
    if (before.keys.every((key) => before[key] == after[key])) return;
    final change = _Change(page, before, after, drag);
    past.add(change);
    changes.add(change);
    if (past.length > 30) past.removeAt(0);
    if (changes.length > 30) changes.removeAt(0);
  }

  bool matches(_Values expected) => expected.entries.every((e) =>
      widget.fields.containsKey(e.key) &&
      widget.fields[e.key]!.read() == e.value);
  Future<void> apply(_Values target,
      {_Change? change, bool redo = false}) async {
    if (busy || scope != OperationPreferences.instance.revision) return;
    if (change != null && !matches(redo ? change.before : change.after)) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(rdText('相关设置已有新修改，请先撤销后续操作'))));
      return;
    }
    final previous = read();
    final revision = scope;
    setState(() => busy = true);
    try {
      for (final entry in target.entries) {
        if (!mounted || revision != OperationPreferences.instance.revision)
          return;
        if (previous[entry.key] != entry.value)
          await widget.fields[entry.key]!.write(entry.value);
      }
      if (!mounted || revision != OperationPreferences.instance.revision)
        return;
      if (change != null && matches(target)) {
        (redo ? future : past).remove(change);
        (redo ? past : future).add(change);
        last = read();
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(rdText('部分设置未能恢复，请重试'))));
    } finally {
      if (mounted) {
        setState(() => busy = false);
        record();
        widget.onRestored?.call();
      }
    }
  }

  String description(_Change item, BuildContext context) {
    final time = TimeOfDay.fromDateTime(item.time).format(context);
    if (item.before.length != 1) return time;
    final key = item.before.keys.single;
    final old = item.before[key], next = item.after[key];
    if (old is bool && next is bool)
      return time +
          (rdEnglish
              ? (old ? '  On to off' : '  Off to on')
              : old
                  ? '  开启 → 关闭'
                  : '  关闭 → 开启');
    if (old is num && next is num && key != '主题色') return '$time  $old → $next';
    return time;
  }

  Future<void> select(String action) async {
    if (action == 'undo' && past.isNotEmpty)
      return apply(past.last.before, change: past.last);
    if (action == 'redo' && future.isNotEmpty)
      return apply(future.last.after, change: future.last, redo: true);
    if (action == 'history') {
      final entries =
          RdRecovery._changes.reversed.where((e) => e.page == page).toList();
      final chosen = await showDialog<_Change>(
          context: context,
          builder: (ctx) =>
              SimpleDialog(title: Text(rdText('本页设置历史')), children: [
                for (final item in entries)
                  ListTile(
                      title: Text(item.before.keys
                          .map(rdText)
                          .join(rdEnglish ? ', ' : '、')),
                      subtitle: Text(description(item, ctx)),
                      trailing: const Icon(Icons.undo, size: 18),
                      enabled: matches(item.after),
                      onTap: () => Navigator.pop(ctx, item)),
                TextButton(
                    onPressed: () {
                      RdRecovery._changes.removeWhere((e) => e.page == page);
                      past.clear();
                      future.clear();
                      Navigator.pop(ctx);
                    },
                    child: Text(rdText('清空本页历史')))
              ]));
      if (mounted && chosen != null) await apply(chosen.before, change: chosen);
      return;
    }
    final defaults = action == 'defaults';
    final target = defaults
        ? {
            for (final item in widget.fields.entries)
              if (item.value.hasDefault) item.key: item.value.initial
          }
        : opened;
    final keys = target.keys
        .where((k) => widget.fields[k]!.read() != target[k])
        .toList();
    if (keys.isEmpty) return;
    final ok = await rdConfirm(context, defaults ? '恢复本页默认设置？' : '恢复到打开时？',
        keys.map(rdText).join(rdEnglish ? ', ' : '、'),
        confirm: '恢复');
    if (ok && mounted) await apply(target);
  }

  @override
  Widget build(BuildContext context) => busy
      ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator())
      : RdMenu.button(context,
          tooltip: rdText('撤销与恢复'),
          icon: const Icon(Icons.history, size: 21),
          onSelected: select,
          itemBuilder: (ctx) => [
                RdMenu.option(ctx, 'undo', '撤销上次修改',
                    icon: Icons.undo, enabled: past.isNotEmpty),
                RdMenu.option(ctx, 'redo', '重做',
                    icon: Icons.redo, enabled: future.isNotEmpty),
                RdMenu.option(ctx, 'opened', '恢复到打开时',
                    enabled: !matches(opened)),
                if (widget.fields.values.any((v) => v.hasDefault))
                  RdMenu.option(ctx, 'defaults', '恢复本页默认设置',
                      enabled: widget.fields.values
                          .any((v) => v.hasDefault && v.read() != v.initial)),
                if (!widget.draft)
                  RdMenu.option(ctx, 'history', '本页设置历史',
                      enabled: RdRecovery._changes.any((e) => e.page == page))
              ]);
}

Future<bool> rdConfirm(BuildContext context, String title, String message,
        {String confirm = '确认', bool danger = false}) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(rdText(title)),
                content: Text(rdText(message)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(rdText('取消'))),
                  FilledButton(
                      style: danger
                          ? FilledButton.styleFrom(
                              backgroundColor: Theme.of(ctx).colorScheme.error,
                              foregroundColor:
                                  Theme.of(ctx).colorScheme.onError)
                          : null,
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(rdText(confirm)))
                ])) ??
    false;

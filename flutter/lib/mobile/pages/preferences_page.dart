import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../common.dart' show gFFI, showToast;
import '../../consts.dart' show AndroidChannel;
import '../../models/control_pad_settings.dart';
import '../../models/operation_preferences.dart';
import '../ui/strings.dart';
import '../widgets/rd_ui.dart';
import '../widgets/session_controls.dart' show previewLayoutPreset;

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});
  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  final prefs = OperationPreferences.instance;
  bool busy = false;

  Future<void> run(Future<void> Function() action,
      {bool exporting = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showToast(rdText(exporting ? '无法导出配置' : '导入失败，请检查配置内容'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> file({required bool export}) async {
    final root = await getApplicationSupportDirectory();
    final folder = await root.createTemp('preferences-');
    final staging = File('${folder.path}/ReDesk.redesk');
    String? source;
    gFFI.ffiModel.beginAndroidDocumentPicker();
    try {
      if (export) {
        await staging.writeAsString(prefs.export(), flush: true);
        final saved = await gFFI.invokeMethodWithResult<bool>(
            AndroidChannel.kExportFile, {'path': staging.path});
        if (saved == true && mounted) showToast(rdText('配置已导出'));
      } else {
        final items = await gFFI.invokeMethodWithResult<List<dynamic>>(
            AndroidChannel.kPickImportFiles);
        if (items == null || items.isEmpty) return;
        if (items.length != 1) {
          showToast(rdText('请选择一个配置文件'));
          return;
        }
        final copied = await gFFI
            .invokeMethodWithResult<bool>(AndroidChannel.kImportFile, {
          'path': staging.path,
          'uri': items.single['uri'],
          'maxBytes': OperationPreferences.maxCharacters * 4,
        });
        if (copied != true) throw const FormatException();
        source = await staging.readAsString();
      }
    } finally {
      gFFI.ffiModel.endAndroidDocumentPicker();
      if (await staging.exists()) await staging.delete();
      await folder.delete();
    }
    if (source != null && mounted) await review(source);
  }

  Future<void> review(String text, {bool undo = false}) async {
    final changes = prefs.changes(text);
    if (changes.isEmpty) {
      showToast(rdText('没有需要更改的设置'));
      return;
    }
    final counts = <String, int>{};
    for (final key in changes.keys) {
      final group = OperationPreferences.libraries.contains(key)
          ? '预设库'
          : key.startsWith('keyboard') ||
                  key == 'focus-input' ||
                  key == 'pad-keyboard'
              ? '键盘与输入'
              : key.startsWith('pad-') || key == 'control-layout'
                  ? '控制布局'
                  : '画面与手势';
      counts[group] = (counts[group] ?? 0) + 1;
    }
    final raw = changes['control-layout'];
    final layout = raw == null
        ? null
        : raw.isEmpty
            ? ControlLayout.standard()
            : ControlLayout.decode(raw);
    final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              scrollable: true,
              title: Text(rdText(undo ? '恢复备份' : '导入预览')),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final entry in counts.entries)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            Expanded(child: Text(rdText(entry.key))),
                            Text(
                                rdEnglish
                                    ? '${entry.value} changed'
                                    : '${entry.value} 项变更',
                                style: RdStyle.hint(ctx))
                          ])),
                    if (layout != null)
                      TextButton.icon(
                          icon: const Icon(Icons.preview_outlined),
                          label: Text(rdText('查看布局')),
                          onPressed: () => previewLayoutPreset(
                              ctx,
                              ControlPadSettings.instance,
                              rdText('导入预览'),
                              layout,
                              readOnly: true)),
                    if (changes.values.any(
                        (v) => v.contains('"lua"') || v.contains(r'\"lua\"')))
                      Text(rdText('配置中包含 Lua 脚本')),
                    const SizedBox(height: 8),
                    Text(rdText('导入前会自动备份将被替换的设置。'), style: RdStyle.hint(ctx)),
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(rdText('取消'))),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(rdText(undo ? '恢复备份' : '导入')))
              ],
            ));
    if (!mounted || accepted != true) return;
    await prefs.restore(text);
    if (mounted) showToast(rdText(undo ? '已恢复备份' : '已导入操作配置'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(rdText('配置与备份'))),
      body: AbsorbPointer(
          absorbing: busy,
          child: ListView(children: [
            RdSection('文件', [
              RdTile(Icons.file_upload_outlined, '导出为文件',
                  () => run(() => file(export: true), exporting: true)),
              RdTile(Icons.file_download_outlined, '从文件导入',
                  () => run(() => file(export: false))),
            ]),
            Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: RdStyle.pageInset + RdStyle.contentInset),
                child: Text(rdText('导出内容包括控制布局、预设、键盘和手势设置。'),
                    style: RdStyle.hint(context))),
            RdSection('剪贴板', [
              RdTile(
                  Icons.content_copy_outlined,
                  '复制操作配置',
                  () => run(() async {
                        await Clipboard.setData(
                            ClipboardData(text: prefs.export()));
                        if (mounted) showToast(rdText('已复制控制布局、键盘和手势配置'));
                      }, exporting: true)),
              RdTile(
                  Icons.content_paste_outlined,
                  '从剪贴板导入',
                  () => run(() async {
                        final text =
                            (await Clipboard.getData(Clipboard.kTextPlain))
                                ?.text;
                        if (!mounted) return;
                        if (text == null || text.isEmpty) {
                          showToast(rdText('剪贴板中没有配置'));
                          return;
                        }
                        await review(text);
                      }))
            ]),
            if (prefs.backup.isNotEmpty)
              RdSection('本地备份', [
                RdTile(Icons.history, '恢复备份',
                    () => run(() => review(prefs.backup, undo: true)))
              ])
          ])));
}

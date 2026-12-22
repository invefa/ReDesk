import 'package:flutter_hbb/mobile/ui/strings.dart';
import 'dart:async';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/rendering.dart' show RenderEditable;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flex_color_picker/flex_color_picker.dart'
    show showColorPickerDialog, ColorPickerType;
import '../../models/control_program.dart';
import 'effects.dart';
import 'lua_language.dart';
import 'menu.dart';
import '../widgets/rd_ui.dart';
import '../widgets/control_surface.dart';
part 'code_tools.dart';
part 'code_completion.dart';
part 'code_lab.dart';
part 'code_parameters.dart';

class RdCodeEditor extends StatefulWidget {
  const RdCodeEditor(
      {super.key,
      required this.document,
      required this.events,
      required this.actions,
      required this.check,
      required this.preview,
      this.steps,
      this.feedback,
      this.recording,
      this.full = false});
  final List? steps;
  final ControlRecording? recording;
  final ValueNotifier<List<String>>? feedback;
  final LuaDocument document;
  final List<String> actions;
  final Set<String> events;
  final String? Function() check;
  final WidgetBuilder preview;
  final bool full;
  @override
  State<RdCodeEditor> createState() => _CodeState();
}

class _CodeState extends State<RdCodeEditor> {
  final scroll = ScrollController();
  final horizontal = ScrollController();
  final focus = FocusNode();
  LuaDocument get doc => widget.document;
  bool collapsed = false, showPreview = false;
  double previewWidth = 220;
  double previewHeight = 238;
  final labKey = GlobalKey<_CodeLabState>();
  final simulations = <String>[];
  double? dragging;
  String? error;
  Timer? debounce;
  late String source;
  bool get wrap => rdEffects.enabled('codeWrap');
  double get font => (rdEffects.option('codeFont') as num? ?? 13).toDouble();
  @override
  void initState() {
    super.initState();
    final tab = rdEffects.option('codeTab');
    doc.indent = tab == 'tab'
        ? '\t'
        : tab == '4'
            ? '    '
            : '  ';
    source = doc.text;
    doc.addListener(changed);
    focus.addListener(refresh);
    focus.onKeyEvent = handleHintKey;
    scroll.addListener(queueHints);
    horizontal.addListener(queueHints);
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void changed() {
    if (source != doc.text) {
      source = doc.text;
      error = null;
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 350), () {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) validate();
      });
    }
    refresh();
  }

  void validate({bool report = false}) {
    final result = widget.check();
    final line = int.tryParse(
        RegExp(r'component:(\d+)').firstMatch(result ?? '')?[1] ?? '');
    setState(() {
      error = result;
      doc.errorLine = line;
    });
    doc.refreshHighlight();
    if (report) {
      if (line != null) {
        doc.jump(line);
        _revealCaret();
        focus.requestFocus();
      }
      if (result == null) {
        final issues =
            luaIssues(doc.text, widget.actions.length, widget.events);
        if (issues.isEmpty) {
          message('已通过当前触发手势检查');
        } else {
          doc.jump(issues.first.$1);
          _revealCaret();
          message(issues.first.$2);
        }
      } else if (line == null) {
        message(result);
      }
    }
  }

  void _revealCaret() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients || _lineOffsets.isEmpty) return;
      final y = _lineOffsets[(doc.line - 1).clamp(0, _lineOffsets.length - 1)];
      scroll.jumpTo((y - 12).clamp(0.0, scroll.position.maxScrollExtent));
    });
  }

  List<double> _lineOffsets = const [];
  final Map<String, Size> _measurements = {};
  (double, double, TextScaler)? _metrics;
  double _contentWidth = 0;
  String? _measuredSource;
  final _offers = <String, VoidCallback>{};
  final fieldKey = GlobalKey();
  final hintScroll = ScrollController();
  OverlayEntry? hintEntry;
  TextEditingValue? _suggestedValue, dismissed;
  _Signature? _signature;
  Color? _swatch;
  int activeHint = 0;
  bool hintQueued = false;
  ScrollPosition? parentScroll;
  bool touching = false;
  Rect hintAnchor = Rect.zero;
  double fieldBottom = 0;
  void queueHints() {
    if (hintQueued) return;
    hintQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      hintQueued = false;
      if (mounted) updateHints();
    });
  }

  @override
  void didUpdateWidget(RdCodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _suggestedValue = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != parentScroll) {
      parentScroll?.removeListener(queueHints);
      parentScroll = position;
      parentScroll?.addListener(queueHints);
    }
    _suggestedValue = null;
  }

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    debounce?.cancel();
    hideHints();
    parentScroll?.removeListener(queueHints);
    hintScroll.dispose();
    doc.removeListener(changed);
    scroll.dispose();
    horizontal.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> expand() async {
    focus.unfocus();
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => RdCodeEditor(
            document: doc,
            events: widget.events,
            actions: widget.actions,
            check: widget.check,
            preview: widget.preview,
            steps: widget.steps,
            feedback: widget.feedback,
            recording: widget.recording,
            full: true)));
    if (mounted) validate();
  }

  Widget button(String text, IconData icon, VoidCallback? onTap) => IconButton(
      tooltip: rdText(text),
      icon: Icon(icon, size: 19),
      onPressed: onTap,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 38, minHeight: 38));
  @override
  Widget build(BuildContext context) {
    queueHints();
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final key = wide ? 'codeHeightWide' : 'codeHeightTall';
    final saved = rdEffects.option(key) as num?;
    final height = (dragging ?? saved?.toDouble() ?? 184)
        .clamp(96.0, math.max(150.0, MediaQuery.sizeOf(context).height * .68));
    if (widget.full)
      return Scaffold(
          resizeToAvoidBottomInset: true,
          body: SafeArea(child: LayoutBuilder(builder: (ctx, box) {
            final split = box.maxWidth >= 570 && showPreview;
            final w = previewWidth.clamp(
                150.0, math.max(150.0, box.maxWidth - 340.0));
            final editor = Column(children: [
              if (box.maxHeight >= 200)
                Row(children: [
                  button('返回', Icons.arrow_back, () => Navigator.pop(ctx)),
                  Expanded(child: Text(rdText('Lua 脚本'))),
                  button('脚本接口', Icons.menu_book_outlined, () => reference()),
                  button(
                      '试用',
                      showPreview
                          ? Icons.visibility_off_outlined
                          : Icons.play_arrow_rounded, () {
                    if (!showPreview) validate();
                    setState(() => showPreview = !showPreview);
                  }),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(rdText('完成')))
                ]),
              Expanded(child: body()),
            ]);
            if (!showPreview || box.maxHeight < 145) return editor;
            final lab = _CodeLab(this, key: labKey);
            if (split)
              return Row(children: [
                Expanded(child: editor),
                GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (d) => setState(() => previewWidth =
                        (w - d.delta.dx).clamp(150.0, box.maxWidth - 340.0)),
                    child: const SizedBox(
                        width: 24,
                        height: double.infinity,
                        child: Center(
                            child: Icon(Icons.drag_indicator, size: 16)))),
                SizedBox(width: w.toDouble(), child: lab)
              ]);
            if (box.maxHeight < 310) return editor;
            final maxHeight = box.maxHeight - 190;
            final h = previewHeight.clamp(116.0, maxHeight);
            return Column(children: [
              Expanded(child: editor),
              GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (d) => setState(() =>
                      previewHeight = (h - d.delta.dy).clamp(116.0, maxHeight)),
                  child: const SizedBox(
                      height: 22,
                      width: double.infinity,
                      child: Icon(Icons.drag_handle, size: 18))),
              SizedBox(height: h, child: lab)
            ]);
          })));
    return Column(children: [
      Row(children: [
        Expanded(
            child: InkWell(
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                onTap: () => setState(() => collapsed = !collapsed),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(rdText('脚本'))))),
        button('脚本接口', Icons.menu_book_outlined, () => reference()),
        button('全屏编辑', Icons.fullscreen, expand),
        button(collapsed ? '展开脚本' : '收起脚本',
            collapsed ? Icons.expand_more : Icons.expand_less, () {
          focus.unfocus();
          setState(() => collapsed = !collapsed);
        })
      ]),
      if (!collapsed) ...[
        SizedBox(height: height + 78, child: body()),
        GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () {
              rdEffects.set(key, null);
              setState(() => dragging = null);
            },
            onVerticalDragUpdate: (d) => setState(() => dragging =
                ((dragging ?? height) + d.delta.dy).clamp(96.0,
                    math.max(150.0, MediaQuery.sizeOf(context).height * .68))),
            onVerticalDragEnd: (_) {
              rdEffects.set(key, dragging);
              dragging = null;
            },
            child: Semantics(
                container: true,
                label: '调整脚本高度',
                child: const SizedBox(
                    height: 25,
                    width: double.infinity,
                    child: Center(child: Icon(Icons.drag_handle, size: 18)))))
      ]
    ]);
  }

  Widget body() => LayoutBuilder(builder: (ctx, box) {
        final compact = box.maxHeight < 155;
        final colors = Theme.of(ctx).colorScheme;
        queueHints();
        return Material(
            color: colors.onSurface.withOpacity(.045),
            borderRadius: RdStyle.controlRadius,
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Expanded(
                  child: Listener(
                      onPointerDown: (_) {
                        touching = true;
                        hideHints();
                      },
                      onPointerCancel: (_) {
                        touching = false;
                        queueHints();
                      },
                      onPointerUp: (_) {
                        touching = false;
                        queueHints();
                      },
                      child: field())),
              if (!compact)
                SizedBox(
                    height: 32,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: error != null
                            ? InkWell(
                                borderRadius: RdStyle.fieldRadius,
                                onTap: () => validate(report: true),
                                child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(error!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: colors.error))))
                            : Row(children: [
                                Expanded(
                                    child: Text(
                                        rdEnglish ? 'Ln ${doc.line}, Col ${doc.column}' : '第 ${doc.line} 行，第 ${doc.column} 列',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RdStyle.hint(ctx))),
                                Text('${doc.text.length} / 8192',
                                    style: RdStyle.hint(ctx))
                              ]))),
              if (box.maxHeight >= 76)
                TextFieldTapRegion(
                    child: SizedBox(
                        height: 40,
                        child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: tools())))
            ]));
      });
  Widget field() => LayoutBuilder(builder: (ctx, box) {
        final colors = Theme.of(ctx).colorScheme;
        // TextField otherwise merges the theme's tracking into just the
        // editable text. A single extra wrap would offset every later number.
        const caretWidth = 2.0;
        final style = TextStyle(
            inherit: false,
            fontFamily: 'monospace',
            fontWeight: FontWeight.normal,
            textBaseline: TextBaseline.alphabetic,
            letterSpacing: 0,
            fontSize: font,
            height: 1.55,
            color: colors.onSurface);
        final scaler = MediaQuery.textScalerOf(ctx);
        final gutter =
            rdEffects.enabled('codeLines') ? scaler.scale(font) * 3.4 : 8.0;
        final visible = math.max(1.0, box.maxWidth - gutter - 6);
        // RenderEditable reserves a one-pixel gap beside the caret.
        final lineWidth = math.max(1.0, visible - caretWidth - 1);
        final metrics = (wrap ? lineWidth : double.infinity, font, scaler);
        if (_metrics != metrics) {
          _metrics = metrics;
          _measurements.clear();
          _measuredSource = null;
        }
        if (_measuredSource != doc.text) {
          _measuredSource = doc.text;
          final painter = TextPainter(
              textDirection: TextDirection.ltr,
              textScaler: scaler,
              strutStyle:
                  StrutStyle.fromTextStyle(style, forceStrutHeight: true));
          final rows = doc.text.split('\n');
          final active = rows.toSet();
          _measurements.removeWhere((row, _) => !active.contains(row));
          _lineOffsets = [];
          double offset = 0;
          _contentWidth = 0;
          for (final row in rows) {
            _lineOffsets.add(offset);
            final size = _measurements.putIfAbsent(row, () {
              painter.text =
                  TextSpan(text: row.isEmpty ? ' ' : row, style: style);
              painter.layout(maxWidth: metrics.$1);
              return painter.size;
            });
            offset += size.height;
            _contentWidth = math.max(_contentWidth, size.width + 6);
          }
          painter.dispose();
          _lineOffsets.add(offset);
        }
        final stops = _lineOffsets;
        final width = math.max(visible, _contentWidth);
        final y = stops.last;
        final index = doc.line - 1;
        final activeHeight =
            (index + 1 < stops.length ? stops[index + 1] : y) - stops[index];
        Widget editor = TextField(
            key: fieldKey,
            dragStartBehavior: DragStartBehavior.down,
            controller: doc,
            cursorWidth: caretWidth,
            textDirection: TextDirection.ltr,
            focusNode: focus,
            scrollController: scroll,
            maxLines: null,
            minLines: null,
            expands: true,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: style,
            strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
            autocorrect: false,
            smartQuotesType: SmartQuotesType.disabled,
            smartDashesType: SmartDashesType.disabled,
            decoration: null,
            scrollPadding: const EdgeInsets.only(bottom: 44, top: 8),
            inputFormatters: [
              LuaTyping(
                  unit: doc.indent,
                  pairs: rdEffects.enabled('codePairs'),
                  indent: rdEffects.enabled('codeIndent')),
              TextInputFormatter.withFunction((old, next) =>
                  next.text.length > 8192 || next.text.contains('\x00')
                      ? old
                      : next)
            ]);
        if (!wrap)
          editor = SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: horizontal,
              child: SizedBox(width: width, child: editor));
        return Padding(
            padding: const EdgeInsets.only(top: 6, right: 6),
            child: Stack(children: [
              Positioned.fill(
                  child: AnimatedBuilder(
                      animation: scroll,
                      builder: (_, child) {
                        final dy = scroll.hasClients ? scroll.offset : 0.0;
                        return Stack(children: [
                          Positioned(
                              left: 0,
                              right: 0,
                              top: stops[index] - dy,
                              height: activeHeight,
                              child: ColoredBox(
                                  color: colors.primary.withOpacity(.075))),
                          for (int i = 0; i < stops.length - 1; i++)
                            if (rdEffects.enabled('codeLines') &&
                                stops[i] >= dy - 48 &&
                                stops[i] < dy + box.maxHeight)
                              Positioned(
                                  left: 0,
                                  width: gutter - 7,
                                  top: stops[i] - dy,
                                  child: Text((i + 1).toString(),
                                      textAlign: TextAlign.right,
                                      style: style.copyWith(
                                          color: doc.errorLine == i + 1
                                              ? colors.error
                                              : i == index
                                                  ? colors.primary
                                                  : colors.outline)))
                        ]);
                      })),
              Positioned.fill(left: gutter, child: editor)
            ]));
      });
}

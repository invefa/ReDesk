part of 'code_editor.dart';

class _Signature {
  const _Signature(
      this.name, this.parameters, this.index, this.type, this.hint);
  final List<String> parameters;
  final String name, type, hint;
  final int index;
}

extension _CodeCompletion on _CodeState {
  void hideHints() {
    hintEntry?.remove();
    hintEntry?.dispose();
    hintEntry = null;
  }

  void dismissHints() {
    dismissed = doc.value;
    hideHints();
  }

  KeyEventResult handleHintKey(FocusNode node, KeyEvent event) {
    if (hintEntry == null || event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      dismissHints();
    } else if (_offers.isEmpty) {
      return KeyEventResult.ignored;
    } else if (key == LogicalKeyboardKey.tab ||
        key == LogicalKeyboardKey.enter) {
      _offers.values.elementAt(activeHint)();
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      activeHint =
          (activeHint + (key == LogicalKeyboardKey.arrowDown ? 1 : -1)) %
              _offers.length;
      hintEntry?.markNeedsBuild();
      if (hintScroll.hasClients) {
        final y = activeHint * hintRowHeight;
        final scroll = hintScroll.position;
        final target = y < scroll.pixels
            ? y
            : math.max(
                scroll.pixels, y + hintRowHeight - scroll.viewportDimension);
        hintScroll.jumpTo(target.clamp(0.0, scroll.maxScrollExtent));
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  double get hintRowHeight =>
      math.max(36, MediaQuery.textScalerOf(context).scale(13) * 1.45 + 12);

  // Use the editable's actual caret, including wrapping and both scroll axes.
  RenderEditable? get editable {
    RenderEditable? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is EditableTextState) {
        found = (e.state as EditableTextState).renderEditable;
      } else {
        e.visitChildren(visit);
      }
    }

    fieldKey.currentContext?.visitChildElements(visit);
    return found;
  }

  void updateHints() {
    if (!focus.hasFocus ||
        touching ||
        collapsed ||
        !rdEffects.enabled('codeHints') ||
        dismissed == doc.value ||
        ModalRoute.of(context)?.isCurrent == false) {
      hideHints();
      return;
    }
    dismissed = null;
    if (_suggestedValue != doc.value) {
      _suggestedValue = doc.value;
      activeHint = 0;
      _offers.clear();
      _signature = null;
      _swatch = null;
      suggestions();
      if (hintScroll.hasClients && hintScroll.offset != 0) hintScroll.jumpTo(0);
    }
    if (_offers.isEmpty && _signature == null) {
      hideHints();
      return;
    }
    final render = editable;
    if (render == null || !render.attached || !render.hasSize) {
      hideHints();
      return;
    }
    final rect = render.getLocalRectForCaret(doc.selection.extent);
    final overlay = Overlay.of(context);
    final root = overlay.context.findRenderObject() as RenderBox;
    hintAnchor = render.localToGlobal(rect.topLeft, ancestor: root) & rect.size;
    final viewport = fieldKey.currentContext!.findRenderObject() as RenderBox;
    final bounds =
        viewport.localToGlobal(Offset.zero, ancestor: root) & viewport.size;
    fieldBottom = bounds.bottom;
    if (!rect.overlaps(Offset.zero & render.size) ||
        !hintAnchor.overlaps(bounds)) {
      hideHints();
      return;
    }
    if (hintEntry == null) {
      hintEntry = OverlayEntry(builder: buildHints);
      overlay.insert(hintEntry!);
    } else {
      hintEntry!.markNeedsBuild();
    }
  }

  Widget buildHints(BuildContext ctx) {
    if (!mounted || !focus.hasFocus) return const SizedBox.shrink();
    final media = MediaQuery.of(ctx);
    final safeTop = media.padding.top + 5;
    final bottom = math.min(fieldBottom,
        media.size.height - media.viewInsets.bottom - media.padding.bottom - 5);
    final anchor = hintAnchor;
    final above = anchor.top - safeTop - 6;
    final below = bottom - anchor.bottom - 6;
    if (math.max(above, below) < 32 ||
        anchor.bottom <= safeTop ||
        anchor.top >= bottom) return const SizedBox.shrink();
    final width =
        math.min(322.0, media.size.width - 16 - media.padding.horizontal);
    if (width < 60) return const SizedBox.shrink();
    final x = (anchor.left - 22).clamp(
        media.padding.left + 8,
        math.max(media.padding.left + 8,
            media.size.width - width - 8 - media.padding.right));
    final signature = _signature;
    final options = _offers.keys.toList();
    final lineHeight = hintRowHeight;
    final header = signature == null
        ? 0.0
        : math.max(54.0, media.textScaler.scale(13) * 3.3 + 12);
    final wanted = header + lineHeight * math.min(5, options.length) + 8;
    final up = below < wanted && above > below;
    final height = math.min(wanted, up ? above : below);
    final colors = Theme.of(context).colorScheme;
    final showHeader =
        signature != null && (options.isEmpty || height >= header + lineHeight);
    return Positioned(
        left: x.toDouble(),
        top: up ? anchor.top - height - 6 : anchor.bottom + 6,
        width: width,
        height: height,
        child: TextFieldTapRegion(
            child: TapRegion(
                onTapOutside: (_) => dismissHints(),
                child: Material(
                    elevation: 4,
                    color: colors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                        borderRadius: RdStyle.fieldRadius,
                        side:
                            BorderSide(color: Theme.of(context).dividerColor)),
                    child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Column(children: [
                          if (showHeader)
                            SizedBox(
                                height: math.min(header, height - 8),
                                child: _FunctionHint(signature)),
                          if (options.isNotEmpty)
                            Expanded(
                                child: ListView.builder(
                                    padding: EdgeInsets.zero,
                                    controller: hintScroll,
                                    itemExtent: lineHeight,
                                    itemCount: options.length,
                                    itemBuilder: (_, i) {
                                      final title = options[i];
                                      final entry = luaReference
                                          .where((e) =>
                                              e.signature == title ||
                                              e.name == title)
                                          .firstOrNull;
                                      final kind = title.contains('(') ||
                                              title.startsWith('math.') ||
                                              title.startsWith('param.')
                                          ? Icons.functions
                                          : title.contains('.')
                                              ? Icons.list_alt
                                              : luaKeywords.contains(title)
                                                  ? Icons.code
                                                  : Icons.data_object;
                                      final detail = entry?.description ??
                                          (title.startsWith('Event.')
                                              ? controlEvents.entries
                                                  .where((e) =>
                                                      e.key.toLowerCase() ==
                                                      title
                                                          .substring(6)
                                                          .toLowerCase())
                                                  .firstOrNull
                                                  ?.value
                                              : const {
                                                  'Curve.Linear': '线性',
                                                  'Curve.EaseOut': '减速',
                                                  'Curve.EaseInOut': '缓入缓出'
                                                }[title]);
                                      return Material(
                                          color: i == activeHint
                                              ? colors.primary.withOpacity(.105)
                                              : Colors.transparent,
                                          borderRadius: RdStyle.keyRadius,
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                              onTap: _offers[title],
                                              child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(horizontal: 7),
                                                  child: Row(children: [
                                                    Icon(
                                                        title == '选择颜色'
                                                            ? Icons
                                                                .square_rounded
                                                            : kind,
                                                        size: 16,
                                                        color: title == '选择颜色'
                                                            ? _swatch
                                                            : colors
                                                                .onSurfaceVariant),
                                                    const SizedBox(width: 7),
                                                    Expanded(
                                                        flex: detail == null
                                                            ? 1
                                                            : 3,
                                                        child: Text(title,
                                                            style: const TextStyle(
                                                                fontSize: 13,
                                                                fontFamily:
                                                                    'monospace'),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis)),
                                                    if (detail != null) ...[
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                          flex: 2,
                                                          child: Text(detail,
                                                              textAlign:
                                                                  TextAlign.end,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: RdStyle
                                                                      .hint(ctx)
                                                                  .copyWith(
                                                                      fontSize:
                                                                          12)))
                                                    ]
                                                  ]))));
                                    }))
                        ]))))));
  }
}

class _FunctionHint extends StatelessWidget {
  const _FunctionHint(this.signature);
  final _Signature signature;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Expanded(
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: signature.name + '('),
                                  for (final p in signature.parameters
                                      .asMap()
                                      .entries) ...[
                                    if (p.key != 0) const TextSpan(text: ', '),
                                    TextSpan(
                                        text: p.value,
                                        style: p.key == signature.index
                                            ? TextStyle(
                                                color: c.primary,
                                                decoration:
                                                    TextDecoration.underline,
                                                decorationColor: c.primary)
                                            : null)
                                  ],
                                  const TextSpan(text: ')')
                                ]),
                                style: const TextStyle(
                                    fontFamily: 'monospace', fontSize: 13))))),
                Expanded(
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(signature.type + ' · ' + signature.hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RdStyle.hint(context))))
              ]))
        ]));
  }
}

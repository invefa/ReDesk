part of 'session_controls.dart';

class _KeyboardRows extends StatefulWidget {
  const _KeyboardRows(
      {super.key,
      required this.profile,
      required this.undo,
      required this.edit,
      required this.refresh});
  final VoidCallback undo;
  final Map profile;
  final void Function(List, int?) edit;
  final ValueChanged<VoidCallback> refresh;
  @override
  State<_KeyboardRows> createState() => _KeyboardRowsState();
}

class _KeyboardRowsState extends State<_KeyboardRows>
    with SingleTickerProviderStateMixin {
  final trash = GlobalKey();
  final anchors = <Map, GlobalKey>{};
  late final AnimationController lift;
  @override
  void initState() {
    super.initState();
    lift = AnimationController(vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  Offset origin = Offset.zero, initial = Offset.zero;
  Timer? deletion;
  bool armed = false;
  Map? landing;

  String? deletedLabel;
  Timer? notice;
  Offset get floating => Offset.lerp(
      origin + local - initial,
      local - Offset((width(moving!) - gap) / 2, size + 32),
      Curves.easeOutCubic.transform(lift.value))!;
  void settle(Map key, Offset from) {
    landing = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || landing != key) return;
      final rect = bounds(anchors[key]!);
      final box = context.findRenderObject() as RenderBox;
      final to = box.globalToLocal(rect.topLeft);
      final visible = bounds(area).contains(rect.center);
      final layer = Overlay.of(context);
      final start = box.localToGlobal(from);
      final finish = visible ? box.localToGlobal(to) : start;
      late OverlayEntry entry;
      entry = OverlayEntry(
          builder: (_) => TweenAnimationBuilder<double>(
              duration: rdEffects.time(145),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              onEnd: () {
                entry.remove();
                entry.dispose();
                if (mounted && landing == key) setState(() => landing = null);
              },
              builder: (_, t, child) {
                final pos = Offset.lerp(start, finish, t)!;
                return Positioned(
                    left: pos.dx,
                    top: pos.dy,
                    child: IgnorePointer(
                        child: Opacity(
                            opacity: visible ? 1 : 1 - t, child: child)));
              },
              child: Material(
                  color: RdStyle.overlaySurface,
                  borderRadius: RdStyle.keyRadius,
                  child: PanelKeyFace(key, size: size))));
      layer.insert(entry);
    });
  }

  List get rows => widget.profile['rows'];
  double get size => widget.profile['size'];
  double get gap => widget.profile['gap'];
  final lanes = <List, GlobalKey>{};
  final offsets = <List, ScrollController>{};
  final cancel = GlobalKey(), create = GlobalKey(), area = GlobalKey();
  final vertical = ScrollController();
  List? source, target;
  Map? moving;
  int index = 0;
  Offset point = Offset.zero, local = Offset.zero;
  bool cancelling = false, creating = false;
  Timer? timer;
  Timer? dwell;
  Rect bounds(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void dispose() {
    timer?.cancel();
    dwell?.cancel();
    lift.dispose();
    deletion?.cancel();
    notice?.cancel();
    vertical.dispose();
    for (final controller in offsets.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double width(Map key) => size * key['width'] + gap;
  void start(List row, Map key, Offset position) {
    if (moving != null) return;
    setState(() {
      final box = context.findRenderObject() as RenderBox;
      origin = box.globalToLocal(bounds(anchors[key]!).topLeft);
      initial = box.globalToLocal(position);
      deletedLabel = null;
      source = target = row;
      moving = key;
      index = row.indexOf(key);
      point = position;
      local = (context.findRenderObject() as RenderBox).globalToLocal(point);
    });
    lift.duration = rdEffects.time(180);
    lift.forward(from: 0);
    timer = Timer.periodic(const Duration(milliseconds: 16), (_) => scroll());
  }

  bool advance(ScrollController controller, double x, double extent) {
    if (!controller.hasClients || controller.positions.length != 1)
      return false;
    final distance = x < extent / 2 ? x : extent - x;
    final speed = (1 - distance / 32).clamp(0.0, 1.0);
    final next =
        (controller.offset + (x < extent / 2 ? -1 : 1) * 10 * speed * speed)
            .clamp(0.0, controller.position.maxScrollExtent);
    if (next == controller.offset) return false;
    controller.jumpTo(next);
    return true;
  }

  void scroll() {
    if (moving == null || cancelling || creating) return;
    final rect = bounds(area);
    final lane = bounds(lanes[target]!);
    final horizontal =
        advance(offsets[target]!, point.dx - lane.left, lane.width);
    final upDown = rect.contains(point) &&
        advance(vertical, point.dy - rect.top, rect.height);
    if (horizontal || upDown) update(point);
  }

  void update(Offset position) {
    if (moving == null) return;
    point = position;
    local = (context.findRenderObject() as RenderBox).globalToLocal(point);
    final overTrash = bounds(trash).contains(point);
    cancelling = bounds(cancel).contains(point) || overTrash;
    if (overTrash) {
      deletion ??= Timer(const Duration(milliseconds: 120), () {
        if (mounted && moving != null) setState(() => armed = true);
      });
    } else {
      deletion?.cancel();
      deletion = null;
      armed = false;
    }
    if (bounds(create).contains(point)) {
      dwell ??= Timer(const Duration(milliseconds: 280), () {
        if (mounted && moving != null) setState(() => creating = true);
      });
    } else {
      dwell?.cancel();
      dwell = null;
      creating = false;
    }
    if (!cancelling && !creating) {
      final previous = target;
      final rect = bounds(area);
      if (point.dy >= rect.top && point.dy < rect.bottom) {
        for (final List row in rows) {
          final lane = bounds(lanes[row]!);
          if (point.dy >= lane.top + lane.height * .22 &&
              point.dy < lane.bottom - lane.height * .22) {
            target = row;
            break;
          }
        }
      }
      final x =
          point.dx - bounds(lanes[target]!).left + offsets[target]!.offset;
      double left = 0;
      int next = 0;
      for (final Map key in target!) {
        if (identical(key, moving)) continue;
        // Keep the gap steady when the finger jitters around a key centre.
        final buffer = previous != target ? 0 : (next < index ? -3 : 3);
        if (x < left + (width(key) - gap) / 2 + buffer) break;
        left += width(key);
        next++;
      }
      index = next;
    }
    setState(() {});
  }

  void end({bool discard = false}) {
    if (moving == null) return;
    timer?.cancel();
    dwell?.cancel();
    dwell = null;
    deletion?.cancel();
    deletion = null;
    lift.stop();
    if (armed && !discard) {
      deletedLabel = moving!['label'];
      widget.refresh(() => source!.remove(moving));
      notice?.cancel();
      notice = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => deletedLabel = null);
      });
    } else if (!discard && !cancelling) {
      widget.refresh(() {
        source!.remove(moving);
        if (creating) {
          rows.add([moving]);
        } else {
          target!.insert(index, moving);
        }
      });
    }
    setState(() {
      if (!armed && !rdEffects.off && rdEffects.level != 'lite')
        settle(moving!, floating);
      armed = false;
      moving = null;
      source = target = null;
      creating = cancelling = false;
    });
  }

  Future<void> remove(List row) async {
    if (row.isNotEmpty) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(rdText('删除这一行？')),
                  content: Text(rdEnglish ? 'Keys to remove: ${row.length}' : '将移除这一行的 ${row.length} 个按键。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(rdText('取消'))),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(rdText('删除')))
                  ]));
      if (!mounted || ok != true) return;
    }
    widget.refresh(() => rows.remove(row));
  }

  Widget lane(List row) {
    final active = moving != null;
    final selected = active && !creating && !cancelling && target == row;
    final accent = Theme.of(context).colorScheme.primary;
    final children = <Widget>[];
    double left = 0;
    int slot = 0;
    void space() {
      final w = width(moving!);
      children.add(Positioned(
          left: left,
          width: w - gap,
          top: 0,
          bottom: 0,
          child: ColoredBox(
              color: accent.withOpacity(.15),
              child: Center(child: Container(width: 2, color: accent)))));
      left += w;
    }

    for (final Map key in row) {
      final hidden = key == moving && !cancelling;
      if (!hidden && selected && slot == index) space();
      children.add(AnimatedPositioned(
          key: ObjectKey(key),
          duration: key == landing ? Duration.zero : rdEffects.time(130),
          left: left,
          top: 0,
          child: Opacity(
              opacity: hidden || key == landing ? 0 : 1,
              child: ControlHold(
                  delay: ControlPadSettings.instance.holdDelay,
                  key: anchors.putIfAbsent(key, () => GlobalKey()),
                  onLongPressStart: (d) => start(row, key, d.globalPosition),
                  onLongPressMoveUpdate: (d) {
                    if (moving == key) update(d.globalPosition);
                  },
                  onLongPressEnd: (_) {
                    if (moving == key) end();
                  },
                  onLongPressCancel: () {
                    if (moving == key) end(discard: true);
                  },
                  child: PanelKeyFace(key,
                      size: size,
                      onTap: () => widget.edit(row, row.indexOf(key)))))));
      if (!hidden) {
        left += width(key);
        slot++;
      }
    }
    if (selected && slot == index) space();
    return AnimatedContainer(
        duration: rdEffects.time(130),
        color: selected ? accent.withOpacity(.13) : null,
        padding: EdgeInsets.symmetric(vertical: gap / 2),
        child: SizedBox(
            height: size.clamp(40.0, 56.0),
            child: Row(children: [
              Expanded(
                  child: SingleChildScrollView(
                      key: lanes.putIfAbsent(row, () => GlobalKey()),
                      controller:
                          offsets.putIfAbsent(row, () => ScrollController()),
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                          width: left,
                          height: size,
                          child: Stack(children: children)))),
              IgnorePointer(
                  ignoring: active,
                  child: AnimatedSize(
                      duration: rdEffects.time(150),
                      curve: Curves.easeOut,
                      child: active
                          ? const SizedBox.shrink()
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                  tooltip: '添加按键',
                                  onPressed: () => widget.edit(row, null),
                                  icon: const Icon(Icons.add,
                                      color: Colors.white, size: 20)),
                              IconButton(
                                  tooltip: '删除此行',
                                  onPressed: () => remove(row),
                                  icon: const Icon(Icons.remove_circle_outline,
                                      color: Colors.white60, size: 18))
                            ])))
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final active = moving != null;
    return PopScope(
        canPop: !active,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) end(discard: true);
        },
        child: Stack(clipBehavior: Clip.none, children: [
          Column(children: [
            SizedBox(
                height: 38,
                child: AnimatedSwitcher(
                    duration: rdEffects.time(110),
                    child: active
                        ? Row(children: [
                            Expanded(
                                child: Container(
                                    key: cancel,
                                    alignment: Alignment.center,
                                    color: cancelling && deletion == null
                                        ? Theme.of(context)
                                            .colorScheme
                                            .surfaceContainerHighest
                                        : null,
                                    child: Text(rdText('取消拖拽')))),
                            const SizedBox(width: 18),
                            Expanded(
                                child: AnimatedContainer(
                                    key: trash,
                                    duration: rdEffects.time(100),
                                    alignment: Alignment.center,
                                    color: armed
                                        ? Theme.of(context)
                                            .colorScheme
                                            .errorContainer
                                        : null,
                                    child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.delete_outline,
                                              size: 17,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error),
                                          Text(armed ? '松手删除' : '删除按键',
                                              style: TextStyle(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .error))
                                        ])))
                          ])
                        : deletedLabel != null
                            ? Row(children: [
                                Expanded(
                                    child: Text(rdEnglish ? 'Deleted $deletedLabel' : '已删除 $deletedLabel',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                                TextButton(
                                    onPressed: widget.undo,
                                    child: Text(rdText('撤销')))
                              ])
                            : Text(rdText('轻点编辑，长按拖动或跨行移动'),
                                style: TextStyle(fontSize: 12)))),
            Container(
                key: area,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                constraints: BoxConstraints(
                    maxHeight: 3 * (size.clamp(40, 56) + gap) + 8),
                decoration: BoxDecoration(
                    color: RdStyle.overlaySurface
                        .withOpacity(widget.profile['opacity']),
                    borderRadius: RdStyle.controlRadius),
                child: SingleChildScrollView(
                    controller: vertical,
                    child: Column(
                        children: [for (final List row in rows) lane(row)]))),
            SizedBox(
                key: create,
                height: 42,
                width: double.infinity,
                child: active
                    ? Center(child: Text(creating ? '松手新建一行' : '拖到这里新建一行'))
                    : TextButton(
                        onPressed: () => widget.refresh(() => rows.add([])),
                        child: Text(rdText('添加一行'))))
          ]),
          if (active)
            Positioned(
                left: floating.dx,
                top: floating.dy,
                child: IgnorePointer(
                    child: Transform.scale(
                        scale: rdEffects.level == 'lite'
                            ? 1
                            : armed
                                ? 0.86
                                : 1 + .06 * lift.value,
                        child: Material(
                            elevation:
                                rdEffects.level == 'lite' ? 0 : 4 * lift.value,
                            color: RdStyle.overlaySurface,
                            borderRadius: RdStyle.keyRadius,
                            child: PanelKeyFace(moving!,
                                size: size, active: lift.value > .45)))))
        ]));
  }
}

Future<void> _previewLayout(BuildContext context, Map data, bool wide) async {
  await rdSheet<void>(
      kind: RdSheetKind.editor,
      heightId: 'keyboard-preview',
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
            final profile = data['profiles'][data[panelSlot(data, wide)]];
            final dock = profile['dock'];
            final side = dock == 'left' || dock == 'right';
            final double size = profile['size'], gap = profile['gap'];
            final lines = [
              for (final List row in profile['rows'])
                row
                    .where((k) =>
                        !const ['固定', '切换布局', '设置', '收起'].contains(k['key']))
                    .toList()
            ];
            final axis = side ? Axis.vertical : Axis.horizontal;
            Widget line(List items, bool first) => SingleChildScrollView(
                scrollDirection: axis,
                child: Flex(
                    direction: axis,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (first)
                        for (final icon in [
                          Icons.push_pin,
                          Icons.swap_horiz,
                          Icons.tune,
                          Icons.expand_more
                        ])
                          SizedBox.square(
                              dimension: 32,
                              child:
                                  Icon(icon, color: Colors.white70, size: 16)),
                      for (final item in items)
                        Padding(
                            padding: EdgeInsets.only(
                                right: side ? 0 : gap, bottom: side ? gap : 0),
                            child: PanelKeyFace(item, size: size))
                    ]));
            return SafeArea(
                child: SizedBox(
                    height: double.infinity,
                    child: Column(children: [
                      RdSegments(
                          options: const ['竖屏预览', '横屏预览'],
                          index: wide ? 1 : 0,
                          select: (i) => update(() => wide = i == 1)),
                      Expanded(
                          child: Center(
                              child: FittedBox(
                                  child: Container(
                                      width: wide ? 760 : 360,
                                      height: wide ? 360 : 760,
                                      color: const Color(0xff53677b),
                                      alignment: const {
                                            'left': Alignment.centerLeft,
                                            'right': Alignment.centerRight,
                                            'bottom': Alignment.bottomCenter,
                                            'top': Alignment.topCenter
                                          }[dock] ??
                                          Alignment.center,
                                      child: Container(
                                          width: side
                                              ? size + 8
                                              : dock == 'float'
                                                  ? (wide ? 760 : 360) * .74
                                                  : double.infinity,
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                              color: RdStyle.overlaySurface
                                                  .withOpacity(
                                                      profile['opacity']),
                                              borderRadius: dock == 'float'
                                                  ? RdStyle.controlRadius
                                                  : BorderRadius.zero),
                                          child: side || wide || lines.isEmpty
                                              ? line(
                                                  lines
                                                      .expand((row) => row)
                                                      .toList(),
                                                  true)
                                              : ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                      maxHeight:
                                                          3 * (size + gap)),
                                                  child: SingleChildScrollView(
                                                      child: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                        for (int i = 0;
                                                            i < lines.length;
                                                            i++)
                                                          Padding(
                                                              padding: EdgeInsets
                                                                  .only(
                                                                      bottom:
                                                                          gap),
                                                              child: line(
                                                                  lines[i],
                                                                  i == 0))
                                                      ])))))))),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(rdText('关闭预览')))
                    ])));
          }));
}

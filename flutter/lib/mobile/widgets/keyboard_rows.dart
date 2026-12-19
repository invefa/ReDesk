part of 'session_controls.dart';

class _KeyboardRows extends StatefulWidget {
  const _KeyboardRows(
      {super.key,
      required this.profile,
      required this.edit,
      required this.refresh});
  final Map profile;
  final void Function(List, int?) edit;
  final ValueChanged<VoidCallback> refresh;
  @override
  State<_KeyboardRows> createState() => _KeyboardRowsState();
}

class _KeyboardRowsState extends State<_KeyboardRows> {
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
      source = target = row;
      moving = key;
      index = row.indexOf(key);
      point = position;
      local = (context.findRenderObject() as RenderBox).globalToLocal(point);
    });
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
    cancelling = bounds(cancel).contains(point);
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
    if (!discard && !cancelling) {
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
                  title: const Text('删除这一行？'),
                  content: Text('将移除这一行的 ${row.length} 个按键。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('删除'))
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
          duration: const Duration(milliseconds: 130),
          left: left,
          top: 0,
          child: Opacity(
              opacity: hidden ? 0 : 1,
              child: GestureDetector(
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
    return Container(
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
              if (!active) ...[
                IconButton(
                    tooltip: '添加按键',
                    onPressed: () => widget.edit(row, null),
                    icon: const Icon(Icons.add, color: Colors.white, size: 20)),
                IconButton(
                    tooltip: '删除此行',
                    onPressed: () => remove(row),
                    icon: const Icon(Icons.remove_circle_outline,
                        color: Colors.white60, size: 18))
              ]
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
            Container(
                key: cancel,
                height: 38,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                color: cancelling
                    ? Theme.of(context).colorScheme.errorContainer
                    : null,
                child: Text(active ? '取消拖拽' : '轻点编辑，长按拖动或跨行移动',
                    style: TextStyle(
                        fontSize: 12,
                        color: active
                            ? Theme.of(context).colorScheme.error
                            : null))),
            Container(
                key: area,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                constraints: BoxConstraints(
                    maxHeight: 3 * (size.clamp(40, 56) + gap) + 8),
                decoration: BoxDecoration(
                    color: const Color(0xff20262e)
                        .withOpacity(widget.profile['opacity']),
                    borderRadius: BorderRadius.circular(10)),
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
                        child: const Text('添加一行')))
          ]),
          if (active && !cancelling)
            Positioned(
                left: local.dx - width(moving!) / 2,
                top: local.dy - size - 32,
                child: IgnorePointer(
                    child: Material(
                        elevation: 4,
                        color: const Color(0xff20262e),
                        borderRadius: BorderRadius.circular(6),
                        child:
                            PanelKeyFace(moving!, size: size, active: true))))
        ]));
  }
}

Future<void> _previewLayout(BuildContext context, Map data, bool wide) async {
  await rdSheet<void>(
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
                    height: MediaQuery.sizeOf(ctx).height * .78,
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
                                          color: const Color(0xff20262e)
                                              .withOpacity(profile['opacity']),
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
                          child: const Text('关闭预览'))
                    ])));
          }));
}

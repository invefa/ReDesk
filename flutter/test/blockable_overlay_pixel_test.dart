import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/common/widgets/overlay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('blockable overlay keeps underlying canvas colors untouched',
      (tester) async {
    final key = GlobalKey();
    final state = BlockableOverlayState();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        home: BlockableOverlay(
          state: state,
          underlying: const ColoredBox(color: Color(0xFFF4F7FB)),
        ),
      ),
    ));
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    expect(bytes![0], 0xF4);
    expect(bytes[1], 0xF7);
    expect(bytes[2], 0xFB);
    await tester.pumpWidget(const SizedBox());
  });
}

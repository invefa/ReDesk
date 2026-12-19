import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/ui/cursor_fade.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('canvas origin is used under nested translated overlays',
      (tester) async {
    final point = ValueNotifier(const Offset(120, 120));
    await tester.pumpWidget(MaterialApp(
        home: Padding(
            padding: const EdgeInsets.only(left: 70, top: 46),
            child: CursorViewport(
                child: Stack(children: [
              Positioned(
                  left: 100,
                  top: 100,
                  child: Builder(
                      builder: (ctx) => CursorFade(
                          position: () =>
                              CursorViewport.global(ctx, point.value),
                          changes: point,
                          opacity: .25,
                          child: const SizedBox.square(dimension: 40))))
            ])))));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        .25);
    point.value = const Offset(50, 166);
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1);
  });
  testWidgets('cursor fades a translated control and touch restores it',
      (tester) async {
    final point = ValueNotifier(const Offset(88, 120));
    await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
      Positioned(
          left: 100,
          top: 100,
          child: CursorFade(
              position: () => point.value,
              changes: point,
              opacity: .25,
              child: const ColoredBox(
                  color: Colors.red, child: SizedBox.square(dimension: 40))))
    ])));
    Future<void> check(double value) async {
      await tester.pumpAndSettle();
      expect(
          tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
          value);
    }

    await check(.625);
    point.value = const Offset(120, 120);
    await check(.25);
    final finger = await tester.startGesture(point.value);
    await check(1);
    await finger.up();
    await check(.25);
    point.value = Offset.zero;
    await check(1);
  });
}

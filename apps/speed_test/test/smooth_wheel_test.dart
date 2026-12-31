import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speed_test/src/sandbox/smooth_wheel.dart';

void main() {
  const frame = Duration(milliseconds: 16);

  late PageController pages;
  Future<void> open(WidgetTester tester) async {
    pages = PageController();
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SmoothWheel(
          pages: true,
          controller: pages,
          child: PageView(
            controller: pages,
            scrollDirection: Axis.vertical,
            children: [for (var i = 0; i < 5; i++) const SizedBox()],
          ),
        ),
      ),
    );
  }

  /// Sends one step a frame, and returns where the pages were at each.
  Future<List<double>> wheel(
    WidgetTester tester,
    List<double> steps, {
    Offset at = const Offset(400, 300),
    int frames = 1,
    int after = 70,
  }) async {
    final places = <double>[];
    var time = tester.binding.clock.now().millisecondsSinceEpoch;
    Future<void> next() async {
      await tester.pump(frame);
      time += frame.inMilliseconds;
      places.add(pages.page!);
    }

    for (final step in steps) {
      tester.binding.handlePointerEvent(
        PointerScrollEvent(
          timeStamp: Duration(milliseconds: time),
          position: at,
          scrollDelta: Offset(0, step),
        ),
      );
      for (var i = 0; i < frames; i++) {
        await next();
      }
    }
    for (var i = 0; i < after; i++) {
      await next();
    }
    return places;
  }

  void expectSmooth(List<double> places) {
    for (var i = 1; i < places.length; i++) {
      expect(places[i], greaterThanOrEqualTo(places[i - 1] - 0.001));
      expect(places[i] - places[i - 1], lessThan(0.16));
    }
  }

  // Up fast, and then the long rest that a trackpad sends by itself.
  final swipe = [
    for (var i = 1; i <= 6; i++) i * 6.0,
    for (var i = 0; i < 50; i++) 36 * math.exp(-i / 9),
  ];

  testWidgets('a swipe on a trackpad turns one page, without a jump', (
    tester,
  ) async {
    await open(tester);
    final places = await wheel(tester, swipe);
    expectSmooth(places);
    expect(places.last, closeTo(1, 0.001));
    expect((await wheel(tester, swipe)).last, closeTo(2, 0.001));
  });

  testWidgets('a long swipe turns one page of a short view', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    expect(
      (await wheel(tester, swipe, at: const Offset(400, 100))).last,
      closeTo(1, 0.001),
    );
  });

  testWidgets('a step of a mouse wheel turns one page', (tester) async {
    await open(tester);
    final places = await wheel(tester, [100]);
    expectSmooth(places);
    expect(places.last, closeTo(1, 0.001));
    expect((await wheel(tester, [-100])).last, closeTo(0, 0.001));
  });

  testWidgets('steps that follow each other go on from where it is', (
    tester,
  ) async {
    await open(tester);
    expectSmooth(await wheel(tester, [100, 100, 100], frames: 9));
    expect(pages.page! % 1, closeTo(0, 0.001));
    expect(pages.page, greaterThanOrEqualTo(1));
  });

  testWidgets('it stops at the last page', (tester) async {
    await open(tester);
    await wheel(tester, List.filled(60, 100));
    expect(pages.page, closeTo(4, 0.001));
    await wheel(tester, [100]);
    expect(pages.page, closeTo(4, 0.001));
    expect(tester.takeException(), isNull);
  });
}

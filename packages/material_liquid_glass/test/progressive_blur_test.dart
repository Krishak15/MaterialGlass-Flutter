import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

void main() {
  Widget app(Widget child, {required GlassEngineKind engine}) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(800, 600)),
      child: GlassScope(
        config: GlassConfig(engine: engine),
        backdrop: child,
        child: const SizedBox(),
      ),
    ),
  );

  List<BackdropFilterLayer> filters(WidgetTester tester) =>
      tester.layers.whereType<BackdropFilterLayer>().toList();

  testWidgets('what is blurred still scrolls and takes taps', (tester) async {
    var taps = 0;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      app(
        engine: GlassEngineKind.tint,
        ProgressiveBlur(
          top: 100,
          bottom: 100,
          color: const Color(0xFFFFFFFF),
          child: ListView(
            controller: scroll,
            children: [
              for (var i = 0; i < 30; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox(height: 80),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(400, 20));
    expect(taps, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pump();
    expect(scroll.offset, greaterThan(100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the edges that are asked for are blurred', (tester) async {
    Future<int> count({
      double top = 0,
      double bottom = 0,
      double? sigma,
    }) async {
      await tester.pumpWidget(
        app(
          engine: GlassEngineKind.frosted,
          ProgressiveBlur(
            top: top,
            bottom: bottom,
            sigma: sigma ?? ProgressiveBlur.defaultSigma,
            child: const ColoredBox(color: Color(0xFF00FF00)),
          ),
        ),
      );
      return filters(tester).length;
    }

    expect(await count(), 0);
    final one = await count(top: 100);
    expect(one, greaterThan(1));
    expect(await count(top: 100, bottom: 100), 2 * one);
    expect(await count(top: 100, sigma: 0), 0);
  });

  testWidgets('edges without room for both meet in the middle', (tester) async {
    await tester.pumpWidget(
      app(
        engine: GlassEngineKind.frosted,
        const ProgressiveBlur(
          top: 900,
          bottom: 300,
          child: ColoredBox(color: Color(0xFF00FF00)),
        ),
      ),
    );
    final clips = tester.layers.whereType<ClipRectLayer>().map(
      (layer) => layer.clipRect!,
    );
    expect(
      clips.map((clip) => clip.bottom).reduce((a, b) => a > b ? a : b),
      600,
    );
    expect(
      clips.where((clip) => clip.top == 0).map((clip) => clip.bottom),
      everyElement(lessThanOrEqualTo(450)),
    );
  });

  testWidgets('hold leaves only the last plain blurs to fade', (tester) async {
    Future<double> firstReach(double hold) async {
      await tester.pumpWidget(
        app(
          engine: GlassEngineKind.frosted,
          ProgressiveBlur(
            top: 100,
            hold: hold,
            child: const ColoredBox(color: Color(0xFF00FF00)),
          ),
        ),
      );
      return tester.layers
          .whereType<ClipRectLayer>()
          .map((layer) => layer.clipRect!)
          .where((clip) => clip.top == 0 && clip.bottom <= 100)
          .map((clip) => clip.bottom)
          .reduce((a, b) => a < b ? a : b);
    }

    expect(await firstReach(0), lessThan(20));
    expect(await firstReach(0.5), greaterThanOrEqualTo(50));
    expect(await firstReach(1), 100);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tint engine shows the color alone', (tester) async {
    await tester.pumpWidget(
      app(
        engine: GlassEngineKind.tint,
        const ProgressiveBlur(
          top: 100,
          color: Color(0xFFFF0000),
          child: SizedBox.expand(),
        ),
      ),
    );
    expect(filters(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });
}

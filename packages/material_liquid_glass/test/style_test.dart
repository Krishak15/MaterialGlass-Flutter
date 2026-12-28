import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/model/glass_legibility.dart';
import 'package:material_liquid_glass/src/model/glass_shape.dart';
import 'package:material_liquid_glass/src/widgets/glass_ink.dart';

const Color _black = Color(0xFF000000);
const Color _white = Color(0xFFFFFFFF);
const Color _own = Color(0xFF123456);

GlassReading _read(
  List<Color> behind, {
  GlassStyle style = const GlassStyle.clear(),
  bool? was,
}) => readGlass(
  behind: [(behind, style.tint)],
  style: style,
  appearance: style.appearance ?? const GlassAppearance(),
  was: was,
)!;

void main() {
  group('reading what is behind the glass', () {
    test('content is light over dark and dark over light', () {
      expect(_read([_black]).dark, isFalse);
      expect(_read([_white]).dark, isTrue);
      expect(_read([_black]).veil, 0);
      expect(_read([_white]).veil, 0);
    });

    test('it keeps its color over a gray in between', () {
      // Both colors do about as well here.
      const gray = Color(0xFF747474);
      expect(_read([gray], was: true).dark, isTrue);
      expect(_read([gray], was: false).dark, isFalse);
      expect(_read([_white], was: false).dark, isTrue);
      expect(_read([_black], was: true).dark, isFalse);
    });

    test('a bright corner does not turn the content of a dark panel', () {
      const rust = Color(0xFF8C4020);
      const sky = Color(0xFFE6C8AA);
      expect(
        _read([sky, sky, for (var i = 0; i < 10; i++) rust]).dark,
        isFalse,
      );
      expect(
        _read([rust, rust, for (var i = 0; i < 10; i++) sky]).dark,
        isTrue,
      );
    });

    test('clear glass takes no tint, whatever is behind it', () {
      for (final behind in [
        [_black, _white],
        [const Color(0xFF747474)],
        [const Color(0xFFB45A32), const Color(0xFFE6C8AA)],
      ]) {
        expect(_read(behind).veil, 0);
      }
    });

    test('the veil is as strong as the contrast needs, and no stronger', () {
      const style = GlassStyle.clear(
        content: GlassContentMode.light,
        veil: 1,
        tint: Color(0x00000000),
        appearance: GlassAppearance(),
      );
      for (final level in [0.5, 0.6, 0.8, 1.0]) {
        final gray = Color.from(
          alpha: 1,
          red: level,
          green: level,
          blue: level,
        );
        final veil = _read([gray], style: style).veil;
        final after = level * (1 - veil);
        final light = Color.from(
          alpha: 1,
          red: after,
          green: after,
          blue: after,
        ).computeLuminance();
        expect(1.05 / (light + 0.05), closeTo(4.5, 0.05));
      }
      expect(
        _read([_white], style: style.copyWith(veil: 0.2)).veil,
        closeTo(0.2, 1e-9),
      );
    });

    test('nothing behind it says nothing', () {
      expect(
        readGlass(
          behind: const [(<Color>[], Color(0x00000000))],
          style: const GlassStyle.clear(),
          appearance: const GlassAppearance(),
          was: null,
        ),
        isNull,
      );
    });
  });

  group('style', () {
    test('tinted glass is left alone', () {
      const style = GlassStyle.tinted();
      expect(style.tintFor(_own, emphasis: 1), _own);
      expect(
        style.appearanceFor(const GlassAppearance()),
        const GlassAppearance(),
      );
      expect(style.measures, isFalse);
    });

    test('clear glass drops the tint, and keeps an accent', () {
      const style = GlassStyle.clear();
      expect(style.tintFor(_own), style.tint);
      expect(style.tintFor(_own, emphasis: 1), style.selectedTint);
      expect(style.tintFor(_own, accent: 1), _own);
    });

    test('a thin piece gets a thin bevel', () {
      const style = GlassStyle.clear();
      final thin = style.appearanceFor(const GlassAppearance().sizedFor(24));
      final thick = style.appearanceFor(const GlassAppearance());
      expect(thin.bevelWidth, lessThan(thick.bevelWidth));
      expect(thin.lightAngle, thick.lightAngle);
    });
  });

  group('text on the glass', () {
    Color textColor(WidgetTester tester) =>
        DefaultTextStyle.of(tester.element(find.text('Text'))).style.color!;

    Widget app(Color behind, GlassStyle style, {Color? theme}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            style: style,
            config: const GlassConfig(engine: GlassEngineKind.tint),
            backdrop: ColoredBox(color: behind),
            child: Center(
              child: GlassButton(
                onPressed: () {},
                containerColor: _own,
                contentColor: const Color(0xFFABCDEF),
                child: const Text('Text'),
              ),
            ),
          ),
        );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        // The copy of the backdrop is made outside of the fake clock.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 130));
      }
    }

    testWidgets('follows the backdrop, there and back', (tester) async {
      await tester.pumpWidget(app(_black, const GlassStyle.clear()));
      await settle(tester);
      expect(textColor(tester).computeLuminance(), greaterThan(0.95));
      await tester.pumpWidget(app(_white, const GlassStyle.clear()));
      await settle(tester);
      expect(textColor(tester).computeLuminance(), lessThan(0.05));
      await tester.pumpWidget(app(_black, const GlassStyle.clear()));
      await settle(tester);
      expect(textColor(tester).computeLuminance(), greaterThan(0.95));
      // At rest it asks for no more frames.
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('keeps its own color on tinted glass', (tester) async {
      await tester.pumpWidget(app(_black, const GlassStyle.tinted()));
      await settle(tester);
      expect(textColor(tester), const Color(0xFFABCDEF));
    });

    testWidgets('petals and their button share the color of the backdrop', (
      tester,
    ) async {
      Color? color() =>
          IconTheme.of(tester.element(find.byKey(const ValueKey('wheel icon'))))
              .color;
      Widget wheel(Color behind) => Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          style: const GlassStyle.ambient(),
          config: const GlassConfig(engine: GlassEngineKind.tint),
          backdrop: ColoredBox(color: behind),
          child: Center(
            child: GlassPetalWheel(
              petals: const [
                GlassPetal(icon: SizedBox(), label: 'a'),
                GlassPetal(icon: SizedBox(), label: 'b'),
              ],
              selectedIndex: null,
              onSelected: (_) {},
              open: false,
              onOpenChanged: (_) {},
              button: const GlassPetalWheelButton(
                icon: SizedBox(key: ValueKey('wheel icon')),
                label: 'Open',
              ),
              colors: const GlassPetalWheelColors(
                container: _own,
                content: _own,
                selectedContainer: _own,
                selectedContent: _own,
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(wheel(_black));
      await settle(tester);
      expect(color(), _white);
      await tester.pumpWidget(wheel(_white));
      await settle(tester);
      expect(color(), _black);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('only what is chosen takes the color of the backdrop', (
      tester,
    ) async {
      const blue = Color(0xFF3B78C8);
      Widget choice(GlassStyle style) => Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          style: style,
          config: const GlassConfig(engine: GlassEngineKind.tint),
          backdrop: const ColoredBox(color: blue),
          child: Center(
            child: GlassSwitch(
              value: true,
              onChanged: (_) {},
              label: 'On',
              colors: const GlassSwitchColors(
                track: _own,
                thumb: _white,
                checkedTrack: Color(0xFFFF0000),
                checkedThumb: _white,
              ),
            ),
          ),
        ),
      );
      late GlassInk ink;
      Future<void> show(GlassStyle style) async {
        await tester.pumpWidget(choice(style));
        await settle(tester);
        ink = tester
            .widgetList<GlassInkScope>(find.byType(GlassInkScope))
            .first
            .ink;
      }

      const red = Color(0xFFFF0000);
      await show(const GlassStyle.clear());
      expect(ink.tint(red, accent: 1), red);
      final plain = ink.base(_own);

      await show(const GlassStyle.clear(backdropAccent: true));
      final accent = ink.tint(red, accent: 1);
      expect(HSLColor.fromColor(accent).hue, closeTo(214, 12));
      expect(ink.mark(red).withValues(alpha: 1), accent.withValues(alpha: 1));
      // The rest is as clear as it was.
      expect(ink.base(_own), plain);
      await tester.pumpWidget(const SizedBox());
    });

    test('an accent from the backdrop is measured, and part of the style', () {
      const style = GlassStyle.frosted(backdropAccent: true);
      expect(style, isNot(const GlassStyle.frosted()));
      expect(style.copyWith(), style);
      expect(
        const GlassStyle.tinted().copyWith(backdropAccent: true).measures,
        isTrue,
      );
    });

    for (final style in const [
      GlassStyle.clear(),
      GlassStyle.clear(backdropAccent: true),
      GlassStyle.clear(veil: 0.4),
    ]) {
      testWidgets(
        'a menu that opens has the right colors all the way, $style',
        (tester) async {
          // The button lies over black, and all of the items over white.
          Widget menu({required bool expanded}) => Directionality(
            textDirection: TextDirection.ltr,
            child: GlassScope(
              style: style,
              config: const GlassConfig(engine: GlassEngineKind.tint),
              backdrop: const Column(
                children: [
                  Expanded(
                    child: ColoredBox(color: _white, child: SizedBox.expand()),
                  ),
                  SizedBox(
                    height: 60,
                    child: ColoredBox(color: _black, child: SizedBox.expand()),
                  ),
                ],
              ),
              child: Align(
                alignment: Alignment.bottomRight,
                child: GlassFabMenu(
                  expanded: expanded,
                  onExpandedChanged: (_) {},
                  items: [
                    GlassFabMenuItem(
                      icon: const SizedBox(),
                      label: 'Item',
                      onPressed: () {},
                    ),
                  ],
                  fabLabel: 'Menu',
                  fabIconBuilder: (_, _) =>
                      const SizedBox(key: ValueKey('fab icon')),
                  colors: const GlassFabMenuColors(
                    fabContainer: _own,
                    fabContent: _own,
                    closeContainer: _own,
                    closeContent: _own,
                    itemContainer: _own,
                    itemContent: _own,
                  ),
                ),
              ),
            ),
          );
          GlassInk inkAt(Finder finder) =>
              GlassInkScope.of(tester.element(finder))!;
          final fab = find.byKey(const ValueKey('fab icon'));
          await tester.pumpWidget(menu(expanded: false));
          await settle(tester);
          final tint = inkAt(fab).tint(_own);
          expect(inkAt(fab).darkness, 0);

          await tester.pumpWidget(menu(expanded: true));
          await tester.pump(const Duration(milliseconds: 16));
          for (var i = 0; i < 90; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(inkAt(fab).darkness, 0);
            expect(inkAt(fab).tint(_own), tint);
            final item = find.text('Item');
            final opacity = tester
                .widget<Opacity>(
                  find.ancestor(of: item, matching: find.byType(Opacity)).first,
                )
                .opacity;
            if (opacity > 0) expect(inkAt(item).darkness, 1);
          }
          await settle(tester);
          expect(inkAt(fab).tint(_own), tint);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    testWidgets('can be fixed', (tester) async {
      await tester.pumpWidget(
        app(_white, const GlassStyle.clear(content: GlassContentMode.light)),
      );
      await settle(tester);
      expect(textColor(tester).computeLuminance(), greaterThan(0.95));
    });

    testWidgets('a scope can go while its backdrop is measured', (
      tester,
    ) async {
      await tester.pumpWidget(app(_black, const GlassStyle.clear()));
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('shapes', () {
    test('a petal points where it is turned, and stays in its box', () {
      for (var turn = 0.0; turn < 2 * math.pi; turn += 0.7) {
        final data = GlassShapeData.place(
          const Offset(20, 30) & const Size(80, 100),
          GlassShapeSpec(
            form: GlassForm.petal,
            corners: const GlassCorners.all(12),
            bulge: 0.1,
            turn: turn,
            tint: _own,
          ),
          TextDirection.ltr,
        );
        // Not getBounds, which counts the control points of curves too.
        final box = data.turnedRect.inflate(1);
        for (final metric in data.path.computeMetrics()) {
          for (var at = 0.0; at < metric.length; at += 4) {
            expect(
              box.contains(metric.getTangentForOffset(at)!.position),
              isTrue,
            );
          }
        }
        final out = Offset.fromDirection(turn - math.pi / 2, 40);
        const middle = Offset(60, 80);
        final side = Offset.fromDirection(turn, 28);
        // Wide at the far end, and narrow at the near one.
        expect(data.path.contains(middle + out * 0.75 + side), isTrue);
        expect(data.path.contains(middle - out * 0.75 + side), isFalse);
      }
    });
  });

  group('shrink and scale', () {
    testWidgets('glass in a scaled and a shrunk parent paints', (tester) async {
      final scale = AnimationController(vsync: tester, value: 1);
      addTearDown(scale.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            style: const GlassStyle.clear(),
            config: const GlassConfig(engine: GlassEngineKind.tint),
            backdrop: const ColoredBox(color: _black),
            child: Center(
              child: Transform.scale(
                scale: 0.5,
                child: GlassShrink(
                  scale: scale,
                  child: GlassIconButton(
                    onPressed: () {},
                    icon: const SizedBox.square(dimension: 24),
                    label: 'One',
                    containerColor: _own,
                    contentColor: _white,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (final value in [0.6, 0.0, 1.0]) {
        scale.value = value;
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      // Its place in the layout stays.
      expect(tester.getSize(find.byType(GlassShrink)), const Size(56, 56));
    });
  });
}

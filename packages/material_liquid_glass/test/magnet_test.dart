import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/widgets/glass_group.dart';

const Color _light = Color(0xFFCDEDC5);
const Color _dark = Color(0xFF10380B);

Widget _buttonOf(String name, VoidCallback onPressed) => GlassIconButton(
  key: ValueKey(name),
  onPressed: onPressed,
  icon: const SizedBox(),
  label: name,
  containerColor: _light,
  contentColor: _dark,
);

Widget _app(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  bool stillness = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: stillness),
  child: Directionality(
    textDirection: direction,
    child: GlassScope(
      config: const GlassConfig(engine: GlassEngineKind.tint),
      backdrop: const SizedBox(),
      child: Center(child: child),
    ),
  ),
);

double _x(WidgetTester tester, String name) =>
    tester.getCenter(find.byKey(ValueKey(name))).dx;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('neighbors come to a press and go back, $direction', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          direction: direction,
          GlassMagnet(
            children: [
              for (final name in ['a', 'b', 'c', 'd'])
                _buttonOf(name, () => taps++),
            ],
          ),
        ),
      );
      final rest = [for (final n in 'abcd'.split('')) _x(tester, n)];
      final hold = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('b'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      final held = [for (final n in 'abcd'.split('')) _x(tester, n)];
      final pressed = rest[1];
      expect(held[1], pressed);
      expect((held[0] - pressed).abs(), lessThan((rest[0] - pressed).abs()));
      expect((held[2] - pressed).abs(), lessThan((rest[2] - pressed).abs()));
      expect((held[3] - rest[3]).abs(), lessThan((held[2] - rest[2]).abs()));
      await hold.up();
      await tester.pumpAndSettle();
      expect([for (final n in 'abcd'.split('')) _x(tester, n)], rest);
      expect(taps, 1);
    });
  }

  testWidgets('its components share one surface', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            _buttonOf('a', () {}),
            GlassSwitch(
              value: true,
              onChanged: (_) {},
              label: 'Wi-Fi',
              colors: const GlassSwitchColors(
                track: _light,
                thumb: _dark,
                checkedTrack: _dark,
                checkedThumb: _light,
              ),
            ),
          ],
        ),
      ),
    );
    final surfaces = tester.allRenderObjects.whereType<RenderGlassGroup>();
    expect(surfaces.toSet(), hasLength(1));
  });

  testWidgets('a held one is round', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(children: [_buttonOf('a', () {}), _buttonOf('b', () {})]),
      ),
    );
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final melter = tester.allRenderObjects.whereType<RenderGlassMelter>().first;
    final children = <RenderObject>[];
    melter.visitChildren(children.add);
    expect(melter.roundOf(children.first), closeTo(1, 0.05));
    expect(melter.roundOf(children.last), 0);
    await hold.up();
    // Little by little, and it doesn't come back.
    var before = 1.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = melter.roundOf(children.first);
      expect(now, inInclusiveRange(before - 0.15, before));
      before = now;
    }
    await tester.pumpAndSettle();
    expect(melter.roundOf(children.first), closeTo(0, 0.001));
  });

  testWidgets('nothing melts at rest', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(children: [_buttonOf('a', () {}), _buttonOf('b', () {})]),
      ),
    );
    final melter = tester.allRenderObjects
        .whereType<RenderGlassMelter>()
        .toSet();
    final shapes = tester.allRenderObjects
        .whereType<RenderGlassShape>()
        .toSet();
    expect(shapes, hasLength(2));
    double melt() {
      var child = shapes.first as RenderObject;
      while (child.parent != melter.single) {
        child = child.parent!;
      }
      return melter.single.meltOf(child);
    }

    expect(melt(), 0);
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(melt(), greaterThan(0));
    await hold.up();
    await tester.pumpAndSettle();
    expect(melt(), 0);
  });

  testWidgets('one that grows pushes and pulls, and comes to rest', (
    tester,
  ) async {
    Widget row(bool open) => _app(
      GlassMagnet(
        children: [
          _buttonOf('a', () {}),
          GlassMorph(
            expanded: open,
            onExpandedChanged: (_) {},
            label: 'More',
            colors: const GlassMorphColors(
              container: _light,
              content: _dark,
              openContainer: _dark,
              openContent: _light,
            ),
            items: [
              for (var i = 0; i < 3; i++)
                GlassMorphItem(
                  icon: const SizedBox(),
                  label: '$i',
                  onPressed: () {},
                ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpWidget(row(false));
    final before = _x(tester, 'a');
    await tester.pumpWidget(row(true));
    await tester.pumpAndSettle();
    expect(_x(tester, 'a'), lessThan(before));
    await tester.pumpWidget(row(false));
    await tester.pumpAndSettle();
    expect(_x(tester, 'a'), before);
  });
}

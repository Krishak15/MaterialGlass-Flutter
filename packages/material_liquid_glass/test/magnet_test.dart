import 'package:flutter/rendering.dart';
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

Widget _morph({
  required bool open,
  GlassMorphAnchor anchor = GlassMorphAnchor.center,
  Axis direction = Axis.horizontal,
  bool enabled = true,
}) => GlassMorph(
  expanded: open,
  onExpandedChanged: enabled ? (_) {} : null,
  label: 'More',
  anchor: anchor,
  direction: direction,
  colors: const GlassMorphColors(
    container: _light,
    content: _dark,
    openContainer: _dark,
    openContent: _light,
  ),
  items: [GlassMorphItem(icon: const SizedBox(), label: '1', onPressed: () {})],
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

  testWidgets('it jumps if the device asks for no motion', (tester) async {
    await tester.pumpWidget(
      _app(
        stillness: true,
        GlassMagnet(children: [_buttonOf('a', () {}), _buttonOf('b', () {})]),
      ),
    );
    final rest = _x(tester, 'b');
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    final held = _x(tester, 'b');
    expect(held, lessThan(rest));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_x(tester, 'b'), held);
    await hold.up();
    await tester.pumpAndSettle();
    expect(_x(tester, 'b'), rest);
  });

  for (final stillness in [false, true]) {
    testWidgets('it holds until the last finger lifts, still: $stillness', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          stillness: stillness,
          GlassMagnet(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [_buttonOf('a', () {}), _buttonOf('b', () {})],
              ),
              _buttonOf('c', () {}),
            ],
          ),
        ),
      );
      final rest = _x(tester, 'c');
      final one = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('a'))),
      );
      final other = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('b'))),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await other.up();
      await tester.pumpAndSettle();
      expect(_x(tester, 'c'), lessThan(rest - 5));
      await one.up();
      await tester.pumpAndSettle();
      expect(_x(tester, 'c'), closeTo(rest, 0.01));
    });
  }

  testWidgets('it can go away under a finger', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(children: [_buttonOf('a', () {}), _buttonOf('b', () {})]),
      ),
    );
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(_app(const SizedBox()));
    await hold.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('one that goes away under a finger lets go of the rest', (
    tester,
  ) async {
    Widget row({required bool all}) => _app(
      GlassMagnet(
        children: [
          _buttonOf('a', () {}),
          if (all) _buttonOf('b', () {}),
          _buttonOf('c', () {}),
        ],
      ),
    );
    await tester.pumpWidget(row(all: true));
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('b'))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(row(all: false));
    await tester.pumpAndSettle();
    await hold.up();
    await tester.pumpAndSettle();
    expect(_x(tester, 'c') - _x(tester, 'a'), 56 + 14);
  });

  for (final (name, wrap) in <(String, Widget Function(Widget child))>[
    (
      'GlassShrink',
      (child) =>
          GlassShrink(scale: const AlwaysStoppedAnimation(0.5), child: child),
    ),
    ('Transform', (child) => Transform.scale(scale: 0.5, child: child)),
    (
      'AnimatedScale',
      (child) => AnimatedScale(
        scale: 1,
        duration: const Duration(seconds: 1),
        child: child,
      ),
    ),
    (
      'FittedBox',
      (child) => SizedBox.square(dimension: 40, child: FittedBox(child: child)),
    ),
  ]) {
    testWidgets('a component can be in a $name', (tester) async {
      await tester.pumpWidget(
        _app(
          GlassMagnet(
            children: [wrap(_buttonOf('a', () {})), _buttonOf('b', () {})],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final room = name == 'FittedBox' ? 40 : 56;
      expect(tester.getSize(find.byType(GlassMagnet)).width, room + 14 + 56);
    });
  }

  group('hidden components', () {
    Future<int> alphaIn(WidgetTester tester, Widget Function(Widget) wrap) =>
        _alphaAt(
          tester,
          GlassMagnet(
            children: [_buttonOf('a', () {}), wrap(_buttonOf('b', () {}))],
          ),
          const ValueKey('b'),
        );

    testWidgets('one that shows does', (tester) async {
      expect(await alphaIn(tester, (child) => child), greaterThan(100));
    });

    testWidgets('one that is hidden but keeps its room', (tester) async {
      expect(
        await alphaIn(
          tester,
          (child) => Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: child,
          ),
        ),
        0,
      );
    });

    testWidgets('one that is hidden but keeps its state', (tester) async {
      expect(
        await alphaIn(
          tester,
          (child) =>
              Visibility(visible: false, maintainState: true, child: child),
        ),
        0,
      );
      expect(tester.getSize(find.byType(GlassMagnet)).width, 56 + 14);
    });

    testWidgets('one that has shrunk away by itself', (tester) async {
      expect(
        await alphaIn(
          tester,
          (child) => GlassShrink(
            scale: const AlwaysStoppedAnimation(0),
            aboutEachCenter: true,
            child: child,
          ),
        ),
        0,
      );
    });
  });

  testWidgets('one that is shrinking by itself shrinks about its middle', (
    tester,
  ) async {
    final scale = AnimationController(vsync: tester, value: 1);
    addTearDown(scale.dispose);
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            _buttonOf('a', () {}),
            GlassShrink(
              scale: scale,
              aboutEachCenter: true,
              child: _buttonOf('b', () {}),
            ),
          ],
        ),
      ),
    );
    Rect box() {
      final shape = tester.renderObject<RenderBox>(
        find.descendant(
          of: find.byKey(const ValueKey('b')),
          matching: find.byType(GlassShape),
        ),
      );
      return MatrixUtils.transformRect(
        shape.getTransformTo(null),
        Offset.zero & shape.size,
      );
    }

    final full = box();
    scale.value = 0.5;
    await tester.pump();
    expect(box().center, full.center);
    expect(box().width, closeTo(28, 0.01));
  });

  testWidgets('a component keeps its state when another comes before it', (
    tester,
  ) async {
    const key = ValueKey('counter');
    Widget row({required bool more}) => _app(
      GlassMagnet(
        children: [
          if (more) _buttonOf('a', () {}),
          const _Counter(key: key),
        ],
      ),
    );
    await tester.pumpWidget(row(more: false));
    tester.state<_CounterState>(find.byKey(key)).count = 7;
    await tester.pumpWidget(row(more: true));
    expect(tester.state<_CounterState>(find.byKey(key)).count, 7);
  });

  testWidgets('what is next to the glass of a component has its room', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            _buttonOf('a', () {}),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(key: ValueKey('label'), width: 100, height: 20),
                _buttonOf('b', () {}),
              ],
            ),
          ],
        ),
      ),
    );
    final button = tester.getRect(find.byKey(const ValueKey('a')));
    final label = tester.getRect(find.byKey(const ValueKey('label')));
    expect(label.left, button.right + GlassMagnetDefaults.spacing);
  });

  testWidgets('one that opens takes no more room than it fills', (
    tester,
  ) async {
    const colors = GlassMorphColors(
      container: _light,
      content: _dark,
      openContainer: _dark,
      openContent: _light,
    );
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            _buttonOf('a', () {}),
            for (final anchor in GlassMorphAnchor.values)
              GlassMorph(
                expanded: false,
                onExpandedChanged: (_) {},
                label: 'More',
                colors: colors,
                anchor: anchor,
                items: const [
                  GlassMorphItem(icon: SizedBox(), label: '1', onPressed: null),
                ],
              ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassMagnet)).width, 4 * 56 + 3 * 14);
  });

  testWidgets('one that is off pulls nothing', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            const GlassIconButton(
              key: ValueKey('a'),
              onPressed: null,
              icon: SizedBox(),
              label: 'a',
              containerColor: _light,
              contentColor: _dark,
            ),
            _buttonOf('b', () {}),
          ],
        ),
      ),
    );
    final rest = _x(tester, 'b');
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(_x(tester, 'b'), rest);
    await hold.up();
  });

  testWidgets('a scroll that starts on one lets go', (tester) async {
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            Center(
              child: GlassMagnet(
                children: [_buttonOf('a', () {}), _buttonOf('b', () {})],
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final rest = _x(tester, 'b');
    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_x(tester, 'b'), lessThan(rest));
    await hold.moveBy(const Offset(0, -40));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(_x(tester, 'b'), closeTo(rest, 0.01));
    await hold.up();
    await tester.pumpAndSettle();
  });

  for (final anchor in GlassMorphAnchor.values) {
    testWidgets('one that is off leaves its neighbors alone, $anchor', (
      tester,
    ) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _app(
          GlassMagnet(
            children: [
              _buttonOf('a', () => taps.add('a')),
              _morph(open: false, anchor: anchor, enabled: false),
              _buttonOf('c', () => taps.add('c')),
            ],
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('a')));
      await tester.tap(find.byKey(const ValueKey('c')));
      await tester.pumpAndSettle();
      expect(taps, ['a', 'c']);
    });
  }

  testWidgets('one that hides itself with a tap lets go', (tester) async {
    var shows = true;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassMagnet(
            children: [
              _buttonOf('a', () {}),
              Visibility(
                visible: shows,
                maintainState: true,
                child: _buttonOf('b', () => setState(() => shows = false)),
              ),
              _buttonOf('c', () {}),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('b')));
    await tester.pumpAndSettle();
    expect(shows, isFalse);
    expect(_x(tester, 'c') - _x(tester, 'a'), closeTo(56 + 2 * 14, 0.01));
  });

  testWidgets('its size is known ahead, also with one that opens', (
    tester,
  ) async {
    debugCheckIntrinsicSizes = true;
    addTearDown(() => debugCheckIntrinsicSizes = false);
    for (final direction in Axis.values) {
      await tester.pumpWidget(
        _app(
          IntrinsicHeight(
            child: IntrinsicWidth(
              child: GlassMagnet(
                direction: direction,
                children: [
                  _buttonOf('a', () {}),
                  _morph(open: false, direction: direction),
                ],
              ),
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(GlassMagnet));
      expect(size.longestSide, 56 + 14 + 56);
      expect(size.shortestSide, 56);
    }
    debugCheckIntrinsicSizes = false;
  });

  testWidgets('one in a box of a fixed size has all of it', (tester) async {
    Widget row({required bool open}) => _app(
      GlassMagnet(
        children: [
          _buttonOf('a', () {}),
          SizedBox(width: 126, height: 56, child: _morph(open: open)),
          _buttonOf('c', () {}),
        ],
      ),
    );
    for (final open in [false, true]) {
      await tester.pumpWidget(row(open: open));
      await tester.pumpAndSettle();
      expect(_x(tester, 'c') - _x(tester, 'a'), 56 + 2 * 14 + 126);
    }
  });

  testWidgets('a group in it keeps its merge radius', (tester) async {
    const spec = GlassShapeSpec(corners: GlassCorners.all(20), tint: _light);
    await tester.pumpWidget(
      _app(
        GlassMagnet(
          children: [
            GlassGroup(
              mergeRadius: 20,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 2; i++)
                    GlassShape(
                      spec: () => spec,
                      child: const SizedBox.square(dimension: 40),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final group = tester.allRenderObjects.whereType<RenderGlassGroup>().first;
    expect(group.debugPainted, hasLength(2));
    for (final shape in group.debugPainted) {
      expect(shape.mergeRadius, 20);
    }
  });

  final others = <String, Widget Function()>{
    'an item of a navigation bar': () => SizedBox(
      width: 300,
      child: GlassNavigationBar(
        selectedIndex: 0,
        onSelected: (_) {},
        colors: const GlassNavigationBarColors(
          container: _light,
          content: _dark,
          selectedContent: _dark,
          indicator: _light,
        ),
        items: const [
          GlassNavigationItem(icon: SizedBox(), label: '1'),
          GlassNavigationItem(icon: SizedBox(), label: '2'),
        ],
      ),
    ),
    'an item of a toolbar': () => GlassFloatingToolbar(
      selectedIndex: 0,
      onSelected: (_) {},
      showFab: false,
      onFabPressed: () {},
      colors: const GlassToolbarColors(
        container: _light,
        content: _dark,
        selectedContainer: _dark,
        selectedContent: _light,
        fabContainer: _light,
        fabContent: _dark,
      ),
      items: const [
        GlassToolbarItem(icon: SizedBox(), label: '1'),
        GlassToolbarItem(icon: SizedBox(), label: '2'),
      ],
    ),
  };
  for (final MapEntry(key: name, value: build) in others.entries) {
    testWidgets('$name pulls', (tester) async {
      await tester.pumpWidget(
        _app(GlassMagnet(children: [_buttonOf('a', () {}), build()])),
      );
      final rest = _x(tester, 'a');
      final right = tester.getRect(find.byKey(const ValueKey('a'))).right;
      final hold = await tester.startGesture(Offset(right + 14 + 40, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_x(tester, 'a'), greaterThan(rest + 5));
      await hold.up();
      await tester.pumpAndSettle();
      expect(_x(tester, 'a'), closeTo(rest, 0.01));
    });
  }

  testWidgets('too little room is an error', (tester) async {
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 150,
          child: GlassMagnet(
            children: [
              for (final name in ['a', 'b', 'c', 'd']) _buttonOf(name, () {}),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException().toString(), contains('overflowed'));
  });

  testWidgets('text on a group goes with all that is behind it', (
    tester,
  ) async {
    Future<Color> textColor(Widget Function(Widget group) wrap) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: GlassTheme(
              key: UniqueKey(),
              style: const GlassStyle.clear(),
              child: GlassScope(
                config: const GlassConfig(engine: GlassEngineKind.tint),
                backdrop: const Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 532,
                      child: ColoredBox(color: Color(0xFF000000)),
                    ),
                    Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
                  ],
                ),
                child: Center(
                  child: wrap(
                    GlassButtonGroup(
                      checked: const [false, false, false, false],
                      onCheckedChanged: (_, _) {},
                      itemBuilder: (_, index) => Text('T$index'),
                      colors: const GlassButtonGroupColors(
                        container: _light,
                        content: _dark,
                        checkedContainer: _dark,
                        checkedContent: _light,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(seconds: 1));
      }
      final text = tester.widget<RichText>(
        find.descendant(of: find.text('T0'), matching: find.byType(RichText)),
      );
      return text.text.style!.color!;
    }

    final alone = await textColor((group) => group);
    expect(alone.computeLuminance(), greaterThan(0.8));
    expect(await textColor((group) => GlassMagnet(children: [group])), alone);
  });
}

class _Counter extends StatefulWidget {
  const _Counter({super.key});

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 56);
}

/// How solid the picture of [child] is a little below the middle of [key].
Future<int> _alphaAt(WidgetTester tester, Widget child, Key key) async {
  await tester.pumpWidget(RepaintBoundary(child: _app(child)));
  final at = tester.getCenter(find.byKey(key, skipOffstage: false));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    final alpha = data.getUint8(
      (at.dy.round() * image.width + at.dx.round()) * 4 + 3,
    );
    image.dispose();
    return alpha;
  }))!;
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/shared/component_geometry.dart';

const Color _a = Color(0xFFCDEDC5);
const Color _b = Color(0xFF7DBB72);

/// The glass without its shader, which tests can't run.
Widget _host(
  Widget child, {
  Widget backdrop = const SizedBox(),
  TextDirection direction = TextDirection.ltr,
}) {
  return MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: direction,
      child: GlassScope(
        config: const GlassConfig(engine: GlassEngineKind.tint),
        backdrop: backdrop,
        child: child,
      ),
    ),
  );
}

/// Every melt radius on screen.
Set<double> _radii(WidgetTester tester) => {
  for (final shape in tester.widgetList<GlassShape>(find.byType(GlassShape)))
    shape.spec().mergeRadius,
};

void main() {
  group('layout', () {
    test('a held button keeps the group as wide', () {
      final rest = ComponentGeometry.buttonGroup(
        natural: [80, 90, 100],
        press: [0, 0, 0],
        height: 56,
        gap: 4,
      );
      final held = ComponentGeometry.buttonGroup(
        natural: [80, 90, 100],
        press: [0, 1, 0],
        height: 56,
        gap: 4,
      );
      expect(rest.size, const Size(278, 56));
      expect(held.size.width, closeTo(278, 1e-9));
      expect(held.rects[1].width, closeTo(90 * 1.12, 1e-9));
    });

    test('a wide group shares its room equally', () {
      final group = ComponentGeometry.buttonGroup(
        natural: [50, 60],
        press: [0, 0],
        height: 56,
        gap: 4,
        minWidth: 304,
      );
      expect(group.rects.map((rect) => rect.width), [150, 150]);
    });

    test('a folded split button is a wide icon button', () {
      final folded = ComponentGeometry.splitButton(
        leadingNatural: 120,
        trailingNatural: 56,
        collapsedWidth: 72,
        press: [0, 0],
        shove: [0, 0],
        height: 56,
        gap: 4,
        collapse: 1,
      );
      expect(folded.size, const Size(72, 56));
      expect(folded.rects[1], const Rect.fromLTWH(0, 0, 72, 56));
    });

    test('an open FAB menu stacks up from the close button', () {
      final open = ComponentGeometry.fabMenu(
        fabSize: 80,
        progress: 1,
        natural: [150, 120],
        expansions: [1, 1],
        itemPress: [0, 0],
        itemShove: [0, 0],
        fabPress: 0,
        fabShove: 0,
        open: true,
      );
      final close = open.rects[2];
      expect(close.size, const Size(56, 56));
      expect(close.top - open.rects[0].bottom, closeTo(8, 1e-9));
      expect(open.rects[0].top - open.rects[1].bottom, closeTo(4, 1e-9));
      expect(open.rects[0].right, closeTo(close.right, 1e-9));
    });

    test('a radial menu stays on the screen', () {
      for (final x in [0.0, 200.0, 400.0]) {
        final arc = RadialArc.around(
          anchor: Offset(x, 500),
          count: 4,
          width: 400,
          topLimit: 24,
        );
        for (final center in arc.centers) {
          expect(center.dx, inInclusiveRange(39.999, 360.001));
          // At a side edge the original's tilt drops the last of four items
          // 88 * sin(28 degrees), or 41.3, below the finger.
          expect(center.dy, lessThan(542));
        }
      }
    });

    test('a radial menu near the top opens below', () {
      final arc = RadialArc.around(
        anchor: const Offset(200, 60),
        count: 3,
        width: 400,
        topLimit: 24,
      );
      expect(arc.centers.every((center) => center.dy > 60), isTrue);
    });
  });

  testWidgets('icon button', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        Center(
          child: GlassIconButton(
            onPressed: () => taps++,
            icon: const SizedBox(),
            label: 'Back',
            containerColor: _a,
            contentColor: _b,
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassIconButton)), const Size(56, 56));
    await tester.tap(find.byType(GlassIconButton));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('button group', (tester) async {
    final taps = <(int, bool)>[];
    await tester.pumpWidget(
      _host(
        Center(
          child: GlassButtonGroup(
            checked: const [true, false],
            onCheckedChanged: (index, checked) => taps.add((index, checked)),
            itemBuilder: (context, index) => Text(['Day', 'Week'][index]),
            colors: const GlassButtonGroupColors(
              container: _a,
              content: _b,
              checkedContainer: _b,
              checkedContent: _a,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(taps, [(1, true)]);
  });

  testWidgets('split button', (tester) async {
    var sent = 0;
    var checked = false;
    await tester.pumpWidget(
      _host(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) => GlassSplitButton(
              onLeadingPressed: () => sent++,
              checked: checked,
              onCheckedChanged: (value) => setState(() => checked = value),
              leading: const [Text('Send')],
              colors: GlassSplitButtonColors.family(container: _a, content: _b),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Send'));
    await tester.tapAt(
      tester.getRect(find.byType(GlassSplitButton)).centerRight -
          const Offset(20, 0),
    );
    await tester.pumpAndSettle();
    expect(sent, 1);
    expect(checked, isTrue);
  });

  testWidgets('toolbar selects by tap and by drag', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _host(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) => GlassFloatingToolbar(
              items: const [
                GlassToolbarItem(icon: Text('A'), label: 'A'),
                GlassToolbarItem(icon: Text('B'), label: 'B'),
                GlassToolbarItem(icon: Text('C'), label: 'C'),
              ],
              selectedIndex: selected,
              onSelected: (index) => setState(() => selected = index),
              showFab: true,
              onFabPressed: () {},
              colors: const GlassToolbarColors(
                container: _a,
                content: _b,
                selectedContainer: _b,
                selectedContent: _a,
                fabContainer: _b,
                fabContent: _a,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    await tester.drag(find.text('B'), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(selected, 2);
  });

  testWidgets('FAB menu opens, runs an item and closes', (tester) async {
    var expanded = false;
    final ran = <String>[];
    await tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.bottomRight,
          child: StatefulBuilder(
            builder: (context, setState) => GlassFabMenu(
              expanded: expanded,
              onExpandedChanged: (value) => setState(() => expanded = value),
              items: [
                for (final label in ['Edit', 'Share'])
                  GlassFabMenuItem(
                    icon: const SizedBox(),
                    label: label,
                    onPressed: () {
                      ran.add(label);
                      setState(() => expanded = false);
                    },
                  ),
              ],
              colors: const GlassFabMenuColors(
                fabContainer: _a,
                fabContent: _b,
                closeContainer: _b,
                closeContent: _a,
                itemContainer: _a,
                itemContent: _b,
              ),
            ),
          ),
        ),
      ),
    );
    final corner = tester.getRect(find.byType(GlassFabMenu)).bottomRight;
    await tester.tapAt(corner - const Offset(40, 40));
    await tester.pumpAndSettle();
    expect(expanded, isTrue);

    // Lands on one item and lifts on the next.
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Edit')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await finger.moveTo(tester.getCenter(find.text('Share')));
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up();
    await tester.pumpAndSettle();
    expect(ran, ['Share']);
    expect(expanded, isFalse);
  });

  testWidgets('FAB menu pieces melt by one radius, so no edge breaks', (
    tester,
  ) async {
    Widget menu({required bool expanded}) => _host(
      GlassFabMenu(
        expanded: expanded,
        onExpandedChanged: (_) {},
        items: [
          for (final label in ['Edit', 'Share', 'Save'])
            GlassFabMenuItem(
              icon: const SizedBox(),
              label: label,
              onPressed: () {},
            ),
        ],
        colors: const GlassFabMenuColors(
          fabContainer: _a,
          fabContent: _b,
          closeContainer: _b,
          closeContent: _a,
          itemContainer: _a,
          itemContent: _b,
        ),
      ),
    );
    await tester.pumpWidget(menu(expanded: true));
    await tester.pumpWidget(menu(expanded: false));
    var melted = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_radii(tester), hasLength(1), reason: 'frame $i');
      melted = melted || _radii(tester).single > 0;
    }
    expect(melted, isTrue);
    await tester.pumpAndSettle();
    expect(_radii(tester), {0.0});
  });

  testWidgets('radial menu runs the item under the finger', (tester) async {
    final ran = <String>[];
    final menu = GlassRadialMenuController(
      vsync: tester,
      items: [
        for (final label in ['Save', 'Share', 'Send'])
          GlassRadialMenuItem(
            icon: const SizedBox(),
            label: label,
            onPressed: () => ran.add(label),
          ),
      ],
    );
    await tester.pumpWidget(
      _host(
        GlassRadialMenu(
          controller: menu,
          colors: const GlassRadialMenuColors(
            container: _a,
            content: _b,
            selectedContainer: _b,
            selectedContent: _a,
            anchor: _a,
          ),
        ),
        backdrop: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: GlassRadialMenuSource(
                controller: menu,
                liftKey: 1,
                child: const SizedBox.square(dimension: 100),
              ),
            ),
            GlassRadialMenuLift(
              controller: menu,
              builder: (context, key) => const ColoredBox(color: _a),
            ),
          ],
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(menu.isOpen, isTrue);
    // The pieces melt by one radius, so no edge breaks.
    var melted = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_radii(tester), hasLength(1), reason: 'frame $i');
      melted = melted || _radii(tester).single > 0;
    }
    expect(melted, isTrue);
    // The middle item is straight above.
    await finger.moveBy(const Offset(0, -88));
    await tester.pump(const Duration(milliseconds: 100));
    expect(menu.selected, 1);
    await finger.up();
    await tester.pumpAndSettle();
    expect(ran, ['Share']);
    expect(menu.liftedKey, isNull);
    await tester.pumpWidget(const SizedBox());
    menu.dispose();
  });
}

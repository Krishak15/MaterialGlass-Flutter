import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

const Color _a = Color(0xFFCDEDC5);
const Color _b = Color(0xFF7DBB72);

Widget _app(Widget child, double textScale, {double width = 780}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(800, 600),
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: GlassScope(
        config: const GlassConfig(engine: GlassEngineKind.tint),
        backdrop: const SizedBox(),
        child: Center(
          child: SizedBox(
            width: width,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

Widget _button(GlassButtonSize size) => GlassButton(
  onPressed: () {},
  containerColor: _a,
  contentColor: _b,
  size: size,
  child: const Text('Agj'),
);

Widget _group(GlassButtonSize size) => GlassButtonGroup(
  checked: const [true, false],
  onCheckedChanged: (_, _) {},
  size: size,
  itemBuilder: (_, index) => Text(index == 0 ? 'Agj' : 'B'),
  colors: const GlassButtonGroupColors(
    container: _a,
    content: _b,
    checkedContainer: _b,
    checkedContent: _a,
  ),
);

Widget _segmented(GlassButtonSize size) => GlassSegmentedButton<int>(
  segments: const [
    GlassSegment(value: 0, child: Text('Agj')),
    GlassSegment(value: 1, child: Text('B')),
  ],
  selected: 0,
  onSelected: (_) {},
  size: size,
  colors: const GlassSegmentedButtonColors(
    container: _a,
    content: _b,
    selectedContainer: _b,
    selectedContent: _a,
  ),
);

Widget _split(GlassButtonSize size, {ValueNotifier<double>? collapse}) =>
    GlassSplitButton(
      collapse: collapse,
      onLeadingPressed: () {},
      checked: false,
      onCheckedChanged: (_) {},
      size: size,
      leading: const [Text('Agj')],
      colors: GlassSplitButtonColors.family(container: _a, content: _b),
    );

Widget _menu({bool expanded = true, int items = 3}) => GlassFabMenu(
  expanded: expanded,
  onExpandedChanged: (_) {},
  items: [
    for (var i = 0; i < items; i++)
      GlassFabMenuItem(
        icon: const SizedBox(),
        label: i == 0 ? 'Agj' : 'Item $i',
        onPressed: () {},
      ),
  ],
  colors: const GlassFabMenuColors(
    fabContainer: _a,
    fabContent: _b,
    closeContainer: _a,
    closeContent: _b,
    itemContainer: _a,
    itemContent: _b,
  ),
);

Widget _search({TextEditingController? controller, double maxWidth = 360}) =>
    GlassSearchBar(
      maxWidth: maxWidth,
      expanded: true,
      onExpandedChanged: (_) {},
      controller: controller,
      hintText: 'Agj',
      colors: const GlassSearchBarColors(
        button: _a,
        buttonContent: _b,
        field: _a,
        text: _b,
        hint: _b,
      ),
    );

/// The glass that 'Agj' is on.
Rect _glass(WidgetTester tester) => tester.getRect(
  find.ancestor(of: find.text('Agj'), matching: find.byType(GlassShape)).first,
);

void main() {
  const heights = {
    GlassButtonSize.extraSmall: [32, 32, 42, 52, 72],
    GlassButtonSize.small: [40, 40, 50, 60, 80],
    GlassButtonSize.medium: [56, 56, 68, 80, 104],
    GlassButtonSize.large: [96, 96, 112, 128, 160],
    GlassButtonSize.extraLarge: [136, 136, 156, 176, 216],
  };
  const scales = [0.8, 1.0, 1.5, 2.0, 3.0];

  final buttons = {
    'button': _button,
    'button group': _group,
    'segmented button': _segmented,
    'split button': _split,
  };
  for (final MapEntry(key: name, value: build) in buttons.entries) {
    testWidgets('$name grows with its text', (tester) async {
      tester.view
        ..physicalSize = const Size(1200, 600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final MapEntry(key: size, value: expected) in heights.entries) {
        double? space;
        for (final (i, scale) in scales.indexed) {
          await tester.pumpWidget(_app(build(size), scale, width: 1100));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final glass = _glass(tester);
          final text = tester.getRect(find.text('Agj'));
          expect(glass.height, closeTo(expected[i], 1e-6));
          expect(text.center.dy, closeTo(glass.center.dy, 0.5));
          expect(
            size.heightFor(TextScaler.linear(scale)),
            closeTo(expected[i], 1e-6),
          );
          // The space above the text is the same at every size from 1 up.
          if (scale < 1) continue;
          space ??= text.top - glass.top;
          expect(text.top - glass.top, closeTo(space, 0.6));
          expect(space, greaterThan(4));
        }
      }
    });
  }

  testWidgets('FAB menu items grow, the buttons do not', (tester) async {
    for (final (scale, height) in [(1.0, 56.0), (2.0, 80.0)]) {
      await tester.pumpWidget(_app(_menu(), scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final shapes = find.byType(GlassShape);
      final items = [for (var i = 0; i < 3; i++) tester.getRect(shapes.at(i))];
      final close = tester.getRect(shapes.last);
      expect(close.size, const Size.square(56));
      for (final item in items) {
        expect(item.height, height);
      }
      // The gaps stay, and nothing overlaps.
      expect(close.top - items[0].bottom, 8);
      expect(items[0].top - items[1].bottom, 4);
      expect(items[1].top - items[2].bottom, 4);
      expect(tester.getRect(find.text('Agj')).height, 24 * scale);
    }
  });

  testWidgets('search bar grows with its text', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final (scale, height) in [(1.0, 56.0), (2.0, 80.0), (3.0, 104.0)]) {
      controller.clear();
      await tester.pumpWidget(_app(_search(controller: controller), scale));
      await tester.pump();
      expect(tester.getSize(find.byType(GlassSearchBar)), Size(360, height));
      final hint = tester.getRect(find.text('Agj'));
      controller.text = 'Agj';
      await tester.pump();
      final typed = tester.getRect(find.byType(EditableText));
      expect(typed.height, closeTo(24 * scale, 1));
      // The text doesn't jump when typing starts.
      expect(typed.top, closeTo(hint.top, 0.5));
      expect(typed.left, hint.left);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('search bar needs more width with large text', (tester) async {
    expect(
      GlassSearchBarDefaults.minWidthFor(TextScaler.noScaling),
      GlassSearchBarDefaults.minWidth,
    );
    const twice = TextScaler.linear(2);
    final needed = GlassSearchBarDefaults.minWidthFor(twice);
    expect(needed, 244);
    await tester.pumpWidget(_app(_search(), 2, width: needed));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(_search(), 2, width: needed - 10));
    expect(tester.takeException(), isNotNull);
  });

  testWidgets('grows when the setting changes', (tester) async {
    await tester.pumpWidget(_app(_button(GlassButtonSize.medium), 1));
    expect(_glass(tester).height, 56);
    await tester.pumpWidget(_app(_button(GlassButtonSize.medium), 2));
    expect(_glass(tester).height, 80);
  });

  testWidgets('stops growing where the app says', (tester) async {
    await tester.pumpWidget(
      _app(
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: _button(GlassButtonSize.medium),
        ),
        3,
      ),
    );
    expect(_glass(tester).height, 68);
  });

  testWidgets('a round trailing side stays as wide as it is high', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_split(GlassButtonSize.medium), 2));
    expect(tester.getSize(find.byType(GlassShape).last), const Size.square(80));
  });

  testWidgets('stays inside a parent with a fixed height', (tester) async {
    final children = {
      for (final MapEntry(key: name, value: build) in buttons.entries)
        name: build(GlassButtonSize.medium),
      'search bar': _search(),
    };
    for (final MapEntry(key: name, value: child) in children.entries) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(SizedBox(height: 56, child: child), 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      final glass = _glass(tester);
      expect(glass.height, 56, reason: name);
      expect(
        tester.getRect(find.text('Agj')).center.dy,
        closeTo(glass.center.dy, 0.5),
        reason: name,
      );
    }
  });

  testWidgets('search bar gets wider than maxWidth if text needs it', (
    tester,
  ) async {
    for (final (scale, width) in [(1.0, 200.0), (3.0, 312.0)]) {
      await tester.pumpWidget(_app(_search(maxWidth: 200), scale));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(GlassSearchBar)).width, width);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('ends stay round and the bevel suits the height', (tester) async {
    final children = {
      for (final MapEntry(key: name, value: build) in buttons.entries)
        name: build(GlassButtonSize.medium),
      'search bar': _search(),
      'FAB menu': _menu(),
    };
    for (final MapEntry(key: name, value: child) in children.entries) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(child, 2));
      await tester.pumpAndSettle();
      final shape = tester.widget<GlassShape>(
        find
            .ancestor(of: find.text('Agj'), matching: find.byType(GlassShape))
            .first,
      );
      expect(shape.spec().corners.topStart, 40, reason: name);
      if (name == 'FAB menu') continue;
      final look = tester
          .widget<GlassGroup>(find.byType(GlassGroup).last)
          .appearance;
      expect(look?.bevelWidth, closeTo(16.8, 1e-6), reason: name);
    }
  });

  testWidgets('a folded split button grows both ways', (tester) async {
    final folded = ValueNotifier<double>(1);
    addTearDown(folded.dispose);
    await tester.pumpWidget(
      _app(_split(GlassButtonSize.medium, collapse: folded), 2),
    );
    expect(
      tester.getSize(find.byType(GlassSplitButton)),
      const Size(72 + 24, 80),
    );
  });
}

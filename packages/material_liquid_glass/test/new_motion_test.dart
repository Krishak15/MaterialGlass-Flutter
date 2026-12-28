import 'package:flutter/rendering.dart' show OpacityLayer;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/shared/glass_piece.dart';

const Color _a = Color(0xFFCDEDC5);
const Color _b = Color(0xFF10380B);

Widget _app(
  Widget child, {
  bool still = false,
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  color: _a,
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: Directionality(
        textDirection: direction,
        child: GlassScope(
          config: const GlassConfig(engine: GlassEngineKind.tint),
          backdrop: const SizedBox(),
          child: Center(child: child),
        ),
      ),
    ),
  ),
);

class _Host<T> extends StatefulWidget {
  const _Host(this.initial, this.build);

  final T initial;
  final Widget Function(T value, ValueChanged<T> change) build;

  @override
  State<_Host<T>> createState() => _HostState<T>();
}

class _HostState<T> extends State<_Host<T>> {
  late T value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.build(value, (next) => setState(() => value = next));
}

Finder _named(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

Future<void> _frames(WidgetTester tester, [int count = 150]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(tester.takeException(), isNull);
}

Widget _searchBar({
  ValueChanged<String>? onChanged,
  ValueChanged<int>? onSelected,
  int selected = 1,
}) => _Host<bool>(
  false,
  (active, change) => GlassNavigationBar(
    items: [
      for (var i = 0; i < 4; i++)
        GlassNavigationItem(
          icon: const SizedBox.square(dimension: 24),
          label: 'Item $i',
        ),
    ],
    selectedIndex: selected,
    onSelected: onSelected ?? (_) {},
    search: GlassNavigationSearch(
      active: active,
      onActiveChanged: change,
      hintText: 'Look for',
      onChanged: onChanged,
    ),
    colors: const GlassNavigationBarColors(
      container: _a,
      content: _b,
      indicator: _b,
      selectedContent: _a,
    ),
  ),
);

Widget _wheel({
  int petals = 8,
  bool closes = false,
  ValueChanged<int>? onSelected,
}) => _Host<bool>(
  false,
  (open, change) => GlassPetalWheel(
    petals: [
      for (var i = 0; i < petals; i++)
        GlassPetal(icon: const SizedBox.square(dimension: 24), label: 'P$i'),
    ],
    selectedIndex: 0,
    onSelected: onSelected ?? (_) {},
    open: open,
    onOpenChanged: change,
    closesOnSelected: closes,
    button: const GlassPetalWheelButton(
      icon: SizedBox.square(dimension: 24),
      label: 'Open it',
      shape: GlassPetalButtonShape.squircle,
    ),
    colors: const GlassPetalWheelColors(
      container: _a,
      content: _b,
      selectedContainer: _b,
      selectedContent: _a,
    ),
  ),
);

bool _open(WidgetTester tester) =>
    tester.widget<GlassPetalWheel>(find.byType(GlassPetalWheel)).open;

void main() {
  group('navigation bar with search', () {
    bool active(WidgetTester tester) => tester
        .widget<GlassNavigationBar>(find.byType(GlassNavigationBar))
        .search!
        .active;

    testWidgets('the button grows into a field that has the focus', (
      tester,
    ) async {
      var text = '';
      await tester.pumpWidget(_app(_searchBar(onChanged: (t) => text = t)));
      final before = tester.getSize(find.byType(GlassNavigationBar));
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.tapAt(tester.getCenter(_named('Search')));
      await _frames(tester);
      expect(active(tester), isTrue);
      expect(tester.getSize(find.byType(GlassNavigationBar)), before);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.enterText(find.byType(EditableText), 'hello');
      expect(text, 'hello');
      // Wide: all but the circle.
      expect(tester.getSize(find.byType(EditableText)).width, greaterThan(200));

      // The bar is a circle with the current item, which takes one back.
      await tester.tapAt(tester.getCenter(_named('Item 1, Close search')));
      await _frames(tester);
      expect(active(tester), isFalse);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(_named('Item 3'), findsOneWidget);
    });

    testWidgets('Escape and the back button close it', (tester) async {
      await tester.pumpWidget(_app(_searchBar()));
      await tester.tapAt(tester.getCenter(_named('Search')));
      await _frames(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester);
      expect(active(tester), isFalse);
      await tester.tapAt(tester.getCenter(_named('Search')));
      await _frames(tester);
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(active(tester), isFalse);
    });

    testWidgets('with two items, right to left and large text', (tester) async {
      await tester.pumpWidget(
        _app(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            child: SizedBox(width: 280, child: _searchBar()),
          ),
          direction: TextDirection.rtl,
        ),
      );
      await tester.tapAt(tester.getCenter(_named('Search')));
      await _frames(tester);
      expect(tester.takeException(), isNull);
      expect(active(tester), isTrue);
    });
  });

  testWidgets('a dragged lens goes after the finger and catches up', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_searchBar()));
    double lens() => tester.getCenter(find.byKey(const ValueKey('lens'))).dx;
    final y = tester.getCenter(_named('Item 1')).dy;
    final from = tester.getCenter(_named('Item 1')).dx;
    final finger = await tester.startGesture(Offset(from, y));
    for (var i = 1; i <= 4; i++) {
      final before = lens();
      await finger.moveBy(const Offset(25, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      // From the first pixel on, and never far behind.
      expect(lens(), greaterThan(before));
      expect(lens(), lessThan(from + 25 * i));
    }
    await tester.pumpAndSettle();
    // The bar grows around its middle, so it isn't exactly there.
    expect(lens(), closeTo(from + 100, 8));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the lens rises at once, and follows after a short slide', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_searchBar()));
    Size lens() => tester.getSize(find.byKey(const ValueKey('lens')));
    final rest = lens().height;
    final finger = await tester.startGesture(
      tester.getCenter(_named('Item 1')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    expect(lens().height, greaterThan(rest + 3));

    await finger.moveBy(const Offset(8, 0));
    await finger.moveBy(const Offset(4, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(lens().height, rest);
  });

  for (final spoken in [false, true]) {
    testWidgets('a tap sends a lens of clear glass, by voice: $spoken', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          _Host<int>(
            1,
            (selected, change) =>
                _searchBar(selected: selected, onSelected: change),
          ),
        ),
      );
      final lens = find.byKey(const ValueKey('lens'));
      GlassShapeSpec spec() => tester.widget<GlassShape>(lens).spec();
      final from = tester.getCenter(lens).dx;
      final rest = tester.getSize(lens).height;
      expect(spec().scale, 0);

      if (spoken) {
        tester.semantics.tap(find.semantics.byLabel('Item 2'));
      } else {
        await tester.tap(_named('Item 2'));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(spec().scale, 1);
      expect(spec().tint.a, 0);
      expect(tester.getSize(lens).height, greaterThan(rest + 12));
      expect(tester.getCenter(lens).dx, greaterThan(from + 10));
      await tester.pumpAndSettle();
      expect(spec().scale, 0);
      expect(
        tester.getCenter(lens).dx,
        closeTo(tester.getCenter(_named('Item 2')).dx, 1),
      );
      semantics.dispose();
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('the bar gives when pulled past its end, $direction', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_searchBar(), direction: direction));
      Rect bar() => tester.getRect(
        find
            .descendant(
              of: find.byType(GlassNavigationBar),
              matching: find.byType(GlassShape),
            )
            .first,
      );
      final rest = bar();
      final finger = await tester.startGesture(
        tester.getCenter(_named('Item 1')),
      );
      final out = direction == TextDirection.ltr ? -1.0 : 1.0;
      await finger.moveBy(Offset(20 * out, 0));
      await finger.moveBy(Offset(300 * out, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(bar().width, greaterThan(rest.width + 8));
      expect(
        out < 0 ? rest.left - bar().left : bar().right - rest.right,
        inInclusiveRange(10, 40),
      );
      await finger.up();
      await tester.pumpAndSettle();
      expect(bar(), rest);
    });
  }

  testWidgets('without animations the mark stays with the finger', (
    tester,
  ) async {
    int? chosen;
    await tester.pumpWidget(
      _app(
        _Host<int>(
          1,
          (selected, change) => _searchBar(
            selected: selected,
            onSelected: (index) => change(chosen = index),
          ),
        ),
        still: true,
      ),
    );
    final lens = find.byKey(const ValueKey('lens'));
    final from = tester.getCenter(lens).dx;
    final finger = await tester.startGesture(
      tester.getCenter(_named('Item 1')),
    );
    await finger.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(tester.getCenter(lens).dx, closeTo(from + 40, 0.01));
    expect(tester.widget<GlassShape>(lens).spec().scale, 0);
    await finger.moveTo(tester.getCenter(_named('Item 2')));
    await finger.up();
    await tester.pump();
    expect(chosen, 2);
    expect(
      tester.getCenter(lens).dx,
      closeTo(tester.getCenter(_named('Item 2')).dx, 0.01),
    );
  });

  testWidgets('the lens goes back if a scroll takes the finger', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 300),
            child: _searchBar(),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(
      tester.getCenter(_named('Item 1')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await finger.moveBy(const Offset(0, -40));
    await finger.moveBy(const Offset(0, -40));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // No lens is left while the finger scrolls on.
    final lens = tester.widget<GlassShape>(find.byKey(const ValueKey('lens')));
    expect(lens.spec().scale, 0);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('content is a layer only while it fades', (tester) async {
    final fade = ValueNotifier<double>(1);
    addTearDown(fade.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassContentFade(
          listenable: fade,
          opacity: () => fade.value,
          child: const Text('Text'),
        ),
      ),
    );
    int layers() => tester.layers.whereType<OpacityLayer>().length;
    expect(layers(), 0);
    fade.value = 0.5;
    await tester.pump();
    expect(layers(), 1);
    fade.value = 1;
    await tester.pump();
    expect(layers(), 0);
    expect(find.semantics.byLabel('Text'), findsOne);
    fade.value = 0;
    await tester.pump();
    expect(find.semantics.byLabel('Text'), findsNothing);
  });

  group('petal wheel with a button', () {
    testWidgets('opens from it, and a tap outside closes it', (tester) async {
      var behind = 0;
      await tester.pumpWidget(
        _app(
          Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => behind++,
                ),
              ),
              _wheel(),
            ],
          ),
        ),
      );
      final middle = tester.getCenter(find.byType(GlassPetalWheel));
      // Closed, only the button is in the way.
      await tester.tapAt(middle + const Offset(110, 0));
      await tester.pump();
      expect(behind, 1);
      expect(_open(tester), isFalse);

      await tester.tapAt(middle);
      await _frames(tester);
      expect(_open(tester), isTrue);
      expect(find.semantics.byLabel('Open it'), findsNothing);

      // Off the wheel. What is behind doesn't get it.
      await tester.tapAt(const Offset(5, 5));
      await _frames(tester);
      expect(_open(tester), isFalse);
      expect(behind, 1);
      expect(find.semantics.byLabel('Open it'), findsOne);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // In the middle of the wheel, where there is no petal.
      await tester.tapAt(middle);
      await _frames(tester);
      await tester.tapAt(middle);
      await _frames(tester);
      expect(_open(tester), isFalse);
    });

    testWidgets('a choice leaves it open, or closes it', (tester) async {
      for (final closes in [false, true]) {
        final picks = <int>[];
        await tester.pumpWidget(
          _app(
            KeyedSubtree(
              key: ValueKey(closes),
              child: _wheel(closes: closes, onSelected: picks.add),
            ),
          ),
        );
        final middle = tester.getCenter(find.byType(GlassPetalWheel));
        await tester.tapAt(middle);
        await _frames(tester);
        await tester.tapAt(middle + const Offset(110, 0));
        await _frames(tester);
        expect(picks, [2]);
        expect(_open(tester), !closes);
      }
    });

    testWidgets('works with a keyboard and the back button', (tester) async {
      await tester.pumpWidget(_app(_wheel(petals: 5)));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester);
      expect(_open(tester), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester);
      expect(_open(tester), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester);
      expect(_open(tester), isTrue);
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(_open(tester), isFalse);
    });
  });

  testWidgets('clear glass makes the button of a petal wheel clear too', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(GlassTheme(style: const GlassStyle.clear(), child: _wheel())),
    );
    final button = tester
        .widgetList<GlassShape>(find.byType(GlassShape))
        .map((shape) => shape.spec())
        .firstWhere((spec) => spec.scale == 1);
    expect(button.accent, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('glass that opens up is slower, and the rest is not', (
    tester,
  ) async {
    await tester.pumpWidget(const _Vsync());
    final vsync = tester.state<_VsyncState>(find.byType(_Vsync));
    final value = SpringValue(vsync);
    final finger = SpringValue.ofFinger(vsync);
    addTearDown(value.dispose);
    addTearDown(finger.dispose);
    final flowing = SpringValue.flowing(vsync);
    final press = GlassPress(vsync);
    addTearDown(flowing.dispose);
    addTearDown(press.dispose);
    expect(value.speed, 1);
    expect(press.press.speed, 1);
    expect(finger.speed, 1);
    expect(flowing.speed, 0.75);
  });

  testWidgets('GlassMotion goes for glass that opens up, too', (tester) async {
    await tester.pumpWidget(const GlassMotion(speed: 1.5, child: _Vsync()));
    final vsync = tester.state<_VsyncState>(find.byType(_Vsync));
    final flowing = SpringValue.flowing(vsync);
    addTearDown(flowing.dispose);
    expect(flowing.speed, 1.5);
  });

  testWidgets('GlassMotion sets the speed and keeps the motion', (
    tester,
  ) async {
    Future<double> after(double speed, int milliseconds) async {
      await tester.pumpWidget(const SizedBox());
      late SpringValue value;
      await tester.pumpWidget(
        GlassMotion(
          speed: speed,
          child: _Spring(onReady: (spring) => value = spring),
        ),
      );
      value.animateTo(1, const GlassSpring(damping: 0.6, stiffness: 200));
      await tester.pump();
      await tester.pump(Duration(milliseconds: milliseconds));
      final now = value.value;
      await tester.pumpAndSettle();
      return now;
    }

    final plain = await after(1, 100);
    expect(plain, inExclusiveRange(0.1, 0.99));
    expect(await after(2, 50), closeTo(plain, 0.001));
    expect(await after(0.5, 200), closeTo(plain, 0.001));
  });
}

class _Spring extends StatefulWidget {
  const _Spring({required this.onReady});

  final ValueChanged<SpringValue> onReady;

  @override
  State<_Spring> createState() => _SpringState();
}

class _SpringState extends State<_Spring> with SingleTickerProviderStateMixin {
  late final SpringValue _value = SpringValue(this);

  @override
  void initState() {
    super.initState();
    widget.onReady(_value);
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

class _Vsync extends StatefulWidget {
  const _Vsync();

  @override
  State<_Vsync> createState() => _VsyncState();
}

class _VsyncState extends State<_Vsync> with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

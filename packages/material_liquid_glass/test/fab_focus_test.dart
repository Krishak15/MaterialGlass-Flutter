import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

const Color _color = Color(0xFF123456);

/// A menu, with something before it that takes the focus.
class _Screen extends StatefulWidget {
  const _Screen({required this.field});

  final FocusNode field;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  bool open = false;
  int picks = 0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Focus(
        focusNode: widget.field,
        child: const SizedBox(width: 50, height: 50),
      ),
      Align(
        alignment: Alignment.bottomRight,
        child: GlassFabMenu(
          expanded: open,
          onExpandedChanged: (value) => setState(() => open = value),
          items: [
            for (final label in ['One', 'Two'])
              GlassFabMenuItem(
                icon: const SizedBox(),
                label: label,
                onPressed: () => setState(() {
                  picks++;
                  open = false;
                }),
              ),
          ],
          fabLabel: 'Menu',
          fabIconBuilder: (_, _) => const SizedBox(key: ValueKey('fab')),
          colors: const GlassFabMenuColors(
            fabContainer: _color,
            fabContent: _color,
            closeContainer: _color,
            closeContent: _color,
            itemContainer: _color,
            itemContent: _color,
          ),
        ),
      ),
    ],
  );
}

Widget _app(Widget child) => WidgetsApp(
  color: _color,
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: GlassScope(
    config: const GlassConfig(engine: GlassEngineKind.tint),
    backdrop: const SizedBox.expand(),
    child: child,
  ),
);

void main() {
  late FocusNode field;
  setUp(() => field = FocusNode(debugLabel: 'field'));
  tearDown(() => field.dispose());

  _ScreenState screen(WidgetTester tester) =>
      tester.state(find.byType(_Screen));
  final fab = find.byKey(const ValueKey('fab'));
  String? focused() => FocusManager.instance.primaryFocus?.debugLabel;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('Escape closes a tapped menu, and focus goes back', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_Screen(field: field)));
    field.requestFocus();
    await tester.pump();
    await tester.tapAt(tester.getCenter(fab));
    await tester.pumpAndSettle();
    expect(screen(tester).open, isTrue);
    expect(field.hasFocus, isFalse);
    await press(tester, LogicalKeyboardKey.escape);
    expect(screen(tester).open, isFalse);
    expect(field.hasPrimaryFocus, isTrue);
    // Closed, it leaves Escape to others.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
  });

  testWidgets('Escape works with nothing focused before', (tester) async {
    await tester.pumpWidget(_app(_Screen(field: field)));
    await tester.tapAt(tester.getCenter(fab));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape);
    expect(screen(tester).open, isFalse);
    expect(focused(), isNot(startsWith('GlassFabMenu')));
  });

  testWidgets('with a keyboard, focus goes back to the button', (tester) async {
    await tester.pumpWidget(_app(_Screen(field: field)));
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'GlassFabMenu button');
    for (final (last, picks) in [
      (LogicalKeyboardKey.escape, 0),
      (LogicalKeyboardKey.enter, 1),
    ]) {
      await press(tester, LogicalKeyboardKey.enter);
      expect(screen(tester).open, isTrue);
      // From the button to an item, whichever way that is.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(focused(), isNot('GlassFabMenu button'));
      expect(field.hasFocus, isFalse);
      await press(tester, last);
      expect(screen(tester).open, isFalse);
      expect(screen(tester).picks, picks);
      expect(focused(), 'GlassFabMenu button');
    }
  });

  testWidgets('focus that moved on stays there', (tester) async {
    await tester.pumpWidget(_app(_Screen(field: field)));
    await tester.tapAt(tester.getCenter(fab));
    await tester.pumpAndSettle();
    field.requestFocus();
    await tester.pump();
    await tester.tapAt(tester.getCenter(fab));
    await tester.pumpAndSettle();
    expect(screen(tester).open, isFalse);
    expect(field.hasPrimaryFocus, isTrue);
  });

  testWidgets('Tab gets past a closed petal wheel', (tester) async {
    final after = FocusNode(debugLabel: 'after');
    addTearDown(after.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            Focus(focusNode: field, child: const SizedBox(height: 20)),
            SizedBox.square(
              dimension: 300,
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
                  icon: SizedBox(),
                  label: 'Open',
                ),
                colors: const GlassPetalWheelColors(
                  container: _color,
                  content: _color,
                  selectedContainer: _color,
                  selectedContent: _color,
                ),
              ),
            ),
            Focus(focusNode: after, child: const SizedBox(height: 20)),
          ],
        ),
      ),
    );
    field.requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'GlassPetalWheel button');
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'after');
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

const GlassPopoverColors _colors = GlassPopoverColors(
  button: Color(0xFFCDEDC5),
  buttonContent: Color(0xFF10380B),
  panel: Color(0xFFCDEDC5),
  panelContent: Color(0xFF10380B),
);

/// An 800 by 600 screen, in the plain look.
Widget _app(
  Widget child, {
  Alignment alignment = Alignment.center,
  TextDirection direction = TextDirection.ltr,
  double textScale = 1,
  bool stillness = false,
}) {
  return WidgetsApp(
    color: const Color(0xFFFFFFFF),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: stillness,
        ),
        child: Directionality(
          textDirection: direction,
          child: GlassScope(
            config: const GlassConfig(engine: GlassEngineKind.tint),
            backdrop: const SizedBox(),
            child: Align(alignment: alignment, child: child),
          ),
        ),
      ),
    ),
  );
}

/// Keeps `expanded`, as an app would.
class _Host extends StatefulWidget {
  const _Host(this.build, {this.expanded = false});

  final Widget Function(bool expanded, ValueChanged<bool> change) build;
  final bool expanded;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late bool expanded = widget.expanded;

  @override
  Widget build(BuildContext context) =>
      widget.build(expanded, (value) => setState(() => expanded = value));
}

const Key _inside = Key('inside');

Widget _popover({
  bool expanded = false,
  Size inside = const Size(200, 100),
  GlassPopoverSide side = GlassPopoverSide.below,
  GlassPopoverAlign align = GlassPopoverAlign.center,
  bool covers = false,
  Widget? child,
}) => _Host(
  expanded: expanded,
  (expanded, change) => GlassPopover(
    expanded: expanded,
    onExpandedChanged: change,
    label: 'Settings',
    icon: const SizedBox(),
    colors: _colors,
    side: side,
    align: align,
    coversButton: covers,
    child: child ?? SizedBox.fromSize(key: _inside, size: inside),
  ),
);

Widget _menu(
  List<GlassMenuItem> items, {
  bool expanded = false,
  GlassPopoverAlign align = GlassPopoverAlign.start,
}) => _Host(
  expanded: expanded,
  (expanded, change) => GlassMenu(
    expanded: expanded,
    onExpandedChanged: change,
    label: 'More',
    icon: const SizedBox(),
    colors: _colors,
    align: align,
    items: items,
  ),
);

bool _open(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).expanded;

/// The panel, which has 16 around what is inside.
Rect _panel(WidgetTester tester) =>
    tester.getRect(find.byKey(_inside)).inflate(16);

final Finder _button = find.byType(GlassPopover);

void main() {
  testWidgets('a tap opens it, and one outside closes it', (tester) async {
    await tester.pumpWidget(_app(_popover()));
    expect(tester.getSize(_button), const Size(56, 56));
    expect(find.byKey(_inside), findsNothing);

    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(_open(tester), isTrue);
    // It takes no more room than before.
    expect(tester.getSize(_button), const Size(56, 56));
    final button = tester.getRect(_button);
    final panel = _panel(tester);
    expect(panel.size, const Size(232, 132));
    expect(panel.top, button.bottom + GlassPopoverDefaults.gap);
    expect(panel.center.dx, button.center.dx);

    // Between the things in the panel, a tap does nothing.
    await tester.tapAt(panel.topLeft + const Offset(20, 8));
    await tester.pumpAndSettle();
    expect(_open(tester), isTrue);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);
    expect(find.byKey(_inside), findsNothing);
  });

  testWidgets('its own button closes it too', (tester) async {
    await tester.pumpWidget(_app(_popover()));
    final at = tester.getCenter(_button);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);
  });

  testWidgets('a tap on the way in opens it again', (tester) async {
    await tester.pumpWidget(_app(_popover(expanded: true)));
    final at = tester.getCenter(_button);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_open(tester), isFalse);
    expect(find.byKey(_inside), findsOneWidget);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(_open(tester), isTrue);
    expect(_panel(tester).size, const Size(232, 132));
  });

  testWidgets('Escape and the back button close it', (tester) async {
    await tester.pumpWidget(_app(_popover()));
    await tester.tap(_button);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);

    await tester.tap(_button);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);
    expect(_button, findsOneWidget);
  });

  testWidgets('it gives the focus back', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            Focus(focusNode: field, child: const SizedBox(height: 20)),
            _popover(),
          ],
        ),
      ),
    );
    field.requestFocus();
    await tester.pump();
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isTrue);
  });

  testWidgets('it lines up as asked, in both directions', (tester) async {
    for (final direction in TextDirection.values) {
      for (final align in GlassPopoverAlign.values) {
        await tester.pumpWidget(
          _app(_popover(expanded: true, align: align), direction: direction),
        );
        await tester.pumpAndSettle();
        final button = tester.getRect(_button);
        final panel = _panel(tester);
        final reason = '$direction $align';
        if (align == GlassPopoverAlign.center) {
          expect(panel.center.dx, button.center.dx, reason: reason);
        } else if ((align == GlassPopoverAlign.start) ==
            (direction == TextDirection.ltr)) {
          expect(panel.left, button.left, reason: reason);
        } else {
          expect(panel.right, button.right, reason: reason);
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('it takes the side with room and stays on the screen', (
    tester,
  ) async {
    const margin = GlassPopoverDefaults.screenMargin;
    await tester.pumpWidget(
      _app(_popover(expanded: true), alignment: Alignment.bottomRight),
    );
    await tester.pumpAndSettle();
    var panel = _panel(tester);
    expect(panel.bottom, 600 - 56 - GlassPopoverDefaults.gap);
    expect(panel.right, 800 - margin);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _popover(expanded: true, side: GlassPopoverSide.above),
        alignment: Alignment.topLeft,
      ),
    );
    await tester.pumpAndSettle();
    panel = _panel(tester);
    expect(panel.top, 56 + GlassPopoverDefaults.gap);
    expect(panel.left, margin);
  });

  testWidgets('it stays clear of a notch, also inside a SafeArea', (
    tester,
  ) async {
    tester.view.viewPadding = const FakeViewPadding(left: 300);
    tester.view.padding = const FakeViewPadding(left: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        SafeArea(child: _popover(expanded: true)),
        alignment: Alignment.topLeft,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      _panel(tester).left,
      300 / tester.view.devicePixelRatio + GlassPopoverDefaults.screenMargin,
    );
  });

  testWidgets('covering, it lies where the button was', (tester) async {
    for (final (side, corner) in [
      (GlassPopoverSide.below, (Rect r) => r.topLeft),
      (GlassPopoverSide.above, (Rect r) => r.bottomLeft),
    ]) {
      await tester.pumpWidget(
        _app(
          _popover(
            expanded: true,
            covers: true,
            side: side,
            align: GlassPopoverAlign.start,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(corner(_panel(tester)), corner(tester.getRect(_button)));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('too tall for the screen, it scrolls', (tester) async {
    await tester.pumpWidget(
      _app(_popover(expanded: true, inside: const Size(200, 2000))),
    );
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.byKey(_inside));
    await tester.dragFrom(const Offset(400, 500), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(_inside)).dy, lessThan(before.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('with less motion it opens and closes at once', (tester) async {
    await tester.pumpWidget(_app(_popover(), stillness: true));
    await tester.tap(_button);
    await tester.pump();
    await tester.pump();
    expect(_panel(tester).size, const Size(232, 132));
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_inside), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('it can go away while it is open or moving', (tester) async {
    await tester.pumpWidget(_app(_popover(expanded: true)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(const SizedBox()));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(_popover()));
    await tester.tap(_button);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(_app(const SizedBox()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a screen reader can open, read and close it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            const Text('Beside'),
            _popover(child: const Text('Inside')),
          ],
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Settings')),
      isSemantics(
        label: 'Settings',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Inside'), findsOneWidget);
    expect(find.semantics.byLabel('Inside'), findsOne);
    expect(find.semantics.byLabel('Close'), findsOne);
    // The button, and the panel by the same name.
    expect(find.semantics.byLabel('Settings'), findsExactly(2));
    tester.semantics.dismiss(
      find.semantics.byPredicate(
        (node) =>
            node.label == 'Settings' &&
            node.getSemanticsData().hasAction(SemanticsAction.dismiss),
      ),
    );
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);
    handle.dispose();
  });

  group('GlassMenu', () {
    testWidgets('picking a row closes it and runs the action', (tester) async {
      final ran = <String>[];
      await tester.pumpWidget(
        _app(
          _menu([
            GlassMenuItem(label: 'Edit', onPressed: () => ran.add('Edit')),
            GlassMenuItem(label: 'Share', onPressed: () => ran.add('Share')),
          ]),
        ),
      );
      await tester.tap(_button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(ran, ['Share']);
      expect(_open(tester), isFalse);
    });

    testWidgets('a press slides to another row, or off them all', (
      tester,
    ) async {
      final ran = <String>[];
      await tester.pumpWidget(
        _app(
          _menu(expanded: true, [
            for (final label in ['Edit', 'Share', 'Save'])
              GlassMenuItem(label: label, onPressed: () => ran.add(label)),
          ]),
        ),
      );
      await tester.pumpAndSettle();
      var touch = await tester.startGesture(
        tester.getCenter(find.text('Edit')),
      );
      await touch.moveTo(const Offset(5, 5));
      await touch.up();
      await tester.pumpAndSettle();
      expect(ran, isEmpty);
      expect(_open(tester), isTrue);

      touch = await tester.startGesture(tester.getCenter(find.text('Edit')));
      await touch.moveTo(tester.getCenter(find.text('Save')));
      await touch.up();
      await tester.pumpAndSettle();
      expect(ran, ['Save']);
    });

    testWidgets('a row without an action does nothing', (tester) async {
      await tester.pumpWidget(
        _app(
          _menu(expanded: true, const [
            GlassMenuItem(label: 'Paste', onPressed: null),
          ]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(_open(tester), isTrue);
    });

    testWidgets('a long menu scrolls, and still takes taps', (tester) async {
      final ran = <int>[];
      await tester.pumpWidget(
        _app(
          _menu(expanded: true, [
            for (var i = 0; i < 30; i++)
              GlassMenuItem(label: 'Row $i', onPressed: () => ran.add(i)),
          ]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Row 2'), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(ran, isEmpty);
      expect(_open(tester), isTrue);
      await tester.tap(find.text('Row 4'));
      await tester.pumpAndSettle();
      expect(ran, [4]);
      expect(_open(tester), isFalse);
    });

    testWidgets('long labels and large text fit', (tester) async {
      await tester.pumpWidget(
        _app(
          textScale: 2.5,
          _menu(expanded: true, [
            GlassMenuItem(
              label: 'A label that is much too long for any menu',
              icon: const SizedBox(),
              onPressed: () {},
            ),
            GlassMenuItem(label: 'Short', onPressed: () {}, selected: true),
          ]),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text('Short')).height, greaterThan(48));
    });

    testWidgets('rows can come and go under a finger', (tester) async {
      var count = 3;
      final ran = <int>[];
      late StateSetter update;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return GlassMenu(
                expanded: true,
                onExpandedChanged: (_) {},
                label: 'More',
                icon: const SizedBox(),
                colors: _colors,
                items: [
                  for (var i = 0; i < count; i++)
                    GlassMenuItem(label: 'Row $i', onPressed: () => ran.add(i)),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final touch = await tester.startGesture(
        tester.getCenter(find.text('Row 2')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      update(() => count = 1);
      await tester.pump();
      await touch.up();
      await tester.pumpAndSettle();
      expect(ran, isEmpty);
      update(() => count = 5);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Row 4'));
      await tester.pumpAndSettle();
      expect(ran, [4]);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('what is in it grows and comes into focus with the glass', (
    tester,
  ) async {
    bool blurred() => tester.layers.any((layer) => layer is ImageFilterLayer);
    double shown() => tester.getRect(find.byKey(_inside)).width;

    await tester.pumpWidget(_app(_popover()));
    await tester.tap(_button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    expect(blurred(), isTrue);
    expect(shown(), lessThan(180));
    await tester.pumpAndSettle();
    expect(blurred(), isFalse);
    expect(shown(), 200);

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 64));
    expect(blurred(), isTrue);
    expect(shown(), lessThan(200));
    await tester.pumpAndSettle();
    expect(find.byKey(_inside), findsNothing);
  });

  testWidgets('a growing row can be tapped where it is seen', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(_menu([GlassMenuItem(label: 'Row', onPressed: () => taps++)])),
    );
    await tester.tap(find.byType(GlassMenu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 96));
    await tester.tap(find.text('Row'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
}

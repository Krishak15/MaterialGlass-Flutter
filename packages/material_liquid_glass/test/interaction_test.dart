import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/glass_petal_wheel.dart'
    show PetalFit;
import 'package:material_liquid_glass/src/components/shared/component_geometry.dart';
import 'package:material_liquid_glass/src/model/glass_shape.dart';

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

Widget _icon() => const SizedBox.square(dimension: 24);

Widget _bar({
  int items = 4,
  List<int>? picks,
  bool minimized = false,
  ValueChanged<bool>? onMinimized,
  bool usable = true,
}) => _Host<int>(
  0,
  (selected, change) => GlassNavigationBar(
    items: [
      for (var i = 0; i < items; i++)
        GlassNavigationItem(icon: _icon(), label: 'Item $i'),
    ],
    selectedIndex: selected,
    onSelected: usable
        ? (index) {
            picks?.add(index);
            change(index);
          }
        : null,
    minimized: minimized,
    onMinimizedChanged: onMinimized,
    colors: const GlassNavigationBarColors(
      container: _a,
      content: _b,
      indicator: _b,
      selectedContent: _a,
    ),
  ),
);

Widget _wheel({List<int>? picks, bool open = true, bool spins = true}) =>
    _Host<int>(
      0,
      (selected, change) => GlassPetalWheel(
        petals: [
          for (var i = 0; i < 6; i++) GlassPetal(icon: _icon(), label: 'P$i'),
        ],
        slots: 8,
        open: open,
        spins: spins,
        selectedIndex: selected,
        onSelected: (index) {
          picks?.add(index);
          change(index);
        },
        colors: const GlassPetalWheelColors(
          container: _a,
          content: _b,
          selectedContainer: _b,
          selectedContent: _a,
        ),
      ),
    );

/// Every frame on the way, so an overflow or a bad size would throw.
Future<void> _frames(WidgetTester tester, [int count = 150]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(tester.takeException(), isNull);
}

Finder _named(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void main() {
  group('keyboard, mouse and disabled', () {
    testWidgets('Tab goes to each control and Enter presses it', (
      tester,
    ) async {
      final presses = <String>[];
      await tester.pumpWidget(
        _app(
          Row(
            children: [
              for (final name in ['one', 'two'])
                GlassButton(
                  onPressed: () => presses.add(name),
                  containerColor: _a,
                  contentColor: _b,
                  child: Text(name),
                ),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(presses, ['one', 'two']);
    });

    testWidgets('a control without a callback is off for all', (tester) async {
      var presses = 0;
      Widget button({required bool on, required bool given}) => _app(
        GlassEnabled(
          enabled: on,
          child: GlassButton(
            onPressed: given ? () => presses++ : null,
            containerColor: _a,
            contentColor: _b,
            child: const Text('one'),
          ),
        ),
      );
      for (final (on, given) in [(true, false), (false, true)]) {
        await tester.pumpWidget(button(on: on, given: given));
        await tester.tap(find.text('one'), warnIfMissed: false);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(presses, 0);
        expect(
          tester.getSemantics(find.text('one')),
          isSemantics(hasEnabledState: true, isEnabled: false),
        );
      }
      await tester.pumpWidget(button(on: true, given: true));
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();
      expect(presses, 1);
    });

    testWidgets('arrow keys move a slider', (tester) async {
      await tester.pumpWidget(
        _app(
          _Host<double>(
            0.5,
            (value, change) => GlassSlider(
              value: value,
              onChanged: change,
              label: 'Volume',
              colors: const GlassSliderColors(
                active: _b,
                inactive: _a,
                handle: _b,
              ),
            ),
          ),
        ),
      );
      double value() =>
          tester.widget<GlassSlider>(find.byType(GlassSlider)).value;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(value(), greaterThan(0.5));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(value(), 0);
    });

    testWidgets('a mouse can pass over', (tester) async {
      await tester.pumpWidget(
        _app(
          GlassIconButton(
            onPressed: () {},
            icon: _icon(),
            label: 'One',
            containerColor: _a,
            contentColor: _b,
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byType(GlassIconButton)));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a popover is mostly open within a third of a second', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Host<bool>(
          false,
          (open, change) => GlassPopover(
            expanded: open,
            onExpandedChanged: change,
            label: 'More',
            icon: _icon(),
            colors: const GlassPopoverColors(
              button: _a,
              buttonContent: _b,
              panel: _a,
              panelContent: _b,
            ),
            child: const SizedBox(key: Key('in'), width: 200, height: 100),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GlassPopover));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 320));
    final early = tester.getRect(find.byKey(const Key('in')));
    await tester.pumpAndSettle();
    final rest = tester.getRect(find.byKey(const Key('in')));
    expect((early.center - rest.center).distance, lessThan(20));
  });

  group('morph', () {
    Widget morph(
      List<String> log, {
      Axis direction = Axis.horizontal,
      GlassMorphAnchor anchor = GlassMorphAnchor.center,
      bool closes = false,
    }) => _Host<bool>(
      false,
      (open, change) => GlassMorph(
        expanded: open,
        onExpandedChanged: change,
        closesOnPressed: closes,
        direction: direction,
        anchor: anchor,
        label: 'Create',
        items: [
          for (final name in ['a', 'b', 'c'])
            GlassMorphItem(
              icon: _icon(),
              label: name,
              onPressed: () => log.add(name),
            ),
        ],
        colors: const GlassMorphColors(
          container: _a,
          content: _b,
          openContainer: _b,
          openContent: _a,
        ),
      ),
    );

    testWidgets('opens, runs an action and closes', (tester) async {
      for (final direction in Axis.values) {
        for (final anchor in GlassMorphAnchor.values) {
          final log = <String>[];
          await tester.pumpWidget(
            _app(
              KeyedSubtree(
                key: ValueKey((direction, anchor)),
                child: morph(
                  log,
                  direction: direction,
                  anchor: anchor,
                  closes: true,
                ),
              ),
            ),
          );
          final box = tester.getRect(find.byType(GlassMorph));
          final first = tester.getCenter(_named('Create'));
          final inside = direction == Axis.horizontal
              ? (first.dx - box.left) / box.width
              : (first.dy - box.top) / box.height;
          expect(inside, switch (anchor) {
            GlassMorphAnchor.start => lessThan(0.2),
            GlassMorphAnchor.center => closeTo(0.5, 0.01),
            GlassMorphAnchor.end => greaterThan(0.8),
          });
          // Closed, a tap reaches the first button and not one below it.
          await tester.tapAt(first);
          await _frames(tester);
          expect(log, isEmpty);
          // Nothing around it moves.
          expect(tester.getRect(find.byType(GlassMorph)), box);
          await tester.tapAt(tester.getCenter(_named('b')));
          await _frames(tester);
          expect(log, ['b']);
          expect(tester.getCenter(_named('b')), first);
        }
      }
    });

    testWidgets('turns around halfway', (tester) async {
      await tester.pumpWidget(_app(morph([])));
      final first = tester.getCenter(_named('Create'));
      await tester.tapAt(first);
      await _frames(tester, 8);
      await tester.tapAt(tester.getCenter(_named('Create')));
      await _frames(tester);
      expect(tester.getCenter(_named('Create')), first);
    });
  });

  group('navigation bar', () {
    testWidgets('a tap goes there, in both directions', (tester) async {
      for (final direction in TextDirection.values) {
        final picks = <int>[];
        await tester.pumpWidget(
          _app(
            KeyedSubtree(
              key: ValueKey(direction),
              child: _bar(picks: picks),
            ),
            direction: direction,
          ),
        );
        await tester.tapAt(tester.getCenter(_named('Item 2')));
        await _frames(tester);
        expect(picks, [2]);
        final first = tester.getCenter(_named('Item 0')).dx;
        final last = tester.getCenter(_named('Item 3')).dx;
        expect(first < last, direction == TextDirection.ltr);
        expect(tester.binding.hasScheduledFrame, isFalse);
      }
    });

    testWidgets('a slide picks where it is let go, once', (tester) async {
      final picks = <int>[];
      await tester.pumpWidget(_app(_bar(picks: picks)));
      final from = tester.getCenter(_named('Item 0'));
      final to = tester.getCenter(_named('Item 2'));
      final finger = await tester.startGesture(from);
      for (var i = 1; i <= 20; i++) {
        await finger.moveTo(Offset.lerp(from, to, i / 20)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(picks, isEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await _frames(tester);
      expect(picks, [2]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a slide past the end stays on the last', (tester) async {
      final picks = <int>[];
      await tester.pumpWidget(_app(_bar(picks: picks)));
      await tester.flingFrom(
        tester.getCenter(_named('Item 1')),
        const Offset(500, 0),
        4000,
      );
      await _frames(tester);
      expect(picks, [3]);
    });

    testWidgets('folds to a circle, and a tap opens it', (tester) async {
      final asked = <bool>[];
      await tester.pumpWidget(_app(_bar()));
      final wide = tester.getSize(find.byType(GlassNavigationBar));
      await tester.pumpWidget(
        _app(_bar(minimized: true, onMinimized: asked.add)),
      );
      await _frames(tester);
      // The room stays.
      expect(tester.getSize(find.byType(GlassNavigationBar)), wide);
      final start = tester.getTopLeft(find.byType(GlassNavigationBar));
      await tester.tapAt(start + const Offset(32, 32));
      expect(asked, [false]);
      await tester.tapAt(start + const Offset(200, 32));
      expect(asked, [false]);
      await _frames(tester);
    });

    testWidgets('takes any width and text size, and can be off', (
      tester,
    ) async {
      for (final width in [120.0, 200.0, 320.0, 800.0]) {
        for (final scale in [1.0, 3.0]) {
          await tester.pumpWidget(
            _app(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SizedBox(width: width, child: _bar(items: 5)),
              ),
            ),
          );
          await _frames(tester, 3);
        }
      }
      final picks = <int>[];
      await tester.pumpWidget(_app(_bar(picks: picks, usable: false)));
      await tester.tapAt(tester.getCenter(find.byType(GlassNavigationBar)));
      await _frames(tester);
      expect(picks, isEmpty);
    });
  });

  group('petal wheel', () {
    test('petals fit next to each other', () {
      for (var slots = 5; slots <= 12; slots++) {
        final fit = PetalFit.of(slots, 0.03, 0.12);
        expect(fit.halfSize.width, greaterThan(fit.corner));
        expect(fit.distance + fit.halfSize.height, closeTo(1, 1e-9));
        expect(fit.distance - fit.halfSize.height, greaterThan(0));
      }
    });

    test('petals never lie over each other', () {
      for (var slots = 5; slots <= 12; slots++) {
        for (final roundness in [0.0, 0.5, 1.0]) {
          for (final bulge in [0.0, 0.2, 0.4]) {
            for (final hole in [0.0, 0.45]) {
              for (final shape in GlassPetalShape.values) {
                final fit = PetalFit.of(
                  slots,
                  0.03,
                  bulge,
                  roundness: roundness,
                  hole: hole,
                  shape: shape,
                );
                final round = shape == GlassPetalShape.round;
                final path = GlassShapeData(
                  center: Offset(0, -fit.distance),
                  halfSize: fit.halfSize,
                  radii: GlassCornerRadii(
                    topLeft: fit.corner,
                    topRight: fit.corner,
                    bottomRight: fit.corner,
                    bottomLeft: fit.corner,
                  ),
                  tint: _a,
                  mergeRadius: 0,
                  form: round ? GlassForm.box : GlassForm.petal,
                  bulge: bulge,
                ).path;
                final why = '$slots $roundness $bulge $hole $shape';
                expect(
                  path.contains(Offset(0, -fit.distance)),
                  isTrue,
                  reason: why,
                );
                for (var far = 0.0; far <= 1; far += 0.02) {
                  final edge = Offset.fromDirection(
                    -math.pi / 2 + math.pi / slots,
                    far,
                  );
                  expect(path.contains(edge), isFalse, reason: '$why $far');
                }
              }
            }
          }
        }
      }
    });

    testWidgets('a choice tugs at the petals next to it, which come back', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_wheel()));
      await _frames(tester);
      final middle = tester.getCenter(find.byType(GlassPetalWheel));
      double angle(String name) =>
          (tester.getCenter(_named(name)) - middle).direction;
      double reach(String name) =>
          (tester.getCenter(_named(name)) - middle).distance;
      final before = [angle('P1'), angle('P3')];
      final out = reach('P2');
      await tester.tapAt(middle + const Offset(110, 0));
      var near = 0.0;
      var after = 0.0;
      for (var i = 0; i < 330; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        near = math.max(near, angle('P1') - before[0]);
        after = math.max(after, before[1] - angle('P3'));
      }
      // Clockwise and back: both toward the one between them.
      expect(near, greaterThan(0.02));
      expect(after, greaterThan(0.02));
      expect(angle('P1'), closeTo(before[0], 0.002));
      expect(angle('P3'), closeTo(before[1], 0.002));
      expect(reach('P2'), greaterThan(out + 5));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a tap chooses the petal, and the opening nothing', (
      tester,
    ) async {
      final picks = <int>[];
      await tester.pumpWidget(_app(_wheel(picks: picks)));
      await _frames(tester);
      final middle = tester.getCenter(find.byType(GlassPetalWheel));
      // Two places on from the top, clockwise.
      await tester.tapAt(middle + const Offset(110, 0));
      await _frames(tester, 40);
      expect(picks, [2]);
      await tester.tapAt(middle);
      // The last two places are empty.
      await tester.tapAt(middle - const Offset(110, 0));
      await _frames(tester, 250);
      expect(picks, [2]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a turn ends in a place, and what is on it stays upright', (
      tester,
    ) async {
      final picks = <int>[];
      await tester.pumpWidget(_app(_wheel(picks: picks)));
      await _frames(tester);
      final middle = tester.getCenter(find.byType(GlassPetalWheel));
      final before = tester.getCenter(_named('P0')) - middle;
      final finger = await tester.startGesture(middle + const Offset(0, -110));
      for (var i = 1; i <= 24; i++) {
        final angle = -1.5708 + 1.5708 * i / 24;
        await finger.moveTo(middle + Offset.fromDirection(angle, 110));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await _frames(tester, 300);
      expect(picks, isEmpty);
      final after = tester.getCenter(_named('P0')) - middle;
      final turned = (after.direction - before.direction) / (3.14159265 / 4);
      expect(turned, closeTo(turned.roundToDouble(), 0.01));
      expect(turned.round(), inInclusiveRange(1, 2));
      await tester.tapAt(middle + after);
      await _frames(tester);
      expect(picks, [0]);
    });

    testWidgets('closed, it can not be tapped', (tester) async {
      final picks = <int>[];
      await tester.pumpWidget(_app(_wheel(picks: picks, open: false)));
      await _frames(tester);
      final middle = tester.getCenter(find.byType(GlassPetalWheel));
      await tester.tapAt(middle + const Offset(110, 0));
      await _frames(tester);
      expect(picks, isEmpty);
    });

    testWidgets('without motion it is there at once', (tester) async {
      await tester.pumpWidget(_app(_wheel(), still: true));
      await tester.pump();
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('fixed after a review', () {
    testWidgets('names are back after the bar was folded', (tester) async {
      var minimized = false;
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return _bar(minimized: minimized);
            },
          ),
        ),
      );
      final before = tester.getSize(find.text('Item 2').first).width;
      expect(before, greaterThan(20));
      Color last() => tester
          .widget<DefaultTextStyle>(
            find
                .ancestor(
                  of: find.text('Item 0').last,
                  matching: find.byType(DefaultTextStyle),
                )
                .first,
          )
          .style
          .color!;
      expect(last(), _a);
      set(() => minimized = true);
      await _frames(tester);
      // On the bar itself, so in the color of the plain items.
      expect(last(), _b);
      set(() => minimized = false);
      await _frames(tester);
      expect(tester.getSize(find.text('Item 2').first).width, before);
    });

    testWidgets('a bar goes back if its owner keeps the item', (tester) async {
      Widget bar(int selected) => _app(
        GlassNavigationBar(
          items: [
            for (var i = 0; i < 4; i++)
              GlassNavigationItem(icon: _icon(), label: 'Item $i'),
          ],
          selectedIndex: selected,
          onSelected: (_) {},
          colors: const GlassNavigationBarColors(
            container: _a,
            content: _b,
            indicator: _b,
            selectedContent: _a,
          ),
        ),
      );
      await tester.pumpWidget(bar(0));
      await _frames(tester);
      final still = tester.getRect(find.byType(GlassShape).at(1));
      await tester.tapAt(tester.getCenter(find.text('Item 2').first));
      await _frames(tester);
      expect(tester.getRect(find.byType(GlassShape).at(1)), still);
    });

    testWidgets('a bar and a wheel that are off say so', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          GlassEnabled(
            enabled: false,
            child: Column(
              children: [
                SizedBox(height: 100, child: _bar()),
                Expanded(child: _wheel()),
              ],
            ),
          ),
        ),
      );
      await _frames(tester);
      for (final label in ['Item 1', 'P1']) {
        final data = tester
            .getSemantics(find.bySemanticsLabel(label).first)
            .getSemanticsData();
        expect(data.flagsCollection.isEnabled, Tristate.isFalse, reason: label);
        expect(data.hasAction(SemanticsAction.tap), isFalse, reason: label);
      }
      handle.dispose();
    });

    testWidgets('a closed wheel opens from its own middle', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          GlassPetalWheel(
            petals: [
              for (var i = 0; i < 6; i++)
                GlassPetal(icon: _icon(), label: 'P$i'),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
            colors: const GlassPetalWheelColors(
              container: _a,
              content: _b,
              selectedContainer: _b,
              selectedContent: _a,
            ),
            open: false,
            center: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox.square(dimension: 40),
            ),
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.byType(GlassPetalWheel)));
      expect(taps, 1);
    });

    testWidgets('GlassEnabled turns a FAB menu off', (tester) async {
      final calls = <String>[];
      Widget menu({required bool expanded}) => _app(
        GlassEnabled(
          enabled: false,
          child: GlassFabMenu(
            expanded: expanded,
            onExpandedChanged: (_) => calls.add('fab'),
            fabLabel: 'Add',
            colors: const GlassFabMenuColors(
              fabContainer: _a,
              fabContent: _b,
              closeContainer: _b,
              closeContent: _a,
              itemContainer: _a,
              itemContent: _b,
            ),
            items: [
              GlassFabMenuItem(
                icon: _icon(),
                label: 'Edit',
                onPressed: () => calls.add('edit'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(menu(expanded: false));
      await tester.tapAt(tester.getCenter(_named('Add')));
      await tester.pumpWidget(menu(expanded: true));
      await _frames(tester);
      await tester.tapAt(tester.getCenter(find.text('Edit')));
      await _frames(tester);
      expect(calls, isEmpty);
    });

    testWidgets('one side of a split button can be off', (tester) async {
      final calls = <String>[];
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          GlassSplitButton(
            leading: const [Text('Send')],
            leadingLabel: 'Send now',
            trailingLabel: 'Options',
            onLeadingPressed: null,
            checked: false,
            colors: GlassSplitButtonColors.family(container: _a, content: _b),
            onCheckedChanged: (_) => calls.add('options'),
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Send now')))
          .getSemanticsData();
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      await tester.tapAt(tester.getCenter(find.text('Send')));
      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Options')));
      await _frames(tester);
      expect(calls, ['options']);
      handle.dispose();
    });

    testWidgets('an open popover closes when it is turned off', (tester) async {
      final calls = <String>[];
      var enabled = true;
      var expanded = true;
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return GlassEnabled(
                enabled: enabled,
                child: GlassPopover(
                  expanded: expanded,
                  onExpandedChanged: (value) => setState(() {
                    calls.add('$value');
                    expanded = value;
                  }),
                  label: 'More',
                  colors: const GlassPopoverColors(
                    button: _a,
                    buttonContent: _b,
                    panel: _a,
                    panelContent: _b,
                  ),
                  icon: _icon(),
                  child: const SizedBox(width: 100, height: 60),
                ),
              );
            },
          ),
        ),
      );
      await _frames(tester);
      set(() => enabled = false);
      await _frames(tester);
      expect(calls, ['false']);
    });

    testWidgets('glass shrunk to nothing is gone for a screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final scale = AnimationController(vsync: tester, value: 1);
      await tester.pumpWidget(
        _app(
          GlassShrink(
            scale: scale,
            aboutEachCenter: true,
            child: GlassButton(
              onPressed: () {},
              containerColor: _a,
              contentColor: _b,
              child: const Text('Save'),
            ),
          ),
        ),
      );
      expect(find.semantics.byLabel('Save'), findsOne);
      scale.value = 0;
      await tester.pump();
      expect(find.semantics.byLabel('Save'), findsNothing);
      scale.value = 0.5;
      await tester.pump();
      expect(find.semantics.byLabel('Save'), findsOne);
      final render = tester.renderObject(find.byType(GlassShrink));
      await tester.pumpWidget(const SizedBox());
      expect(render.debugDisposed, isTrue);
      scale.dispose();
      handle.dispose();
    });

    test('a radial menu fits in every corner', () {
      for (final count in [3, 4, 5, 6]) {
        for (var x = 0.0; x <= 390; x += 13) {
          for (var y = 0.0; y <= 800; y += 16) {
            final arc = RadialArc.around(
              anchor: Offset(x, y),
              count: count,
              width: 390,
              topLimit: 24,
              height: 800,
            );
            for (final spot in arc.centers) {
              final why = '$count items at $x, $y: $spot';
              expect(spot.dx, inInclusiveRange(39.99, 350.01), reason: why);
              expect(spot.dy, inInclusiveRange(63.99, 760.01), reason: why);
            }
          }
        }
      }
    });

    test('a petal is drawn inside its paint bounds', () {
      for (final width in [40.0, 56.0, 90.0]) {
        for (final bulge in [0.0, 0.5, 1.0]) {
          final shape = GlassShapeData(
            center: Offset.zero,
            halfSize: Size(width / 2, 40),
            radii: const GlassCornerRadii(
              topLeft: 4,
              topRight: 4,
              bottomRight: 4,
              bottomLeft: 4,
            ),
            tint: const Color(0xFF000000),
            mergeRadius: 0,
            form: GlassForm.petal,
            bulge: bulge,
          );
          final path = shape.path;
          final bounds = glassPaintBounds([shape]);
          // Not from the path's own bounds, which count its control points.
          for (var y = -40.0; y <= 40; y++) {
            expect(path.contains(Offset(bounds.right, y)), isFalse);
            expect(path.contains(Offset(bounds.left, y)), isFalse);
          }
        }
      }
    });
  });
}

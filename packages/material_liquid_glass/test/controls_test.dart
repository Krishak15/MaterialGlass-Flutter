import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

const Color _a = Color(0xFFCDEDC5);
const Color _b = Color(0xFF7DBB72);

/// Hosts [builder] on tinted glass, since tests can't run the shader.
Future<void> _pump(
  WidgetTester tester,
  Widget Function(StateSetter setState) builder, {
  TextDirection direction = TextDirection.ltr,
  bool still = false,
}) {
  return tester.pumpWidget(
    WidgetsApp(
      color: _a,
      pageRouteBuilder: <T>(settings, page) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => page(context),
      ),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: Directionality(
            textDirection: direction,
            child: GlassScope(
              config: const GlassConfig(engine: GlassEngineKind.tint),
              backdrop: const SizedBox.expand(),
              child: Center(
                child: StatefulBuilder(
                  builder: (context, setState) => builder(setState),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('button', () {
    testWidgets('fits its content and taps', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        (_) => GlassButton(
          onPressed: () => taps++,
          icon: const GlassAddIcon(),
          containerColor: _a,
          contentColor: _b,
          child: const Text('Add'),
        ),
      );
      final size = tester.getSize(find.byType(GlassButton));
      expect(size.height, GlassButtonSize.medium.height);
      expect(size.width, lessThan(200));
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(
        tester.getSemantics(find.text('Add')),
        isSemantics(label: 'Add', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('cuts a long label instead of overflowing', (tester) async {
      await _pump(
        tester,
        (_) => SizedBox(
          width: 120,
          child: GlassButton(
            onPressed: () {},
            icon: const GlassAddIcon(),
            containerColor: _a,
            contentColor: _b,
            child: const Text('A label that is far too long'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(GlassButton)).width, 120);
    });
  });

  group('switch', () {
    Future<List<bool>> pump(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
    }) async {
      var on = false;
      final asked = <bool>[];
      await _pump(
        tester,
        direction: direction,
        (setState) => GlassSwitch(
          value: on,
          onChanged: (value) {
            asked.add(value);
            setState(() => on = value);
          },
          label: 'Wi-Fi',
          colors: const GlassSwitchColors(
            track: _a,
            thumb: _b,
            checkedTrack: _b,
            checkedThumb: _a,
          ),
        ),
      );
      return asked;
    }

    testWidgets('toggles with a tap and says so', (tester) async {
      final asked = await pump(tester);
      final glass = find.byType(GlassSwitch);
      expect(tester.getSize(glass), const Size(52, 48));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Wi-Fi')),
        isSemantics(label: 'Wi-Fi', hasToggledState: true, isToggled: false),
      );
      await tester.tap(glass);
      await tester.pumpAndSettle();
      await tester.tap(glass);
      await tester.pumpAndSettle();
      expect(asked, [true, false]);
    });

    testWidgets('follows a drag once for each side', (tester) async {
      final asked = await pump(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassSwitch)),
      );
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(const Offset(12, 0));
        await tester.pump();
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(asked, [true]);
    });

    testWidgets('turns on toward the left in right-to-left', (tester) async {
      final asked = await pump(tester, direction: TextDirection.rtl);
      await tester.drag(find.byType(GlassSwitch), const Offset(-40, 0));
      await tester.pumpAndSettle();
      expect(asked, [true]);
    });
  });

  group('segmented button', () {
    Future<List<String>> pump(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
    }) async {
      var selected = 'Day';
      final picked = <String>[];
      await _pump(
        tester,
        direction: direction,
        (setState) => GlassSegmentedButton<String>(
          segments: [
            for (final name in ['Day', 'Week', 'Month'])
              GlassSegment(value: name, child: Text(name)),
          ],
          selected: selected,
          onSelected: (value) {
            picked.add(value);
            setState(() => selected = value);
          },
          colors: const GlassSegmentedButtonColors(
            container: _a,
            content: _b,
            selectedContainer: _b,
            selectedContent: _a,
          ),
        ),
      );
      return picked;
    }

    testWidgets('gives every segment the same width', (tester) async {
      await pump(tester);
      double x(String name) => tester.getCenter(find.text(name)).dx;
      expect(x('Week') - x('Day'), closeTo(x('Month') - x('Week'), 0.01));
    });

    testWidgets('picks by tap, and only something new', (tester) async {
      final picked = await pump(tester);
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(picked, ['Month']);
      expect(
        tester.getSemantics(find.text('Month')),
        isSemantics(label: 'Month', isSelected: true, isButton: true),
      );
    });

    testWidgets('picks each segment a drag crosses', (tester) async {
      for (final direction in TextDirection.values) {
        final picked = await pump(tester, direction: direction);
        final finger = await tester.startGesture(
          tester.getCenter(find.text('Day')),
        );
        for (final name in ['Week', 'Month']) {
          await finger.moveTo(tester.getCenter(find.text(name)));
          await tester.pump();
        }
        await finger.up();
        await tester.pumpAndSettle();
        expect(picked, ['Week', 'Month'], reason: '$direction');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('slider', () {
    test('its pieces fill the width without overlapping', () {
      for (final fraction in [-1.0, 0.0, 0.01, 0.5, 1.0, 2.0]) {
        final [before, after, handle] = GlassSliderDefaults.pieces(
          200,
          fraction,
        );
        expect(handle.left, inInclusiveRange(0, 184));
        expect(before.width, greaterThanOrEqualTo(0));
        expect(after.width, greaterThanOrEqualTo(0));
        if (before.width > 0) expect(before.right, handle.left - 6);
        if (after.width > 0) {
          expect(after.left, handle.right + 6);
          expect(after.right, closeTo(200, 1e-9));
        }
      }
    });

    test('a track that runs out shrinks to a drop', () {
      Rect before(double left) =>
          GlassSliderDefaults.pieces(216, left / 200).first;
      expect(before(50).size, const Size(44, 24));
      expect(before(16).size, const Size(10, 10));
      expect(before(16).center.dy, 24);
      expect(before(6).isEmpty, isTrue);
    });

    test('a pull stretches it and speed draws the handle out', () {
      final [before, _, handle] = GlassSliderDefaults.pieces(
        216,
        1,
        stretch: 12,
      );
      expect(handle.right, 228);
      expect(before.left, 0);
      expect(before.right, handle.left - 6);
      expect(before.height, closeTo(24 * 0.8, 1e-9));
      final fast = GlassSliderDefaults.pieces(216, 0.5, trail: 10)[2];
      expect((fast.left, fast.right), (90, 116));
      expect(fast.height, closeTo(44 * 0.8, 1e-9));
    });

    Future<(List<double>, List<double>)> pump(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
      bool still = false,
    }) async {
      var value = 20.0;
      final changes = <double>[];
      final ends = <double>[];
      await _pump(
        tester,
        direction: direction,
        still: still,
        (setState) => SizedBox(
          width: 216,
          child: GlassSlider(
            value: value,
            min: 10,
            max: 30,
            onChanged: (next) {
              changes.add(next);
              setState(() => value = next);
            },
            onChangeEnd: ends.add,
            label: 'Volume',
            colors: const GlassSliderColors(
              active: _b,
              inactive: _a,
              handle: _b,
            ),
          ),
        ),
      );
      return (changes, ends);
    }

    testWidgets('jumps to a tap', (tester) async {
      final (changes, ends) = await pump(tester);
      final box = tester.getRect(find.byType(GlassSlider));
      await tester.tapAt(box.centerLeft + const Offset(8 + 50, 0));
      await tester.pumpAndSettle();
      expect(changes.single, closeTo(15, 1e-9));
      expect(ends, changes);
    });

    testWidgets('follows a drag and stops at its ends', (tester) async {
      for (final direction in TextDirection.values) {
        final (changes, ends) = await pump(tester, direction: direction);
        await tester.drag(find.byType(GlassSlider), const Offset(400, 0));
        await tester.pumpAndSettle();
        expect(changes.last, direction == TextDirection.ltr ? 30 : 10);
        expect(ends, [changes.last]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    Rect handle(WidgetTester tester) =>
        tester.getRect(find.byType(GlassShape).at(2));
    Rect box(WidgetTester tester) => tester.getRect(find.byType(GlassSlider));

    /// Drags at [speed] pixels per second and hands back the finger.
    Future<TestGesture> swipe(
      WidgetTester tester,
      double speed, {
      double from = 0,
      int frames = 10,
    }) async {
      final finger = await tester.startGesture(
        box(tester).center + Offset(from, 0),
      );
      for (var i = 1; i <= frames; i++) {
        final time = Duration(milliseconds: 8 * i);
        await finger.moveBy(Offset(speed * 0.008, 0), timeStamp: time);
        await tester.pump(const Duration(milliseconds: 8));
      }
      return finger;
    }

    Future<void> lift(TestGesture finger, {int frames = 10}) =>
        finger.up(timeStamp: Duration(milliseconds: 8 * frames));

    testWidgets('keeps its place under an off-center grab', (tester) async {
      final (changes, _) = await pump(tester);
      final finger = await tester.startGesture(
        box(tester).center + const Offset(12, 0),
      );
      final start = handle(tester).center.dx;
      await finger.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(handle(tester).center.dx, closeTo(start, 1));
      await tester.pumpAndSettle();
      expect(handle(tester).center.dx, closeTo(start + 20, 0.01));
      await finger.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(handle(tester).center.dx, closeTo(start + 30, 3));
      // One of the 20 values for each 10 of the 200 pixels.
      expect(changes.last, closeTo(23, 1e-6));
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('stays where a slow finger leaves it', (tester) async {
      final (changes, ends) = await pump(tester);
      final finger = await swipe(tester, 250, frames: 20);
      expect(changes.last, closeTo(24, 0.5));
      await lift(finger, frames: 20);
      await tester.pumpAndSettle();
      // The finger went 40 of the 200 pixels, and so did the value.
      expect(changes.last, closeTo(24, 1e-6));
      expect(ends, [changes.last]);
    });

    testWidgets('a flick carries on at the same speed', (tester) async {
      for (final direction in TextDirection.values) {
        final sign = direction == TextDirection.ltr ? 1 : -1;
        final (changes, ends) = await pump(tester, direction: direction);
        final finger = await swipe(tester, 500, from: -60, frames: 15);
        final left = changes.last;
        final before = handle(tester).center.dx;
        await lift(finger, frames: 15);
        expect(ends, isEmpty);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        // 16 ms at 500 is 8 pixels. No stop and no leap at the hand-over.
        expect(handle(tester).center.dx - before, inInclusiveRange(4, 12));
        await tester.pumpAndSettle();
        expect((changes.last - left) * sign, closeTo(5, 1.5));
        expect(ends, [changes.last]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a throw into the end stretches and comes back', (
      tester,
    ) async {
      final (changes, ends) = await pump(tester);
      final finger = await swipe(tester, 1500, frames: 6);
      await lift(finger, frames: 6);
      var most = 0.0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        most = math.max(most, handle(tester).right - box(tester).right);
      }
      expect(most, inInclusiveRange(3, 12));
      expect(handle(tester).right, closeTo(box(tester).right, 0.01));
      expect(changes.last, 30);
      expect(ends, [30]);
    });

    testWidgets('comes to rest inside at any speed', (tester) async {
      for (var speed = 300.0; speed < 1400; speed += 25) {
        final (changes, ends) = await pump(tester);
        await lift(await swipe(tester, speed));
        await tester.pumpAndSettle();
        final at = handle(tester).left - box(tester).left;
        expect(at, inInclusiveRange(0, 200.001), reason: 'at $speed');
        expect(at, closeTo((changes.last - 10) * 10, 0.01));
        expect(ends, [changes.last]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a pull past the start gives less and less', (tester) async {
      final (changes, ends) = await pump(tester);
      final finger = await tester.startGesture(box(tester).center);
      double past() => box(tester).left - handle(tester).left;
      await finger.moveBy(const Offset(-120, 0));
      await tester.pumpAndSettle();
      final near = past();
      await finger.moveBy(const Offset(-20, 0));
      await tester.pump();
      final further = past();
      await finger.moveBy(const Offset(-900, 0));
      await tester.pump();
      expect(near, greaterThan(0));
      expect(further, greaterThan(near));
      expect(further - near, lessThan(20));
      expect(past(), inInclusiveRange(further, 12));
      expect(changes.last, 10);
      await finger.up();
      expect(ends, [10]);
      await tester.pumpAndSettle();
      expect(past(), closeTo(0, 0.01));
    });

    testWidgets('a touch catches a throw', (tester) async {
      final (changes, ends) = await pump(tester);
      await lift(await swipe(tester, 700, from: -60, frames: 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final finger = await tester.startGesture(box(tester).centerLeft);
      await tester.pump();
      final caught = changes.last;
      expect(ends, [caught]);
      await tester.pump(const Duration(milliseconds: 80));
      expect(changes.last, caught);
      await finger.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('does without throw and stretch for less motion', (
      tester,
    ) async {
      final (changes, ends) = await pump(tester, still: true);
      final finger = await swipe(tester, 1000, frames: 5);
      final left = changes.last;
      await lift(finger, frames: 5);
      await tester.pump();
      expect((changes.last, ends.single), (left, left));
      final far = await tester.startGesture(handle(tester).center);
      await far.moveBy(const Offset(400, 0));
      await tester.pump();
      expect(handle(tester).right, box(tester).right);
      await far.up();
      await tester.pumpAndSettle();
    });

    testWidgets('steps for a screen reader', (tester) async {
      final (changes, _) = await pump(tester);
      final node = tester.getSemantics(find.byType(GlassSlider));
      expect(
        node,
        isSemantics(
          label: 'Volume',
          value: '50%',
          increasedValue: '60%',
          decreasedValue: '40%',
          isSlider: true,
        ),
      );
      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(changes.single, closeTo(22, 1e-9));
    });
  });

  group('search bar', () {
    test('the field starts behind the button and ends beside it', () {
      final closed = GlassSearchBarDefaults.arrange(
        openWidth: 300,
        expansion: 0,
      );
      expect(closed.size, const Size(56, 56));
      expect(closed.rects[0], closed.rects[1]);
      final open = GlassSearchBarDefaults.arrange(openWidth: 300, expansion: 1);
      expect(open.size, const Size(300, 56));
      expect(open.rects[0], const Rect.fromLTRB(64, 0, 300, 56));
    });

    Future<void> pump(
      WidgetTester tester, {
      required TextEditingController text,
      List<String>? changes,
      List<String>? submits,
      bool still = false,
    }) {
      var expanded = false;
      return _pump(
        tester,
        still: still,
        (setState) => GlassSearchBar(
          expanded: expanded,
          onExpandedChanged: (value) => setState(() => expanded = value),
          controller: text,
          onChanged: changes?.add,
          onSubmitted: submits?.add,
          colors: const GlassSearchBarColors(
            button: _a,
            buttonContent: _b,
            field: _a,
            text: _b,
            hint: _b,
          ),
        ),
      );
    }

    testWidgets('takes text with a screen reader on',
        (tester) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await pump(tester, text: text);
      await tester.tap(find.byType(GlassSearchBar));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true, hasEnabledState: true, isEnabled: true),
      );

      // Browsers tie their input to this node, so typing must not replace it.
      final node = tester.getSemantics(find.byType(EditableText)).id;
      await tester.enterText(find.byType(EditableText), 'moss');
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byType(EditableText)).id, node);
    });

    testWidgets('opens, takes text, clears and closes', (tester) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      final changes = <String>[];
      final submits = <String>[];
      await pump(tester, text: text, changes: changes, submits: submits);
      final bar = find.byType(GlassSearchBar);
      final field = find.byType(EditableText);
      bool focused() => tester.widget<EditableText>(field).focusNode.hasFocus;
      expect(tester.getSize(bar), const Size(56, 56));

      await tester.tap(bar);
      // Every frame on the way, so an overflow or a bad size would throw.
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(tester.getSize(bar).width, 360);
      expect(focused(), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.enterText(field, 'moss');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(submits, ['moss']);

      final box = tester.getRect(bar);
      await tester.tapAt(box.centerRight - const Offset(24, 0));
      await tester.pumpAndSettle();
      expect(text.text, '');
      expect(changes, ['moss', '']);
      expect(focused(), isTrue);

      await tester.enterText(field, 'fern');
      await tester.tapAt(box.centerLeft + const Offset(28, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(bar), const Size(56, 56));
      expect(focused(), isFalse);
      expect(text.text, 'fern');
    });

    testWidgets('opens at once with less motion', (tester) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await pump(tester, text: text, still: true);
      await tester.tap(find.byType(GlassSearchBar));
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(find.byType(GlassSearchBar)).width, 360);
    });
  });
}

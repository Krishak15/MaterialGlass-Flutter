import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_glass/material_glass.dart';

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

    Future<(List<double>, List<double>)> pump(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
    }) async {
      var value = 20.0;
      final changes = <double>[];
      final ends = <double>[];
      await _pump(
        tester,
        direction: direction,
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

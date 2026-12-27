import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/shared/component_geometry.dart';

const Color _a = Color(0xFFCDEDC5);
const Color _b = Color(0xFF7DBB72);

/// [child] in the middle of this much room, in the plain look.
Widget _room(
  Widget child, {
  double width = 328,
  double height = 600,
  TextDirection direction = TextDirection.ltr,
}) {
  return MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: direction,
      child: GlassScope(
        config: const GlassConfig(engine: GlassEngineKind.tint),
        backdrop: const SizedBox(),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            height: height,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

Matcher _says(String first, [String second = '']) => isA<FlutterError>().having(
  (error) => error.toString(),
  'message',
  allOf(contains(first), contains(second)),
);

/// Pumps [widget] and expects one error, with all of [parts] in its report.
Future<void> _reports(
  WidgetTester tester,
  Widget widget,
  List<String> parts,
) async {
  final reports = <String>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) =>
      // One line, wherever the report wraps.
      reports.add(details.toString().replaceAll(RegExp(r'\s+'), ' '));
  await tester.pumpWidget(widget);
  await tester.pumpAndSettle();
  FlutterError.onError = before;
  expect(reports, hasLength(1));
  for (final part in parts) {
    expect(reports.single, contains(part));
  }
}

Widget _toolbar({
  int items = 3,
  int selected = 0,
  bool showFab = true,
  List<int>? picked,
}) {
  return GlassFloatingToolbar(
    items: [
      for (var i = 0; i < items; i++)
        GlassToolbarItem(icon: Text('$i'), label: '$i'),
    ],
    selectedIndex: selected,
    onSelected: (index) => picked?.add(index),
    showFab: showFab,
    onFabPressed: () {},
    colors: const GlassToolbarColors(
      container: _a,
      content: _b,
      selectedContainer: _b,
      selectedContent: _a,
      fabContainer: _b,
      fabContent: _a,
    ),
  );
}

Widget _group(List<String> labels) => GlassButtonGroup(
  checked: List.filled(labels.length, false),
  onCheckedChanged: (_, _) {},
  itemBuilder: (_, index) => Text(labels[index]),
  colors: const GlassButtonGroupColors(
    container: _a,
    content: _b,
    checkedContainer: _b,
    checkedContent: _a,
  ),
);

Widget _segmented(List<String> labels) => GlassSegmentedButton<String>(
  segments: [
    for (final label in labels) GlassSegment(value: label, child: Text(label)),
  ],
  selected: labels.firstOrNull ?? '',
  onSelected: (_) {},
  colors: const GlassSegmentedButtonColors(
    container: _a,
    content: _b,
    selectedContainer: _b,
    selectedContent: _a,
  ),
);

Widget _menu(int items, {bool expanded = true, String label = 'Item'}) {
  return GlassFabMenu(
    expanded: expanded,
    onExpandedChanged: (_) {},
    items: [
      for (var i = 0; i < items; i++)
        GlassFabMenuItem(
          icon: const SizedBox(),
          label: '$label $i',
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
}

Widget _media({bool playing = true}) => GlassMediaControls(
  playing: playing,
  onPlayingChanged: (_) {},
  onReplay: () {},
  onForward: () {},
  colors: const GlassMediaControlsColors(
    sideContainer: _a,
    pausedContainer: _a,
    playingContainer: _b,
  ),
  replayIcon: const Text('replay'),
  playIcon: const SizedBox(),
  pauseIcon: const SizedBox(),
  forwardIcon: const SizedBox(),
);

Rect _closeButton(WidgetTester tester) =>
    tester.getRect(find.byType(GlassShape).last);

void main() {
  group('toolbar', () {
    testWidgets('is as wide as widthFor says', (tester) async {
      for (final showFab in [true, false]) {
        for (var items = 1; items <= 6; items++) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _room(_toolbar(items: items, showFab: showFab), width: 700),
          );
          expect(
            tester.getSize(find.byType(GlassFloatingToolbar)).width,
            GlassFloatingToolbarDefaults.widthFor(items, withFab: showFab),
          );
        }
      }
    });

    testWidgets('reports more items than fit', (tester) async {
      await tester.pumpWidget(_room(_toolbar(items: 4)));
      expect(tester.takeException(), isNull);
      await _reports(tester, _room(_toolbar(items: 5)), [
        'overflowed by 8.0 pixels on the right',
        'has 5 items',
      ]);
    });

    testWidgets('needs no room for a FAB that is tucked in', (tester) async {
      await tester.pumpWidget(_room(_toolbar(items: 5, showFab: false)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('says what is wrong with its items', (tester) async {
      await tester.pumpWidget(_room(_toolbar(items: 0)));
      expect(tester.takeException(), _says('has no items'));
      for (final selected in [-1, 3]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_room(_toolbar(selected: selected)));
        expect(tester.takeException(), _says('selectedIndex is $selected'));
      }
    });

    testWidgets('can lose items along with the selection', (tester) async {
      await tester.pumpWidget(_room(_toolbar(items: 4, selected: 3)));
      await tester.pumpWidget(_room(_toolbar(items: 2, selected: 1)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(GlassFloatingToolbar)).width,
        GlassFloatingToolbarDefaults.widthFor(2),
      );
    });
  });

  group('button group', () {
    testWidgets('reports labels that need too much width', (tester) async {
      await tester.pumpWidget(_room(_group(['Day', 'Week'])));
      expect(tester.takeException(), isNull);
      await _reports(tester, _room(_group(List.filled(5, 'Wednesday'))), [
        'on the right',
        'GlassButtonGroup has 5 buttons',
      ]);
    });

    test('a wide group with one long label still fits its room', () {
      final group = ComponentGeometry.buttonGroup(
        natural: [200, 50, 50],
        press: [0, 0, 0],
        height: 56,
        gap: 4,
        minWidth: 328,
      );
      expect(group.size.width, closeTo(328, 1e-9));
      expect([for (final rect in group.rects) rect.width], [200, 60, 60]);
    });
  });

  testWidgets('split button reports a label that needs too much width', (
    tester,
  ) async {
    await _reports(
      tester,
      _room(
        GlassSplitButton(
          onLeadingPressed: () {},
          checked: false,
          onCheckedChanged: (_) {},
          leading: const [Text('Send this very long message now')],
          colors: GlassSplitButtonColors.family(container: _a, content: _b),
        ),
      ),
      ['on the right', 'GlassSplitButton'],
    );
  });

  group('segmented button', () {
    testWidgets('cuts text short and reports it', (tester) async {
      await tester.pumpWidget(_room(_segmented(['Day', 'Week', 'Month'])));
      expect(tester.takeException(), isNull);
      await _reports(
        tester,
        _room(_segmented([for (var i = 0; i < 5; i++) 'Wednesday $i'])),
        ['on the right', 'GlassSegmentedButton has 5 segments'],
      );
      expect(
        tester
            .renderObject<RenderBox>(find.byType(GlassSegmentedButton<String>))
            .size
            .width,
        328,
      );
    });

    testWidgets('says so when it is empty', (tester) async {
      await tester.pumpWidget(_room(_segmented([])));
      expect(tester.takeException(), _says('has no segments'));
    });
  });

  group('FAB menu', () {
    testWidgets('keeps the close button beside a long label', (tester) async {
      await tester.pumpWidget(
        _room(_menu(2, label: 'A label that is much too long to fit in here')),
      );
      expect(tester.takeException(), isNull);
      expect(_closeButton(tester).right, 328);
      expect(tester.getRect(find.textContaining('0')).right, lessThan(328));
      expect(tester.getRect(find.textContaining('0')).left, greaterThan(0));
    });

    testWidgets('keeps the close button with too little height', (
      tester,
    ) async {
      await tester.pumpWidget(_room(_menu(6, expanded: false), height: 300));
      expect(tester.takeException(), isNull);
      await _reports(tester, _room(_menu(6), height: 300), [
        'on the top',
        'GlassFabMenu has 6 items',
      ]);
      await tester.pumpAndSettle();
      final close = _closeButton(tester);
      expect(close.top, greaterThan(0));
      expect(close.bottom, lessThanOrEqualTo(300));
      // The nearest items still take a touch where they are drawn.
      expect(tester.getRect(find.text('Item 0')).bottom, lessThan(close.top));
    });

    testWidgets('says how many items it can show', (tester) async {
      await tester.pumpWidget(_room(_menu(7)));
      expect(tester.takeException(), _says('has 7 items', 'no more than 6'));
    });
  });

  group('radial menu', () {
    Future<GlassRadialMenuController> open(
      WidgetTester tester,
      List<GlassRadialMenuItem> items,
    ) async {
      final controller = GlassRadialMenuController(vsync: tester, items: items);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _room(
          Stack(
            fit: StackFit.expand,
            children: [
              GlassRadialMenuSource(
                controller: controller,
                liftKey: 0,
                child: const SizedBox.expand(),
              ),
              GlassRadialMenu(
                controller: controller,
                colors: const GlassRadialMenuColors(
                  container: _a,
                  content: _b,
                  selectedContainer: _b,
                  selectedContent: _a,
                  anchor: _a,
                ),
              ),
            ],
          ),
        ),
      );
      return controller;
    }

    List<GlassRadialMenuItem> items(int count, List<String> ran, String name) =>
        [
          for (var i = 0; i < count; i++)
            GlassRadialMenuItem(
              icon: Text('$i'),
              label: '$i',
              onPressed: () => ran.add('$name $i'),
            ),
        ];

    testWidgets('keeps what it opened with when items go away', (tester) async {
      final ran = <String>[];
      final controller = await open(tester, items(5, ran, 'old'));
      final finger = await tester.startGesture(const Offset(164, 300));
      await tester.pump(const Duration(seconds: 1));
      controller.items = items(2, ran, 'new');
      // Straight up is the middle one of five.
      await finger.moveBy(const Offset(0, -88));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.selected, 2);
      await finger.up();
      await tester.pumpAndSettle();
      expect(ran, ['old 2']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('runs the newest callback of the same items', (tester) async {
      final ran = <String>[];
      final controller = await open(tester, items(5, ran, 'old'));
      final finger = await tester.startGesture(const Offset(164, 300));
      await tester.pump(const Duration(seconds: 1));
      controller.items = items(5, ran, 'new');
      await finger.moveBy(const Offset(0, -88));
      await finger.up();
      await tester.pumpAndSettle();
      expect(ran, ['new 2']);
    });

    testWidgets('runs what it shows when items trade places', (tester) async {
      final ran = <String>[];
      final controller = await open(tester, items(5, ran, 'old'));
      final finger = await tester.startGesture(const Offset(164, 300));
      await tester.pump(const Duration(seconds: 1));
      controller.items = items(5, ran, 'new').reversed.toList()
        ..insert(0, controller.items.last)
        ..removeLast();
      await finger.moveBy(const Offset(0, -88));
      await finger.up();
      await tester.pumpAndSettle();
      expect(ran, ['old 2']);
    });

    testWidgets('says how many items it can show', (tester) async {
      await open(tester, items(7, [], ''));
      final finger = await tester.startGesture(const Offset(164, 300));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), _says('has 7 items', 'no more than 6'));
      await finger.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('media controls report too little width', (tester) async {
    Widget controls({required bool playing}) =>
        _room(_media(playing: playing), width: 240);
    await tester.pumpWidget(controls(playing: false));
    expect(tester.takeException(), isNull);
    await _reports(tester, controls(playing: true), [
      'overflowed by 32 pixels on the right',
      'needs 272',
    ]);
    await tester.pumpAndSettle();
  });

  testWidgets('slider says when its value is not a number', (tester) async {
    await tester.pumpWidget(
      _room(
        GlassSlider(
          value: double.nan,
          onChanged: (_) {},
          label: 'Position',
          colors: const GlassSliderColors(active: _a, inactive: _b, handle: _b),
        ),
      ),
    );
    expect(tester.takeException(), _says('not a number'));
  });

  testWidgets('an open search bar reports no room for text', (tester) async {
    Widget bar({required double width, bool expanded = true}) => _room(
      GlassSearchBar(
        expanded: expanded,
        onExpandedChanged: (_) {},
        colors: const GlassSearchBarColors(
          button: _a,
          buttonContent: _b,
          field: _a,
          text: _b,
          hint: _b,
        ),
      ),
      width: width,
    );
    await tester.pumpWidget(bar(width: 100, expanded: false));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(bar(width: GlassSearchBarDefaults.minWidth));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await _reports(tester, bar(width: 100), [
      'on the right',
      'no room for text',
    ]);
  });

  group('no false alarm', () {
    testWidgets('without any room, as in a closed panel', (tester) async {
      for (final child in [
        _toolbar(),
        _group(['Day', 'Week']),
        _segmented(['Day', 'Week']),
        _menu(3),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_room(child, width: 0));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('when a wide button squeezes a narrow one', (tester) async {
      final group = _group(['A label that is really quite long no', 'B']);
      await tester.pumpWidget(_room(group, width: 700));
      expect(tester.takeException(), isNull);
      final finger = await tester.startGesture(
        tester.getCenter(find.textContaining('A label')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('while the parent grows along', (tester) async {
      Widget search(bool expanded) => IntrinsicWidth(
        child: GlassSearchBar(
          expanded: expanded,
          onExpandedChanged: (_) {},
          colors: const GlassSearchBarColors(
            button: _a,
            buttonContent: _b,
            field: _a,
            text: _b,
            hint: _b,
          ),
        ),
      );
      Widget toolbar(bool showFab) =>
          IntrinsicWidth(child: _toolbar(showFab: showFab));
      for (final build in [search, toolbar]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_room(build(false), width: 700));
        await tester.pumpWidget(_room(build(true), width: 700));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(tester.getSize(find.byType(GlassFloatingToolbar)).width, 240);
    });

    testWidgets('while an animated parent catches up', (tester) async {
      Widget panel(Widget child, {double? width, double? height}) => _room(
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          width: width,
          height: height,
          child: child,
        ),
        width: 700,
      );
      final cases = [
        (
          panel(_media(playing: false), width: 128),
          panel(_media(), width: 272),
        ),
        (
          panel(_toolbar(showFab: false), width: 176),
          panel(_toolbar(), width: 240),
        ),
        (
          panel(_menu(3, expanded: false), height: 80),
          panel(_menu(3), height: 400),
        ),
      ];
      for (final (before, after) in cases) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(before);
        await tester.pumpWidget(after);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('when just the open FAB menu fits', (tester) async {
      // Three items and the close button. The closed FAB is 24 bigger.
      await tester.pumpWidget(_room(_menu(3), height: 240));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_closeButton(tester).bottom, 240);
      expect(tester.getRect(find.byType(GlassShape).at(2)).top, 0);
    });
  });

  testWidgets('right to left keeps the start on screen', (tester) async {
    await _reports(
      tester,
      _room(_toolbar(items: 7), direction: TextDirection.rtl),
      ['on the left', 'has 7 items'],
    );
    final first = tester.getRect(find.text('0'));
    expect(first.right, lessThan(328));
    expect(first.left, greaterThan(250));
    // It takes a touch there too.
    expect(find.text('0').hitTestable(), findsOneWidget);
  });

  testWidgets('right to left sits at the start of a wide room', (tester) async {
    Widget wide(Widget child) => _room(
      SizedBox(width: 600, child: child),
      width: 600,
      direction: TextDirection.rtl,
    );
    await tester.pumpWidget(wide(_media()));
    expect(tester.getRect(find.byType(GlassShape).first).right, 600);

    GlassSearchBar search(bool expanded) => GlassSearchBar(
      expanded: expanded,
      onExpandedChanged: (_) {},
      maxWidth: 300,
      colors: const GlassSearchBarColors(
        button: _a,
        buttonContent: _b,
        field: _a,
        text: _b,
        hint: _b,
      ),
    );
    // The button stays where it is while the field comes out.
    await tester.pumpWidget(wide(search(false)));
    expect(_closeButton(tester).right, 600);
    await tester.pumpWidget(wide(search(true)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      expect(_closeButton(tester).right, 600);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('media controls have an intrinsic size', (tester) async {
    await tester.pumpWidget(_room(IntrinsicWidth(child: _media())));
    expect(tester.getSize(find.byType(GlassMediaControls)).width, 272);
    await tester.pumpWidget(_room(IntrinsicHeight(child: _media())));
    expect(tester.getSize(find.byType(GlassMediaControls)).height, 96);
  });

  group('items that go away under a finger', () {
    testWidgets('button group', (tester) async {
      await tester.pumpWidget(_room(_group(['a', 'b', 'c'])));
      final finger = await tester.startGesture(
        tester.getCenter(find.text('c')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(_room(_group(['a', 'b'])));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('toolbar', (tester) async {
      final picked = <int>[];
      Widget bar(int items) => _room(_toolbar(items: items, picked: picked));
      await tester.pumpWidget(bar(4));
      final finger = await tester.startGesture(
        tester.getCenter(find.text('3')),
      );
      await finger.moveBy(const Offset(12, 0));
      await finger.moveBy(const Offset(12, 0));
      await tester.pumpWidget(bar(2));
      await finger.up();
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
    });
  });
}

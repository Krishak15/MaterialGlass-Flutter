import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/shared/glass_pane.dart';
import 'package:material_liquid_glass/src/widgets/glass_scope.dart';

const Color _light = Color(0xFFCDEDC5);
const Color _dark = Color(0xFF10380B);
const GlassDialogColors _colors = GlassDialogColors(
  panel: _light,
  panelContent: _dark,
  action: _dark,
  actionContent: _light,
);

late BuildContext _page;
final GlobalKey _button = GlobalKey();

/// An 800 by 600 screen, in the plain look.
Widget _app({
  Widget? child,
  double textScale = 1,
  bool stillness = false,
  Alignment alignment = Alignment.bottomRight,
  GlassEngineKind engine = GlassEngineKind.tint,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: stillness,
    ),
    child: child!,
  ),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: GlassScope(
    config: GlassConfig(engine: engine),
    backdrop: const SizedBox(),
    child: Builder(
      builder: (context) {
        _page = context;
        return Align(
          alignment: alignment,
          child: child ?? SizedBox(key: _button, width: 56, height: 56),
        );
      },
    ),
  ),
);

Finder get _panels => find.byType(GlassShape);

/// Where the pane is, on its way or not.
Rect _pane(WidgetTester tester) => tester.getRect(_panels.first);

/// To a tenth, as a move leaves rounding errors.
Size _sizeOf(Rect pane) =>
    Size((pane.width * 10).round() / 10, (pane.height * 10).round() / 10);

/// Lets [time] go by in frames.
Future<void> _run(WidgetTester tester, Duration time) async {
  const frame = Duration(milliseconds: 16);
  for (var at = Duration.zero; at < time; at += frame) {
    await tester.pump(frame);
  }
}

/// Where the pane is in each frame until it is still.
Future<List<Rect>> _way(WidgetTester tester) async {
  final way = <Rect>[];
  await tester.pump();
  for (var i = 0; i < 90 && _panels.evaluate().isNotEmpty; i++) {
    way.add(_pane(tester));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return way;
}

void main() {
  group('showGlassDialog', () {
    Future<bool?> ask({
      bool dismissible = true,
      List<GlassDialogAction<bool>>? actions,
      String message = 'You can’t undo this.',
    }) => showGlassDialog<bool>(
      context: _page,
      colors: _colors,
      title: 'Delete photo?',
      message: message,
      dismissible: dismissible,
      actions:
          actions ??
          const [
            GlassDialogAction(label: 'Cancel', value: false),
            GlassDialogAction(
              label: 'Delete',
              value: true,
              kind: GlassDialogActionKind.destructive,
            ),
          ],
    );

    testWidgets('makes room for the keyboard, open or not', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app());
      ask();
      await tester.pumpAndSettle();
      expect(_pane(tester).center.dy, 300);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      expect(_pane(tester).center.dy, 200);
    });

    testWidgets('answers with the value of its action', (tester) async {
      await tester.pumpWidget(_app());
      bool? answer;
      ask().then((value) => answer = value);
      await tester.pumpAndSettle();
      expect(_pane(tester).center, const Offset(400, 300));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
      expect(_panels, findsNothing);
    });

    testWidgets('two quick taps close only the dialog', (tester) async {
      await tester.pumpWidget(_app());
      ask();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.tap(find.text('Cancel'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(_button), findsOneWidget);
    });

    testWidgets('closes on a tap outside and on Escape', (tester) async {
      await tester.pumpWidget(_app());
      for (final close in <Future<void> Function()>[
        () => tester.tapAt(const Offset(10, 10)),
        () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      ]) {
        var closed = false;
        ask().then((value) => closed = value == null);
        await tester.pumpAndSettle();
        await close();
        await tester.pumpAndSettle();
        expect(closed, isTrue);
      }
    });

    testWidgets('stays if it is not dismissible', (tester) async {
      await tester.pumpWidget(_app());
      ask(dismissible: false);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('grows in its place, in one shape', (tester) async {
      await tester.pumpWidget(_app());
      ask();
      final way = await _way(tester);
      expect(way.first.width, lessThan(0.9 * way.last.width));
      for (final pane in way) {
        expect((pane.center - const Offset(400, 300)).distance, lessThan(1));
        expect(
          pane.width / pane.height,
          moreOrLessEquals(way.last.width / way.last.height, epsilon: 0.01),
        );
      }
    });

    testWidgets('lines its text up at the start without an icon', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      ask(message: 'Short');
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Short')).textAlign,
        TextAlign.start,
      );
    });

    testWidgets('stacks buttons whose labels are long', (tester) async {
      await tester.pumpWidget(_app());
      ask(
        actions: const [
          GlassDialogAction(label: 'Keep it for thirty days'),
          GlassDialogAction(label: 'Delete it right now'),
        ],
      );
      await tester.pumpAndSettle();
      final keep = tester.getCenter(find.text('Keep it for thirty days'));
      final delete = tester.getCenter(find.text('Delete it right now'));
      expect(keep.dx, delete.dx);
      expect(delete.dy, lessThan(keep.dy));
    });

    testWidgets('scrolls a long text at a large size', (tester) async {
      await tester.pumpWidget(_app(textScale: 2.5));
      ask(message: 'Many words. ' * 80);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_pane(tester).height, lessThanOrEqualTo(600 - 48));
      expect(find.text('Delete').hitTestable(), findsOneWidget);
    });

    testWidgets('is there at once with reduced motion', (tester) async {
      await tester.pumpWidget(_app(stillness: true));
      ask();
      await tester.pump();
      await tester.pump();
      expect(_pane(tester).center, const Offset(400, 300));
    });
  });

  group('showGlassBottomSheet', () {
    Future<String?> sheet({
      List<double> stops = const [],
      bool dismissible = true,
      Widget content = const SizedBox(height: 200, child: Text('Inside')),
    }) => showGlassBottomSheet<String>(
      context: _page,
      label: 'Filters',
      panelColor: _light,
      contentColor: _dark,
      stops: stops,
      dismissible: dismissible,
      builder: (context) => content,
    );

    testWidgets('is as high as its content', (tester) async {
      await tester.pumpWidget(_app());
      sheet();
      await tester.pumpAndSettle();
      expect(_pane(tester).height, 224);
      expect(_pane(tester).bottom, 592);
      expect(_pane(tester).width, 560);
    });

    testWidgets('slides up from under the screen, in one shape', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      sheet();
      final way = await _way(tester);
      expect(way.first.top, greaterThanOrEqualTo(600));
      for (final pane in way) {
        expect(_sizeOf(pane), _sizeOf(way.last));
        expect(pane.left, closeTo(way.last.left, 0.1));
      }
      Navigator.of(_page).pop();
      final back = await _way(tester);
      expect(back.last.top, greaterThan(590));
      expect(back.map(_sizeOf).toSet(), {_sizeOf(way.last)});
      await tester.pumpAndSettle();
    });

    testWidgets('goes on as fast as it was thrown', (tester) async {
      Future<double> leftAfter(double speed) async {
        await tester.pumpWidget(_app());
        sheet();
        await tester.pumpAndSettle();
        await tester.fling(find.text('Inside'), const Offset(0, 60), speed);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final top = _pane(tester).top;
        await tester.pumpAndSettle();
        expect(_panels, findsNothing);
        return top;
      }

      final slow = await leftAfter(900);
      expect(await leftAfter(4000), greaterThan(slow + 20));
    });

    testWidgets('closes when it is pulled down far', (tester) async {
      await tester.pumpWidget(_app());
      var closed = false;
      sheet().then((_) => closed = true);
      await tester.pumpAndSettle();
      await tester.timedDrag(
        find.text('Inside'),
        const Offset(0, 30),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(_pane(tester).bottom, 592);
      await tester.timedDrag(
        find.text('Inside'),
        const Offset(0, 150),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(_panels, findsNothing);
    });

    testWidgets('a finger on it closes nothing but the sheet', (tester) async {
      for (final leaves in [
        () => Navigator.of(_page).pop(),
        () => Navigator.of(_page).push(
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Text('New')),
        ),
      ]) {
        await tester.pumpWidget(_app(child: const Text('Page')));
        Navigator.of(_page).push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const Text('Second'),
          ),
        );
        await tester.pumpAndSettle();
        sheet();
        await tester.pumpAndSettle();
        final finger = await tester.startGesture(_pane(tester).center);
        for (var i = 0; i < 9; i++) {
          await finger.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        leaves();
        await tester.pumpAndSettle();
        expect(find.text('Second', skipOffstage: false), findsOneWidget);
        final pushed = find.text('New').evaluate().isNotEmpty;
        expect(
          find.text('Inside', skipOffstage: false).evaluate(),
          hasLength(pushed ? 1 : 0),
        );
        await finger.up();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('leaves the screen also if it was still opening', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      for (final frames in [1, 4, 8, 14]) {
        sheet();
        await _run(tester, Duration(milliseconds: 16 * frames));
        Navigator.of(_page).pop();
        final way = await _way(tester);
        expect(way.last.top, greaterThan(590), reason: '$frames');
      }
    });

    testWidgets('glass that is asked for from a painted button is real', (
      tester,
    ) async {
      late BuildContext inside;
      await tester.pumpWidget(_app(engine: GlassEngineKind.frosted));
      sheet(
        content: Builder(
          builder: (context) {
            inside = context;
            return const SizedBox(height: 200);
          },
        ),
      );
      await tester.pumpAndSettle();
      final real = GlassScopeData.of(_page).config;
      expect(GlassScopeData.of(inside).config, isNot(same(real)));
      showGlassToast(
        context: inside,
        message: 'On top',
        panelColor: _light,
        contentColor: _dark,
      );
      await _run(tester, const Duration(seconds: 1));
      final glass = tester.element(find.byType(GlassPane).last);
      expect(GlassScopeData.of(glass).config, same(real));
      expect(GlassScopeData.of(glass).real, isNull);
      await _run(tester, const Duration(seconds: 6));
    });

    testWidgets('comes back if it is not dismissible', (tester) async {
      await tester.pumpWidget(_app());
      sheet(dismissible: false);
      await tester.pumpAndSettle();
      await tester.fling(find.text('Inside'), const Offset(0, 150), 2000);
      await tester.pumpAndSettle();
      expect(_pane(tester).bottom, 592);
    });

    testWidgets('rests at its stops', (tester) async {
      await tester.pumpWidget(_app());
      sheet(stops: const [0.9, 0.4], content: const Text('Inside'));
      await tester.pumpAndSettle();
      expect(_pane(tester).height, closeTo(0.4 * 592, 1));
      final grip = _pane(tester).topCenter + const Offset(0, 12);
      await tester.timedDragFrom(
        grip,
        const Offset(0, -200),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(_pane(tester).height, closeTo(0.9 * 592, 1));
      expect(_pane(tester).bottom, closeTo(592, 1));
    });

    testWidgets('a list in it scrolls', (tester) async {
      await tester.pumpWidget(_app());
      sheet(
        stops: const [0.5],
        content: ListView(
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 40, child: Text('Row $i')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Row 2'), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(find.text('Row 0').hitTestable(), findsNothing);
      expect(_pane(tester).height, closeTo(0.5 * 592, 1));
    });

    testWidgets('a screen reader can change its height', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      sheet(stops: const [0.4, 0.9], content: const Text('Inside'));
      await tester.pumpAndSettle();
      final handle = find.semantics.byAction(SemanticsAction.increase);
      expect(handle, findsOne);
      tester.semantics.increase(handle);
      await tester.pumpAndSettle();
      expect(_pane(tester).height, closeTo(0.9 * 592, 1));
      semantics.dispose();
    });
  });

  group('showGlassToast', () {
    GlassToast toast({
      String message = 'Photo deleted',
      VoidCallback? onUndo,
      GlassToastSide side = GlassToastSide.top,
    }) => showGlassToast(
      context: _page,
      message: message,
      panelColor: _light,
      contentColor: _dark,
      actionLabel: onUndo == null ? null : 'Undo',
      onAction: onUndo,
      side: side,
    );

    testWidgets('comes, and goes by itself', (tester) async {
      await tester.pumpWidget(_app());
      var gone = false;
      toast().closed.then((_) => gone = true);
      await tester.pump();
      await _run(tester, const Duration(seconds: 2));
      expect(_pane(tester).top, closeTo(12, 0.5));
      expect(_pane(tester).center.dx, closeTo(400, 0.5));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(gone, isTrue);
      expect(find.text('Photo deleted'), findsNothing);
    });

    testWidgets('drops in as a bead and then widens', (tester) async {
      await tester.pumpWidget(_app());
      toast();
      final way = await _way(tester);
      expect(way.first.bottom, lessThanOrEqualTo(0));
      expect(way.first.width, 52);
      for (final pane in way) {
        expect(pane.height, closeTo(52, 0.1));
        expect(pane.center.dx, closeTo(400, 0.5));
        // Never wide where it is still coming in.
        if (pane.top < -14) expect(pane.width, closeTo(52, 0.1));
      }
      expect(way.last.width, greaterThan(100));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('its action runs once and closes it', (tester) async {
      await tester.pumpWidget(_app());
      var undone = 0;
      toast(onUndo: () => undone++, side: GlassToastSide.bottom);
      await tester.pump();
      await _run(tester, const Duration(seconds: 2));
      expect(_pane(tester).bottom, closeTo(588, 0.5));
      await tester.tap(find.text('Undo'));
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('a new one takes the place of the old one', (tester) async {
      await tester.pumpWidget(_app());
      toast(message: 'One');
      await tester.pump();
      await _run(tester, const Duration(seconds: 1));
      toast(message: 'Two');
      await tester.pump();
      await _run(tester, const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('One'), findsNothing);
      expect(find.text('Two'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('a swipe sends it back', (tester) async {
      await tester.pumpWidget(_app());
      toast();
      await tester.pump();
      await _run(tester, const Duration(seconds: 1));
      await tester.drag(find.text('Photo deleted'), const Offset(0, -60));
      await tester.pump();
      await _run(tester, const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Photo deleted'), findsNothing);
    });

    testWidgets('leaves the rest of the screen alone', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: 56, height: 56),
          ),
        ),
      );
      toast();
      await tester.pump();
      await _run(tester, const Duration(seconds: 1));
      await tester.tapAt(const Offset(780, 580));
      expect(taps, 1);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('stays while a mouse is over it, also after a click', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      toast();
      await _run(tester, const Duration(seconds: 1));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.text('Photo deleted')),
      );
      await _run(tester, const Duration(seconds: 6));
      expect(_panels, findsOneWidget);
      await mouse.down(tester.getCenter(find.text('Photo deleted')));
      await mouse.up();
      await _run(tester, const Duration(seconds: 6));
      expect(_panels, findsOneWidget);
      await mouse.moveTo(const Offset(5, 500));
      await _run(tester, const Duration(seconds: 6));
      expect(_panels, findsNothing);
      await mouse.removePointer();
    });

    testWidgets('a screen reader reads its message out', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      toast();
      await _run(tester, const Duration(seconds: 1));
      final live = tester.getSemantics(find.text('Photo deleted'));
      expect(live.label, 'Photo deleted');
      expect(live.flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
      await _run(tester, const Duration(seconds: 6));
    });

    testWidgets('a wide action goes below the message', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(textScale: 2));
      showGlassToast(
        context: _page,
        message: 'Saved',
        actionLabel: 'View all',
        icon: const SizedBox(width: 22, height: 22),
        panelColor: _light,
        contentColor: _dark,
      );
      await _run(tester, const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final message = tester.getRect(find.text('Saved'));
      final action = tester.getRect(find.text('View all'));
      expect(action.top, greaterThanOrEqualTo(message.bottom));
      expect(_pane(tester).expandToInclude(action), _pane(tester));
      await _run(tester, const Duration(seconds: 6));
    });

    testWidgets('can be taken away at once', (tester) async {
      await tester.pumpWidget(_app());
      for (final frames in [0, 1, 60]) {
        var gone = false;
        final shown = toast()..closed.then((_) => gone = true);
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        shown
          ..remove()
          ..remove();
        await tester.pump();
        await tester.pump();
        expect(find.text('Photo deleted'), findsNothing, reason: '$frames');
        expect(gone, isTrue);
        shown.close();
        await tester.pump();
      }
    });

    testWidgets('goes along with its screen', (tester) async {
      await tester.pumpWidget(_app());
      toast();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('GlassToolPanel', () {
    Widget panel(
      int? selected, {
      double bar = 400,
      bool stillness = false,
      Widget Function(int item)? tools,
    }) => _app(
      stillness: stillness,
      child: GlassToolPanel(
        selected: selected,
        label: 'Tools',
        panelColor: _light,
        contentColor: _dark,
        builder: (context, item) =>
            tools?.call(item) ??
            SizedBox(
              height: 80.0 + 40 * item,
              child: Center(
                child: GlassIconButton(
                  onPressed: () {},
                  icon: const SizedBox(),
                  label: 'Tool $item',
                  containerColor: _light,
                  contentColor: _dark,
                ),
              ),
            ),
        bar: SizedBox(width: bar, height: 64),
      ),
    );

    testWidgets('opens, takes on a new size, and closes', (tester) async {
      await tester.pumpWidget(panel(null));
      expect(_panels, findsNothing);
      await tester.pumpWidget(panel(1));
      await tester.pumpAndSettle();
      final first = _pane(tester);
      expect(first.bottom, 600 - 64 - 8);
      await tester.pumpWidget(panel(null));
      final way = await _way(tester);
      expect(way.map(_sizeOf).toSet(), {_sizeOf(first)});
      expect(way.last.top, greaterThan(first.bottom - 10));
      await tester.pumpWidget(panel(1));
      await tester.pumpAndSettle();
      expect(_pane(tester), first);
      await tester.pumpWidget(panel(2));
      await tester.pumpAndSettle();
      expect(_pane(tester).height, first.height + 40);
      expect(_pane(tester).bottom, first.bottom);
      await tester.pumpWidget(panel(null));
      await tester.pumpAndSettle();
      expect(_panels, findsNothing);
    });

    testWidgets('changes its tools with reduced motion', (tester) async {
      await tester.pumpWidget(panel(1, stillness: true));
      await tester.pumpAndSettle();
      final first = _pane(tester);
      await tester.pumpWidget(panel(2, stillness: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_pane(tester).height, first.height + 40);
    });

    testWidgets('old tools stay as they are while they leave', (tester) async {
      final log = <String>[];
      Widget long(int selected) => panel(
        selected,
        tools: (item) => _Logged(
          log: log,
          name: '$item',
          child: const SizedBox(height: 900, width: 100),
        ),
      );
      await tester.pumpWidget(long(0));
      await tester.pumpAndSettle();
      await tester.dragFrom(_pane(tester).center, const Offset(0, -150));
      await tester.pumpAndSettle();
      final scrolled = tester.getRect(find.byType(_Logged));
      expect(scrolled.top, lessThan(_pane(tester).top - 50));
      await tester.pumpWidget(long(1));
      await tester.pump(const Duration(milliseconds: 1));
      final old = find.byWidgetPredicate((w) => w is _Logged && w.name == '0');
      expect(tester.getRect(old).top, scrolled.top);
      expect(log, ['init 0', 'init 1']);
      await tester.pumpAndSettle();
      expect(log, ['init 0', 'init 1', 'dispose 0']);
    });

    testWidgets('a screen reader finds it where it is', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(panel(null));
      await tester.pumpWidget(panel(1));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsLabel('Tools'));
      expect(node.isInvisible, isFalse);
      expect(find.semantics.byLabel('Tools'), findsOne);
      semantics.dispose();
    });

    testWidgets('is about as wide as its bar', (tester) async {
      await tester.pumpWidget(panel(1));
      await tester.pumpAndSettle();
      expect(_pane(tester).width, 376);
      await tester.pumpWidget(panel(1, bar: 480));
      await tester.pumpAndSettle();
      expect(_pane(tester).width, 456);
    });

    testWidgets('comes up in its place over a short bar', (tester) async {
      await tester.pumpWidget(panel(null, bar: 200));
      await tester.pumpWidget(panel(1, bar: 200));
      final way = await _way(tester);
      expect(way.last.width, 300);
      expect(way.last.bottom, 600 - 64 - 8);
      expect(way.first.bottom, lessThan(600));
      expect(way.first.top, greaterThan(way.last.top + 40));
    });
  });
}

class _Logged extends StatefulWidget {
  const _Logged({required this.log, required this.name, required this.child});

  final List<String> log;
  final String name;
  final Widget child;

  @override
  State<_Logged> createState() => _LoggedState();
}

class _LoggedState extends State<_Logged> {
  @override
  void initState() {
    super.initState();
    widget.log.add('init ${widget.name}');
  }

  @override
  void dispose() {
    widget.log.add('dispose ${widget.name}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

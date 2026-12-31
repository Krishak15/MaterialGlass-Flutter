import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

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
    config: const GlassConfig(engine: GlassEngineKind.tint),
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

/// Where the pane is, which is the second of its shapes.
Rect _pane(WidgetTester tester) => tester.getRect(_panels.at(1));

void main() {
  group('showGlassDialog', () {
    Future<bool?> ask({
      bool dismissible = true,
      BuildContext? from,
      List<GlassDialogAction<bool>>? actions,
      String message = 'You can’t undo this.',
    }) => showGlassDialog<bool>(
      context: _page,
      from: from,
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

    testWidgets('comes out of the button', (tester) async {
      await tester.pumpWidget(_app());
      ask(from: _button.currentContext);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final button = tester.getRect(find.byKey(_button));
      expect((_pane(tester).center - button.center).distance, lessThan(80));
      await tester.pumpAndSettle();
      expect(_pane(tester).center, const Offset(400, 300));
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
      await tester.pump(const Duration(seconds: 2));
      expect(_pane(tester).top, closeTo(12, 0.5));
      expect(_pane(tester).center.dx, closeTo(400, 0.5));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(gone, isTrue);
      expect(find.text('Photo deleted'), findsNothing);
    });

    testWidgets('its action runs once and closes it', (tester) async {
      await tester.pumpWidget(_app());
      var undone = 0;
      toast(onUndo: () => undone++, side: GlassToastSide.bottom);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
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
      await tester.pump(const Duration(seconds: 1));
      toast(message: 'Two');
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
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
      await tester.pump(const Duration(seconds: 1));
      await tester.drag(find.text('Photo deleted'), const Offset(0, -60));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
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
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(const Offset(780, 580));
      expect(taps, 1);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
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
    Widget panel(int? selected) => _app(
      child: GlassToolPanel(
        selected: selected,
        itemCount: 4,
        label: 'Tools',
        panelColor: _light,
        contentColor: _dark,
        builder: (context, item) => SizedBox(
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
        bar: const SizedBox(width: 400, height: 64),
      ),
    );

    testWidgets('opens, takes on a new size, and closes', (tester) async {
      await tester.pumpWidget(panel(null));
      expect(_panels, findsNothing);
      await tester.pumpWidget(panel(1));
      await tester.pumpAndSettle();
      final first = _pane(tester);
      expect(first.bottom, 600 - 64 - 8);
      await tester.pumpWidget(panel(2));
      await tester.pumpAndSettle();
      expect(_pane(tester).height, first.height + 40);
      expect(_pane(tester).bottom, first.bottom);
      await tester.pumpWidget(panel(null));
      await tester.pumpAndSettle();
      expect(_panels, findsNothing);
    });
  });
}

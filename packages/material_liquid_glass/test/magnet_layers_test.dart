// What a parent does to a component in a magnet, whose glass the magnet draws.
// Each is held against the same thing in a row, where it draws its own.
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/widgets/glass_group.dart';

const Color _light = Color(0xFFCDEDC5);
const Color _dark = Color(0xFF10380B);
const Color _icon = Color(0xFFFF0000);

Widget _button({VoidCallback? onPressed, Key? key}) => GlassIconButton(
  key: key,
  onPressed: onPressed ?? () {},
  icon: const SizedBox.square(dimension: 24, child: ColoredBox(color: _icon)),
  label: 'button',
  containerColor: _light,
  contentColor: _dark,
);

Widget _app(Widget child, {Color backdrop = const Color(0x00000000)}) =>
    MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          child: GlassScope(
            config: const GlassConfig(engine: GlassEngineKind.tint),
            backdrop: SizedBox.expand(child: ColoredBox(color: backdrop)),
            child: Center(child: child),
          ),
        ),
      ),
    );

Widget _row(Widget child) =>
    Row(mainAxisSize: MainAxisSize.min, children: [child]);
Widget _magnet(Widget child) => GlassMagnet(children: [child]);

/// How far the glass and the icon reach in the picture, in pixels.
Future<(Rect, Rect)> _look(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  final (pixels, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    final width = image.width;
    image.dispose();
    return (data.buffer.asUint8List(), width);
  }))!;
  return (_box(pixels, width, icon: false), _box(pixels, width, icon: true));
}

Rect _box(Uint8List pixels, int width, {required bool icon}) {
  Rect? box;
  for (var i = 0; i < pixels.length; i += 4) {
    if (pixels[i + 3] < 40) continue;
    if (icon && (pixels[i] < 120 || pixels[i + 1] > pixels[i] * 0.7)) continue;
    final at =
        Offset(((i ~/ 4) % width).toDouble(), ((i ~/ 4) ~/ width).toDouble()) &
        const Size(1, 1);
    box = box?.expandToInclude(at) ?? at;
  }
  return box ?? Rect.zero;
}

Matcher _near(Rect rect) => isA<Rect>()
    .having((r) => r.left, 'left', closeTo(rect.left, 1.01))
    .having((r) => r.top, 'top', closeTo(rect.top, 1.01))
    .having((r) => r.right, 'right', closeTo(rect.right, 1.01))
    .having((r) => r.bottom, 'bottom', closeTo(rect.bottom, 1.01));

/// Calls back once for each state it gets.
class _Born extends StatefulWidget {
  const _Born(this.onBorn);

  final VoidCallback onBorn;

  @override
  State<_Born> createState() => _BornState();
}

class _BornState extends State<_Born> {
  @override
  void initState() {
    super.initState();
    widget.onBorn();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 10);
}

void main() {
  final wraps = <String, Widget Function(Animation<double> t, Widget child)>{
    'nothing': (t, child) => child,
    'a shrink': (t, child) => GlassShrink(scale: t, child: child),
    'a shrink about each center': (t, child) =>
        GlassShrink(scale: t, aboutEachCenter: true, child: child),
    'both shrinks': (t, child) => GlassShrink(
      scale: t,
      aboutEachCenter: true,
      child: GlassShrink(scale: t, child: child),
    ),
    'both shrinks, the other way around': (t, child) => GlassShrink(
      scale: t,
      child: GlassShrink(scale: t, aboutEachCenter: true, child: child),
    ),
    'a scale around a shrink': (t, child) => Transform.scale(
      scale: 0.5,
      child: GlassShrink(scale: t, aboutEachCenter: true, child: child),
    ),
    'a fade around a scale': (t, child) => FadeTransition(
      opacity: t.drive(Tween(begin: 0.6, end: 1)),
      child: ScaleTransition(scale: t, child: child),
    ),
    'a layer around a slide': (t, child) => RepaintBoundary(
      child: SlideTransition(
        position: t.drive(Tween(begin: const Offset(1, 0), end: Offset.zero)),
        child: child,
      ),
    ),
    'a size that goes along': (t, child) =>
        SizeTransition(sizeFactor: t, axis: Axis.horizontal, child: child),
  };

  for (final MapEntry(key: name, value: wrap) in wraps.entries) {
    for (final forward in [true, false]) {
      testWidgets('$name, ${forward ? 'coming' : 'going'}', (tester) async {
        final looks = <List<(Rect, Rect)>>[];
        for (final line in [_row, _magnet]) {
          final t = AnimationController(
            vsync: tester,
            value: forward ? 0 : 1,
            duration: const Duration(milliseconds: 400),
          );
          addTearDown(t.dispose);
          await tester.pumpWidget(_app(const SizedBox()));
          await tester.pumpWidget(_app(line(wrap(t, _button()))));
          await tester.pump();
          forward ? t.forward() : t.reverse();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          t.stop();
          // What is in a layer of its own is found a frame later.
          await tester.pump();
          await tester.pump();
          final midway = await _look(tester);
          forward ? t.forward() : t.reverse();
          await tester.pumpAndSettle();
          looks.add([midway, await _look(tester)]);
        }
        for (var i = 0; i < 2; i++) {
          expect(looks[1][i].$1, _near(looks[0][i].$1), reason: 'glass $i');
          expect(looks[1][i].$2, _near(looks[0][i].$2), reason: 'icon $i');
        }
        if (forward) expect(looks[1][1].$2.width, greaterThan(10));
      });
    }
  }

  testWidgets('it rests, also with a layer in between', (tester) async {
    await tester.pumpWidget(_app(_magnet(RepaintBoundary(child: _button()))));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    // One that never gets to paint doesn't ask for it over and over.
    await tester.pumpWidget(
      _app(Opacity(opacity: 0, child: _magnet(_button()))),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('one that is hidden may still take touches', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        _magnet(
          Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            maintainInteractivity: true,
            child: _button(onPressed: () => taps++),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(GlassMagnet)));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('glass in an overlay from in there has its own surface', (
    tester,
  ) async {
    final overlay = OverlayPortalController();
    var born = 0;
    late final OverlayEntry entry;
    addTearDown(
      () => entry
        ..remove()
        ..dispose(),
    );
    entry = OverlayEntry(
      builder: (_) => _app(
        _magnet(
          OverlayPortal(
            controller: overlay,
            overlayChildBuilder: (_) => Align(
              alignment: Alignment.topLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _button(key: const ValueKey('over')),
                  GlassGroup(child: _Born(() => born++)),
                ],
              ),
            ),
            child: _button(),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(initialEntries: [entry]),
      ),
    );
    overlay.show();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final over = tester.renderObject(
      find.descendant(
        of: find.byKey(const ValueKey('over')),
        matching: find.byType(GlassShape),
      ),
    );
    RenderObject? above = over.parent;
    while (above != null && above is! RenderGlassGroup) {
      above = above.parent;
    }
    expect((above! as RenderGlassGroup).shapes, [over]);
    expect(born, 1);
  });

  testWidgets('the text of a navigation bar goes with what is behind it', (
    tester,
  ) async {
    for (final line in [_row, _magnet]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          backdrop: const Color(0xFF000000),
          line(
            GlassTheme(
              style: const GlassStyle.clear(),
              child: SizedBox(
                width: 360,
                child: GlassNavigationBar(
                  selectedIndex: 0,
                  onSelected: (_) {},
                  colors: const GlassNavigationBarColors(
                    container: _light,
                    content: _dark,
                    selectedContent: _dark,
                    indicator: _dark,
                  ),
                  items: const [
                    GlassNavigationItem(icon: SizedBox(), label: 'Home'),
                    GlassNavigationItem(icon: SizedBox(), label: 'Saved'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(seconds: 1));
      }
      final text = tester.widget<RichText>(
        find
            .descendant(
              of: find.text('Saved').first,
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(
        text.text.style!.color!.computeLuminance(),
        greaterThan(0.8),
        reason: '$line',
      );
    }
  });
}

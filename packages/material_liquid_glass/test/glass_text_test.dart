import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/components/glass_text.dart';
import 'package:material_liquid_glass/src/engine/glass_backdrop_source.dart';
import 'package:material_liquid_glass/src/text/tube_font_data.dart';
import 'package:material_liquid_glass/src/text/tube_pieces.dart';
import 'package:material_liquid_glass/src/widgets/glass_scope.dart';

const Duration _whole = GlassText.defaultDuration;

/// A clock ends in the first frame past its time.
const Duration _tick = Duration(milliseconds: 1);

Widget _app(
  Widget child, {
  GlassEngineKind engine = GlassEngineKind.tint,
  GlassStyle? style,
  TextDirection direction = TextDirection.ltr,
  TextScaler textScaler = TextScaler.noScaling,
  bool still = false,
  bool ticks = true,
}) => MediaQuery(
  data: MediaQueryData(
    size: const Size(800, 600),
    textScaler: textScaler,
    disableAnimations: still,
  ),
  child: Directionality(
    textDirection: direction,
    child: GlassScope(
      config: GlassConfig(engine: engine),
      style: style,
      backdrop: const ColoredBox(color: Color(0xFF336699)),
      child: TickerMode(
        enabled: ticks,
        child: Center(child: child),
      ),
    ),
  ),
);

RenderGlassText _render(WidgetTester tester) =>
    tester.renderObject(find.byWidgetPredicate((w) => '$w' == '_GlassLine'));

Size _size(WidgetTester tester) => tester.getSize(find.byType(GlassText));

double _width(
  String text, {
  GlassTextFont font = GlassTextFont.script,
  double size = 96,
  double weight = 1,
}) => TubeFontData.of(font).layout(text).widthFor(size, weight: weight);

double _height(GlassTextFont font, {double size = 96, double weight = 1}) {
  final data = TubeFontData.of(font);
  return (data.bottom - data.top + 2 * data.radius * weight) *
      data.scaleFor(size);
}

/// What is drawn now, piece by piece.
List<double> _drawn(WidgetTester tester) {
  final pieces = _render(tester).debugPieces;
  return Float32List.sublistView(
    pieces.data,
    0,
    pieces.count * TubePieces.stride,
  ).toList();
}

/// The middle of each piece's ends.
List<Offset> _points(WidgetTester tester) {
  final data = _drawn(tester);
  return [
    for (var i = 0; i < data.length; i += TubePieces.stride)
      for (final k in [0, 4]) Offset(data[i + k], data[i + k + 1]),
  ];
}

/// The box around the glass of the last frame.
Rect _ink(WidgetTester tester) {
  final data = _drawn(tester);
  var ink = Rect.largest;
  for (var i = 0; i < data.length; i += TubePieces.stride) {
    for (var k = 0; k <= 8; k++) {
      final t = k / 8;
      double at(int axis) =>
          (1 - t) * (1 - t) * data[i + axis] +
          2 * (1 - t) * t * data[i + 2 + axis] +
          t * t * data[i + 4 + axis];
      final r = data[i + 6] + (data[i + 7] - data[i + 6]) * t;
      final spot = Rect.fromCircle(center: Offset(at(0), at(1)), radius: r);
      ink = ink == Rect.largest ? spot : ink.expandToInclude(spot);
    }
  }
  return ink;
}

/// How far the glass of one frame is from that of another, at most.
double _apart(List<Offset> a, List<Offset> b) {
  var most = 0.0;
  for (final (from, to) in [(a, b), (b, a)]) {
    for (final p in from) {
      var least = double.infinity;
      for (final q in to) {
        if ((p - q).distance < least) least = (p - q).distance;
      }
      if (least > most) most = least;
    }
  }
  return most;
}

void main() {
  group('layout', () {
    for (final font in const [
      GlassTextFont.script,
      GlassTextFont.cursive,
      GlassTextFont.neon,
      GlassTextFont.deco,
    ]) {
      testWidgets('is that of the line in $font', (tester) async {
        await tester.pumpWidget(
          _app(GlassText('Hello', font: font, fontSize: 60, weight: 1.5)),
        );
        final size = _size(tester);
        expect(
          size.width,
          closeTo(_width('Hello', font: font, size: 60, weight: 1.5), 0.1),
        );
        expect(size.height, closeTo(_height(font, size: 60, weight: 1.5), 0.1));
        // The glass is in its box with all its thickness.
        final ink = _ink(tester);
        expect(ink.left, greaterThan(-0.05));
        expect(ink.top, greaterThan(-0.05));
        expect(ink.right, lessThan(size.width + 0.05));
        expect(ink.bottom, lessThan(size.height + 0.05));
        expect(_render(tester).debugPieces.count, greaterThan(10));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('gets smaller where there is no room', (tester) async {
      const text = GlassText('Good morning');
      final box = Size(_width('Good morning'), _height(GlassTextFont.script));
      for (final (width, height) in [
        (200.0, 600.0),
        (800.0, 50.0),
        (90.0, 50.0),
        (1.0, 1.0),
      ]) {
        await tester.pumpWidget(
          _app(
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width, maxHeight: height),
              child: text,
            ),
          ),
        );
        final size = _size(tester);
        expect(size.width, lessThanOrEqualTo(width));
        expect(size.height, lessThanOrEqualTo(height));
        expect(size.aspectRatio, closeTo(box.aspectRatio, 1e-3));
        // As large as it can be.
        expect(
          size.width > width - 1e-6 || size.height > height - 1e-6,
          isTrue,
        );
        for (final point in _points(tester)) {
          expect(size.contains(point), isTrue, reason: '$point in $size');
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('has room for a swash', (tester) async {
      await tester.pumpWidget(
        _app(const GlassText('jolly', font: GlassTextFont.cursive)),
      );
      final ink = _ink(tester);
      expect(ink.left, closeTo(0, 0.1));
      expect(ink.right, lessThan(_size(tester).width + 0.1));
      final line = TubeFontData.of(GlassTextFont.cursive).layout('jolly');
      expect(
        _size(tester).width,
        greaterThan(line.width * line.font.scaleFor(96) + 10),
      );
    });

    testWidgets('puts the line in the middle of a larger box', (tester) async {
      await tester.pumpWidget(_app(const GlassText('ooo')));
      final small = _points(tester);
      final before = _size(tester);
      await tester.pumpWidget(
        _app(const SizedBox(width: 700, height: 500, child: GlassText('ooo'))),
      );
      final shift =
          const Size(700, 500).center(Offset.zero) - before.center(Offset.zero);
      final large = _points(tester);
      expect(large, hasLength(small.length));
      for (var i = 0; i < small.length; i++) {
        expect((large[i] - small[i] - shift).distance, lessThan(0.01));
      }
    });

    testWidgets('tells its size and baseline without being laid out', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      final render = _render(tester);
      final size = render.size;
      expect(render.getMaxIntrinsicWidth(double.infinity), size.width);
      expect(render.getMinIntrinsicWidth(double.infinity), size.width);
      expect(render.getMaxIntrinsicHeight(double.infinity), size.height);
      expect(
        render.getMinIntrinsicHeight(size.width / 2),
        closeTo(size.height / 2, 1e-6),
      );
      expect(
        render.getMaxIntrinsicWidth(size.height / 2),
        closeTo(size.width / 2, 1e-6),
      );
      expect(render.getDryLayout(const BoxConstraints()), size);

      final data = TubeFontData.of(GlassTextFont.script);
      final baseline = (data.radius - data.top) * data.scaleFor(96);
      const room = BoxConstraints(maxWidth: 800, maxHeight: 600);
      expect(
        render.getDryBaseline(room, TextBaseline.alphabetic),
        closeTo(baseline, 1e-6),
      );
      // With half the room everything is half as large.
      expect(
        render.getDryBaseline(
          BoxConstraints(maxWidth: size.width / 2),
          TextBaseline.alphabetic,
        ),
        closeTo(baseline / 2, 1e-6),
      );
      expect(
        render.getDryBaseline(
          BoxConstraints.tight(size + const Offset(0, 40)),
          TextBaseline.alphabetic,
        ),
        closeTo(baseline + 20, 1e-6),
      );
      expect(
        render.getDryBaseline(room, TextBaseline.ideographic),
        closeTo(baseline + data.bottom * data.scaleFor(96), 1e-6),
      );
    });

    testWidgets('lines up with other text on its baseline', (tester) async {
      await tester.pumpWidget(
        _app(
          const Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              GlassText('ab', key: ValueKey('a')),
              GlassText('ab', key: ValueKey('b'), fontSize: 30),
              Text('ab', style: TextStyle(fontSize: 20)),
            ],
          ),
        ),
      );
      double baselineOf(Key key, double size) {
        final data = TubeFontData.of(GlassTextFont.script);
        return tester.getTopLeft(find.byKey(key)).dy +
            (data.radius - data.top) * data.scaleFor(size);
      }

      expect(
        baselineOf(const ValueKey('a'), 96),
        closeTo(baselineOf(const ValueKey('b'), 30), 1e-3),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('grows with the text size of the device', (tester) async {
      await tester.pumpWidget(
        _app(
          const GlassText('ab', fontSize: 40),
          textScaler: const TextScaler.linear(2),
        ),
      );
      expect(_size(tester).width, closeTo(_width('ab', size: 80), 1e-3));
    });

    testWidgets('is the same from right to left', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      final drawn = _drawn(tester);
      final place = tester.getRect(find.byType(GlassText));
      await tester.pumpWidget(
        _app(const GlassText('Hello'), direction: TextDirection.rtl),
      );
      expect(_drawn(tester), drawn);
      expect(tester.getRect(find.byType(GlassText)), place);
    });

    testWidgets('takes any text and any size', (tester) async {
      for (final text in ['', ' ', '\n', 'a\nb', '漢字', '🙂', 'é', 'x' * 300]) {
        for (final size in [0.0, 1e-9, 40.0, 1e6]) {
          await tester.pumpWidget(
            _app(GlassText(text, key: UniqueKey(), fontSize: size)),
          );
          expect(_size(tester).isFinite, isTrue);
          expect(tester.takeException(), isNull, reason: '"$text" at $size');
        }
      }
      await tester.pumpWidget(_app(const GlassText('')));
      expect(_size(tester).width, 0);
      // It keeps its line.
      expect(_size(tester).height, closeTo(_height(GlassTextFont.script), 0.1));
      await tester.pumpWidget(
        _app(const SizedBox.shrink(child: GlassText('Hello'))),
      );
      expect(_size(tester), Size.zero);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_app(const GlassText('a', weight: 0, shadow: 9)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('can be anywhere in a list, and as wide as it likes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: GlassText('wide ' * 20),
          ),
        ),
      );
      expect(_size(tester).width, closeTo(_width('wide ' * 20), 0.1));
      expect(tester.takeException(), isNull);
    });
  });

  group('a new text', () {
    testWidgets('melts from one width to the other', (tester) async {
      var ends = 0;
      Widget text(String text) => _app(GlassText(text, onEnd: () => ends++));
      await tester.pumpWidget(text('Hi'));
      final first = _width('Hi');
      final last = _width('Later');
      final before = _points(tester);
      await tester.pumpWidget(text('Later'));
      expect(_size(tester).width, closeTo(first, 0.1));
      expect(_apart(_points(tester), before), lessThan(5));
      await tester.pump(_whole ~/ 2);
      expect(_size(tester).width, inExclusiveRange(first + 20, last - 20));
      // The line stays in the middle of what it has.
      expect(tester.getCenter(find.byType(GlassText)).dx, closeTo(400, 0.1));
      await tester.pump(_whole ~/ 2 + _tick);
      expect(ends, 1);
      await tester.pump();
      expect(_size(tester).width, closeTo(last, 0.1));
      expect(tester.hasRunningAnimations, isFalse);

      // As if it had always been there.
      final melted = _points(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(text('Later'));
      expect(_points(tester), melted);
      expect(ends, 1);
    });

    testWidgets('goes on from where the last one is', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      await tester.pumpWidget(_app(const GlassText('Later')));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final width = _size(tester).width;
      final before = _points(tester);
      await tester.pumpWidget(_app(const GlassText('Soon')));
      expect(_size(tester).width, closeTo(width, 1e-3));
      expect(_apart(_points(tester), before), lessThan(6));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_size(tester).width, closeTo(width, 2));
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Soon'), 0.1));
    });

    testWidgets('that comes in every frame still gets to set', (tester) async {
      var ends = 0;
      // For how many frames each text had its turn.
      final turns = <String, int>{};
      String at(int i) => '${1000 + i}';
      await tester.pumpWidget(_app(GlassText(at(0), onEnd: () => ends++)));
      var i = 1;
      for (; i < 400; i++) {
        await tester.pumpWidget(
          _app(GlassText(at(i), onEnd: () => ends++)),
          duration: const Duration(milliseconds: 16),
        );
        turns.update(_line(tester), (n) => n + 1, ifAbsent: () => 1);
      }
      expect(ends, 0);
      expect(turns.values.where((n) => n > 80), hasLength(4));
      await tester.pumpAndSettle();
      expect(ends, 1);
      expect(_size(tester).width, closeTo(_width(at(399)), 0.1));
      final last = _points(tester);
      await tester.pumpWidget(_app(GlassText(at(399), key: UniqueKey())));
      expect(_points(tester), last);
    });

    testWidgets('waits if three were cut short, and only the last one comes', (
      tester,
    ) async {
      Future<void> show(String text) => tester.pumpWidget(
        _app(GlassText(text)),
        duration: const Duration(milliseconds: 100),
      );
      await show('a');
      for (final text in ['b', 'c', 'd', 'e', 'f', 'g']) {
        await show(text);
      }
      expect(_line(tester), 'e');
      await tester.pump(const Duration(milliseconds: 600));
      expect(_line(tester), 'e');
      await tester.pump(const Duration(milliseconds: 700));
      expect(_line(tester), 'g');
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('g'), 0.1));
      // Then it is quick again.
      await show('h');
      expect(_line(tester), 'h');
      await tester.pumpAndSettle();
    });

    testWidgets('can turn back', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      final rest = _points(tester);
      await tester.pumpWidget(_app(const GlassText('Later')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(_app(const GlassText('Hello')));
      await tester.pumpAndSettle();
      expect(_points(tester), rest);
    });

    testWidgets('can come from nothing and go to nothing', (tester) async {
      await tester.pumpWidget(_app(const GlassText('')));
      expect(_render(tester).debugPieces.count, 0);
      await tester.pumpWidget(_app(const GlassText('Hello')));
      expect(_size(tester).width, closeTo(0, 1e-3));
      await tester.pump(_whole ~/ 2);
      expect(_render(tester).debugPieces.count, greaterThan(0));
      expect(_size(tester).width, inExclusiveRange(20, _width('Hello') - 20));
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Hello'), 0.1));
      await tester.pumpWidget(_app(const GlassText('')));
      await tester.pumpAndSettle();
      expect(_size(tester).width, 0);
      expect(_render(tester).debugPieces.count, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('in another font melts to its size', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      final first = _size(tester);
      await tester.pumpWidget(
        _app(const GlassText('Hello', font: GlassTextFont.deco)),
      );
      expect(_size(tester).width, closeTo(first.width, 0.1));
      expect(_size(tester).height, closeTo(first.height, 0.1));
      await tester.pump(_whole ~/ 2);
      final last = Size(
        _width('Hello', font: GlassTextFont.deco),
        _height(GlassTextFont.deco),
      );
      expect(
        _size(tester).height,
        inExclusiveRange(last.height + 5, first.height - 5),
      );
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(last.width, 0.1));
      expect(_size(tester).height, closeTo(last.height, 0.1));
    });

    for (final font in const [
      GlassTextFont.script,
      GlassTextFont.cursive,
      GlassTextFont.neon,
      GlassTextFont.deco,
    ]) {
      testWidgets('stays within the room it has in $font', (tester) async {
        final thick = TubeFontData.of(font).radius;
        for (final (words, room) in const [
          (['bonjour', 'ciao', 'bonjour'], Size(360, 600)),
          (['Good morning', 'Hi', 'Good night'], Size(200, 600)),
          (['WWWW', 'iiii', 'WWWW'], Size(300, 50)),
          (['ciao', '', 'bonjour mon ami'], Size(360, 600)),
        ]) {
          // Each word gets to set, or is cut short by the next.
          for (final frames in [110, 30, 12]) {
            Future<void> show(String text) => tester.pumpWidget(
              _app(
                ConstrainedBox(
                  constraints: BoxConstraints.loose(room),
                  child: GlassText(text, font: font),
                ),
              ),
            );
            await tester.pumpWidget(const SizedBox());
            await show(words.first);
            double? last;
            void check(String reason) {
              final pieces = _render(tester).debugPieces;
              if (pieces.count == 0) {
                last = null;
                return;
              }
              final size = _size(tester);
              final ink = _ink(tester)
                  .shift(room.center(Offset.zero) - size.center(Offset.zero));
              final box = (Offset.zero & room).inflate(0.5);
              expect(
                box.contains(ink.topLeft) && box.contains(ink.bottomRight),
                isTrue,
                reason: '$ink in $box, $reason',
              );
              // The letters change their size smoothly.
              final scale = pieces.radius / thick;
              if (last != null) {
                expect(scale / last!, inInclusiveRange(0.9, 1.1));
              }
              last = scale;
            }

            check('at rest');
            for (final word in words.skip(1)) {
              await show(word);
              check('on to "$word"');
              for (var i = 0; i < frames; i++) {
                await tester.pump(const Duration(milliseconds: 16));
                check('frame $i to "$word" after $frames');
              }
            }
            for (var i = 0; i < 400 && tester.hasRunningAnimations; i++) {
              await tester.pump(const Duration(milliseconds: 16));
              check('frame $i of the last');
            }
            // And in the end it is as large as if it had always been there.
            final size = _size(tester);
            final points = _points(tester);
            await tester.pumpWidget(const SizedBox());
            await show(words.last);
            expect(_size(tester), size);
            expect(_points(tester), points);
          }
        }
      });
    }

    testWidgets('goes at the speed around it', (tester) async {
      Widget text(String text) =>
          _app(GlassMotion(speed: 4, child: GlassText(text)));
      await tester.pumpWidget(text('Hi'));
      await tester.pumpWidget(text('Later'));
      await tester.pump(_whole ~/ 4 + _tick);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
    });

    testWidgets('without a duration is there at once', (tester) async {
      var ends = 0;
      Widget text(String text) =>
          _app(GlassText(text, duration: Duration.zero, onEnd: () => ends++));
      await tester.pumpWidget(text('Hi'));
      await tester.pumpWidget(text('Later'));
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
      expect(ends, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('can be set when the last one ends', (tester) async {
      const words = ['one', 'two', 'three', 'four'];
      var at = 0;
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return GlassText(
                words[at],
                onEnd: () {
                  if (at < words.length - 1) setState(() => at++);
                },
              );
            },
          ),
        ),
      );
      set(() => at++);
      await tester.pumpAndSettle();
      expect(at, 3);
      expect(_size(tester).width, closeTo(_width('four'), 0.1));
    });

    testWidgets('can go away halfway', (tester) async {
      for (final ms in [0, 100, 800, 1500]) {
        await tester.pumpWidget(_app(const GlassText('Hello', key: Key('a'))));
        await tester.pumpWidget(
          _app(const GlassText('Later', key: Key('a'), fontSize: 50)),
        );
        await tester.pump(Duration(milliseconds: ms));
        await tester.pumpWidget(_app(const SizedBox()));
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      }
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('goes on while it moves to another parent', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(GlassText('Hello', key: key, entrance: GlassTextEntrance.write)),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _app(
          SizedBox(
            child: Padding(
              padding: EdgeInsets.zero,
              child: GlassText(
                'Later',
                key: key,
                entrance: GlassTextEntrance.write,
              ),
            ),
          ),
        ),
      );
      await tester.pump(_whole ~/ 2);
      expect(
        _size(tester).width,
        inExclusiveRange(_width('Hello') - 200, _width('Later') + 200),
      );
      expect(_line(tester), 'Later');
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
      expect(tester.takeException(), isNull);
    });
  });

  group('size and weight', () {
    testWidgets('are eased, without a melt', (tester) async {
      var ends = 0;
      Widget text(double size, double weight) => _app(
        GlassText('Hello', fontSize: size, weight: weight, onEnd: () => ends++),
      );
      await tester.pumpWidget(text(40, 1));
      final first = _size(tester);
      await tester.pumpWidget(text(80, 2));
      expect(_size(tester).width, closeTo(first.width, 0.1));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        _size(tester).width,
        inExclusiveRange(first.width + 10, 2 * first.width - 10),
      );
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(2 * first.width, 0.1));
      expect(
        _size(tester).height,
        closeTo(_height(GlassTextFont.script, size: 80, weight: 2), 0.1),
      );
      expect(ends, 0);
    });

    testWidgets('follow when they change in every frame', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello', fontSize: 20)));
      for (var i = 1; i <= 120; i++) {
        await tester.pumpWidget(
          _app(GlassText('Hello', fontSize: 20 + i / 2)),
          duration: const Duration(milliseconds: 16),
        );
      }
      // It lags a little, but it comes along.
      expect(_size(tester).width, greaterThan(_width('Hello', size: 55)));
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Hello', size: 80), 0.1));
    });
  });

  group('an entrance', () {
    for (final entrance in [GlassTextEntrance.write, GlassTextEntrance.pour]) {
      testWidgets('plays ${entrance.name} once, in the room of the line', (
        tester,
      ) async {
        var ends = 0;
        Widget text({Key? key, double shadow = 1}) => _app(
          GlassText(
            'Hello',
            key: key,
            entrance: entrance,
            shadow: shadow,
            onEnd: () => ends++,
          ),
        );
        await tester.pumpWidget(text());
        final full = Size(_width('Hello'), _height(GlassTextFont.script));
        expect(_render(tester).debugPieces.count, 0);
        var last = -1;
        for (var i = 1; i <= 3; i++) {
          await tester.pump(GlassText.defaultEntranceDuration ~/ 4);
          expect(_size(tester).width, closeTo(full.width, 0.1));
          expect(_size(tester).height, closeTo(full.height, 0.1));
          final count = _render(tester).debugPieces.count;
          expect(count, greaterThan(0));
          if (entrance == GlassTextEntrance.write) {
            expect(count, greaterThan(last));
          }
          last = count;
        }
        expect(ends, 0);
        await tester.pump(GlassText.defaultEntranceDuration ~/ 4 + _tick);
        await tester.pump();
        expect(ends, 1);
        expect(tester.hasRunningAnimations, isFalse);

        // A rebuild doesn't start it again.
        await tester.pumpWidget(text(shadow: 0.5));
        expect(tester.hasRunningAnimations, isFalse);
        expect(_render(tester).debugPieces.count, greaterThan(20));

        // Another key does.
        await tester.pumpWidget(text(key: const ValueKey(2)));
        expect(_render(tester).debugPieces.count, 0);
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pumpAndSettle();
        expect(ends, 2);
      });

      testWidgets(
        'of ${entrance.name} melts into a text that comes meanwhile',
        (tester) async {
          await tester.pumpWidget(_app(GlassText('Hello', entrance: entrance)));
          await tester.pump(const Duration(milliseconds: 1100));
          final width = _size(tester).width;
          final before = _points(tester);
          await tester.pumpWidget(_app(GlassText('Soon', entrance: entrance)));
          expect(_size(tester).width, closeTo(width, 1e-3));
          expect(_apart(_points(tester), before), lessThan(8));
          await tester.pumpAndSettle();
          expect(_size(tester).width, closeTo(_width('Soon'), 0.1));
        },
      );
    }

    testWidgets('waits until it is on a screen that shows', (tester) async {
      const text = GlassText('Hello', entrance: GlassTextEntrance.write);
      await tester.pumpWidget(_app(text, ticks: false));
      await tester.pump(const Duration(seconds: 5));
      expect(_render(tester).debugPieces.count, 0);
      await tester.pumpWidget(_app(text));
      await tester.pump(const Duration(milliseconds: 300));
      final some = _render(tester).debugPieces.count;
      await tester.pumpAndSettle();
      expect(some, inExclusiveRange(0, _render(tester).debugPieces.count));
    });

    testWidgets('takes another text before it starts as its own', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const GlassText('Hello', entrance: GlassTextEntrance.pour),
          ticks: false,
        ),
      );
      await tester.pumpWidget(
        _app(const GlassText('Later', entrance: GlassTextEntrance.pour)),
      );
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
    });
  });

  group('without motion', () {
    testWidgets('everything is there at once', (tester) async {
      var ends = 0;
      Widget text(String text, {double size = 96}) => _app(
        still: true,
        GlassText(
          text,
          fontSize: size,
          entrance: GlassTextEntrance.write,
          onEnd: () => ends++,
        ),
      );
      await tester.pumpWidget(text('Hello'));
      final count = _render(tester).debugPieces.count;
      expect(count, greaterThan(20));
      await tester.pumpWidget(text('Later', size: 50));
      expect(_size(tester).width, closeTo(_width('Later', size: 50), 0.1));
      // One who waits for it isn't rushed.
      expect(ends, 0);
      final drawn = _points(tester);
      _render(tester).debugPieces.clear();
      await tester.pump(const Duration(milliseconds: 500));
      // Not painted again.
      expect(_render(tester).debugPieces.count, 0);
      expect(drawn, isNotEmpty);
      await tester.pump(_whole);
      expect(ends, 1);
    });

    testWidgets('a melt that is on its way ends at once', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello')));
      await tester.pumpWidget(_app(const GlassText('Later', fontSize: 50)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(
        _app(const GlassText('Later', fontSize: 50), still: true),
      );
      expect(_size(tester).width, closeTo(_width('Later', size: 50), 0.1));
      await tester.pumpAndSettle();
    });

    testWidgets('a text that changes on a hidden screen jumps', (tester) async {
      await tester.pumpWidget(_app(const GlassText('Hello'), ticks: false));
      await tester.pumpWidget(_app(const GlassText('Later'), ticks: false));
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
      await tester.pumpWidget(_app(const GlassText('Later')));
      await tester.pumpAndSettle();
      expect(_size(tester).width, closeTo(_width('Later'), 0.1));
    });
  });

  testWidgets('a screen reader reads the text, and only once', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(const GlassText('Hello')));
    expect(find.bySemanticsLabel('Hello'), findsOneWidget);
    await tester.pumpWidget(_app(const GlassText('Later')));
    // At once, and not when the letters have set.
    expect(find.bySemanticsLabel('Later'), findsOneWidget);
    expect(find.bySemanticsLabel('Hello'), findsNothing);
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _app(const GlassText('9:41', semanticsLabel: '9 41 in the morning')),
    );
    expect(find.bySemanticsLabel('9 41 in the morning'), findsOneWidget);
    await tester.pumpWidget(_app(const GlassText('')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('it takes touches in all of its box, as a Text does', (
    tester,
  ) async {
    var taps = 0;
    var behind = 0;
    await tester.pumpWidget(
      _app(
        Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => behind++,
              child: const SizedBox(width: 500, height: 300),
            ),
            GestureDetector(
              onTap: () => taps++,
              child: const GlassText('Hello'),
            ),
          ],
        ),
      ),
    );
    final box = tester.getRect(find.byType(GlassText));
    await tester.tapAt(box.center);
    // Beside the letters.
    await tester.tapAt(box.topLeft + const Offset(1, 1));
    expect((taps, behind), (2, 0));
    await tester.tapAt(box.topLeft - const Offset(5, 5));
    expect((taps, behind), (2, 1));
  });

  testWidgets('it paints only while it moves', (tester) async {
    Widget text(String text, {double x = 0}) =>
        _app(Align(alignment: Alignment(x, 0), child: GlassText(text)));
    await tester.pumpWidget(text('Hello'));
    _render(tester).debugPieces.clear();
    await tester.pump(const Duration(seconds: 1));
    // Neither for a rebuild nor for a move.
    await tester.pumpWidget(text('Hello', x: 0.5));
    expect(_render(tester).debugPieces.count, 0);
    await tester.pumpWidget(text('Jello', x: 0.5));
    expect(_render(tester).debugPieces.count, greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('a GlassShrink takes it away', (tester) async {
    final scale = AnimationController(vsync: tester, value: 1);
    addTearDown(scale.dispose);
    for (final each in [false, true]) {
      scale.value = 1;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 600,
            height: 400,
            child: GlassShrink(
              scale: scale,
              aboutEachCenter: each,
              child: const Align(
                alignment: Alignment.topLeft,
                child: GlassText('Hello'),
              ),
            ),
          ),
        ),
      );
      final radius = _render(tester).debugPieces.radius;
      scale.value = 0.5;
      await tester.pump();
      expect(
        _render(tester).debugPieces.radius,
        closeTo(each ? radius / 2 : radius, 1e-6),
      );
      scale.value = 0;
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('it takes every style and a color of its own', (tester) async {
    for (final engine in [GlassEngineKind.tint, GlassEngineKind.frosted]) {
      for (final style in const [
        GlassStyle.tinted(),
        GlassStyle.clear(),
        GlassStyle.frosted(),
        GlassStyle.ambient(),
      ]) {
        for (final tint in const [null, Color(0x80FF0000)]) {
          await tester.pumpWidget(
            _app(
              GlassText('Hello', tint: tint),
              engine: engine,
              style: style,
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          expect(_render(tester).debugPieces.count, greaterThan(0));
        }
      }
    }
    await tester.pumpAndSettle();
  });

  testWidgets('outside a scope it says what to do', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassText('Hello'),
        ),
      ),
    );
    expect(
      tester.takeException(),
      isA<FlutterError>().having(
        (error) => '$error',
        'message',
        contains('GlassScope'),
      ),
    );
  });

  testWidgets('an entrance waits for the shader no more than a moment', (
    tester,
  ) async {
    // No scope, which would load the shader.
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScopeData(
            source: GlassBackdropSource(),
            backdropId: null,
            appearance: const GlassAppearance(),
            config: const GlassConfig(),
            child: const Center(
              child: GlassText('Hello', entrance: GlassTextEntrance.write),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(_render(tester).debugPieces.count, 0);
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump(const Duration(milliseconds: 400));
    final some = _render(tester).debugPieces.count;
    expect(GlassProgram.instance.state, GlassProgramState.cold);
    await tester.pumpAndSettle();
    expect(some, inExclusiveRange(0, _render(tester).debugPieces.count));
  });

  // Last, as the program stays as it is. Inside the package's own tests the key
  // of the shader doesn't exist, so loading it fails.
  testWidgets('an entrance waits for the shader, until it has failed', (
    tester,
  ) async {
    expect(GlassProgram.instance.state, GlassProgramState.cold);
    for (final engine in [GlassEngineKind.capture, GlassEngineKind.filter]) {
      await tester.pumpWidget(
        _app(
          GlassText(
            'Hello',
            key: ValueKey(engine),
            entrance: GlassTextEntrance.write,
          ),
          engine: engine,
        ),
      );
      expect(_render(tester).debugPieces.count, 0);
      await tester.pump();
      if (engine == GlassEngineKind.capture) {
        expect(tester.takeException(), isNotNull);
      }
      expect(GlassProgram.instance.state, GlassProgramState.failed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final some = _render(tester).debugPieces.count;
      await tester.pumpAndSettle();
      expect(some, inExclusiveRange(0, _render(tester).debugPieces.count));
      expect(_render(tester).engine, GlassEngineKind.frosted);
    }
  });
}

/// The line it goes to now.
String _line(WidgetTester tester) => _render(tester).debugLine;

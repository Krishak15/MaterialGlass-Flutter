import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/src/text/glass_text_font.dart';
import 'package:material_liquid_glass/src/text/tube_font_data.dart';
import 'package:material_liquid_glass/src/text/tube_geometry.dart';
import 'package:material_liquid_glass/src/text/tube_morph.dart';
import 'package:material_liquid_glass/src/text/tube_pen.dart';
import 'package:material_liquid_glass/src/text/tube_pieces.dart';

const _fonts = [
  GlassTextFont.script,
  GlassTextFont.cursive,
  GlassTextFont.neon,
  GlassTextFont.deco,
];

TubeLine _line(String text, [GlassTextFont font = GlassTextFont.script]) =>
    TubeFontData.of(font).layout(text);

/// A frame in units.
TubePieces _frame(TubeMotion motion, double u, TubeFontData font) =>
    TubePieces()..also((out) => motion.frame(u, out, fontSize: font.em));

extension on TubePieces {
  void also(void Function(TubePieces) run) => run(this);

  /// Points along every piece, each with its radius.
  List<(double, double, double)> samples([int steps = 12]) => [
    for (var i = 0; i < count; i++)
      for (var k = 0; k <= steps; k++) _at(i * TubePieces.stride, k / steps),
  ];

  (double, double, double) _at(int at, double t) {
    double bend(int axis) {
      final m = 1 - t;
      return m * m * data[at + axis] +
          2 * m * t * data[at + 2 + axis] +
          t * t * data[at + 4 + axis];
    }

    return (bend(0), bend(1), data[at + 6] + (data[at + 7] - data[at + 6]) * t);
  }

  double get longestReach =>
      [for (var i = 0; i < count; i++) data[i * TubePieces.stride + 8]]
          .fold(0, math.max);
}

/// The farthest any point of one frame is from the other frame.
double _apart(TubePieces a, TubePieces b) {
  double oneWay(List<(double, double, double)> from, TubePieces to) {
    final others = to.samples(60);
    var worst = 0.0;
    for (final (x, y, r) in from) {
      var best = double.infinity;
      for (final (ox, oy, or) in others) {
        final d = math.max(
          math.sqrt((x - ox) * (x - ox) + (y - oy) * (y - oy)),
          (r - or).abs(),
        );
        if (d < best) best = d;
      }
      worst = math.max(worst, best);
    }
    return worst;
  }

  return math.max(oneWay(a.samples(), b), oneWay(b.samples(), a));
}

void _expectSound(TubePieces pieces, String reason) {
  for (var i = 0; i < pieces.count * TubePieces.stride; i++) {
    expect(pieces.data[i].isFinite, isTrue, reason: reason);
  }
  for (var i = 0; i < pieces.count; i++) {
    final at = i * TubePieces.stride;
    expect(pieces.data[at + 6], greaterThanOrEqualTo(0), reason: reason);
    expect(pieces.data[at + 7], greaterThanOrEqualTo(0), reason: reason);
  }
  if (pieces.count > 0) {
    expect(pieces.data[9], 1, reason: reason);
    expect(pieces.bounds().isFinite, isTrue, reason: reason);
  }
}

void main() {
  // Made by running the original in Node, in units and at the font's own
  // thickness. Where a letter grows from a drop its strokes can run either way:
  // the original left that to rounding. Here they keep their way, and so they do
  // in the recording of 'Hi'.
  final recorded = jsonDecode(
    File('test/data/glass_text_frames.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  for (final MapEntry(key: name, value: data) in recorded.entries) {
    test('changes as the original does: $name', () {
      final [family, from, to] = name.split('|');
      final font = switch (family) {
        'Borel' => GlassTextFont.script,
        'Playwrite_IN' => GlassTextFont.cursive,
        _ => GlassTextFont.neon,
      };
      final unpacked = TubeFontData.of(font);
      final weight = 1 / font.thickness;
      final morph = TubeMorph.between(_line(from, font), _line(to, font));
      // The original keeps the middle of the line where it is, and this the middle
      // of the box with the swashes.
      double aside(TubeLine line) =>
          line.width / 2 - (line.left(weight) + line.right(weight)) / 2;
      final start = aside(_line(from, font));
      final end = aside(_line(to, font));
      expect(_line(from, font).width, closeTo(data['width'] as num, 0.05));
      final out = TubePieces();
      for (final frame in data['frames'] as List) {
        final u = (frame['u'] as num).toDouble();
        final pieces = (frame['segs'] as List).cast<List<dynamic>>();
        morph.frame(u, out, fontSize: unpacked.em, weight: weight);
        expect(out.count, pieces.length, reason: 'at $u');
        // All of it is moved by as much.
        final shift = out.data[0] - (pieces[0][0] as num);
        if (u == 0) expect(shift, closeTo(start, 0.02));
        if (u == 1) expect(shift, closeTo(end, 0.02));
        expect(shift, greaterThan(math.min(start, end) - 0.02));
        expect(shift, lessThan(math.max(start, end) + 0.02));
        for (var i = 0; i < pieces.length; i++) {
          for (var k = 0; k < TubePieces.stride; k++) {
            expect(
              out.data[i * TubePieces.stride + k],
              closeTo(
                (pieces[i][k] as num) + (k < 6 && k.isEven ? shift : 0),
                0.02,
              ),
              reason: 'number $k of piece $i at $u',
            );
          }
        }
      }
    });
  }

  for (final font in _fonts) {
    test('$font draws every plain sign', () {
      final data = TubeFontData.of(font);
      expect(identical(data, TubeFontData.of(font)), isTrue);
      expect(data.em, inInclusiveRange(90, 150));
      expect(data.top, lessThan(-90));
      expect(data.bottom, greaterThan(0));
      expect(data.radius, inInclusiveRange(4, 7));
      for (var code = 33; code < 127; code++) {
        final sign = String.fromCharCode(code);
        expect(font.supports(sign), isTrue, reason: sign);
        // Beside letters of both kinds, as the joined fonts have forms for them.
        for (final text in [sign, 'a${sign}a', 'o${sign}b', '$sign$sign']) {
          final line = data.layout(text);
          expect(line.chars, hasLength(text.length), reason: text);
          expect(line.width, greaterThan(0), reason: text);
          // Not for every letter: two hyphens can be one stroke.
          expect(line.chars.any((c) => c.strands.isNotEmpty), isTrue);
          final still = _frame(TubeStill(line), 1, data);
          _expectSound(still, text);
          expect(still.count, greaterThan(0));
          // Nothing far out of its place.
          expect(line.left(), inInclusiveRange(-90, 0), reason: text);
          expect(line.right() - line.width, inInclusiveRange(0, 90));
          expect(line.top(), greaterThan(-190), reason: text);
          expect(line.bottom(), lessThan(110), reason: text);
        }
      }
    });
  }

  for (final font in _fonts) {
    test('all that $font draws is in the box of the line', () {
      final data = TubeFontData.of(font);
      final out = TubePieces();
      for (final weight in [1.0, 2.0]) {
        for (var code = 33; code < 127; code++) {
          final sign = String.fromCharCode(code);
          for (final text in [sign, '${sign}a', 'o$sign']) {
            final line = data.layout(text);
            final still = TubeStill(line)
              ..frame(0, out, fontSize: data.em, weight: weight);
            final width = line.widthFor(data.em, weight: weight);
            expect(
              still.widthAt(0, fontSize: data.em, weight: weight),
              closeTo(width, 1e-9),
            );
            final box = Rect.fromLTRB(
              -width / 2,
              line.top(weight),
              width / 2,
              line.bottom(weight),
            ).inflate(0.05 * out.radius);
            var left = double.infinity;
            var right = -double.infinity;
            for (final (x, y, r) in out.samples()) {
              left = math.min(left, x - r);
              right = math.max(right, x + r);
              expect(
                box.contains(Offset(x - r, y - r)) &&
                    box.contains(Offset(x + r, y + r)),
                isTrue,
                reason: '$text at $x, $y in $box',
              );
            }
            // And there is no more room than it needs.
            if (line.left(weight) < 0) expect(left, closeTo(box.left, 1));
            if (line.right(weight) > line.width) {
              expect(right, closeTo(box.right, 1), reason: text);
            }
          }
        }
      }
    });
  }

  test('a swash makes the box wider, and a thick tube too', () {
    final j = _line('j', GlassTextFont.cursive);
    expect(j.left(), lessThan(-10));
    expect(j.right() - j.left(), greaterThan(j.width + 10));
    expect(j.left(2), lessThan(j.left()));
    final empty = _line('');
    expect(empty.widthFor(100), 0);
  });

  test('the ink holds what is drawn, and changes evenly', () {
    final data = TubeFontData.of(GlassTextFont.cursive);
    for (final (from, to) in [
      ('bonjour', 'ciao'),
      ('ciao', 'jolly'),
      ('', 'jolly'),
    ]) {
      final morph = TubeMorph.between(data.layout(from), data.layout(to));
      final out = TubePieces();
      for (var i = 0; i <= 50; i++) {
        morph.frame(i / 50, out, fontSize: 100, weight: 1.3);
        final ink = morph.inkAt(i / 50, fontSize: 100, weight: 1.3);
        // A frame moves curves a little to save pieces.
        final around = ink.inflate(0.2 * out.radius);
        for (final (x, y, r) in out.samples()) {
          // Hardly to be seen, and gone in a moment.
          if (r < out.radius * 0.25) continue;
          final reason = '$from to $to at ${i / 50}: $x, $y, $r in $ink';
          expect(around.contains(Offset(x - r, y - r)), isTrue, reason: reason);
          expect(around.contains(Offset(x + r, y + r)), isTrue, reason: reason);
        }
      }
      final rest = TubeStill(data.layout(to)).inkAt(0, fontSize: 100);
      final end = morph.inkAt(1, fontSize: 100);
      expect(end.left, closeTo(rest.left, 0.3));
      expect(end.right, closeTo(rest.right, 0.3));
    }
    expect(TubeStill(data.layout('')).inkAt(0, fontSize: 100), Rect.zero);
    expect(
      TubeStill(data.layout('a')).inkAt(0, fontSize: double.nan),
      Rect.zero,
    );
  });

  for (final font in [GlassTextFont.script, GlassTextFont.cursive]) {
    test('the letters of $font join', () {
      final chars = _line('hello', font).chars;
      final radius = TubeFontData.of(font).radius;
      List<Offset> ends(TubeChar char) => [
        for (final strand in char.strands)
          if (!strand.closed && !strand.dot) ...[
            Offset(strand.points[0], strand.points[1]),
            Offset(
              strand.points[strand.points.length - 2],
              strand.points[strand.points.length - 1],
            ),
          ],
      ];
      for (var i = 1; i < chars.length; i++) {
        final reason = 'between letters ${i - 1} and $i';
        final before = ends(chars[i - 1]);
        final after = ends(chars[i]);
        if (after.isNotEmpty) {
          final gap = [
            for (final a in before)
              for (final b in after) (a - b).distance,
          ].reduce(math.min);
          expect(gap, lessThan(0.1), reason: reason);
          continue;
        }
        // A ring has no end to join: the stroke runs into its side.
        final ring = chars[i].strands.single.points;
        final gap = [
          for (final a in before)
            for (var k = 0; k < ring.length; k += 4)
              (a - Offset(ring[k], ring[k + 1])).distance,
        ].reduce(math.min);
        expect(gap, lessThan(radius), reason: reason);
      }
    });
  }

  test('a thicker tube gets more room between its letters', () {
    final line = _line('HH', GlassTextFont.deco);
    final wide = line.chars.first.width;
    expect(line.chars.last.x, closeTo(wide + 4, 1e-9));
    expect(line.width, closeTo(2 * wide + 4, 1e-9));
    final plain = _line('ll', GlassTextFont.neon);
    expect(plain.chars.last.x, closeTo(plain.chars.first.width, 1e-9));
  });

  test('what a font hasn\'t is drawn as the closest it has', () {
    String drawn(String text, [GlassTextFont font = GlassTextFont.script]) =>
        _line(text, font).chars.map((char) => char.text).join();
    expect(drawn('Crème brûlée, Ærø, Łódź'), 'Cremebrulee,AEro,Lodz');
    expect(drawn('e\u0301a\u200d'), 'ea');
    expect(drawn('‹a› ‐ „b‟ ′'), '<a>-"b"\'');
    expect(drawn('ß ﬁ 漢 😀'), 'ss');
    expect(drawn('₹5'), '5');
    expect(drawn('₹5', GlassTextFont.neon), '₹5');
    expect(_line('a漢b').width, _line('a b').width);
    expect(GlassTextFont.script.supports('It’s 20 °'), isTrue);
    expect(GlassTextFont.script.supports('été'), isFalse);
    expect(GlassTextFont.script.supports('₹5'), isFalse);
    expect(GlassTextFont.neon.supports('₹5'), isTrue);
    expect(GlassTextFont.script.supports(''), isTrue);
  });

  const texts = [
    '',
    ' ',
    '   \n\t ',
    '.',
    '...',
    'i',
    'O',
    'oOo0',
    'aaaaaaa',
    'hello',
    'hello hello',
    ' 100% & #1! ',
    '😀漢字',
    '\u0301',
  ];

  test('any text becomes any other', () {
    final out = TubePieces();
    for (final from in texts) {
      for (final to in texts) {
        final data = TubeFontData.of(GlassTextFont.script);
        final other = TubeFontData.of(GlassTextFont.deco);
        final morph = TubeMorph.between(data.layout(from), other.layout(to));
        for (final u in [-1.0, 0.0, 0.2, 0.5, 0.8, 1.0, 2.0, double.nan]) {
          morph.frame(u, out, fontSize: 40);
          _expectSound(out, '"$from" to "$to" at $u');
          expect(morph.widthAt(u, fontSize: 40).isFinite, isTrue);
          final next = TubeMorph.between(
            null,
            data.layout('no'),
            moving: morph.snapshot(u),
          )..frame(0.4, out, fontSize: 40);
          _expectSound(out, '"$from" to "$to" at $u, then "no"');
          expect(next.widthAt(1, fontSize: 40), greaterThan(0));
        }
        if (other.layout(to).chars.isEmpty) {
          morph.frame(1, out, fontSize: 40);
          expect(out.count, 0, reason: '"$from" to nothing');
        }
      }
    }
  });

  test('numbers that make no sense draw nothing', () {
    final out = TubePieces();
    for (final motion in [
      TubeStill(_line('ab')),
      TubeWriting(_line('ab')),
      TubeMorph.between(_line('ab'), _line('cd')),
      TubeMorph.between(null, null),
    ]) {
      for (final bad in [double.nan, 0.0, -1.0, double.infinity]) {
        motion.frame(0.5, out, fontSize: bad);
        expect(out.count, 0);
        motion.frame(0.5, out, fontSize: 20, weight: bad);
        expect(out.count, 0);
      }
      motion.frame(0.5, out, fontSize: 20, origin: const Offset(0, double.nan));
      expect(out.count, 0);
      expect(out.bounds(), Rect.zero);
    }
  });

  test('strokes without a length are sound', () {
    final data = TubeFontData.of(GlassTextFont.script);
    TubeLine odd(List<double> points, {bool closed = false}) =>
        TubeLine(data, '?', 10, [
          TubeChar('?', 0, 10, [
            TubeStrand(Float64List.fromList(points), closed: closed),
          ]),
          TubeChar('!', 10, 0, []),
        ]);
    final spot = [
      for (var i = 0; i < 5; i++) ...[3.0, -4.0],
    ];
    final out = TubePieces();
    for (final closed in [false, true]) {
      final line = odd(spot, closed: closed);
      for (final motion in [
        TubeStill(line),
        TubeWriting(line),
        TubeMorph.between(line, _line('og')),
        TubeMorph.between(_line('og'), line),
        TubeMorph.between(line, odd([0, 0, 5, 5, 9, 0])),
      ]) {
        for (final u in [0.0, 0.01, 0.5, 1.0]) {
          motion.frame(u, out, fontSize: 40);
          _expectSound(out, '$motion at $u');
          motion.snapshot(u);
        }
      }
    }
  });

  test('a very long text works, and not for seconds', () {
    final words = List.filled(400, 'glass ').join();
    final data = TubeFontData.of(GlassTextFont.script);
    final out = TubePieces();
    final watch = Stopwatch()..start();
    final morph = TubeMorph.between(
      data.layout(words),
      data.layout(words.split('').reversed.join()),
    )..frame(0.5, out, fontSize: 20);
    _expectSound(out, 'long');
    morph.snapshot(0.5);
    expect(watch.elapsedMilliseconds, lessThan(8000));
  });

  test('letters that stay are solid and slide', () {
    final data = TubeFontData.of(GlassTextFont.neon);
    final morph = TubeMorph.between(data.layout('ab'), data.layout('abc'));
    final solid = data.layout('ab');
    final n = _frame(TubeStill(solid), 0, data).count;
    final start = _frame(morph, 0, data);
    final width = solid.width;
    for (final u in [0.2, 0.5, 0.7, 1.0]) {
      final now = _frame(morph, u, data);
      // The line grows at the same pace, so the left edge stays.
      final grown = (morph.widthAt(u, fontSize: data.em) - width) / 2;
      for (var i = 0; i < n * TubePieces.stride; i++) {
        final k = i % TubePieces.stride;
        final slide = k == 0 || k == 2 || k == 4 ? grown : 0.0;
        expect(now.data[i], closeTo(start.data[i] - slide, 0.01));
      }
    }
  });

  test('letters that stay slide evenly beside a swash that comes', () {
    final data = TubeFontData.of(GlassTextFont.cursive);
    final morph = TubeMorph.between(data.layout('no'), data.layout('no j'));
    final n = _frame(TubeStill(data.layout('no')), 0, data).count;
    final first = _frame(morph, 0, data);
    var last = first.data[0];
    for (var i = 1; i <= 100; i++) {
      final now = _frame(morph, i / 100, data);
      final moved = now.data[0] - first.data[0];
      for (var k = 0; k < n * TubePieces.stride; k++) {
        final at = k % TubePieces.stride;
        final slide = at < 6 && at.isEven ? moved : 0;
        expect(now.data[k], closeTo(first.data[k] + slide, 0.01));
      }
      expect(now.data[0], lessThan(last + 1e-3));
      expect(last - now.data[0], lessThan(3));
      last = now.data[0];
    }
  });

  test('the same line again is the line', () {
    for (final font in _fonts) {
      final data = TubeFontData.of(font);
      final morph = TubeMorph.between(
        data.layout('balloon 88'),
        data.layout('balloon 88'),
      );
      final still = _frame(TubeStill(data.layout('balloon 88')), 0, data);
      for (final u in [0.0, 0.4, 1.0]) {
        expect(_apart(_frame(morph, u, data), still), lessThan(0.3));
      }
    }
  });

  test('another font melts every letter and comes at its own size', () {
    final script = TubeFontData.of(GlassTextFont.script);
    final neon = TubeFontData.of(GlassTextFont.neon);
    final morph = TubeMorph.between(script.layout('one'), neon.layout('one'));
    final out = TubePieces();
    final still = TubePieces();
    for (final (u, line) in [
      (0.0, script.layout('one')),
      (1.0, neon.layout('one')),
    ]) {
      morph.frame(u, out, fontSize: 100);
      TubeStill(line).frame(u, still, fontSize: 100);
      expect(_apart(out, still), lessThan(0.4));
      expect(out.radius, closeTo(still.radius, 1e-6));
      expect(
        morph.widthAt(u, fontSize: 100),
        closeTo(line.widthFor(100), 1e-6),
      );
    }
    morph.frame(0.5, out, fontSize: 100);
    expect(out.longestReach, greaterThan(out.radius * 2));
  });

  group('interrupted', () {
    final script = TubeFontData.of(GlassTextFont.script);
    final neon = TubeFontData.of(GlassTextFont.neon);
    // Each frame may save pieces by moving curves this far, in radii. Two frames
    // can differ by twice that.
    const saved = 2 * (0.035 + 0.14);

    void expectGoesOn(TubeMotion before, double u, TubeLine to) {
      final after = TubeMorph.between(null, to, moving: before.snapshot(u));
      final a = TubePieces();
      final b = TubePieces();
      before.frame(u, a, fontSize: 100);
      after.frame(0, b, fontSize: 100);
      final reason = 'at $u to "${to.text}"';
      expect(_apart(a, b), lessThan(saved * a.radius + 0.1), reason: reason);
      expect(
        b.longestReach,
        closeTo(a.longestReach, 0.02 * a.longestReach),
        reason: reason,
      );
      expect(b.radius, closeTo(a.radius, 1e-3), reason: reason);
      expect(
        after.widthAt(0, fontSize: 100),
        closeTo(before.widthAt(u, fontSize: 100), 1e-6),
        reason: reason,
      );
      // Nor does it leap in the next moment.
      after.frame(0.002, b, fontSize: 100);
      expect(
        _apart(a, b),
        lessThan(saved * a.radius + 1.2),
        reason: '$reason, a moment later',
      );
    }

    const moments = [0.0, 0.1, 0.25, 0.4, 0.55, 0.7, 0.9, 1.0];

    test('a change goes on from where it was', () {
      final morph = TubeMorph.between(
        script.layout('hello'),
        script.layout('good'),
      );
      for (final u in moments) {
        for (final to in ['hello', 'good', 'goodbye', 'x', '']) {
          expectGoesOn(morph, u, script.layout(to));
        }
        expectGoesOn(morph, u, neon.layout('good'));
      }
    });

    test('again and again', () {
      TubeMotion motion = TubeMorph.between(
        script.layout('one'),
        script.layout('two'),
      );
      for (final text in ['three', 'four', 'one', 'fourteen', 'a', 'zero']) {
        final next = script.layout(text);
        expectGoesOn(motion, 0.45, next);
        motion = TubeMorph.between(null, next, moving: motion.snapshot(0.45));
      }
      final end = _frame(motion, 1, script);
      final still = _frame(TubeStill(script.layout('zero')), 1, script);
      expect(_apart(end, still), lessThan(0.5));
    });

    test('a pen goes on from where it was', () {
      final writing = TubeWriting(script.layout('hi there'));
      for (final u in moments) {
        for (final to in ['hi there', 'bye', '']) {
          expectGoesOn(writing, u, script.layout(to));
        }
      }
    });

    test('back to the start is no new melt', () {
      final morph = TubeMorph.between(
        script.layout('hello'),
        script.layout('world'),
      );
      final back = TubeMorph.between(
        null,
        script.layout('hello'),
        moving: morph.snapshot(0.12),
      );
      final melt = TubeMorph.between(
        script.layout('world'),
        script.layout('hello'),
      );
      double hottest(TubeMotion motion) => [
        for (var u = 0.0; u <= 1; u += 0.05)
          _frame(motion, u, script).longestReach,
      ].reduce(math.max);
      expect(hottest(back), lessThan(hottest(melt) * 0.75));
    });

    test('letters that leave are gone soon, however often it happens', () {
      TubeMotion motion = TubeStill(script.layout('abcdefgh'));
      const all = 'abcdefghijklmnopqrstuvwxyz';
      var most = 0;
      for (var i = 0; i < 200; i++) {
        final text = [for (var k = 0; k < 8; k++) all[(i + k) % 26]].join();
        motion = TubeMorph.between(
          null,
          script.layout(text),
          moving: motion.snapshot(0.1),
        );
        most = math.max(most, _frame(motion, 0.1, script).count);
      }
      expect(most, lessThan(1500));
    });
  });

  group('a pen', () {
    test('starts with nothing and ends with the line', () {
      for (final font in _fonts) {
        final data = TubeFontData.of(font);
        final line = data.layout('Write it, 24 x!');
        final writing = TubeWriting(line);
        expect(_frame(writing, 0, data).count, 0);
        final end = _frame(writing, 1, data);
        final still = _frame(TubeStill(line), 1, data);
        expect(end.count, still.count);
        expect(_apart(end, still), lessThan(0.05));
      }
    });

    for (final font in [GlassTextFont.script, GlassTextFont.cursive]) {
      test('writes each letter of $font as a hand does', () {
        final data = TubeFontData.of(font);
        final radius = data.radius;

        /// The strokes of the letter in the middle.
        List<TubeStrand> strokes(String text) {
          final chars = data.layout(text).chars;
          final at = chars.length ~/ 2;
          return penOrder(
            chars[at],
            before: at > 0 ? chars[at - 1] : null,
            after: at + 1 < chars.length ? chars[at + 1] : null,
            radius: radius,
          );
        }

        Offset at(TubeStrand strand, {bool end = false}) {
          final i = end ? strand.points.length - 2 : 0;
          return Offset(strand.points[i], strand.points[i + 1]);
        }

        const all = 'abcdefghijklmnopqrstuvwxyz';
        for (final (before, after) in [('', ''), ('n', 'n'), ('o', 'l')]) {
          for (final letter in all.split('')) {
            final reason = '$letter in $before$letter$after';
            final own = strokes('$before$letter$after');
            // All of it, and nothing twice.
            final given = data.layout('$before$letter$after').chars;
            double lengthOf(Iterable<TubeStrand> strands) => strands.fold(
              0,
              (sum, strand) => sum + strokeLength(strand.points),
            );
            expect(
              lengthOf(own),
              closeTo(lengthOf(given[given.length ~/ 2].strands), 0.1),
              reason: reason,
            );
            // Dots come last.
            if (letter == 'i' || letter == 'j') {
              expect(own.last.dot, isTrue, reason: reason);
            }
            expect(
              own.where((s) => s.dot).length,
              letter == 'i' || letter == 'j' ? 1 : 0,
            );
            // Here each letter ends with what leads to the next.
            if (before.isEmpty || font == GlassTextFont.cursive) continue;
            // The pen runs on from the letter before, if a stroke leads in.
            final ends = [
              for (final strand in given.first.strands)
                if (!strand.dot && !strand.closed) ...[
                  at(strand),
                  at(strand, end: true),
                ],
            ];
            bool meets(Offset p) =>
                ends.any((end) => (end - p).distance < radius);
            final leads = own.indexWhere(
              (s) => !s.dot && (meets(at(s)) || meets(at(s, end: true))),
            );
            if (leads >= 0) {
              expect(leads, 0, reason: reason);
              expect(meets(at(own.first)), isTrue, reason: reason);
            }
          }
        }

        // So does one at the start of a word, from the left.
        final led = font == GlassTextFont.script ? 'behijlmntu' : 'bfhklrs';
        for (final letter in led.split('')) {
          final own = strokes(letter);
          final left = own
              .map((s) => strokeSpan(s.points, 0).$1)
              .reduce(math.min);
          expect(at(own.first).dx, lessThan(left + 2 * radius), reason: letter);
          expect(
            at(own.first).dx,
            lessThan(at(own.first, end: true).dx),
            reason: letter,
          );
        }

        // Round letters run to the left from the top.
        for (final letter in ['a', 'c', 'd', 'g', 'o', 'q']) {
          final points = strokes(letter).first.points;
          var area = 0.0;
          for (var i = 0; i + 3 < points.length; i += 2) {
            area += points[i] * points[i + 3] - points[i + 2] * points[i + 1];
          }
          area += points[points.length - 2] * points[1];
          area -= points[0] * points[points.length - 1];
          expect(area, lessThan(0), reason: letter);
        }
        // Stems go down.
        for (final letter in ['a', 'd', 'i', 'p', 'q', 't', 'u']) {
          final stem = strokes(letter).where((s) => !s.dot).reduce((a, b) {
            double fall(TubeStrand s) => (at(s, end: true) - at(s)).dy.abs();
            return fall(a) > fall(b) ? a : b;
          });
          expect(at(stem).dy, lessThan(at(stem, end: true).dy), reason: letter);
        }
        // The bar of a t comes after its stem, and runs to the right.
        final bar = strokes('ntn').last;
        if (font == GlassTextFont.script) {
          expect(at(bar).dx, lessThan(at(bar, end: true).dx));
          expect((at(bar) - at(bar, end: true)).dy.abs(), lessThan(radius));
        }
      });
    }

    test('moves evenly, without leaps', () {
      final data = TubeFontData.of(GlassTextFont.cursive);
      final writing = TubeWriting(data.layout('tie it'));
      double ink(double u) {
        final out = _frame(writing, u, data);
        var sum = 0.0;
        for (var i = 0; i < out.count; i++) {
          final d = Float64List.fromList(
            out.data.sublist(i * TubePieces.stride, i * TubePieces.stride + 6),
          );
          sum += pieceLength(d, 0);
        }
        return sum;
      }

      final whole = ink(1);
      var last = 0.0;
      for (var i = 1; i <= 200; i++) {
        final now = ink(i / 200);
        expect(now, greaterThan(last - whole * 0.004));
        expect(now - last, lessThan(whole * 0.02));
        last = now;
      }
    });

    test('puts the dot on after the letter, with a hot tip', () {
      final data = TubeFontData.of(GlassTextFont.neon);
      final line = data.layout('i');
      final writing = TubeWriting(line);
      final half = _frame(writing, 0.4, data);
      final tip = (half.count - 1) * TubePieces.stride + 7;
      expect(half.data[tip], greaterThan(data.radius * 1.3));
      final whole = _frame(writing, 1, data);
      expect(half.bounds().top, greaterThan(whole.bounds().top + 10));
    });
  });

  test('the box holds every piece and its bulges', () {
    final out = TubePieces()
      ..add(0, 0, 50, 100, 100, 0, 4, 6, 8, 1)
      ..add(0, double.nan, 0, 0, 0, 0, 1, 1, 1, 1)
      ..add(100, 0, 110, 0, 120, 0, 6, 6, 8, 0);
    expect(out.count, 2);
    // The piece before it is gone, so this one starts a run.
    expect(out.data[TubePieces.stride + 9], 1);
    final box = out.bounds();
    for (final (x, y, r) in out.samples()) {
      expect(box.contains(Offset(x - r, y - r)), isTrue);
      expect(box.contains(Offset(x + r, y + r)), isTrue);
    }
    for (var i = 0; i < 200; i++) {
      out.add(0, 0, 1, 1, 2, 2, 1, 1, 1, 0);
    }
    expect(out.count, 202);
    expect(out.data[4], 100);
    out.clear();
    expect(out.bounds(), Rect.zero);
  });
}

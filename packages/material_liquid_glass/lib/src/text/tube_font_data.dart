// Not part of the public API.
import 'dart:math' as math;
import 'dart:typed_data';

import 'glass_text_font.dart';
import 'tube_geometry.dart';

/// One stroke of a letter.
class TubeStrand {
  /// Creates a stroke.
  TubeStrand(
    this.points, {
    this.closed = false,
    this.dot = false,
    this.size = 1,
    this.glyph = 0,
  });

  /// The curves, as `tube_geometry.dart` has them, in units.
  Float64List points;

  /// Whether it ends where it starts.
  final bool closed;

  /// Whether it is only a point.
  final bool dot;

  /// How thick it is, where 1 is the font's own tube.
  final double size;

  /// Which drawing of the font it is from.
  final int glyph;

  /// Whether an end of it runs on into another stroke.
  bool joined = false;
}

/// One letter in a line.
class TubeChar {
  /// Creates a letter.
  TubeChar(this.text, this.x, this.width, this.strands);

  /// The character that is drawn.
  final String text;

  /// Where it starts in the line, in units.
  final double x;

  /// How much room it takes, without what its neighbour changes.
  final double width;

  /// Its strokes, where they are in the line. There can be none.
  final List<TubeStrand> strands;
}

/// A line of text as strokes. It starts at x = 0 and stands on y = 0, and y
/// grows downwards.
class TubeLine {
  /// Creates a line.
  TubeLine(this.font, this.text, this.width, this.chars);

  /// The font, which also has the scale and the radius.
  final TubeFontData font;

  /// The text as it was given.
  final String text;

  /// How far it is from its start to where a next letter would stand, in units.
  /// Swashes can go past both.
  final double width;

  /// The letters. Spaces aren't among them.
  final List<TubeChar> chars;

  /// Five numbers a stroke: how far it goes to the left, the top, the right and the
  /// bottom, and its radius at weight 1.
  late final Float64List _reach = Float64List.fromList([
    for (final char in chars)
      for (final strand in char.strands)
        if (strand.points.isNotEmpty) ...[
          strokeSpan(strand.points, 0).$1,
          strokeSpan(strand.points, 1).$1,
          strokeSpan(strand.points, 0).$2,
          strokeSpan(strand.points, 1).$2,
          font.radius * strand.size,
        ],
  ]);

  double _farthest(int side, double weight, double least) {
    final reach = _reach;
    var out = least;
    for (var at = 0; at < reach.length; at += 5) {
      final radius = reach[at + 4] * weight;
      out = side < 2
          ? math.min(out, reach[at + side] - radius)
          : math.max(out, reach[at + side] + radius);
    }
    return out;
  }

  /// Where its box starts, in units: at 0, or at the end of a swash that goes past
  /// that. [weight] is how thick the tube is, where 1 is the font's own.
  double left([double weight = 1]) => _farthest(0, weight, 0);

  /// Where its box ends: at [width], or at the end of a swash.
  double right([double weight = 1]) => _farthest(2, weight, width);

  /// The top of its box: that of the font's letters, or of a sign that is higher.
  double top([double weight = 1]) =>
      _farthest(1, weight, font.top - font.radius * weight);

  /// The bottom of its box.
  double bottom([double weight = 1]) =>
      _farthest(3, weight, font.bottom + font.radius * weight);

  /// How wide its box is at a font size, in logical pixels.
  double widthFor(double fontSize, {double weight = 1}) =>
      (right(weight) - left(weight)) * font.scaleFor(fontSize);
}

/// What one character is made of beside certain neighbours.
class _Form {
  const _Form(this.width, this.glyphs, this.dx, this.dy);

  final double width;
  final List<int> glyphs;
  final List<double> dx;
  final List<double> dy;
}

class _Forms {
  const _Forms(this.all, this.which);

  final List<_Form> all;
  final String which;
}

/// A font, unpacked. Letters are unpacked when a text first needs them.
class TubeFontData {
  TubeFontData._(this.font)
    : _glyphs = font.glyphs.split('/'),
      _forms = font.forms.split(';') {
    final metrics = font.metrics.split(' ').map(double.parse).toList();
    em = metrics[0] / _steps;
    _space = metrics[1] / _steps;
    _stroke = metrics[2] / _steps;
    top = metrics[3] / _steps;
    bottom = metrics[4] / _steps;
    _rights = metrics[5].toInt();
    var i = 0;
    for (final rune in font.chars.runes) {
      _index[rune] = i++;
    }
    _kern = [
      for (final row in font.kern.split('/'))
        [for (final step in row.split(',')) (double.tryParse(step) ?? 0)],
    ];
  }

  /// The unpacked [font], the same one each time.
  static TubeFontData of(GlassTextFont font) =>
      _cache[font] ??= TubeFontData._(font);

  static final Expando<TubeFontData> _cache = Expando();

  /// The packs count in fifths of a unit.
  static const _steps = 5.0;

  /// Only the plain signs are kerned.
  static const _kerned = 94;

  /// The packed font.
  final GlassTextFont font;

  /// How many units one font size is. A capital H is 100 units high.
  late final double em;

  /// The highest point of the letters and digits, in units. It is negative.
  late final double top;

  /// Their lowest point.
  late final double bottom;

  /// The tube's radius at weight 1, in units.
  double get radius => _stroke * font.thickness;

  late final double _space;
  late final double _stroke;
  late final int _rights;
  late final List<List<double>> _kern;
  final Map<int, int> _index = {};
  final List<String> _glyphs;
  final List<String> _forms;
  final Map<int, List<TubeStrand>> _strands = {};
  final Map<int, _Forms> _unpacked = {};

  /// Logical pixels a unit at a font size.
  double scaleFor(double fontSize) => fontSize / em;

  static int _digit(String digits, int i) {
    final c = digits.codeUnitAt(i);
    if (c < 0x3a) return c - 0x30;
    return c >= 0x61 ? c - 0x61 + 10 : c - 0x41 + 36;
  }

  List<TubeStrand> _glyph(int i) =>
      _strands[i] ??= i >= _glyphs.length || _glyphs[i].isEmpty
      ? const []
      : [for (final stroke in _glyphs[i].split(';')) _unpackStroke(stroke, i)];

  TubeStrand _unpackStroke(String stroke, int glyph) {
    final dot = stroke.startsWith('.');
    final closed = stroke.startsWith('o');
    final steps = (dot || closed ? stroke.substring(1) : stroke).split(' ');
    if (dot) {
      final x = double.parse(steps[0]) / _steps;
      final y = double.parse(steps[1]) / _steps;
      return TubeStrand(
        Float64List.fromList([x, y, x, y, x, y]),
        dot: true,
        size: double.parse(steps[2]) / _steps / _stroke,
        glyph: glyph,
      );
    }
    final points = Float64List(steps.length);
    var x = 0;
    var y = 0;
    for (var i = 0; i + 1 < steps.length; i += 2) {
      points[i] = (x += int.parse(steps[i])) / _steps;
      points[i + 1] = (y += int.parse(steps[i + 1])) / _steps;
    }
    return TubeStrand(points, closed: closed, glyph: glyph);
  }

  _Forms _formsOf(int k) => _unpacked[k] ??= _unpackForms(_forms[k]);

  static _Forms _unpackForms(String text) {
    final halves = text.split('|');
    return _Forms([
      for (final form in halves[0].split('/')) _unpackForm(form.split(' ')),
    ], halves.length > 1 ? halves[1] : '');
  }

  static _Form _unpackForm(List<String> parts) {
    final glyphs = <int>[];
    final dx = <double>[];
    final dy = <double>[];
    for (final part in parts.skip(1)) {
      final at = part.split('@');
      final shift = at.length > 1 ? at[1].split(',') : const ['0', '0'];
      glyphs.add(int.parse(at[0]));
      dx.add(double.parse(shift[0]) / _steps);
      dy.add(double.parse(shift[1]) / _steps);
    }
    return _Form(double.parse(parts[0]) / _steps, glyphs, dx, dy);
  }

  /// The characters that are drawn for [text]: those the font has, or what
  /// comes closest. A space stands for the rest.
  List<int> _spell(String text) {
    final out = <int>[];
    for (final rune in text.runes) {
      if (_index.containsKey(rune)) {
        out.add(rune);
        continue;
      }
      // Marks that go onto the letter before, and signs without a width.
      if (rune >= 0x300 && rune <= 0x36f ||
          rune >= 0x200b && rune <= 0x200f ||
          rune >= 0xfe00 && rune <= 0xfe0f ||
          rune == 0x2060 ||
          rune == 0xfeff ||
          rune == 0xad) {
        continue;
      }
      final stand = _standIns[rune];
      if (stand != null && stand.runes.every(_index.containsKey)) {
        out.addAll(stand.runes);
      } else {
        out.add(0x20);
      }
    }
    return out;
  }

  int _group(String groups, int? k) => _digit(groups, k == null ? 0 : k + 1);

  double _kernOf(int k, int? next) {
    if (k >= _kerned) return 0;
    final row = _digit(font.kernLeft, k);
    final column = _digit(
      font.kernRight,
      next != null && next < _kerned ? next + 1 : 0,
    );
    return _kern[row][column] / _steps;
  }

  /// Sets a line of [text].
  TubeLine layout(String text) {
    final runes = _spell(text);
    final chars = <TubeChar>[];
    var x = 0.0;
    for (var i = 0; i < runes.length; i++) {
      final room = i < runes.length - 1 ? font.spacing : 0.0;
      final k = _index[runes[i]];
      if (k == null) {
        x += _space + room;
        continue;
      }
      final before = i > 0 ? _index[runes[i - 1]] : null;
      final next = i < runes.length - 1 ? _index[runes[i + 1]] : null;
      final forms = _formsOf(k);
      final form =
          forms.all[forms.which.isEmpty
              ? 0
              : _digit(
                  forms.which,
                  _group(font.left, before) * _rights +
                      _group(font.right, next),
                )];
      chars.add(
        TubeChar(String.fromCharCode(runes[i]), x, form.width, [
          for (var g = 0; g < form.glyphs.length; g++)
            for (final strand in _glyph(form.glyphs[g]))
              TubeStrand(
                _shifted(strand.points, x + form.dx[g], form.dy[g]),
                closed: strand.closed,
                dot: strand.dot,
                size: strand.size,
                glyph: strand.glyph,
              ),
        ]),
      );
      x += form.width + _kernOf(k, next) + room;
    }
    _weld(chars, _stroke);
    return TubeLine(this, text, math.max(x, 0), chars);
  }
}

Float64List _shifted(Float64List points, double dx, double dy) {
  final out = Float64List(points.length);
  for (var i = 0; i < points.length; i += 2) {
    out[i] = points[i] + dx;
    out[i + 1] = points[i + 1] + dy;
  }
  return out;
}

/// One end of a stroke, and the way the stroke goes there.
class _End {
  _End(this.strand, this.char, this.last)
    : points = last ? strand.points : reversed(strand.points) {
    _direction(points, this);
    x = points[points.length - 2];
    y = points[points.length - 1];
  }

  final TubeStrand strand;
  final int char;

  /// Whether it is where the stroke ends, and not where it starts.
  final bool last;
  final Float64List points;
  late final double x;
  late final double y;
  double dx = 0;
  double dy = 0;
}

void _direction(Float64List points, _End to) {
  final n = points.length;
  var dx = points[n - 2] - points[n - 4];
  var dy = points[n - 1] - points[n - 3];
  var length = math.sqrt(dx * dx + dy * dy);
  if (length <= 1e-3) {
    dx = points[n - 2] - points[n - 6];
    dy = points[n - 1] - points[n - 5];
    length = math.sqrt(dx * dx + dy * dy);
  }
  to
    ..dx = length > 0 ? dx / length : 0
    ..dy = length > 0 ? dy / length : 0;
}

/// Joins neighbours: the ends of two strokes that meet become one smooth tube,
/// which each of the two gets half of.
void _weld(List<TubeChar> chars, double radius) {
  final ends = <_End>[
    for (var i = 0; i < chars.length; i++)
      for (final strand in chars[i].strands)
        if (!strand.closed && !strand.dot && strokeLength(strand.points) > 1e-3)
          for (final last in const [false, true]) _End(strand, i, last),
  ];
  final meetings = <(double, int, int)>[];
  for (var i = 0; i < ends.length; i++) {
    final a = ends[i];
    for (var j = i + 1; j < ends.length; j++) {
      final b = ends[j];
      if (b.char > a.char + 1) break;
      if (identical(a.strand, b.strand)) continue;
      if (a.char == b.char && a.strand.glyph == b.strand.glyph) continue;
      final gap = math.sqrt(
        (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y),
      );
      if (gap > 2.4 * radius) continue;
      final facing = -(a.dx * b.dx + a.dy * b.dy);
      if (facing < 0.2) continue;
      meetings.add((gap - radius * facing, i, j));
    }
  }
  meetings.sort((a, b) {
    final by = a.$1.compareTo(b.$1);
    if (by != 0) return by;
    return a.$2 != b.$2 ? a.$2 - b.$2 : a.$3 - b.$3;
  });
  final used = <int>{};
  for (final (_, i, j) in meetings) {
    if (used.contains(i) || used.contains(j)) continue;
    used
      ..add(i)
      ..add(j);
    final a = ends[i];
    final b = ends[j];
    final gap = math.sqrt(
      (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y),
    );
    // The other end may have been joined since.
    final from = _trimmed(a, 1.5 * radius + gap / 2);
    final to = _trimmed(b, 1.5 * radius + gap / 2);
    final (left, right) = _bridge(from, to, a, b);
    a.strand
      ..points = a.last ? left : reversed(left)
      ..joined = true;
    b.strand
      ..points = b.last ? right : reversed(right)
      ..joined = true;
  }
}

/// The stroke towards [end], without the last [length] of it.
Float64List _trimmed(_End end, double length) {
  final points = end.last ? end.strand.points : reversed(end.strand.points);
  final n = pieceCount(points);
  var left = math.min(length, strokeLength(points) * 0.4);
  var keep = n;
  while (keep > 1 && pieceLength(points, keep - 1) <= left + 1e-6) {
    left -= pieceLength(points, --keep);
  }
  final last = pieceLength(points, keep - 1);
  return cutStroke(
    points,
    Float64List.fromList([
      for (var i = 0; i < keep; i++) ...[
        i.toDouble(),
        0,
        i == keep - 1 && left > 0 && last > 0 ? clampUnit(1 - left / last) : 1,
      ],
    ]),
  );
}

(Float64List, Float64List) _bridge(
  Float64List from,
  Float64List to,
  _End a,
  _End b,
) {
  _direction(from, a);
  _direction(to, b);
  final px = from[from.length - 2];
  final py = from[from.length - 1];
  final qx = to[to.length - 2];
  final qy = to[to.length - 1];
  final pull = 0.39 * math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy));
  // A cubic, cut into four quadratics.
  final xs = [px, px + a.dx * pull, qx + b.dx * pull, qx];
  final ys = [py, py + a.dy * pull, qy + b.dy * pull, qy];
  double at(List<double> c, double t) {
    final m = 1 - t;
    return m * m * m * c[0] +
        3 * m * m * t * c[1] +
        3 * m * t * t * c[2] +
        t * t * t * c[3];
  }

  double slope(List<double> c, double t) {
    final m = 1 - t;
    return m * m * (c[1] - c[0]) +
        2 * m * t * (c[2] - c[1]) +
        t * t * (c[3] - c[2]);
  }

  double control(List<double> c, double s, double e) {
    final h = (e - s) * 1.5;
    return (at(c, s) + slope(c, s) * h + at(c, e) - slope(c, e) * h) / 2;
  }

  List<double> piece(double s, double e, double end) => [
    control(xs, s, e),
    control(ys, s, e),
    at(xs, end),
    at(ys, end),
  ];
  return (
    Float64List.fromList([
      ...from,
      ...piece(0, 0.25, 0.25),
      ...piece(0.25, 0.5, 0.5),
    ]),
    Float64List.fromList([
      ...to,
      ...piece(0.75, 1, 0.75),
      ...piece(0.5, 0.75, 0.5),
    ]),
  );
}

/// What is drawn for characters a font hasn't.
final Map<int, String> _standIns = {
  for (final MapEntry(key: stand, value: all) in _folds.entries)
    for (final rune in all.runes) rune: stand,
};

const Map<String, String> _folds = {
  'A': 'ÀÁÂÃÄÅĀĂĄǍẠẢẤẦẨẪẬẮẰẲẴẶ',
  'a': 'àáâãäåāăąǎạảấầẩẫậắằẳẵặª',
  'AE': 'Æ',
  'ae': 'æ',
  'B': 'Ḃ',
  'b': 'ḃ',
  'C': 'ÇĆĈĊČ',
  'c': 'çćĉċč',
  'D': 'ÐĎĐ',
  'd': 'ðďđ',
  'E': 'ÈÉÊËĒĔĖĘĚẸẺẼẾỀỂỄỆ',
  'e': 'èéêëēĕėęěẹẻẽếềểễệ',
  'G': 'ĜĞĠĢ',
  'g': 'ĝğġģ',
  'H': 'ĤĦ',
  'h': 'ĥħ',
  'I': 'ÌÍÎÏĨĪĬĮİǏỈỊ',
  'i': 'ìíîïĩīĭįıǐỉị',
  'IJ': 'Ĳ',
  'ij': 'ĳ',
  'J': 'Ĵ',
  'j': 'ĵ',
  'K': 'Ķ',
  'k': 'ķĸ',
  'L': 'ĹĻĽĿŁ',
  'l': 'ĺļľŀł',
  'N': 'ÑŃŅŇŊ',
  'n': 'ñńņňŉŋ',
  'O': 'ÒÓÔÕÖØŌŎŐƠǑỌỎỐỒỔỖỘỚỜỞỠỢ',
  'o': 'òóôõöøōŏőơǒọỏốồổỗộớờởỡợº',
  'OE': 'Œ',
  'oe': 'œ',
  'R': 'ŔŖŘ',
  'r': 'ŕŗř',
  'S': 'ŚŜŞŠȘ',
  's': 'śŝşšșſ',
  'SS': 'ẞ',
  'ss': 'ß',
  'T': 'ŢŤŦȚ',
  't': 'ţťŧț',
  'Th': 'Þ',
  'th': 'þ',
  'U': 'ÙÚÛÜŨŪŬŮŰŲƯǓỤỦỨỪỬỮỰ',
  'u': 'ùúûüũūŭůűųưǔụủứừửữự',
  'W': 'ŴẀẂẄ',
  'w': 'ŵẁẃẅ',
  'Y': 'ÝŶŸỲỴỶỸ',
  'y': 'ýÿŷỳỵỷỹ',
  'Z': 'ŹŻŽ',
  'z': 'źżž',
  "'": '‘’‚‛′´ʹʻʼˈ',
  '"': '“”„‟″«»',
  '-': '‐‑‒–−',
  '--': '—―',
  '<': '‹',
  '>': '›',
  '...': '…',
  '.': '·',
  '/': '⁄',
  'x': '×',
  '*': '•',
  '!': '¡',
  '?': '¿',
};

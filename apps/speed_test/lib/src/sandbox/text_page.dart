import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'controls.dart';
import 'palette.dart';
import 'sandbox_stage.dart';

enum _Show {
  words('Words', GlassText.defaultDuration, 4.7),
  // It has to set well before the next second.
  clock('Clock', Duration(milliseconds: 600), 5.3),
  counter('Counter', Duration(milliseconds: 900), 3.8);

  const _Show(this.label, this.melt, this.widest);
  final String label;

  /// What shows it best.
  final Duration melt;

  /// How wide the widest of its texts is in any font, where 1 is the font size.
  final double widest;
}

enum _Font {
  script('Script', GlassTextFont.script, _hello),
  cursive('Cursive', GlassTextFont.cursive, _hello),
  neon('Neon', GlassTextFont.neon, [
    'Open', '24/7', 'Cinema', '100%', 'Encore', '1987', //
  ]),
  deco('Deco', GlassTextFont.deco, [
    'Grand', '1925', 'Hotel', 'No. 42', 'Jazz', '8 pm', //
  ]);

  const _Font(this.label, this.font, this.words);
  final String label;
  final GlassTextFont font;

  /// What it says until a text is typed.
  final List<String> words;

  static const List<String> _hello = [
    'hello', 'hola', 'bonjour', 'ciao', 'namaste', 'hallo', 'merhaba', //
    'salut', 'aloha',
  ];
}

class TextPage extends StatefulWidget {
  const TextPage({super.key});

  @override
  State<TextPage> createState() => _TextPageState();
}

class _TextPageState extends State<TextPage> {
  /// How long a word can be read before the next one. With the melt it makes
  /// 3.6 seconds.
  static const Duration _rest = Duration(seconds: 2);
  static const int _longest = 14;
  static const int _mostCounted = 999999;

  _Show _show = _Show.words;
  _Font _font = _Font.script;
  int _word = 0;
  String _own = '';
  int _count = 128;
  DateTime _now = DateTime.now();
  double _size = 128;
  double _weight = 1;
  ColorRole? _role;
  Duration _melt = _Show.words.melt;
  GlassTextEntrance _entrance = GlassTextEntrance.write;

  /// The next word, or the next second.
  Timer? _next;

  /// Whether the entrance has yet to end. The clock stands still until then, as
  /// its next second would cut it short.
  late bool _entering = _entrance != GlassTextEntrance.none;

  /// Goes up to show the entrance again.
  int _take = 0;

  bool get _typed => _own.trim().isNotEmpty;

  String get _text {
    switch (_show) {
      case _Show.words:
        return _typed ? _own.trim() : _font.words[_word % _font.words.length];
      case _Show.clock:
        String two(int value) => '$value'.padLeft(2, '0');
        return '${two(_now.hour)}:${two(_now.minute)}:${two(_now.second)}';
      case _Show.counter:
        return '$_count';
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  /// Glass that melts says when it has set, and then the next one is due. Where
  /// nothing melts, it is due from now.
  void _change(VoidCallback update) {
    final before = (_text, _font);
    setState(update);
    _next?.cancel();
    if (_show == _Show.clock || (_text, _font) == before) _schedule();
  }

  void _schedule() {
    _next?.cancel();
    if (_entering) return;
    switch (_show) {
      case _Show.words:
        if (!_typed) _next = Timer(_rest, _nextWord);
      case _Show.clock:
        _next = Timer(
          Duration(milliseconds: 1000 - DateTime.now().millisecond),
          () => _change(() => _now = DateTime.now()),
        );
      case _Show.counter:
    }
  }

  void _onEnd() {
    _entering = false;
    _schedule();
  }

  void _nextWord() => _change(() => _word++);

  void _add(int amount) =>
      _change(() => _count = (_count + amount).clamp(0, _mostCounted));

  void _play() {
    setState(() {
      _take++;
      _entering = _entrance != GlassTextEntrance.none;
      _now = DateTime.now();
    });
    _schedule();
  }

  VoidCallback? get _onTap => switch (_show) {
    _Show.words => _typed ? null : _nextWord,
    _Show.clock => null,
    _Show.counter => () => _add(1),
  };

  String get _hint {
    if (!_font.font.supports(_text)) {
      return "This font hasn't all of these characters.";
    }
    return switch (_show) {
      _Show.words when _typed => 'Clear your text to see the words again.',
      _Show.words => 'Tap it for the next word, or type your own.',
      _Show.clock => 'Only the digits that change melt.',
      _Show.counter => 'Tap it to count up.',
    };
  }

  List<Widget> get _controls => [
    ChipsControl<_Show>(
      title: 'Show',
      options: _Show.values,
      value: _show,
      label: (option) => option.label,
      onChanged: (value) => _change(() {
        _show = value;
        _melt = value.melt;
        _now = DateTime.now();
      }),
    ),
    if (_show == _Show.words)
      TextControl(
        title: 'Your text',
        value: _own,
        hint: 'Type a word',
        maxLength: _longest,
        onChanged: (value) => _change(() => _own = value),
      ),
    if (_show == _Show.counter)
      ActionsControl(
        title: 'Count',
        actions: [
          for (final amount in const [-1, 1, 10, 100])
            (amount < 0 ? '$amount' : '+$amount', () => _add(amount)),
        ],
      ),
    ChipsControl<_Font>(
      title: 'Font',
      options: _Font.values,
      value: _font,
      label: (option) => option.label,
      onChanged: (value) => _change(() => _font = value),
    ),
    SliderControl(
      title: 'Size',
      value: _size,
      min: 40,
      max: 160,
      unit: ' dp',
      onChanged: (value) => setState(() => _size = value),
    ),
    SliderControl(
      title: 'Weight',
      value: _weight,
      min: 0.5,
      max: 1.8,
      scale: 100,
      unit: '%',
      onChanged: (value) => setState(() => _weight = value),
    ),
    ChipsControl<ColorRole?>(
      title: 'Color role',
      options: const [null, ...ColorRole.values],
      value: _role,
      label: (option) => option?.label ?? 'None',
      onChanged: (value) => setState(() => _role = value),
    ),
    SliderControl(
      title: 'Melt time',
      value: _melt.inMilliseconds / 1000,
      min: 0.2,
      max: 4,
      decimals: 1,
      unit: ' s',
      onChanged: (value) => setState(
        () => _melt = Duration(milliseconds: (value * 1000).round()),
      ),
    ),
    ChipsControl<GlassTextEntrance>(
      title: 'Entrance',
      options: GlassTextEntrance.values,
      value: _entrance,
      label: (option) => switch (option) {
        GlassTextEntrance.none => 'None',
        GlassTextEntrance.write => 'Write',
        GlassTextEntrance.pour => 'Pour',
      },
      onChanged: (value) {
        _entrance = value;
        _play();
      },
    ),
    if (_entrance != GlassTextEntrance.none)
      ActionsControl(actions: [('Play again', _play)]),
  ];

  @override
  Widget build(BuildContext context) => SandboxStage(
    title: 'Text',
    hint: _hint,
    defaultAppearance: const GlassAppearance(),
    defaultTint: 0.6,
    bestPhoto: SandboxPhoto.lake,
    tube: true,
    colored: _role != null,
    fits: true,
    controls: _controls,
    stage: (context, tweaks) {
      final role = _role;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTap,
        child: LayoutBuilder(
          builder: (context, constraints) => GlassText(
            _text,
            key: ValueKey(_take),
            font: _font.font,
            // All words have one size, so that a melt doesn't grow over the edge
            // of a narrow screen. A text of your own gets as large as it can.
            fontSize: _show == _Show.words && _typed
                ? _size
                : math.min(_size, constraints.maxWidth / _show.widest),
            weight: _weight,
            tint: role == null
                ? null
                : SandboxTheme.of(context)
                      .role(role)
                      .accent
                      .withValues(alpha: tweaks.tintAlpha),
            duration: _melt,
            entrance: _entrance,
            onEnd: _onEnd,
          ),
        ),
      );
    },
  );
}

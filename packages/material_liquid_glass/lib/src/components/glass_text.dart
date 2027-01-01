import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../engine/glass_backdrop_source.dart';
import '../engine/glass_engine.dart';
import '../engine/tube_surface.dart';
import '../model/glass_affine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_style.dart';
import '../motion/glass_motion.dart';
import '../motion/glass_spring.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart';
import '../text/glass_text_font.dart';
import '../text/tube_font_data.dart';
import '../text/tube_geometry.dart';
import '../text/tube_morph.dart';
import '../text/tube_pieces.dart';
import '../widgets/glass_ink.dart';
import '../widgets/glass_scope.dart';
import '../widgets/glass_shrink.dart';

/// How a [GlassText] first comes onto the screen.
enum GlassTextEntrance {
  /// It is there at once.
  none,

  /// A pen of hot glass writes it, letter after letter.
  write,

  /// Each letter grows out of a drop, from left to right.
  pour,
}

/// One line of text, bent from a clear glass tube.
///
/// Give it another [text] and the letters that change melt, run together and set
/// as the new ones, while those that stay slide over:
///
/// ```dart
/// GlassScope(
///   backdrop: photo,
///   child: Center(
///     child: GlassText(
///       morning ? 'Good morning' : 'Good night',
///       entrance: GlassTextEntrance.write,
///     ),
///   ),
/// )
/// ```
///
/// It is as wide as its line, with every swash, and as high as its font. Where there
/// is no room for that it gets smaller, and it stays within the room it has while it
/// melts. It never breaks into two lines.
///
/// It takes touches anywhere in its box, as [Text] does, so a [GestureDetector]
/// around it needs no more.
///
/// It is made for a few large words. Each needs a [GlassScope] around it, and
/// bends the backdrop of that, but not other glass that it lies on.
class GlassText extends StatefulWidget {
  /// Shows [text] in glass.
  const GlassText(
    this.text, {
    super.key,
    this.font = GlassTextFont.script,
    this.fontSize = defaultFontSize,
    this.weight = 1,
    this.tint,
    this.shadow = 1,
    this.duration = defaultDuration,
    this.stagger = defaultStagger,
    this.entrance = GlassTextEntrance.none,
    this.entranceDuration = defaultEntranceDuration,
    this.onEnd,
    this.semanticsLabel,
  }) : assert(fontSize >= 0 && fontSize < double.infinity),
       assert(weight >= 0 && weight < double.infinity),
       assert(shadow >= 0),
       assert(stagger >= 0 && stagger <= 0.9);

  /// The usual [fontSize].
  static const double defaultFontSize = 96;

  /// The usual [duration]. It is slow enough to watch the glass flow.
  static const Duration defaultDuration = Duration(milliseconds: 1600);

  /// The usual [stagger].
  static const double defaultStagger = 0.28;

  /// The usual [entranceDuration].
  static const Duration defaultEntranceDuration = Duration(milliseconds: 2200);

  /// What it says. It can be empty. [GlassTextFont.supports] tells whether a font
  /// has all of it.
  final String text;

  /// The shape of the letters. In another font they melt into those of that one.
  final GlassTextFont font;

  /// How large the letters are, in logical pixels. They also follow the text size
  /// of the device. A change is eased.
  final double fontSize;

  /// How thick the tube is, where 1 is what the font is made for. A change is
  /// eased.
  final double weight;

  /// Colors the glass. How strongly is in its alpha, from 0 (clear) to 1.
  ///
  /// Null takes what the [GlassStyle] around it says, which most often is clear.
  final Color? tint;

  /// How strong the shadow is. 1 is the usual one, and 0 is none.
  final double shadow;

  /// How long one text takes to become another. A [GlassMotion] changes its
  /// speed.
  final Duration duration;

  /// How much later the last letter starts to melt than the first, as a share of
  /// [duration], from 0 (all at once) to 0.9.
  final double stagger;

  /// How it comes onto the screen when it is first shown. Give it another key to
  /// see that again.
  final GlassTextEntrance entrance;

  /// How long [entrance] takes. A [GlassMotion] changes its speed.
  final Duration entranceDuration;

  /// Called when a new text has set, and when [entrance] is over.
  ///
  /// It isn't called for a text that was replaced before it had set. With
  /// animations turned off on the device the text changes at once, and this is
  /// called when the melt would have been over.
  final VoidCallback? onEnd;

  /// What a screen reader says in place of [text].
  final String? semanticsLabel;

  @override
  State<GlassText> createState() => _GlassTextState();
}

class _GlassTextState extends State<GlassText> with TickerProviderStateMixin {
  /// How long an entrance waits for the shader. Then it starts in the plain look.
  static const Duration _patience = Duration(milliseconds: 600);

  /// How many times in a row a melt may be cut short. Texts that come faster than
  /// that, such as those of a counter, wait for the letters to set. They would
  /// never be anything but melted glass otherwise.
  static const int _mostHurried = 3;

  late final GlassTextFlow _flow;
  GlassInk? _ink;

  /// Whether the device asks for no motion.
  bool _still = false;

  /// Whether it is on a screen that shows.
  bool _shown = false;
  bool _usesShader = false;
  bool _started = false;
  bool _waited = false;
  int _hurried = 0;

  @override
  void initState() {
    super.initState();
    _flow = GlassTextFlow(
      this,
      TubeFontData.of(widget.font).layout(widget.text),
      hidden: widget.entrance != GlassTextEntrance.none,
    );
    _flow.clock
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
    GlassProgram.instance.addListener(_onProgram);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(GlassText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  @override
  void dispose() {
    GlassProgram.instance.removeListener(_onProgram);
    _flow.dispose();
    _ink?.dispose();
    super.dispose();
  }

  void _update() {
    _still = MediaQuery.disableAnimationsOf(context);
    _shown = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    _usesShader = GlassScopeData.of(context).config.engine.usesShader;
    final jumps = _still || !_shown || _flow.hidden || !_started;
    _started = true;
    if (jumps) _flow.settle();
    _flow.resize(
      MediaQuery.textScalerOf(context).scale(widget.fontSize),
      widget.weight,
      jumps ? Duration.zero : widget.duration,
    );
    _follow();
    if (_flow.hidden) _enter();
  }

  /// Goes to what the widget says, if it isn't on its way there yet.
  void _follow() {
    final font = TubeFontData.of(widget.font);
    final goal = _flow.line;
    if (goal.text == widget.text && identical(goal.font, font)) return;
    if (_flow.hidden) {
      _flow.jump(font.layout(widget.text));
    } else if (_still || !_shown) {
      _flow.jump(font.layout(widget.text));
      _run(widget.duration);
    } else {
      // By then the last letter has set.
      final set = widget.stagger + (1 - widget.stagger) * 0.8;
      if (!_flow.moves || _flow.clock.value >= set) {
        _hurried = 0;
      } else if (_hurried == _mostHurried) {
        // Until a later tick. Only the last text that came gets its turn.
        return;
      } else {
        _hurried++;
      }
      _flow.melt(font.layout(widget.text), widget.stagger);
      _run(widget.duration);
    }
  }

  void _enter() {
    if (!_shown) return;
    final motion = _still ? GlassTextEntrance.none : widget.entrance;
    if (motion != GlassTextEntrance.none && _usesShader && !_waited) {
      switch (GlassProgram.instance.state) {
        case GlassProgramState.cold || GlassProgramState.loading:
          if (!_flow.clock.isAnimating) _flow.run(_patience);
          return;
        case GlassProgramState.ready || GlassProgramState.failed:
      }
    }
    _flow.clock.stop();
    switch (motion) {
      case GlassTextEntrance.none:
        _flow.show();
      case GlassTextEntrance.write:
        _flow.write();
      case GlassTextEntrance.pour:
        _flow.pour(widget.stagger);
    }
    if (widget.entrance != GlassTextEntrance.none) {
      _run(widget.entranceDuration);
    }
  }

  void _run(Duration time) {
    if (time > Duration.zero) {
      _flow.run(time * (1 / GlassMotion.speedFor(this)));
      return;
    }
    _flow
      ..clock.stop()
      ..settle();
    final line = _flow.line;
    // Not while the widgets are being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(line, _flow.line)) widget.onEnd?.call();
    });
  }

  void _onTick() {
    if (_hurried > 0) _follow();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_flow.hidden) {
      _waited = true;
      _enter();
      return;
    }
    _flow.settle();
    _hurried = 0;
    widget.onEnd?.call();
  }

  void _onProgram() {
    if (_flow.hidden) _enter();
    setState(() {});
  }

  /// Glass that takes its color from what is behind it has to measure that.
  GlassInk? _inkFor(GlassStyle style, GlassBackdropSource source) {
    final measures = widget.tint == null && style.backdropTint > 0;
    if (!measures && _ink == null) return null;
    final ink = (_ink ??= GlassInk(this))
      ..configure(
        // There is nothing to read on it, so it needs no veil.
        style: measures ? style.copyWith(veil: 0) : const GlassStyle.tinted(),
        enabled: true,
        source: source,
        darkGuess: false,
      );
    return measures ? ink : null;
  }

  @override
  Widget build(BuildContext context) {
    final scope = GlassScopeData.of(context);
    final style = GlassTheme.of(context);
    final label = widget.semanticsLabel ?? widget.text;
    return Semantics(
      label: label.isEmpty ? null : label,
      // Its own layer, so moving glass doesn't repaint anything around it.
      child: RepaintBoundary(
        child: _GlassLine(
          flow: _flow,
          engine: glassEngineAt(scope),
          scope: scope,
          appearance: style.appearanceFor(scope.appearance),
          tint: widget.tint ?? style.tintFor(const Color(0x00000000)),
          ink: _inkFor(style, scope.source),
          shadow: math.min(1, widget.shadow * kTubeShadow),
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          viewSize: MediaQuery.sizeOf(context),
        ),
      ),
    );
  }
}

double _mix(double a, double b, double t) => a + (b - a) * t;

/// What a line needs of height, where 1 is the font size.
class _Heights {
  const _Heights(this.ascent, this.descent, this.low);

  _Heights.of(TubeLine line, double weight)
    : this(
        -line.top(weight) / line.font.em,
        line.bottom(weight) / line.font.em,
        line.font.bottom / line.font.em,
      );

  factory _Heights.lerp(_Heights a, _Heights b, double t) => _Heights(
    _mix(a.ascent, b.ascent, t),
    _mix(a.descent, b.descent, t),
    _mix(a.low, b.low, t),
  );

  /// How far it goes over its baseline and under it, with the thickness of the tube.
  final double ascent;
  final double descent;

  /// How far the letters themselves reach below the baseline.
  final double low;
}

/// The place that a line takes in certain constraints, and how much smaller than
/// its font size it is there.
typedef _Room = ({Size size, double fit, double baseline});

/// The line of a [GlassText] as it is now and where it goes.
///
/// It tells when it looks different. Layout and paint read it, so nothing is
/// built on the way.
class GlassTextFlow extends ChangeNotifier {
  /// Starts with [line] at rest.
  GlassTextFlow(TickerProvider vsync, TubeLine line, {required bool hidden})
    : _hidden = hidden,
      _motion = TubeStill(line),
      _line = line,
      clock = AnimationController(
        vsync: vsync,
        // The widget itself sees to devices that ask for no motion.
        animationBehavior: AnimationBehavior.preserve,
      ),
      _size = SpringValue(vsync),
      _weight = SpringValue(vsync, 1) {
    clock.addListener(_onTick);
    _size.addListener(notifyListeners);
    _weight.addListener(notifyListeners);
  }

  /// From 0 to 1 through a melt or an entrance.
  final AnimationController clock;

  /// In hundreds of pixels. It then rests once a hundredth of a pixel is left,
  /// which is soon enough.
  final SpringValue _size;
  final SpringValue _weight;

  TubeMotion _motion;

  /// What it needed of height when it set out.
  _Heights? _from;

  // Widths are for a font size of 1.

  /// How much wider the box is at first than what moves in it.
  double _spare = 0;

  /// The [_reach] with which it set out.
  double _reached = 0;

  /// The widest line that is still in the melt, and what that was before the last
  /// text came.
  double _most = 0;
  double _mostBefore = 0;
  double _stagger = 0;

  /// The line it is going to be.
  TubeLine get line => _line;
  TubeLine _line;

  /// Whether the entrance has yet to start.
  bool get hidden => _hidden;
  bool _hidden;

  /// Whether the letters are on their way.
  bool get moves => _motion is! TubeStill;

  void _onTick() {
    if (moves) notifyListeners();
  }

  /// How far the line is on its way to its new width, as the letters that stay
  /// slide.
  double get _slide => moves ? smoother(0.05, 0.9, clock.value) : 1;

  /// How large the letters are now.
  double get fontSize => math.max(0, _size.value * 100);

  double get _thickness => math.max(0, _weight.value);

  _Heights get _heights {
    final to = _Heights.of(_line, _thickness);
    final from = _from;
    return from == null ? to : _Heights.lerp(from, to, _slide);
  }

  double _widthAt(double fontSize) =>
      _motion.widthAt(clock.value, fontSize: fontSize, weight: _thickness) +
      _spare * (1 - _slide) * fontSize;

  double _restOf(TubeLine line) => line.widthFor(1, weight: _thickness);

  /// How wide the glass can be now, letters that leave or come included. They go past
  /// the box that the line has then. So this grows before that does, and shrinks once
  /// they are gone.
  double get _reach {
    final rest = _restOf(_line);
    if (!moves) return rest;
    final u = clock.value;
    // Letters that turn into nothing stay where they are the longest.
    final gone = _line.chars.isEmpty ? 0.9 : 0.35;
    return _mix(
      _reached,
      rest,
      rest > _reached
          ? smoother(0, 0.7 * (1 - _stagger), u)
          : smoother(_stagger + gone * (1 - _stagger), 1, u),
    );
  }

  double get _widest =>
      moves ? _mix(_mostBefore, _most, smoother(0, 0.3, clock.value)) : _reach;

  /// How far a box makes room for the glass itself and not only for the line, from 0
  /// to 1. It does where the glass fills what there is.
  static double _holds(double length, double most) =>
      most < double.infinity && most > 0 ? smoother(0.9, 1, length / most) : 0;

  /// Its place where it can be as large as [constraints] let it. Everything in it
  /// changes smoothly, or the letters would jump.
  _Room roomFor(BoxConstraints constraints) {
    final own = _heights;
    final em = fontSize;
    final width = _widthAt(em);
    final ascent = own.ascent * em;
    final descent = own.descent * em;
    var fullWidth = math.max(width, _reach * em);
    var fullAscent = ascent;
    var fullDescent = descent;
    final widest = math.max(fullWidth, _widest * em);
    // The hot tip of a pen is a drop on the letter and doesn't count.
    if (_motion is TubeMorph &&
        (1.3 * widest + em / 2 > constraints.maxWidth ||
            1.5 * (ascent + descent) > constraints.maxHeight)) {
      final ink = _motion.inkAt(clock.value, fontSize: em, weight: _thickness);
      fullWidth = math.max(fullWidth, 2 * math.max(-ink.left, ink.right));
      fullAscent = math.max(ascent, -ink.top);
      fullDescent = math.max(descent, ink.bottom);
    }
    final fullHeight = fullAscent + fullDescent;
    var fit = 1.0;
    if (fullWidth > constraints.maxWidth) {
      fit = constraints.maxWidth / fullWidth;
    }
    if (fullHeight > constraints.maxHeight) {
      fit = math.min(fit, constraints.maxHeight / fullHeight);
    }
    final wide = _holds(widest, constraints.maxWidth);
    final high = _holds(fullHeight, constraints.maxHeight);
    final above = _mix(ascent, fullAscent, high) * fit;
    final below = _mix(descent, fullDescent, high) * fit;
    final size = constraints.constrain(
      Size(_mix(width, fullWidth, wide) * fit, above + below),
    );
    return (
      size: size,
      fit: fit,
      // The line is in the middle of a box that is larger.
      baseline: (size.height - below + above) / 2,
    );
  }

  /// How far the letters reach below their baseline.
  double get descent => _heights.low * fontSize;

  /// Puts the line into [out], with the middle of its baseline at [origin].
  void frame(TubePieces out, {required double scale, required Offset origin}) =>
      _motion.frame(
        clock.value,
        out,
        fontSize: fontSize * scale,
        origin: origin,
        weight: _thickness,
      );

  /// Has the clock go from 0 to 1 once.
  void run(Duration time) => clock
    ..duration = time
    ..forward(from: 0);

  void _go(TubeMotion motion, TubeLine to, [double stagger = 0]) {
    final width = _widthAt(1);
    final reach = _reach;
    final widest = _widest;
    final next = _restOf(to);
    // Drops of glass that come from nothing have the room of their letters at once.
    final empty = _hidden || _motion is TubeStill && _line.chars.isEmpty;
    _reached = empty ? next : reach;
    _most = math.max(moves ? _most : reach, next);
    _mostBefore = moves || empty ? widest : _most;
    _from = _heights;
    _spare = width - motion.widthAt(0, fontSize: 1, weight: _thickness);
    _stagger = stagger;
    _motion = motion;
    _line = to;
    _hidden = false;
  }

  /// Melts into [to], from wherever it is now. Then [run] it.
  void melt(TubeLine to, double stagger) => _go(
    TubeMorph.between(
      null,
      to,
      moving: _motion.snapshot(clock.value, weight: _thickness),
      stagger: stagger,
    ),
    to,
    stagger,
  );

  /// Writes the line with a pen. Then [run] it.
  void write() => _go(TubeWriting(_line), _line);

  /// Has the line grow out of drops. Then [run] it.
  void pour(double stagger) =>
      _go(TubeMorph.between(null, _line, stagger: stagger), _line, stagger);

  /// Is at the end of its way at once.
  void settle() {
    if (moves) jump(_line);
  }

  /// Shows [to] at once, if it isn't hidden.
  void jump(TubeLine to) {
    _motion = TubeStill(to);
    _line = to;
    _from = null;
    _spare = 0;
    notifyListeners();
  }

  /// Ends the wait for an entrance without one.
  void show() {
    _hidden = false;
    notifyListeners();
  }

  /// Goes to another size and weight in about [time]. On a spring, as either may
  /// change in every frame.
  void resize(double fontSize, double weight, Duration time) {
    for (final (value, target) in [
      (_size, fontSize / 100),
      (_weight, weight),
    ]) {
      if (time > Duration.zero) {
        if (target == value.target) continue;
        final pull = 8 * Duration.microsecondsPerSecond / time.inMicroseconds;
        value.animateTo(
          target,
          GlassSpring(damping: 1, stiffness: pull * pull),
        );
      } else if (value.value != target || value.isAnimating) {
        value.jumpTo(target);
      }
    }
  }

  @override
  void dispose() {
    clock.dispose();
    _size.dispose();
    _weight.dispose();
    super.dispose();
  }
}

class _GlassLine extends LeafRenderObjectWidget {
  const _GlassLine({
    required this.flow,
    required this.engine,
    required this.scope,
    required this.appearance,
    required this.tint,
    required this.ink,
    required this.shadow,
    required this.devicePixelRatio,
    required this.viewSize,
  });

  final GlassTextFlow flow;
  final GlassEngineKind engine;
  final GlassScopeData scope;
  final GlassAppearance appearance;
  final Color tint;
  final GlassInk? ink;
  final double shadow;
  final double devicePixelRatio;
  final Size viewSize;

  @override
  RenderGlassText createRenderObject(BuildContext context) {
    final render = RenderGlassText(flow);
    updateRenderObject(context, render);
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, RenderGlassText renderObject) {
    // The little blur that other glass has would only dull a tube this thin.
    final blur = appearance.blurRadius;
    renderObject
      ..ink = ink
      ..configure((
        engine: engine,
        origin: scope.config.origin,
        source: scope.source,
        backdropId: scope.backdropId,
        appearance: appearance,
        blurSigma: blur <= 2 ? 0 : blurSigmaFromRadius(blur),
        tint: tint,
        shadow: shadow,
        devicePixelRatio: devicePixelRatio,
        viewSize: viewSize,
      ));
  }
}

/// All that decides how the line of a [GlassText] is drawn, besides the line.
typedef GlassTextLook = ({
  GlassEngineKind engine,
  GlassOrigin origin,
  GlassBackdropSource source,
  int? backdropId,
  GlassAppearance appearance,
  double blurSigma,
  Color tint,
  double shadow,
  double devicePixelRatio,
  Size viewSize,
});

/// Makes room for the line of a [GlassText] and has an engine draw it.
class RenderGlassText extends RenderBox {
  /// Creates a box that follows a line.
  RenderGlassText(this._flow);

  final GlassTextFlow _flow;
  final TubePieces _pieces = TubePieces();
  TubeSurface? _surface;
  final List<RenderGlassShrink> _shrinks = [];

  /// The place it has since it was last laid out.
  _Room? _room;

  /// The tubes as they were last painted.
  @visibleForTesting
  TubePieces get debugPieces => _pieces;

  /// The text it goes to now.
  @visibleForTesting
  String get debugLine => _flow.line.text;

  /// The engine in use now, after any fallback.
  GlassEngineKind get engine => _look?.engine ?? GlassEngineKind.tint;

  /// Takes over new settings from the widget.
  void configure(GlassTextLook look) {
    final last = _look;
    if (look == last) return;
    _look = look;
    if (look.engine != last?.engine) {
      _surface?.dispose();
      _surface = null;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  GlassTextLook? _look;

  /// Set if the glass takes its color from what is behind it.
  set ink(GlassInk? value) {
    if (identical(value, _ink)) return;
    if (attached) _ink?.removeListener(markNeedsPaint);
    _ink = value;
    if (attached) value?.addListener(markNeedsPaint);
    value?.attach(this, _region);
    markNeedsPaint();
  }

  GlassInk? _ink;

  GlassRegion? _region() {
    final look = _look;
    if (look == null || size.isEmpty) return null;
    return (
      appearance: look.appearance,
      pieces: [(Offset.zero & size, _tint(look))],
    );
  }

  Color _tint(GlassTextLook look) =>
      _ink?.base(const Color(0x00000000)) ?? look.tint;

  void _moved() {
    final room = _room;
    if (room == null || _flow.roomFor(constraints) != room) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flow.addListener(_moved);
    _ink?.addListener(markNeedsPaint);
    for (var above = parent; above != null; above = above.parent) {
      if (above is RenderGlassShrink) {
        _shrinks.add(above);
        above.addListener(markNeedsPaint);
      }
    }
    // It may have moved on in the meantime.
    _moved();
  }

  @override
  void detach() {
    _flow.removeListener(_moved);
    _ink?.removeListener(markNeedsPaint);
    for (final shrink in _shrinks) {
      shrink.removeListener(markNeedsPaint);
    }
    _shrinks.clear();
    super.detach();
  }

  @override
  void dispose() {
    _surface?.dispose();
    _surface = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => engine != GlassEngineKind.tint;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  double computeMinIntrinsicWidth(double height) =>
      computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _flow.roomFor(BoxConstraints(maxHeight: height)).size.width;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _flow.roomFor(BoxConstraints(maxWidth: width)).size.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _flow.roomFor(constraints).size;

  double _distanceTo(TextBaseline baseline, _Room room) =>
      room.baseline +
      switch (baseline) {
        TextBaseline.alphabetic => 0,
        TextBaseline.ideographic => _flow.descent * room.fit,
      };

  @override
  double computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => _distanceTo(baseline, _flow.roomFor(constraints));

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) =>
      _distanceTo(baseline, _room!);

  @override
  void performLayout() {
    final room = _flow.roomFor(constraints);
    _room = room;
    size = room.size;
  }

  GlassAffine _toView() => GlassAffine.of(getTransformTo(null));

  /// The [GlassShrink]s that act on each piece of glass by itself.
  double get _ownScale {
    var scale = 1.0;
    for (final shrink in _shrinks) {
      if (shrink.aboutEachCenter) scale *= shrink.scale;
    }
    return scale;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final look = _look;
    final room = _room;
    if (look == null || room == null || _flow.hidden) return;
    final own = _ownScale;
    final middle = size.center(Offset.zero);
    _flow.frame(
      _pieces,
      scale: room.fit * own,
      origin: Offset(middle.dx, middle.dy + (room.baseline - middle.dy) * own),
    );
    if (_pieces.count == 0) return;
    (_surface ??= TubeSurface(look.engine)).paint(
      context,
      offset,
      TubeRequest(
        pieces: _pieces,
        bounds: tubePaintBounds(_pieces),
        radius: _pieces.radius,
        tint: _tint(look),
        shadow: look.shadow,
        blurSigma: look.blurSigma,
        devicePixelRatio: look.devicePixelRatio,
        toView: _toView,
        viewSize: look.viewSize,
        source: look.source,
        origin: look.origin,
        backdropId: look.backdropId,
      ),
    );
  }
}

// Not part of the public API, apart from GlassTheme, GlassEnabled and
// GlassContent.
import 'package:flutter/widgets.dart';

import '../engine/glass_backdrop_sampler.dart';
import '../engine/glass_backdrop_source.dart';
import '../model/glass_ambience.dart';
import '../model/glass_appearance.dart';
import '../model/glass_legibility.dart';
import '../model/glass_style.dart';
import '../motion/glass_spring.dart';
import 'glass_scope.dart';

/// Sets what the glass below it is made of, such as clear glass for one
/// component on a screen of tinted ones.
class GlassTheme extends InheritedWidget {
  /// Gives the glass in [child] a [style].
  const GlassTheme({super.key, required this.style, required super.child});

  /// What the glass is made of.
  final GlassStyle style;

  /// The style of the nearest theme, or [GlassStyle.tinted].
  static GlassStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassTheme>()?.style ??
      const GlassStyle.tinted();

  @override
  bool updateShouldNotify(GlassTheme oldWidget) => style != oldWidget.style;
}

/// Turns the glass components below it on or off.
///
/// Components that are off are dimmed, take no touches or keys, and screen
/// readers say that they can't be used.
class GlassEnabled extends InheritedWidget {
  /// Turns the components in [child] off if [enabled] is false.
  const GlassEnabled({super.key, required this.enabled, required super.child});

  /// How strong content is on a component that is off.
  static const double contentOpacity = 0.38;

  /// How strong the tint is on a component that is off.
  static const double tintOpacity = 0.5;

  /// Whether the components can be used.
  final bool enabled;

  /// Whether components at [context] can be used. True if nothing says
  /// otherwise.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassEnabled>()?.enabled ??
      true;

  @override
  bool updateShouldNotify(GlassEnabled oldWidget) =>
      enabled != oldWidget.enabled;
}

/// What an ink measures: pieces of glass in one look, each with its tint.
typedef GlassRegion = ({
  GlassAppearance appearance,
  List<(Rect, Color)> pieces,
});

/// The color of what is on one piece of glass, which can move with what is
/// behind it.
class GlassInk extends ChangeNotifier implements BackdropReader {
  /// Creates an ink. Dispose of it with the state that owns it.
  GlassInk(TickerProvider vsync)
    : _dark = SpringValue(vsync),
      _veil = SpringValue(vsync),
      _turned = SpringValue(vsync, 1) {
    _dark.addListener(notifyListeners);
    _veil.addListener(notifyListeners);
    _turned.addListener(notifyListeners);
  }

  /// Fades over in about a fifth of a second.
  static const GlassSpring _fade = GlassSpring(damping: 1, stiffness: 420);

  final SpringValue _dark;
  final SpringValue _veil;

  /// How far it has faded from [_before] to [_after].
  final SpringValue _turned;
  GlassAmbience? _before;
  GlassAmbience? _after;
  GlassStyle _style = const GlassStyle.tinted();
  bool _enabled = true;
  bool? _isDark;
  double _veiled = 0;
  GlassBackdropSampler? _sampler;
  RenderBox? _render;
  GlassRegion? Function()? _region;

  /// The style it follows.
  GlassStyle get style => _style;

  /// Takes over what the widget says.
  void configure({
    required GlassStyle style,
    required bool enabled,
    required GlassBackdropSource source,
    required bool darkGuess,
  }) {
    final changed = style != _style || enabled != _enabled;
    _style = style;
    _enabled = enabled;
    final sampler = style.measures ? source.sampler : null;
    if (!identical(sampler, _sampler)) {
      _sampler?.remove(this);
      _sampler = sampler;
      sampler?.add(this);
    }
    if (_isDark == null || !style.measures) {
      _isDark = null;
      _dark.jumpTo(switch (style.content) {
        GlassContentMode.light => 0,
        GlassContentMode.dark => 1,
        _ => darkGuess ? 1 : 0,
      });
      _veiled = 0;
      _veil.jumpTo(0);
      _after = null;
    } else if (changed) {
      // Measured again under the new style, against the same backdrop.
      sampler?.add(this);
    }
  }

  /// Follows the theme and the settings of the device at [context].
  void follow(BuildContext context, GlassBackdropSource source) => configure(
    style: _readable(GlassTheme.of(context), context),
    enabled: GlassEnabled.of(context),
    source: source,
    darkGuess: MediaQuery.maybePlatformBrightnessOf(context) != Brightness.dark,
  );

  /// People who ask their device for more contrast get clear glass that hides
  /// more.
  static GlassStyle _readable(GlassStyle style, BuildContext context) {
    if (!style.measures ||
        !(MediaQuery.maybeHighContrastOf(context) ?? false)) {
      return style;
    }
    return style.copyWith(veil: 0.85, minimumContrast: 7);
  }

  /// Says where the glass is, and what it looks like there.
  void attach(RenderBox render, GlassRegion? Function() region) {
    _render = render;
    _region = region;
  }

  /// Whether the glass is out of place for a moment, such as while it is pulled.
  /// It keeps its colors until it is back.
  bool Function()? isAway;

  @override
  void read(BackdropSample sample) {
    if (_isDark != null && (isAway?.call() ?? false)) return;
    final render = _render;
    if (render == null || !render.attached || !render.hasSize) return;
    final region = _region?.call();
    if (region == null) return;
    final behind = [
      for (final (box, tint) in region.pieces)
        (sample.behind(render, box), tint),
    ];
    final reading = readGlass(
      behind: _style.backdropTint > 0 ? _takeColor(behind) : behind,
      style: _style,
      appearance: region.appearance,
      was: _isDark,
    );
    if (reading == null) return;
    // Shades that go with the content, which here decides.
    if (_style.backdropAccent && !_isAmbient) {
      _takeColor(behind, light: reading.dark);
    }
    final first = _isDark == null;
    final target = reading.dark ? 1.0 : 0.0;
    if (first) {
      _dark.jumpTo(target);
    } else if (reading.dark != _isDark) {
      _dark.animateTo(target, _fade);
    }
    // Small steps would never let the screen rest.
    if (first) {
      _veil.jumpTo(reading.veil);
      _veiled = reading.veil;
    } else if (reading.dark != _isDark ||
        (reading.veil - _veiled).abs() > 0.03 ||
        (reading.veil == 0 && _veiled != 0)) {
      _veil.animateTo(reading.veil, _fade);
      _veiled = reading.veil;
    }
    _isDark = reading.dark;
  }

  /// Takes its color from what is [behind], and returns that with the tint it is
  /// going to have.
  List<(List<Color>, Color)> _takeColor(
    List<(List<Color>, Color)> behind, {
    bool? light,
  }) {
    final colors = [for (final (colors, _) in behind) ...colors];
    if (colors.isEmpty) return behind;
    final was = _after;
    final next = GlassAmbience.of(colors, was: was, light: light);
    if (was == null) {
      _after = next;
      _turned.jumpTo(1);
      notifyListeners();
    } else if (next.differsFrom(was)) {
      _before = _ambience;
      _after = next;
      _turned
        ..jumpTo(0)
        ..animateTo(1, _fade);
    }
    final tint = _after!.soft.withValues(alpha: _style.backdropTint);
    return [for (final (colors, _) in behind) (colors, tint)];
  }

  GlassAmbience get _ambience {
    final after = _after ?? GlassAmbience.unknown;
    final before = _before;
    return before == null
        ? after
        : GlassAmbience.lerp(before, after, _turned.value);
  }

  bool get _isAmbient => _style.backdropTint > 0;

  /// Whether what is chosen takes its color from the backdrop.
  bool get _takesAccent => _style.takesColor;

  /// 0 when the content is light, 1 when it is dark.
  double get darkness => _dark.value.clamp(0.0, 1.0);

  /// The color of plain content.
  Color get color =>
      _faint(Color.lerp(_style.lightContent, _style.darkContent, darkness)!);

  Color _faint(Color color) => _enabled
      ? color
      : color.withValues(alpha: color.a * GlassEnabled.contentOpacity);

  /// The color of content that a component would give [own]. [marked] is how far
  /// it is on a mark, from 0 to 1, and [accent] how far its glass has a tint of
  /// its own that [own] goes with.
  Color content(Color own, {double marked = 0, double accent = 0}) {
    if (_takesAccent) {
      final plain = _style.content == GlassContentMode.themed
          ? _faint(own)
          : color;
      final on = marked > accent ? marked : accent;
      if (on <= 0) return plain;
      return Color.lerp(plain, _faint(_ambience.onAccent), on.clamp(0.0, 1.0))!;
    }
    if (_style.content == GlassContentMode.themed || accent >= 1) {
      return _faint(own);
    }
    if (accent > 0) {
      return Color.lerp(content(own, marked: marked), _faint(own), accent)!;
    }
    final strength = _style.markStrength;
    if (marked <= 0 || strength == null || strength < 0.5) return color;
    return Color.lerp(
      color,
      _faint(Color.lerp(_style.darkContent, _style.lightContent, darkness)!),
      marked.clamp(0.0, 1.0),
    )!;
  }

  /// The color of something solid on the glass, such as the thumb of a switch,
  /// that a component would give [own].
  Color solid(Color own) => _faint(
    _style.content == GlassContentMode.themed ? own : _style.lightContent,
  );

  /// The color of a mark on the glass that a component would give [own].
  Color mark(Color own) {
    if (_takesAccent) return _faint(_ambience.accent.withValues(alpha: own.a));
    final strength = _style.markStrength;
    if (strength == null || _style.content == GlassContentMode.themed) {
      return _faint(own);
    }
    final here = strength < 0.5 ? strength * (1 - darkness / 2) : strength;
    return color.withValues(alpha: color.a * here);
  }

  /// The tint of a piece that a component would give [own], as it is without an
  /// accent, a veil or being off.
  Color base(Color own, {double emphasis = 0}) {
    if (!_takesAccent) return _style.tintFor(own, emphasis: emphasis);
    final strength = _style.backdropTint;
    final ambience = _ambience;
    if (!_isAmbient) {
      return Color.lerp(
        _style.tintFor(own),
        ambience.picked.withValues(alpha: 0.75),
        emphasis.clamp(0.0, 1.0),
      )!;
    }
    return layerColors(
      Color.lerp(
        ambience.soft.withValues(alpha: strength),
        ambience.picked.withValues(alpha: strength + (1 - strength) * 0.7),
        emphasis.clamp(0.0, 1.0),
      )!,
      _style.tintFor(own),
    );
  }

  /// The tint of a piece that a component would give [own].
  Color tint(Color own, {double emphasis = 0, double accent = 0}) {
    var tint = _takesAccent
        ? Color.lerp(
            base(own, emphasis: emphasis),
            _ambience.accent.withValues(alpha: own.a),
            accent.clamp(0.0, 1.0),
          )!
        : _style.tintFor(own, emphasis: emphasis, accent: accent);
    if (!_takesAccent &&
        _style.selectedTint != null &&
        emphasis > 0 &&
        darkness > 0) {
      // A light tint can't be told from glass over something light.
      final shade =
          0.16 * darkness * emphasis.clamp(0.0, 1.0) * (1 - accent.clamp(0, 1));
      tint = layerColors(tint, _style.darkContent.withValues(alpha: shade));
    }
    if (!_enabled) {
      tint = tint.withValues(alpha: tint.a * GlassEnabled.tintOpacity);
    }
    final veil = _veil.value.clamp(0.0, 1.0) * (1 - accent.clamp(0.0, 1.0));
    if (veil <= 0) return tint;
    final shade = (1 - darkness).round() == 1
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return layerColors(tint, shade.withValues(alpha: veil));
  }

  @override
  void dispose() {
    _sampler?.remove(this);
    _dark.dispose();
    _veil.dispose();
    _turned.dispose();
    super.dispose();
  }
}

/// Hands an ink to the content on its glass.
class GlassInkScope extends InheritedWidget {
  /// Gives [ink] to [child].
  const GlassInkScope({
    super.key,
    required this.ink,
    required this.style,
    required super.child,
  });

  /// The ink.
  final GlassInk ink;

  /// The style the ink has now. The ink itself stays the same.
  final GlassStyle style;

  /// The ink of the nearest glass, or null if there is none.
  static GlassInk? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassInkScope>()?.ink;

  @override
  bool updateShouldNotify(GlassInkScope oldWidget) =>
      !identical(ink, oldWidget.ink) || style != oldWidget.style;
}

/// Has one shape measure what is behind it by itself, for shapes that lie far
/// apart in their group, or that come out of another one.
class GlassShapeInk extends StatefulWidget {
  /// Gives [builder] an ink for its `GlassShape`, and the content in it.
  const GlassShapeInk({super.key, required this.builder});

  /// Builds the shape. The ink is null if the shape shares that of its group.
  final Widget Function(BuildContext context, GlassInk? ink) builder;

  @override
  State<GlassShapeInk> createState() => _GlassShapeInkState();
}

class _GlassShapeInkState extends State<GlassShapeInk>
    with TickerProviderStateMixin {
  late final GlassInk _ink = GlassInk(this);

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = GlassScopeData.of(context).source;
    final group = GlassInkScope.of(context);
    // Shapes that belong together share a tint from the backdrop. A darker one
    // would look chosen.
    final shares = group != null && GlassTheme.of(context).backdropTint > 0;
    if (shares) {
      _ink.configure(
        style: const GlassStyle.tinted(),
        enabled: true,
        source: source,
        darkGuess: true,
      );
    } else {
      _ink.follow(context, source);
    }
    final ink = shares ? group : _ink;
    return GlassInkScope(
      ink: ink,
      style: ink.style,
      child: Builder(
        builder: (context) => widget.builder(context, shares ? null : ink),
      ),
    );
  }
}

/// Gives text and icons in a `GlassGroup` the color that suits the glass.
///
/// The components do this by themselves. Use it for content on glass of your
/// own.
class GlassContent extends StatelessWidget {
  /// Colors [child]. [color] is for styles whose content is
  /// [GlassContentMode.themed].
  const GlassContent({super.key, required this.color, required this.child});

  /// The color on tinted glass.
  final Color color;

  /// The text and icons.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ink = GlassInkScope.of(context);
    if (ink == null) return _colored(color, child);
    return ListenableBuilder(
      listenable: ink,
      builder: (context, child) => _colored(ink.content(color), child!),
      child: child,
    );
  }

  static Widget _colored(Color color, Widget child) => IconTheme.merge(
    data: IconThemeData(color: color),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: color),
      child: child,
    ),
  );
}

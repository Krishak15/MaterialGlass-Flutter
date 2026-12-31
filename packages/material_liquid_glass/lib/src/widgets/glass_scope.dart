// The role of GlassScope.kt.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../engine/engine_policy.dart';
import '../engine/glass_backdrop_source.dart';
import '../engine/glass_engine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_style.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart';
import 'glass_ink.dart';

/// How a scope draws its glass. Apps can leave all of this alone.
@immutable
class GlassConfig {
  /// Creates a configuration. The defaults suit most apps.
  const GlassConfig({
    this.engine = GlassEngineKind.filter,
    this.blur = GlassBlur.pass,
    this.shareBackdrop = false,
    this.origin = GlassOrigin.auto,
    this.allowUntestedPlatforms = false,
  });

  /// The engine to use where it can run.
  final GlassEngineKind engine;

  /// Where the backdrop's blur happens. In a browser, a small blur in its own
  /// pass moves into the shader.
  final GlassBlur blur;

  /// Lets surfaces that don't overlap share one backdrop. Filter engine only.
  final bool shareBackdrop;

  /// For lining up the filter engine while testing.
  final GlassOrigin origin;

  /// For trying shader glass on a platform that isn't switched on yet.
  final bool allowUntestedPlatforms;

  @override
  bool operator ==(Object other) =>
      other is GlassConfig &&
      other.engine == engine &&
      other.blur == blur &&
      other.shareBackdrop == shareBackdrop &&
      other.origin == origin &&
      other.allowUntestedPlatforms == allowUntestedPlatforms;

  @override
  int get hashCode =>
      Object.hash(engine, blur, shareBackdrop, origin, allowUntestedPlatforms);
}

/// Hosts glass: [backdrop] is what the glass bends, and [child] holds the
/// glass, drawn on top.
///
/// Keeping the two apart is what lets every engine work, on every platform,
/// without changing the widgets inside.
class GlassScope extends StatefulWidget {
  /// Creates a host for glass.
  const GlassScope({
    super.key,
    required this.backdrop,
    required this.child,
    this.appearance = const GlassAppearance(),
    this.style,
    this.config = const GlassConfig(),
  });

  /// What the glass bends. It fills the scope and still takes touches where
  /// [child] lets them through.
  final Widget backdrop;

  /// Holds the glass, and anything else that goes over [backdrop].
  final Widget child;

  /// The look of any glass that doesn't set its own.
  final GlassAppearance appearance;

  /// What the glass is made of, such as `GlassStyle.clear()`. If not given, it is
  /// that of the `GlassTheme` around this scope, or tinted.
  final GlassStyle? style;

  /// How the glass is drawn.
  final GlassConfig config;

  @override
  State<GlassScope> createState() => _GlassScopeState();
}

class _GlassScopeState extends State<GlassScope> {
  final GlassBackdropSource _source = GlassBackdropSource();

  // Far above the ids the framework hands out for its own backdrop groups.
  static int _nextBackdropId = 1 << 30;
  final int _backdropId = _nextBackdropId++;

  @override
  void initState() {
    super.initState();
    if (widget.config.engine.usesShader) GlassProgram.instance.load();
  }

  @override
  void didUpdateWidget(GlassScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.config.engine.usesShader) GlassProgram.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return GlassScopeData(
      source: _source,
      backdropId: widget.config.shareBackdrop ? _backdropId : null,
      appearance: widget.appearance,
      config: widget.config,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GlassBackdrop(source: _source, child: widget.backdrop),
          if (widget.style case final style?)
            GlassTheme(style: style, child: widget.child)
          else
            widget.child,
        ],
      ),
    );
  }
}

/// The engine that draws the glass of [scope] now. It can change once the shader
/// has loaded, which `GlassProgram.instance` tells.
GlassEngineKind glassEngineAt(GlassScopeData scope) =>
    glassEngineFor(scope.config);

/// The engine that draws with [config] now, in a scope or not.
GlassEngineKind glassEngineFor(GlassConfig config) => resolveGlassEngine(
  config.engine,
  GlassCapabilities(
    platform: defaultTargetPlatform,
    isWeb: kIsWeb,
    shaderFilter: ui.ImageFilter.isShaderFilterSupported,
    program: GlassProgram.instance.state,
  ),
  allowUntestedPlatforms: config.allowUntestedPlatforms,
);

/// What a [GlassScope] tells the glass inside it.
class GlassScopeData extends InheritedWidget {
  /// Creates the data a scope hands down.
  const GlassScopeData({
    super.key,
    required this.source,
    required this.backdropId,
    required this.appearance,
    required this.config,
    this.real,
    required super.child,
  });

  /// The backdrop, for the engine that captures it.
  final GlassBackdropSource source;

  /// Shared by surfaces that may use one backdrop, or null.
  final int? backdropId;

  /// The look of glass that doesn't set its own.
  final GlassAppearance appearance;

  /// How the glass is drawn.
  final GlassConfig config;

  /// How glass would be drawn if a `GlassFlat` didn't have it painted.
  final GlassConfig? real;

  /// Returns the data of the nearest scope.
  ///
  /// Throws a [FlutterError] if there is none above [context].
  static GlassScopeData of(BuildContext context) {
    final data = context.dependOnInheritedWidgetOfExactType<GlassScopeData>();
    if (data == null) {
      throw FlutterError(
        'Glass was used outside a GlassScope.\n'
        'Wrap the screen in a GlassScope, with what the glass should bend as '
        'its backdrop and the glass itself in its child.',
      );
    }
    return data;
  }

  @override
  bool updateShouldNotify(GlassScopeData oldWidget) =>
      !identical(source, oldWidget.source) ||
      backdropId != oldWidget.backdropId ||
      appearance != oldWidget.appearance ||
      config != oldWidget.config ||
      real != oldWidget.real;
}

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Where the shader is in its life. None of these leaves a surface blank:
/// until [ready], glass draws its plain look.
enum GlassProgramState {
  /// Nobody has asked for the shader yet.
  cold,

  /// The shader is on its way.
  loading,

  /// The shader can draw.
  ready,

  /// The shader didn't load. See [GlassProgram.error].
  failed,
}

/// Loads the shader once and tells surfaces when it is there.
///
/// Statics live in one isolate, and each Flutter engine has its own, so two
/// engines in one app don't share this.
class GlassProgram extends ChangeNotifier {
  GlassProgram._();

  /// The one program of this isolate.
  static final GlassProgram instance = GlassProgram._();

  /// Where the shader is in the app's assets.
  static const String assetKey =
      'packages/material_liquid_glass/shaders/glass.frag';

  ui.FragmentProgram? _program;
  Future<void>? _pending;

  /// Where the shader is in its life.
  GlassProgramState get state => _state;
  GlassProgramState _state = GlassProgramState.cold;

  /// Why loading failed, if it did.
  Object? get error => _error;
  Object? _error;

  /// How long the last load took, for the speed test.
  Duration? get loadTime => _loadTime;
  Duration? _loadTime;

  /// Loads the shader. Never throws: a failure ends in
  /// [GlassProgramState.failed], and the plain look stays.
  Future<void> load() => _pending ??= _load();

  Future<void> _load() async {
    _state = GlassProgramState.loading;
    final watch = Stopwatch()..start();
    try {
      _program = await ui.FragmentProgram.fromAsset(assetKey);
      _state = GlassProgramState.ready;
    } catch (error, stack) {
      _error = error;
      _state = GlassProgramState.failed;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'material_liquid_glass',
          context: ErrorDescription('while loading the glass shader'),
        ),
      );
    }
    _loadTime = watch.elapsed;
    notifyListeners();
  }

  /// A new shader object. Only call this when [state] is
  /// [GlassProgramState.ready].
  ui.FragmentShader createShader() => _program!.fragmentShader();
}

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

/// Loads the shaders once and tells surfaces when they are there: that of the glass,
/// that of the lens which lies on it, that of a progressive blur, and that of text
/// made of glass.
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

  /// Where the shader of the lens is in the app's assets.
  static const String lensAssetKey =
      'packages/material_liquid_glass/shaders/lens.frag';

  /// Where the shader of a progressive blur is in the app's assets.
  static const String blurAssetKey =
      'packages/material_liquid_glass/shaders/progressive_blur.frag';

  /// Where the shader of glass text is in the app's assets.
  static const String tubeAssetKey =
      'packages/material_liquid_glass/shaders/tube.frag';

  ui.FragmentProgram? _program;
  ui.FragmentProgram? _lens;
  ui.FragmentProgram? _blur;
  ui.FragmentProgram? _tube;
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

  /// Loads the shaders. Never throws: a failure ends in
  /// [GlassProgramState.failed], and the plain look stays.
  Future<void> load() => _pending ??= _load();

  Future<void> _load() async {
    _state = GlassProgramState.loading;
    final watch = Stopwatch()..start();
    try {
      final [program, lens, blur, tube] = await Future.wait([
        ui.FragmentProgram.fromAsset(assetKey),
        ui.FragmentProgram.fromAsset(lensAssetKey),
        ui.FragmentProgram.fromAsset(blurAssetKey),
        ui.FragmentProgram.fromAsset(tubeAssetKey),
      ]);
      _program = program;
      _lens = lens;
      _blur = blur;
      _tube = tube;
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

  /// A new shader object for a lens, under the same condition.
  ui.FragmentShader createLensShader() => _lens!.fragmentShader();

  /// A new shader object for a progressive blur, under the same condition.
  ui.FragmentShader createBlurShader() => _blur!.fragmentShader();

  /// A new shader object for glass text, under the same condition.
  ui.FragmentShader createTubeShader() => _tube!.fragmentShader();
}

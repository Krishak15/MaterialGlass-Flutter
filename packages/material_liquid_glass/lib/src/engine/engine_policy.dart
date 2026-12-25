import 'package:flutter/foundation.dart';

import '../shader/glass_program.dart';
import 'glass_engine.dart';

/// What this device and platform can do, gathered in one place so the choice
/// below can be tested without a device.
@immutable
class GlassCapabilities {
  /// Creates a description of a device.
  const GlassCapabilities({
    required this.platform,
    required this.isWeb,
    required this.shaderFilter,
    required this.program,
  });

  /// The platform the app runs on.
  final TargetPlatform platform;

  /// Whether the app runs in a browser.
  final bool isWeb;

  /// Whether the renderer accepts a shader as a filter.
  final bool shaderFilter;

  /// Where the shader is in its life.
  final GlassProgramState program;
}

/// Platforms where shader glass is switched on, outside browsers.
///
/// Any other platform gets [GlassEngineKind.frosted], never an error.
const Set<TargetPlatform> kShaderGlassPlatforms = {
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
};

/// Whether shader glass is switched on in browsers.
///
/// Browsers can't run a shader as a filter, so they get
/// [GlassEngineKind.capture].
const bool kShaderGlassOnWeb = true;

/// The largest blur, as a sigma in physical pixels, that browsers do inside
/// the shader. Its nine reads show as separate copies in a larger one.
const double kMaxShaderBlurSigmaOnWeb = 2;

/// Picks the engine that can run now, starting from the [wanted] one.
GlassEngineKind resolveGlassEngine(
  GlassEngineKind wanted,
  GlassCapabilities capabilities, {
  bool allowUntestedPlatforms = false,
}) {
  if (!wanted.usesShader) return wanted;
  final tested = capabilities.isWeb
      ? kShaderGlassOnWeb
      : kShaderGlassPlatforms.contains(capabilities.platform);
  if (!tested && !allowUntestedPlatforms) return GlassEngineKind.frosted;
  if (capabilities.program != GlassProgramState.ready) {
    return GlassEngineKind.frosted;
  }
  if (wanted == GlassEngineKind.filter && !capabilities.shaderFilter) {
    return GlassEngineKind.capture;
  }
  return wanted;
}

/// Picks where the blur happens, and how large the capture engine's copy of
/// the backdrop is, starting from the [wanted] place.
///
/// In a browser a blur in its own pass is most of what the glass costs. A
/// small one moves into the shader. A larger one works on a copy at half the
/// size, which the blur hides.
({GlassBlur blur, double captureScale}) resolveGlassBlur(
  GlassBlur wanted, {
  required bool isWeb,
  required double sigmaPx,
}) {
  if (!isWeb || wanted != GlassBlur.pass || sigmaPx <= 0) {
    return (blur: wanted, captureScale: 1);
  }
  return sigmaPx <= kMaxShaderBlurSigmaOnWeb
      ? (blur: GlassBlur.shader, captureScale: 1)
      : (blur: GlassBlur.pass, captureScale: 0.5);
}

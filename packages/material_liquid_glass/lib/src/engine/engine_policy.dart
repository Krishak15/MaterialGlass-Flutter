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

/// Platforms where shader glass has been tested and is switched on.
///
/// Adding another platform starts with a line here, once its own tests pass.
/// Until then it gets [GlassEngineKind.frosted], never an error.
const Set<TargetPlatform> kShaderGlassPlatforms = {
  TargetPlatform.android,
  TargetPlatform.iOS,
};

/// Whether shader glass is switched on in browsers.
const bool kShaderGlassOnWeb = false;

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

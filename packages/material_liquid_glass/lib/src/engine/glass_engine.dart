import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import '../shader/glass_uniforms.dart';
import 'glass_backdrop_source.dart';
import 'glass_underlay.dart';

/// How a surface gets drawn. Which ones can run depends on the platform, and
/// only `engine_policy.dart` knows about that.
enum GlassEngineKind {
  /// Tint and border only. Runs everywhere.
  tint,

  /// Tint and border over a plain blur. Runs everywhere.
  frosted,

  /// The shader as a filter over whatever is already on screen.
  filter,

  /// The shader painting from an image of the scope's backdrop.
  capture;

  /// Whether this engine needs the shader.
  bool get usesShader => this == filter || this == capture;
}

/// Where the 2 dp blur happens.
enum GlassBlur {
  /// Nowhere. Sharp glass.
  none,

  /// In its own pass before the shader, as in the original.
  pass,

  /// Inside the shader, with nine reads for each one.
  shader,
}

/// One surface to draw: up to [kMaxGlassShapes] shapes that may merge.
///
/// This and [GlassSurface] are the line between glass and platform. Nothing
/// above it knows how pixels get behind the glass.
@immutable
class GlassPaintRequest {
  /// Creates a request to draw one surface.
  const GlassPaintRequest({
    required this.shapes,
    required this.bounds,
    required this.appearance,
    required this.blur,
    required this.devicePixelRatio,
    required this.toView,
    required this.viewSize,
    required this.source,
    this.origin = GlassOrigin.auto,
    this.backdropId,
    this.captureScale = 1,
    this.under,
    this.lens,
    this.presence = 1,
  });

  /// In logical pixels, relative to the group. Never empty.
  final List<GlassShapeData> shapes;

  /// Everything the shapes can draw into, in the same space.
  final Rect bounds;

  /// The look of the glass.
  final GlassAppearance appearance;

  /// Where the blur happens.
  final GlassBlur blur;

  /// Physical pixels for each logical one.
  final double devicePixelRatio;

  /// How the group's own space lies in the view, in logical pixels. Engines ask
  /// for it while the frame's scene is put together, when it is final.
  final ValueGetter<GlassAffine> toView;

  /// The view, in logical pixels.
  final Size viewSize;

  /// The scope's backdrop, for engines that capture it.
  final GlassBackdropSource source;

  /// How the filter engine lines up the texture. Leave it on auto.
  final GlassOrigin origin;

  /// Set when several surfaces may share one backdrop.
  final int? backdropId;

  /// How large the capture engine's copy of the backdrop is. 1 is every
  /// physical pixel, and 0.5 is half of them each way.
  final double captureScale;

  /// The glass this glass lies on, if it bends that too.
  final GlassUnderlay? under;

  /// Set if this is a lens on other glass. Its one shape has a shader of its own.
  final GlassLensOptics? lens;

  /// How much of the glass is there. [shapes] and [appearance] have it in them.
  /// Engines that draw over the backdrop, rather than bend it, fade by it too.
  final double presence;

  /// The blur's sigma, in physical pixels.
  double get blurSigmaPx =>
      blurSigmaFromRadius(appearance.blurRadius * devicePixelRatio);
}

/// Draws one surface and owns what it needs for that.
abstract interface class GlassSurface {
  /// Paints the glass. The group paints its content on top afterwards.
  void paint(PaintingContext context, Offset offset, GlassPaintRequest request);

  /// Frees what the surface holds.
  void dispose();
}

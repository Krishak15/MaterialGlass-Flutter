// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import 'glass_underlay.dart';

/// A picture of what lies on the glass under a lens. It is drawn again only when
/// that changes, and not when it or the lens moves.
class LensLabels {
  ui.Image? _image;
  RenderGlassUnderContent? _content;
  int? _version;
  double? _ratio;

  /// The picture, and how a place in the space of [toView] turns into one in it,
  /// from 0 to 1. Null if there is nothing to show. It is a little larger
  /// than on the screen, as the lens magnifies it.
  ({ui.Image image, GlassAffine place})? of(
    GlassUnderlay? under,
    GlassAffine toView,
    double devicePixelRatio,
  ) {
    final ratio = 1.2 * devicePixelRatio;
    final content = under?.content;
    if (content == null || content.size.isEmpty) return null;
    final fromView = GlassAffine.of(content.getTransformTo(null));
    if (fromView.isFlat) return null;
    final size = content.size;
    final width = math.max(1, (size.width * ratio).ceil());
    final height = math.max(1, (size.height * ratio).ceil());
    var image = _image;
    if (image == null ||
        !identical(content, _content) ||
        content.version != _version ||
        ratio != _ratio) {
      final builder = ui.SceneBuilder()
        ..pushTransform(Matrix4.diagonal3Values(ratio, ratio, 1).storage);
      content.picture!.addToScene(builder);
      builder.pop();
      final scene = builder.build();
      try {
        image = scene.toImageSync(width, height);
      } finally {
        scene.dispose();
      }
      _image?.dispose();
      _image = image;
      _content = content;
      _version = content.version;
      _ratio = ratio;
    }
    return (
      image: image,
      place: toView
          .then(fromView.inverse)
          .then(GlassAffine(ratio / width, 0, 0, ratio / height, 0, 0)),
    );
  }

  void dispose() {
    _image?.dispose();
    _image = null;
    _content = null;
  }
}

// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'glass_engine.dart';

/// Glass without the shader: a tint and a border in the same shapes, with or
/// without a blur. It is the fallback, and what other platforms get until
/// their engine is ready. Shapes don't melt together here.
class PlainSurface implements GlassSurface {
  PlainSurface({required this.frosted});

  final bool frosted;

  final Paint _fill = Paint();
  final Paint _border = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    GlassPaintRequest request,
  ) {
    final outlines = [for (final shape in request.shapes) shape.path];
    if (frosted) {
      final path = Path();
      for (final outline in outlines) {
        path.addPath(outline, Offset.zero);
      }
      // Stronger than the glass's own blur: it has no edge to show depth.
      final sigma =
          blurSigmaForFrost(request.appearance.blurRadius) * request.presence;
      context.pushClipPath(true, offset, request.bounds, path, (
        context,
        offset,
      ) {
        context.pushLayer(
          BackdropFilterLayer(
            filter: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
          ),
          paintTransparent(request.bounds),
          offset,
        );
      });
    }
    final canvas = context.canvas;
    _border.color = Color.fromRGBO(255, 255, 255, 0.25 * request.presence);
    for (var i = 0; i < outlines.length; i++) {
      final outline = outlines[i].shift(offset);
      _fill.color = request.shapes[i].tint;
      canvas.drawPath(outline, _fill);
      // Inside the edge.
      final inner = request.shapes[i].deflate(0.5);
      if (inner.isEmpty) continue;
      canvas.drawPath(inner.path.shift(offset), _border);
    }
  }

  @override
  void dispose() {}
}

/// Logical pixels, for the frosted look only.
double blurSigmaForFrost(double blurRadius) => 6 + blurRadius;

/// Gives a filter layer something to hold, so it isn't dropped as empty.
PaintingContextCallback paintTransparent(Rect bounds) {
  return (context, offset) {
    context.canvas.drawRect(
      bounds.shift(offset),
      Paint()..color = const Color(0x00000000),
    );
  };
}

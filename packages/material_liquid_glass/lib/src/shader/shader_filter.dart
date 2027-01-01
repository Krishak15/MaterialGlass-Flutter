// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

typedef _SampledFilter = ui.ImageFilter Function(
  ui.FragmentShader shader, {
  ui.FilterQuality filterQuality,
});

// Flutter 3.50 added the quality. Older versions don't have the name, so only the
// tear-off can tell. As an Object, or the newer ones would call the check needless.
const Object _filter = ui.ImageFilter.shader;

/// Runs [shader] as a filter that reads smoothly between pixels. The nearest pixel
/// alone makes bent edges jagged.
///
/// Before Flutter 3.50 that takes [smoothFilterInput] as well.
ui.ImageFilter shaderFilter(ui.FragmentShader shader) {
  const make = _filter;
  return make is _SampledFilter
      ? make(shader, filterQuality: ui.FilterQuality.low)
      : ui.ImageFilter.shader(shader);
}

/// Makes [shader] read smoothly between pixels where a filter takes no quality.
/// Once for each shader will do.
///
/// There the engine puts its own texture in the first sampler, but keeps the
/// sampling set for it. So this sets a one-pixel stand-in, only for its sampling.
void smoothFilterInput(ui.FragmentShader shader) {
  if (_filter is _SampledFilter) return;
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawPaint(ui.Paint());
  final picture = recorder.endRecording();
  final image = picture.toImageSync(1, 1);
  shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
  // The shader keeps its own hold on the pixels.
  image.dispose();
  picture.dispose();
}

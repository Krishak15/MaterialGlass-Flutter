// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../model/glass_affine.dart';
import 'capture_engine.dart';
import 'glass_backdrop_source.dart';

/// Someone who needs to know what a part of the backdrop looks like.
abstract interface class BackdropReader {
  void read(BackdropSample sample);
}

/// Small copies of a scope's backdrop, taken when it changes.
///
/// One copy serves all of the glass in the scope. It is taken at most every
/// [interval], and never while nothing moves.
class GlassBackdropSampler {
  GlassBackdropSampler(this._source);

  static const Duration interval = Duration(milliseconds: 120);

  /// The longer side of a copy, in pixels.
  static const double _longSide = 160;

  final GlassBackdropSource _source;
  final Set<BackdropReader> _readers = {};
  BackdropSample? _sample;
  Timer? _wait;
  bool _stale = true;
  bool _reading = false;

  static final Set<GlassBackdropSampler> _live = {};
  static bool _hooked = false;

  void add(BackdropReader reader) {
    _readers.add(reader);
    _live.add(this);
    if (!_hooked) {
      _hooked = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        if (_live.isEmpty) return;
        // After every other callback of this kind, so the frame is painted.
        SchedulerBinding.instance.addPostFrameCallback((_) {
          for (final sampler in _live.toList()) {
            sampler._afterFrame();
          }
        });
      });
    }
    // It may have come after the last frame changed anything.
    SchedulerBinding.instance.scheduleFrame();
  }

  void remove(BackdropReader reader) {
    _readers.remove(reader);
    if (_readers.isNotEmpty) return;
    _live.remove(this);
    _wait?.cancel();
    _wait = null;
    _sample = null;
    _stale = true;
  }

  /// The backdrop is being drawn anew.
  void changed() => _stale = true;

  void _afterFrame() {
    if (_stale && !_reading && _wait == null) {
      unawaited(_copy());
    } else {
      // The glass may have moved over a backdrop that didn't.
      _tell();
    }
  }

  void _tell() {
    final sample = _sample;
    if (sample == null) return;
    for (final reader in _readers.toList()) {
      reader.read(sample);
    }
  }

  Future<void> _copy() async {
    final render = _source.render;
    final layer = render?.backdropLayer;
    if (render == null || layer == null || render.size.isEmpty) return;
    var dirty = false;
    assert(() {
      dirty = render.debugNeedsPaint;
      return true;
    }());
    if (dirty) return;
    _stale = false;
    _reading = true;
    final ratio = math.min(1.0, _longSide / render.size.longestSide);
    final box = Offset.zero & render.size;
    final image = CaptureSurface.copyFromFrame
        ? layer.toImageFromFrame(box, pixelRatio: ratio)
        : layer.toImageSync(box, pixelRatio: ratio);
    ByteData? bytes;
    final width = image?.width ?? 0;
    final height = image?.height ?? 0;
    try {
      bytes = await image?.toByteData();
    } on Exception catch (error) {
      // Glass that can't be measured keeps the content color it has.
      debugPrint('The backdrop of a GlassScope could not be read: $error');
    } finally {
      image?.dispose();
      _reading = false;
    }
    if (_readers.isEmpty) return;
    if (bytes != null) {
      _sample = BackdropSample(bytes, width, height, ratio, render);
      _tell();
    }
    _wait = Timer(interval, () {
      _wait = null;
      if (_stale) unawaited(_copy());
    });
  }
}

/// A small copy of the backdrop.
class BackdropSample {
  BackdropSample(this._bytes, this.width, this.height, this._ratio, this._from);

  final ByteData _bytes;
  final int width;
  final int height;
  final double _ratio;
  final RenderBox _from;

  /// Whether it is asked where something is going to be, and not where it is.
  /// What moves for a moment, such as a panel that opens, then answers with the
  /// place it comes to rest, so that nothing changes color on the way.
  static bool isLookingAhead = false;

  /// The colors behind [box], which is in the space of [render]. Empty if it is
  /// off the backdrop. At most 64, evenly spread.
  List<ui.Color> behind(RenderBox render, Rect box) {
    if (!_from.attached || !render.attached) return const [];
    final GlassAffine toView;
    isLookingAhead = true;
    try {
      toView = GlassAffine.of(render.getTransformTo(null));
    } finally {
      isLookingAhead = false;
    }
    final fromView = GlassAffine.of(_from.getTransformTo(null));
    if (toView.isFlat || fromView.isFlat) return const [];
    final there = toView
        .then(fromView.inverse)
        .box(box)
        .intersect(Offset.zero & _from.size);
    if (there.width <= 0 || there.height <= 0) return const [];
    final left = there.left * _ratio;
    final top = there.top * _ratio;
    final across = math.min(8, math.max(1, (there.width * _ratio).round()));
    final down = math.min(8, math.max(1, (there.height * _ratio).round()));
    final colors = <ui.Color>[];
    for (var j = 0; j < down; j++) {
      for (var i = 0; i < across; i++) {
        final x = left + there.width * _ratio * (i + 0.5) / across;
        final y = top + there.height * _ratio * (j + 0.5) / down;
        final at =
            4 *
            (math.min<int>(height - 1, y.floor()) * width +
                math.min<int>(width - 1, x.floor()));
        // Premultiplied. Clear parts of the backdrop count as black, which is
        // what is behind an app.
        colors.add(
          ui.Color.from(
            alpha: 1,
            red: _bytes.getUint8(at) / 255,
            green: _bytes.getUint8(at + 1) / 255,
            blue: _bytes.getUint8(at + 2) / 255,
          ),
        );
      }
    }
    return colors;
  }
}

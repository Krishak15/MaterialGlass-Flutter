import 'dart:math' as math;
import 'dart:ui';

/// The numbers from one run. Times are milliseconds.
class RunStats {
  RunStats._(this.values);

  /// Works the numbers out from [steady] frames, and from the [first] ones
  /// after the glass appeared.
  ///
  /// Raster time is processor time on the raster thread. A slow graphics chip
  /// shows up as missed frames and a low frame rate instead, so both matter.
  factory RunStats.from({
    required List<FrameTiming> first,
    required List<FrameTiming> steady,
    required double refreshRate,
  }) {
    final period = 1e6 / refreshRate;
    final starts = [
      for (final frame in steady)
        frame.timestampInMicroseconds(FramePhase.vsyncStart),
    ]..sort();
    var missed = 0;
    for (var i = 1; i < starts.length; i++) {
      missed += math.max(0, ((starts[i] - starts[i - 1]) / period).round() - 1);
    }
    final seconds =
        starts.length < 2 ? 0.0 : (starts.last - starts.first) / 1e6;
    final build = _sorted(steady, (frame) => frame.buildDuration);
    final raster = _sorted(steady, (frame) => frame.rasterDuration);
    final span = _sorted(steady, (frame) => frame.totalSpan);
    final firstRaster = _sorted(first, (frame) => frame.rasterDuration);
    final frames = steady.length;
    return RunStats._({
      'frames': frames,
      'fps': _round(seconds == 0 ? 0 : (frames - 1) / seconds),
      'missed': missed,
      'missed_pct':
          _round(frames == 0 ? 0 : 100 * missed / (frames + missed)),
      'build_p50': percentile(build, 50),
      'build_p95': percentile(build, 95),
      'raster_p50': percentile(raster, 50),
      'raster_p95': percentile(raster, 95),
      'raster_p99': percentile(raster, 99),
      'raster_max': percentile(raster, 100),
      'span_p95': percentile(span, 95),
      'first_raster_max': percentile(firstRaster, 100),
    });
  }

  final Map<String, num> values;

  static List<double> _sorted(
    List<FrameTiming> frames,
    Duration Function(FrameTiming) pick,
  ) =>
      [for (final frame in frames) pick(frame).inMicroseconds / 1000]..sort();

  /// The value that [percent] of the [sorted] list is at or below.
  static double percentile(List<double> sorted, int percent) {
    if (sorted.isEmpty) return 0;
    final rank = (percent / 100 * sorted.length).ceil().clamp(1, sorted.length);
    return _round(sorted[rank - 1]);
  }

  static double _round(double value) => (value * 100).roundToDouble() / 100;
}

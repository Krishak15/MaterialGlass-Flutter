import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'backdrops.dart';
import 'glass_samples.dart';
import 'plan.dart';
import 'stats.dart';
import 'ui.dart';

/// Runs every variant in every scene, then shows the numbers to send back.
class SpeedTestPage extends StatefulWidget {
  const SpeedTestPage({super.key});

  @override
  State<SpeedTestPage> createState() => _SpeedTestPageState();
}

class _SpeedTestPageState extends State<SpeedTestPage>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);

  BenchScene _scene = BenchScene.feed;
  BenchVariant _variant = kVariants.first;
  bool _playing = false;
  String? _results;
  String? _summary;
  bool _copied = false;

  /// Where new frames go. Null drops them.
  List<ui.FrameTiming>? _sink;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _onTimings(List<ui.FrameTiming> timings) => _sink?.addAll(timings);

  void _tick(Duration elapsed) {
    _seconds.value = elapsed.inMicroseconds / 1e6;
    // Flips every 900 ms, whatever the frame rate.
    final playing =
        !_scene.toggles || (elapsed.inMilliseconds ~/ 900).isOdd;
    if (playing != _playing) setState(() => _playing = playing);
  }

  Future<void> _run() async {
    final view = View.of(context);
    final refreshRate = view.display.refreshRate;
    final runs = <Map<String, Object>>[];
    for (final scene in BenchScene.values) {
      for (final variant in kVariants) {
        // Nothing but the feed for a moment, so runs don't leak into each other.
        setState(() {
          _scene = scene;
          _variant = kVariants.first;
        });
        _sink = null;
        await Future<void>.delayed(kGap);
        if (!mounted) return;

        final first = <ui.FrameTiming>[];
        final steady = <ui.FrameTiming>[];
        setState(() => _variant = variant);
        _sink = first;
        await Future<void>.delayed(kFirstLook);
        _sink = steady;
        await Future<void>.delayed(kSteady);
        _sink = null;
        if (!mounted) return;
        runs.add({
          'scene': scene.name,
          'variant': variant.id,
          ...RunStats.from(
            first: first,
            steady: steady,
            refreshRate: refreshRate,
          ).values,
        });
      }
    }
    _ticker.stop();

    final report = <String, Object?>{
      'test': 'material_liquid_glass phase 0, v1',
      'mode': kReleaseMode
          ? 'release'
          : kProfileMode
              ? 'profile'
              : 'DEBUG, not usable',
      'os': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'dart': Platform.version.split(' ').first,
      'refresh_hz': refreshRate,
      'pixel_ratio': view.devicePixelRatio,
      'size_px': [view.physicalSize.width, view.physicalSize.height],
      'shader_filter': ui.ImageFilter.isShaderFilterSupported,
      'shader_state': GlassProgram.instance.state.name,
      'shader_error': GlassProgram.instance.error?.toString(),
      'shader_load_ms':
          (GlassProgram.instance.loadTime?.inMicroseconds ?? 0) / 1000,
      'warm_up': const bool.fromEnvironment('WARM_UP', defaultValue: true),
      'runs': runs,
    };
    // One run to a line keeps it short enough to paste.
    final text = const JsonEncoder().convert(report).replaceAll('},{', '},\n{');
    // Long lines are cut in the console, so print it in pieces.
    debugPrint('MATERIAL_GLASS_RESULTS_START');
    text.split('\n').forEach(debugPrint);
    debugPrint('MATERIAL_GLASS_RESULTS_END');
    setState(() {
      _results = text;
      _summary = [
        for (final run in runs)
          '${run['scene']} / ${run['variant']}: ${run['fps']} fps, '
              '${run['missed_pct']}% missed, '
              'raster p95 ${run['raster_p95']} ms',
      ].join('\n');
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    if (results != null) return _resultsView(results);
    final config = _variant.config;
    final backdrop = MovingFeed(seconds: _seconds);
    final glass = SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (var i = 0; i < _scene.groups; i++)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SampleControls(
                playing: _playing,
                onPlayingChanged: (_) {},
              ),
            ),
        ],
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (config == null)
          backdrop
        else
          GlassScope(
            key: ValueKey(_variant.id),
            backdrop: backdrop,
            config: config,
            // Not the default, so that results compare with earlier ones.
            child: IgnorePointer(child: GlassMotion(speed: 1, child: glass)),
          ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              color: kPaper,
              child: Text(
                '${_scene.label}\n${_variant.label}',
                textAlign: TextAlign.center,
                style: kBody,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultsView(String results) {
    return ColoredBox(
      color: kPaper,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Done',
              style: kBody.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            PlainButton(
              _copied ? 'Copied' : 'Copy the results',
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: results));
                if (mounted) setState(() => _copied = true);
              },
            ),
            const SizedBox(height: 16),
            Text(_summary ?? '', style: kBody.copyWith(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

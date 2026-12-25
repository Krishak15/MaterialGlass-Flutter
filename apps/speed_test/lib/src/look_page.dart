import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'backdrops.dart';
import 'glass_samples.dart';
import 'plan.dart';
import 'ui.dart';

/// Try the controls by hand, over dots or over the moving feed.
class LookPage extends StatefulWidget {
  const LookPage({super.key});

  @override
  State<LookPage> createState() => _LookPageState();
}

class _LookPageState extends State<LookPage>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker;
  int _variant = kVariants.indexWhere((v) => v.id == 'filter_pass');
  bool _playing = false;
  bool _moving = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _nextVariant() {
    // Skips "No glass".
    setState(() => _variant = _variant % (kVariants.length - 1) + 1);
  }

  void _toggleMoving() {
    setState(() => _moving = !_moving);
    if (_moving) {
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final variant = kVariants[_variant];
    return GlassScope(
      config: variant.config!,
      backdrop: _moving ? MovingFeed(seconds: _seconds) : const DotGrid(),
      child: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PlainButton(variant.label, onTap: _nextVariant),
                PlainButton(
                  _moving ? 'Moving feed' : 'Dots',
                  onTap: _toggleMoving,
                  on: false,
                ),
              ],
            ),
            const Spacer(),
            SampleControls(
              playing: _playing,
              onPlayingChanged: (value) => setState(() => _playing = value),
            ),
          ],
        ),
      ),
    );
  }
}

/// Checks that glass lands where it should. With no bend and no blur, the
/// dots must run straight through, and the tint must fill the outline.
class AlignmentPage extends StatefulWidget {
  const AlignmentPage({super.key});

  @override
  State<AlignmentPage> createState() => _AlignmentPageState();
}

class _AlignmentPageState extends State<AlignmentPage> {
  static const _still = GlassAppearance(strength: 0, aberration: 0);

  GlassEngineKind _engine = GlassEngineKind.filter;
  GlassBlur _blur = GlassBlur.none;
  GlassOrigin _origin = GlassOrigin.auto;

  @override
  Widget build(BuildContext context) {
    return GlassScope(
      appearance: _still,
      config: GlassConfig(engine: _engine, blur: _blur, origin: _origin),
      backdrop: const DotGrid(),
      child: Stack(
        children: [
          const Positioned(left: -20, top: 60, child: _Outlined()),
          const Positioned(right: 24, top: 190, child: _Outlined()),
          const Center(child: _Outlined()),
          const Positioned(right: -30, bottom: 24, child: _Outlined()),
          Positioned(
            left: 16,
            right: 16,
            bottom: 170,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PlainButton(
                  'Engine: ${_engine.name}',
                  onTap: () => setState(() {
                    _engine = _engine == GlassEngineKind.filter
                        ? GlassEngineKind.capture
                        : GlassEngineKind.filter;
                  }),
                ),
                PlainButton(
                  'Blur: ${_blur.name}',
                  on: false,
                  onTap: () => setState(() {
                    _blur = GlassBlur
                        .values[(_blur.index + 1) % GlassBlur.values.length];
                  }),
                ),
                PlainButton(
                  'Origin: ${_origin.name}',
                  on: false,
                  onTap: () => setState(() {
                    // The last one is for the capture engine alone.
                    _origin = GlassOrigin.values[
                        (_origin.index + 1) % (GlassOrigin.values.length - 1)];
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Outlined extends StatelessWidget {
  const _Outlined();

  @override
  Widget build(BuildContext context) {
    return GlassGroup(
      child: GlassShape(
        spec: () => const GlassShapeSpec(
          corners: GlassCorners.all(32),
          tint: Color(0x4D3F6FD8),
        ),
        child: Container(
          width: 190,
          height: 88,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFD02020)),
          ),
        ),
      ),
    );
  }
}

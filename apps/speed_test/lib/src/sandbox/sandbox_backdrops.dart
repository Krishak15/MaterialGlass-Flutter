import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../backdrops.dart';
import 'palette.dart';

/// What the glass bends.
enum SandboxBackdrop {
  photo('Photo'),
  dots('Dots'),
  stripes('Stripes'),
  scene('Scene'),
  gallery('Gallery'),
  feed('Moving feed'),
  bands('Dark and light');

  const SandboxBackdrop(this.label);
  final String label;

  Widget build(SandboxPalette palette) => switch (this) {
    SandboxBackdrop.dots => PaletteDots(palette: palette),
    SandboxBackdrop.photo => Image.asset(
      SandboxSettings.instance.photo.asset,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      // Keeps the last one until the next has loaded.
      gaplessPlayback: true,
      excludeFromSemantics: true,
    ),
    SandboxBackdrop.stripes => CustomPaint(
      size: Size.infinite,
      painter: _StripesPainter(palette),
    ),
    SandboxBackdrop.scene => const SceneTile(seed: 3),
    SandboxBackdrop.gallery => const _Gallery(),
    SandboxBackdrop.feed => const _LiveFeed(),
    SandboxBackdrop.bands => const _LiveFeed(bands: true),
  };
}

/// Dots without end. Drag anywhere the glass isn't to move them.
class PaletteDots extends StatefulWidget {
  const PaletteDots({super.key, required this.palette});

  final SandboxPalette palette;

  @override
  State<PaletteDots> createState() => _PaletteDotsState();
}

class _PaletteDotsState extends State<PaletteDots> {
  Offset _moved = Offset.zero;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onPanUpdate: (details) => setState(() => _moved += details.delta),
    child: CustomPaint(
      size: Size.infinite,
      painter: _DotsPainter(
        widget.palette.surface,
        widget.palette.primary.accent,
        _moved,
      ),
    ),
  );
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.surface, this.dots, this.moved);

  final Color surface;
  final Color dots;
  final Offset moved;

  static const double _step = 24;
  static const double _radius = 2;

  /// The first dot that shows, even in part, along one side.
  static double _first(double moved) =>
      (_step / 2 + moved + _radius) % _step - _radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = surface);
    final dot = Paint()..color = dots;
    for (var y = _first(moved.dy); y < size.height + _radius; y += _step) {
      for (var x = _first(moved.dx); x < size.width + _radius; x += _step) {
        canvas.drawCircle(Offset(x, y), _radius, dot);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DotsPainter oldDelegate) =>
      oldDelegate.surface != surface ||
      oldDelegate.dots != dots ||
      oldDelegate.moved != moved;
}

/// Bands of the accent colors. The straight edges show how the glass bends.
class _StripesPainter extends CustomPainter {
  const _StripesPainter(this.palette);

  final SandboxPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [
      for (final role in ColorRole.values) ...[
        palette.role(role).accent,
        palette.role(role).container,
      ],
    ];
    const band = 36.0;
    final reach =
        math.sqrt(size.width * size.width + size.height * size.height) / 2;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 6);
    var i = 0;
    for (var x = -reach; x < reach; x += band) {
      canvas.drawRect(
        Rect.fromLTWH(x, -reach, band + 1, reach * 2),
        Paint()..color = colors[i % colors.length],
      );
      i++;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) =>
      !identical(oldDelegate.palette, palette);
}

/// A little landscape. Each seed looks different and always the same.
class SceneTile extends StatelessWidget {
  const SceneTile({super.key, required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.infinite, painter: _ScenePainter(seed)),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final hue = (seed * 67 % 360).toDouble();
    Color color(double shift, double saturation, double value) =>
        HSVColor.fromAHSV(1, (hue + shift) % 360, saturation, value).toColor();
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color(0, 0.6, 0.85), color(40, 0.35, 1)],
          ).createShader(area),
      )
      ..drawCircle(
        Offset(size.width * (0.25 + seed % 4 * 0.17), size.height * 0.3),
        size.shortestSide * 0.12,
        Paint()..color = const Color(0xFFFFF4D6),
      );
    for (var layer = 0; layer < 3; layer++) {
      final base = size.height * (0.52 + layer * 0.15);
      final wave = size.height * 0.07;
      final path = Path()..moveTo(0, size.height);
      for (var step = 0; step <= 24; step++) {
        final x = size.width * step / 24;
        final angle = step / 24 * math.pi * (2 + layer) + seed * 1.3 + layer;
        path.lineTo(x, base + math.sin(angle) * wave);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = color(150 + layer * 14, 0.55, 0.6 - layer * 0.15),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) => oldDelegate.seed != seed;
}

/// The photos of the backdrops, over and over, to scroll with anything.
class PhotoGrid extends StatelessWidget {
  const PhotoGrid({super.key, this.shift = 0});

  /// Which photo comes first.
  final int shift;

  @override
  Widget build(BuildContext context) {
    const photos = SandboxPhoto.values;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: GridView.builder(
        key: ValueKey(shift),
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 260,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.8,
        ),
        itemCount: 60,
        itemBuilder: (context, index) => ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            // Neighbors differ in every direction.
            photos[(index * 4 + shift + 5) % photos.length].asset,
            fit: BoxFit.cover,
            cacheWidth: 780,
          ),
        ),
      ),
    );
  }
}

/// Scroll it under the glass.
class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemCount: 60,
      itemBuilder: (context, index) => SceneTile(seed: index),
    );
  }
}

/// The speed test's feed, or dark and light bands, moving by itself.
class _LiveFeed extends StatefulWidget {
  const _LiveFeed({this.bands = false});

  final bool bands;

  @override
  State<_LiveFeed> createState() => _LiveFeedState();
}

class _LiveFeedState extends State<_LiveFeed>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.bands
      ? CustomPaint(size: Size.infinite, painter: _BandsPainter(_seconds))
      : MovingFeed(seconds: _seconds);
}

/// Dark and light passing by, to see text on the glass follow them.
class _BandsPainter extends CustomPainter {
  _BandsPainter(this.seconds) : super(repaint: seconds);

  final ValueNotifier<double> seconds;

  @override
  void paint(Canvas canvas, Size size) {
    const band = 420.0;
    const slant = 90.0;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(const Color(0xFFF6F3EE), BlendMode.src);
    final dark = Paint()..color = const Color(0xFF14181F);
    final dots = [
      for (final color in const [
        0xFFE4572E,
        0xFF2E86AB,
        0xFFF3A712,
        0xFF76B041,
      ])
        Paint()..color = Color(color),
    ];
    final start = (seconds.value * 45) % (2 * band) - 2 * band - slant;
    for (var x = start; x < size.width + slant; x += 2 * band) {
      canvas.drawPath(
        Path()
          ..moveTo(x + slant, 0)
          ..lineTo(x + slant + band, 0)
          ..lineTo(x + band, size.height)
          ..lineTo(x, size.height)
          ..close(),
        dark,
      );
      for (var y = 40.0; y < size.height; y += 76) {
        for (var i = 0; i < 12; i++) {
          canvas.drawCircle(
            Offset(x + i * 70 + (y % 3) * 12, y),
            9,
            dots[(i + y ~/ 76) % 4],
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BandsPainter oldDelegate) => false;
}

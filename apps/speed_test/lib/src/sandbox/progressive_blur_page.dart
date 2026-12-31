import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import '../site/site_bridge.dart';
import 'controls.dart';
import 'glyphs.dart';
import 'palette.dart';
import 'sandbox_stage.dart';
import 'smooth_wheel.dart';

const String _serif = 'CormorantGaramond';

const TextStyle _title = TextStyle(
  fontFamily: _serif,
  fontWeight: FontWeight.w300,
  color: Color(0xFFFFFFFF),
  decoration: TextDecoration.none,
  // For a white sky behind it.
  shadows: [Shadow(color: Color(0x40000000), blurRadius: 16)],
);

const TextStyle _small = TextStyle(
  fontSize: 14,
  height: 1.45,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.2,
  color: Color(0xD9FFFFFF),
  decoration: TextDecoration.none,
  shadows: [Shadow(color: Color(0x40000000), blurRadius: 12)],
);

/// How the edges blur.
@immutable
class _Look {
  const _Look({
    required this.top,
    required this.bottom,
    this.sigma = ProgressiveBlur.defaultSigma,
    this.hold = 0,
    this.falloff = ProgressiveBlur.defaultFalloff,
    this.color = ProgressiveBlur.defaultColorAlpha,
  });

  /// How far they reach, as a share of the height.
  final double top;
  final double bottom;
  final double sigma;
  final double hold;
  final double falloff;
  final double color;

  _Look copyWith({
    double? top,
    double? bottom,
    double? sigma,
    double? hold,
    double? falloff,
    double? color,
  }) => _Look(
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    sigma: sigma ?? this.sigma,
    hold: hold ?? this.hold,
    falloff: falloff ?? this.falloff,
    color: color ?? this.color,
  );
}

enum _Scene {
  gallery('Gallery', Glyph.home, _Look(top: 0.24, bottom: 0.26, hold: 0.2)),
  places(
    'Places',
    Glyph.sparkle,
    _Look(top: 0, bottom: 0.64, sigma: 36, falloff: 2.2, color: 0.45),
  ),
  words(
    'Words',
    Glyph.book,
    _Look(top: 0.42, bottom: 0.5, sigma: 16, color: 0.25),
  );

  const _Scene(this.label, this.glyph, this.look);
  final String label;
  final Glyph glyph;

  /// What shows it best.
  final _Look look;
}

enum _Preset {
  best('Best fit'),
  soft('Soft'),
  strong('Strong');

  const _Preset(this.label);
  final String label;

  _Look of(_Scene scene) => switch (this) {
    best => scene.look,
    soft => scene.look.copyWith(sigma: 10, hold: 0, falloff: 3, color: 0.25),
    strong => scene.look.copyWith(sigma: 40, hold: 0.5, falloff: 2, color: 0.8),
  };
}

class ProgressiveBlurPage extends StatefulWidget {
  const ProgressiveBlurPage({super.key});

  @override
  State<ProgressiveBlurPage> createState() => _ProgressiveBlurPageState();
}

class _ProgressiveBlurPageState extends State<ProgressiveBlurPage> {
  _Scene _scene = _Scene.gallery;
  _Preset? _preset = _Preset.best;
  late _Look _look = _scene.look;
  bool _themed = false;
  final PageController _places = PageController();

  @override
  void dispose() {
    _places.dispose();
    super.dispose();
  }

  /// What the sheet of settings covers in the app while it is folded.
  static double _covered(BuildContext context) =>
      SiteScope.maybeOf(context) == null
      ? 96 + MediaQuery.paddingOf(context).bottom
      : 0;

  void _show(_Scene scene) => setState(() {
    if (scene == _scene) return;
    _scene = scene;
    _preset = _Preset.best;
    _look = scene.look;
  });

  void _tune(_Look look) => setState(() {
    _look = look;
    _preset = null;
  });

  List<Widget> get _controls => [
    ChipsControl<_Scene>(
      title: 'Show',
      options: _Scene.values,
      value: _scene,
      label: (scene) => scene.label,
      onChanged: _show,
    ),
    ChipsControl<_Preset?>(
      title: 'Preset',
      options: _Preset.values,
      value: _preset,
      label: (preset) => preset!.label,
      onChanged: (preset) => setState(() {
        _preset = preset;
        _look = preset!.of(_scene);
      }),
    ),
    SliderControl(
      title: 'Reach at the top',
      value: _look.top,
      max: 1,
      scale: 100,
      unit: '%',
      onChanged: (value) => _tune(_look.copyWith(top: value)),
    ),
    SliderControl(
      title: 'Reach at the bottom',
      value: _look.bottom,
      max: 1,
      scale: 100,
      unit: '%',
      onChanged: (value) => _tune(_look.copyWith(bottom: value)),
    ),
    SliderControl(
      title: 'Blur',
      value: _look.sigma,
      max: 50,
      onChanged: (value) => _tune(_look.copyWith(sigma: value)),
    ),
    SliderControl(
      title: 'Full blur before it fades',
      value: _look.hold,
      max: 1,
      scale: 100,
      unit: '%',
      onChanged: (value) => _tune(_look.copyWith(hold: value)),
    ),
    SliderControl(
      title: 'Falloff',
      value: _look.falloff,
      min: 1,
      max: 6,
      decimals: 1,
      onChanged: (value) => _tune(_look.copyWith(falloff: value)),
    ),
    ChipsControl<bool>(
      title: 'Fades into',
      options: const [false, true],
      value: _themed,
      label: (themed) => themed
          ? 'Theme'
          : _scene == _Scene.gallery
          ? 'Lilac'
          : 'Black',
      onChanged: (themed) => setState(() => _themed = themed),
    ),
    SliderControl(
      title: 'Color',
      value: _look.color,
      max: 1,
      scale: 100,
      unit: '%',
      onChanged: (value) => _tune(_look.copyWith(color: value)),
    ),
  ];

  Widget _backdrop(BuildContext context) {
    final accent = SandboxTheme.of(context).primary.accent;
    // The same in the light and the dark theme, for the color of the text. The
    // gallery is light, and the other two are dark.
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF101010);
    final ground = switch (_scene) {
      _Scene.gallery =>
        _themed ? Color.lerp(accent, white, 0.72)! : const Color(0xFFCFC6EA),
      _ => _themed ? Color.lerp(accent, black, 0.6)! : black,
    };
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ColoredBox(
      color: ground,
      child: Padding(
        padding: EdgeInsets.only(bottom: _covered(context)),
        child: LayoutBuilder(
          builder: (context, constraints) => ProgressiveBlur(
            top: _look.top == 0
                ? 0
                : MediaQuery.paddingOf(context).top +
                      _look.top * constraints.maxHeight,
            bottom: _look.bottom * constraints.maxHeight,
            sigma: _look.sigma,
            hold: _look.hold,
            falloff: _look.falloff,
            color: ground,
            colorAlpha: _look.color,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
                dragDevices: PointerDeviceKind.values.toSet(),
              ),
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: still ? 0 : 450),
                layoutBuilder: (child, before) =>
                    Stack(fit: StackFit.expand, children: [...before, ?child]),
                child: switch (_scene) {
                  _Scene.gallery => const _Gallery(),
                  _Scene.places => _Places(controller: _places),
                  _Scene.words => _Words(top: _look.top, bottom: _look.bottom),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Progressive blur',
      hint: 'Pick a scene in the bar, and scroll it.',
      defaultAppearance: const GlassAppearance().sizedFor(
        GlassNavigationBarDefaults.height,
      ),
      bestIn: GlassMaterial.clear,
      fullBleed: true,
      takesDrags: true,
      controls: _controls,
      backdropBuilder: _backdrop,
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(ColorRole.primary);
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(24, 24, 24, 32 + _covered(context)),
          child: Column(
            children: [
              Expanded(
                child: IgnorePointer(
                  child: switch (_scene) {
                    _Scene.gallery => const _GalleryTitle(),
                    _Scene.places => _Captions(controller: _places),
                    _Scene.words => const SizedBox.expand(),
                  },
                ),
              ),
              GlassNavigationBar(
                items: [
                  for (final scene in _Scene.values)
                    GlassNavigationItem(
                      icon: GlyphIcon(scene.glyph),
                      selectedIcon: GlyphIcon(scene.glyph, filled: true),
                      label: scene.label,
                    ),
                ],
                selectedIndex: _scene.index,
                onSelected: (index) => _show(_Scene.values[index]),
                tintAlpha: tweaks.tintAlpha,
                appearance: tweaks.appearance,
                colors: GlassNavigationBarColors(
                  container: colors.container,
                  content: colors.onContainer,
                  indicator: colors.accent,
                  selectedContent: colors.onAccent,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GalleryTitle extends StatelessWidget {
  const _GalleryTitle();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        'Gallery',
        style: _title.copyWith(
          fontSize: 58,
          height: 1,
          letterSpacing: -0.8,
          color: const Color(0xFF2A1F52),
          // For a dark photo behind it.
          shadows: const [
            Shadow(color: Color(0xE6E4DDF6), blurRadius: 14),
            Shadow(color: Color(0x99E4DDF6), blurRadius: 32),
          ],
        ),
      ),
    ),
  );
}

/// A wide photo, then two next to each other, and so on. A wide view gets more
/// columns of them.
class _Gallery extends StatefulWidget {
  const _Gallery();

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const double _gap = 12;

  /// A wide photo, and the two under it.
  static const List<(SandboxPhoto, SandboxPhoto, SandboxPhoto)> _groups = [
    (SandboxPhoto.beach, SandboxPhoto.stars, SandboxPhoto.dunes),
    (SandboxPhoto.lake, SandboxPhoto.peaks, SandboxPhoto.night),
    (SandboxPhoto.waves, SandboxPhoto.clouds, SandboxPhoto.ridge),
  ];

  static Widget _photo(SandboxPhoto photo, double ratio) => AspectRatio(
    aspectRatio: ratio,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E2A1F52),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Image.asset(
          photo.asset,
          fit: BoxFit.cover,
          cacheWidth: 1200,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );

  Widget _column(int column) {
    // Every other column has it at its end, so that the photos next to each other
    // don't line up, and all columns are as long.
    final strip = _photo(SandboxPhoto.clouds, 2.6);
    return Column(
      spacing: _gap,
      children: [
        if (column.isEven) strip,
        for (var i = 0; i < _groups.length * 2; i++)
          ...switch (_groups[(i + column) % _groups.length]) {
            (final wide, final left, final right) => [
              _photo(wide, 1.36),
              Row(
                spacing: _gap,
                children: [
                  Expanded(child: _photo(left, 0.86)),
                  Expanded(child: _photo(right, 0.86)),
                ],
              ),
            ],
          },
        if (column.isOdd) strip,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = (constraints.maxWidth / 460).ceil().clamp(1, 4);
      return SmoothWheel(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 26),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _gap,
              children: [
                for (var column = 0; column < columns; column++)
                  Expanded(child: _column(column)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

const List<(SandboxPhoto, String, String)> _stories = [
  (SandboxPhoto.lake, 'Still water', 'The hour when the lake keeps the sky.'),
  (SandboxPhoto.peaks, 'Thin air', 'Snow, wind, and nothing above you.'),
  (SandboxPhoto.beach, 'First light', 'Walk before the footprints do.'),
  (SandboxPhoto.stars, 'Night sky', 'Leave the lamp. Look up for a while.'),
  (SandboxPhoto.ridge, 'Red ridge', 'The last sun stays on the rock.'),
  (SandboxPhoto.waves, 'Open sea', 'No road here, only weather.'),
];

/// One photo a page. Its caption is in [_Captions], above the blur.
class _Places extends StatelessWidget {
  const _Places({required this.controller});

  final PageController controller;

  @override
  Widget build(BuildContext context) => SmoothWheel(
    pages: true,
    controller: controller,
    child: PageView(
      controller: controller,
      scrollDirection: Axis.vertical,
      children: [
        for (final (photo, _, _) in _stories)
          Image.asset(
            photo.asset,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
      ],
    ),
  );
}

class _Captions extends StatelessWidget {
  const _Captions({required this.controller});

  final PageController controller;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 28),
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final position = controller.positions.singleOrNull;
        final page = position == null || !position.hasContentDimensions
            ? controller.initialPage.toDouble()
            : controller.page!;
        final at = page.round().clamp(0, _stories.length - 1);
        final away = page - at;
        final (_, title, line) = _stories[at];
        return Opacity(
          opacity: (1 - away.abs() * 2.4).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, -away * 60),
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _title.copyWith(
                      fontSize: 60,
                      height: 1,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(line, style: _small.copyWith(fontSize: 15)),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Large text over a photo. Both blur, so the lines melt away.
class _Words extends StatelessWidget {
  const _Words({required this.top, required this.bottom});

  /// How far the blur reaches, as a share of the height.
  final double top;
  final double bottom;

  /// From the edge to the end of the blur.
  static const List<double> _fade = [0, 0.08, 0.3, 0.62, 0.88, 1];

  static const List<String> _lines = [
    'Come down slowly,',
    'evening is in no hurry.',
    'Let the hills go blue,',
    'then grey, then gone.',
    'Each window, a small sun.',
    'Somewhere a kettle sings,',
    'somewhere a door is open.',
    'Take the long way home,',
    'the one along the water,',
    'where light loses its edges',
    'and edges lose themselves.',
    'Say one quiet thing.',
    'The dark will hold it',
    'until morning.',
  ];

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        SandboxPhoto.night.asset,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
      // So that the lines can be read on any part of it.
      const ColoredBox(color: Color(0x4D000000)),
      LayoutBuilder(
        // The lines fade out while they blur, and the photo stays.
        builder: (context, constraints) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (area) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              for (final alpha in _fade) Color.fromRGBO(0, 0, 0, alpha),
              for (final alpha in _fade.reversed)
                Color.fromRGBO(0, 0, 0, alpha),
            ],
            stops: [
              for (var i = 0; i < _fade.length; i++)
                math.min(top, 0.5) * i / (_fade.length - 1),
              for (var i = _fade.length - 1; i >= 0; i--)
                1 - math.min(bottom, 0.5) * i / (_fade.length - 1),
            ],
          ).createShader(area),
          child: _WordList(constraints.maxHeight),
        ),
      ),
    ],
  );
}

class _WordList extends StatefulWidget {
  const _WordList(this.height);

  final double height;

  @override
  State<_WordList> createState() => _WordListState();
}

class _WordListState extends State<_WordList> {
  // Lines in both edges from the start.
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.height * 0.35,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SmoothWheel(
    controller: _scroll,
    child: SingleChildScrollView(
      controller: _scroll,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: widget.height * 0.4,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 22,
              children: [
                for (final (index, line) in _Words._lines.indexed)
                  Text(
                    line,
                    style: _title.copyWith(
                      fontSize: 32,
                      height: 1.1,
                      fontStyle: index % 4 == 3
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

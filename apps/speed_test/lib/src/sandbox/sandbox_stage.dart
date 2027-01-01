import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import '../site/site_bridge.dart';
import 'controls.dart';
import 'palette.dart';
import 'sandbox_backdrops.dart';

/// The glass settings a page hands to its component.
@immutable
class GlassTweaks {
  const GlassTweaks(this.appearance, this.tintAlpha);

  final GlassAppearance appearance;
  final double tintAlpha;
}

typedef StageBuilder = Widget Function(
  BuildContext context,
  GlassTweaks tweaks,
);

/// One component over a backdrop of your choice, with a sheet of settings.
///
/// The component stays in view while the sheet is open. Each page keeps its
/// own glass settings, and the colors are shared.
class SandboxStage extends StatefulWidget {
  const SandboxStage({
    super.key,
    required this.title,
    required this.hint,
    required this.defaultAppearance,
    this.defaultTint = 0.75,
    this.maxTint = 1,
    this.shapeSliders = true,
    this.bestIn = GlassMaterial.tinted,
    this.bestPhoto = SandboxPhoto.peaks,
    this.tube = false,
    this.colored = false,
    this.usualSpeed = GlassMotion.defaultSpeed,
    this.alignment = Alignment.center,
    this.controls = const [],
    required this.stage,
    this.fits = false,
    this.fullBleed = false,
    this.takesDrags = false,
    this.backdropBuilder,
  });

  final String title;
  final String hint;

  /// Where the sliders start. They follow it until one is moved.
  final GlassAppearance defaultAppearance;
  final double defaultTint;
  final double maxTint;

  /// Whether the glass's shape can be changed here.
  final bool shapeSliders;

  /// What the glass is made of until one is chosen.
  final GlassMaterial bestIn;

  /// The photo behind it until one is chosen.
  final SandboxPhoto bestPhoto;

  /// Whether the glass is a tube, which has a shape of its own. The settings that
  /// would change nothing about it are left out.
  final bool tube;

  /// Whether a [tube] has a color of its own now, which the material's doesn't
  /// change.
  final bool colored;

  /// How fast the component moves until a speed is chosen.
  final double usualSpeed;

  final Alignment alignment;

  /// The component's own settings.
  final List<Widget> controls;

  final StageBuilder stage;

  /// Whether a finger moving up or down is for the component. If not, it
  /// scrolls the web page that the stage is on.
  final bool takesDrags;

  /// Whether [stage] gets smaller where there is little room. If not, one that is
  /// too wide runs off the screen.
  final bool fits;

  /// Whether [stage] fills the whole screen, below the sheet.
  final bool fullBleed;

  /// The page's own backdrop, in place of the choice of backdrops.
  final WidgetBuilder? backdropBuilder;

  @override
  State<SandboxStage> createState() => _SandboxStageState();
}

class _SandboxStageState extends State<SandboxStage> {
  GlassAppearance? _appearance;
  double? _tint;

  /// The look of clear and frosted glass, which all components take over.
  final Map<GlassMaterial, GlassAppearance> _looks = {};
  GlassContentMode _text = GlassContentMode.adaptive;
  SandboxBackdrop _backdrop = SandboxBackdrop.photo;
  static final bool _hasFilter = ui.ImageFilter.isShaderFilterSupported;

  GlassEngineKind _engine = _hasFilter
      ? GlassEngineKind.filter
      : GlassEngineKind.capture;
  GlassBlur _blur = GlassBlur.pass;

  /// Keeps the page as it is when a speed is chosen for the first time.
  final GlobalKey _content = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SandboxSettings.instance,
      builder: (context, _) {
        final palette = SandboxSettings.instance.palette;
        final page = Builder(
          key: _content,
          builder: (context) => _page(context, palette),
        );
        return SandboxTheme(
          palette: palette,
          child: switch (SandboxSettings.instance.speed) {
            null => page,
            final speed => GlassMotion(speed: speed, child: page),
          },
        );
      },
    );
  }

  GlassMaterial get _material =>
      SandboxSettings.instance.material ?? widget.bestIn;

  SandboxPhoto get _photo => SandboxSettings.instance.photo ?? widget.bestPhoto;

  bool get _ambient => _material == GlassMaterial.ambient;

  Widget _page(BuildContext context, SandboxPalette palette) {
    final own = _material == GlassMaterial.tinted;
    final tweaks = GlassTweaks(
      own ? _appearance ?? widget.defaultAppearance : widget.defaultAppearance,
      own ? _tint ?? widget.defaultTint : widget.defaultTint,
    );
    final style = own
        ? _material.style
        : _material.style.copyWith(
            appearance: _looks[_material],
            tintStrength: _ambient ? 0 : _tint ?? 0,
            backdropTint: _ambient ? _tint : null,
            content: _text,
            backdropAccent: SandboxSettings.instance.backdropAccent,
          );
    final backdropBuilder = widget.backdropBuilder;
    final stage = widget.stage(context, tweaks);
    final site = SiteScope.maybeOf(context);
    if (site != null) {
      return _onSite(context, site, palette, tweaks, style, stage);
    }
    return GlassScope(
      style: style,
      config: GlassConfig(engine: _engine, blur: _blur),
      backdrop: ColoredBox(
        color: palette.surface,
        child: backdropBuilder != null
            ? backdropBuilder(context)
            : _backdrop.build(palette, photo: _photo),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.fullBleed) stage,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: widget.fullBleed
                    ? const SizedBox()
                    : SafeArea(
                        bottom: false,
                        minimum: const EdgeInsets.all(24),
                        child: widget.fits
                            ? Align(alignment: widget.alignment, child: stage)
                            // Wide components may run off the screen, as in the
                            // original.
                            : OverflowBox(
                                alignment: widget.alignment,
                                minWidth: 0,
                                maxWidth: double.infinity,
                                minHeight: 0,
                                maxHeight: double.infinity,
                                child: stage,
                              ),
                      ),
              ),
              _SettingsSheet(
                title: widget.title,
                hint: widget.hint,
                children: [
                  ControlSection(
                    title: 'Component',
                    children: [
                      ..._materialControls,
                      ...widget.controls,
                      _speedControl,
                    ],
                  ),
                  _glassSection(tweaks),
                  _colorSection(palette),
                  if (backdropBuilder == null)
                    ControlSection(
                      title: 'Backdrop',
                      children: [
                        ChipsControl<SandboxBackdrop>(
                          options: SandboxBackdrop.values,
                          value: _backdrop,
                          label: (option) => option.label,
                          onChanged: (value) =>
                              setState(() => _backdrop = value),
                        ),
                        if (_backdrop == SandboxBackdrop.photo)
                          ChipsControl<SandboxPhoto>(
                            options: SandboxPhoto.values,
                            value: _photo,
                            label: (option) => option.label,
                            onChanged: (value) =>
                                SandboxSettings.instance.photo = value,
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The component alone. The web page around it shows the rest.
  Widget _onSite(
    BuildContext context,
    SiteBridge site,
    SandboxPalette palette,
    GlassTweaks tweaks,
    GlassStyle style,
    Widget stage,
  ) {
    final ownBackdrop = widget.backdropBuilder;
    site.show(
      hint: widget.hint,
      takesDrags: widget.takesDrags,
      choosesBackdrop: ownBackdrop == null,
      photo: _photo,
      component: [..._materialControls, ...widget.controls, _speedControl],
      glass: _glassControls(tweaks),
      onReset: _changed ? _reset : null,
    );
    return GlassScope(
      style: style,
      config: GlassConfig(engine: _engine, blur: _blur),
      backdrop: ColoredBox(
        color: palette.surface,
        child:
            ownBackdrop?.call(context) ??
            site.backdrop.build(palette, photo: _photo),
      ),
      child: widget.fullBleed
          ? stage
          : widget.fits
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Align(alignment: widget.alignment, child: stage),
            )
          : _slidable(stage),
    );
  }

  /// Lets a component that is too wide be dragged to see the rest, at its size.
  Widget _slidable(Widget stage) => LayoutBuilder(
    builder: (context, constraints) => ScrollConfiguration(
      behavior: const _DragWithAnything(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.maxWidth,
            minHeight: constraints.maxHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Align(alignment: widget.alignment, child: stage),
          ),
        ),
      ),
    ),
  );

  bool get _changed =>
      _tint != null ||
      _text != GlassContentMode.adaptive ||
      (_material == GlassMaterial.tinted
          ? _appearance != null
          : _looks.containsKey(_material));

  void _reset() => setState(() {
    _appearance = null;
    _tint = null;
    _looks.clear();
    _text = GlassContentMode.adaptive;
  });

  Widget _glassSection(GlassTweaks tweaks) {
    return ControlSection(
      title: 'Glass',
      action: _changed ? SandboxChip(label: 'Reset', onTap: _reset) : null,
      children: _glassControls(tweaks),
    );
  }

  List<Widget> get _materialControls => [
    ChipsControl<GlassMaterial>(
      title: 'Material',
      options: GlassMaterial.values,
      value: _material,
      label: (option) => option.label,
      onChanged: (value) {
        _tint = null;
        SandboxSettings.instance.material = value;
      },
    ),
    if (_material == GlassMaterial.clear || _material == GlassMaterial.frosted)
      ChipsControl<bool>(
        title: 'Selection color',
        options: const [true, false],
        value: SandboxSettings.instance.backdropAccent,
        label: (option) => option ? 'From the backdrop' : 'Theme',
        onChanged: (value) => SandboxSettings.instance.backdropAccent = value,
      ),
  ];

  SliderControl get _speedControl => SliderControl(
    title: 'Animation speed',
    value: SandboxSettings.instance.speed ?? widget.usualSpeed,
    min: 0.2,
    max: 2,
    scale: 100,
    unit: '%',
    onChanged: (value) => SandboxSettings.instance.speed = value,
  );

  List<Widget> _glassControls(GlassTweaks tweaks) {
    final material = _material;
    final own = material == GlassMaterial.tinted;
    final a = own
        ? tweaks.appearance
        : _looks[material] ?? material.style.appearance!;
    void set(GlassAppearance value) =>
        setState(() => own ? _appearance = value : _looks[material] = value);
    final blur = SliderControl(
      title: 'Blur',
      value: a.blurRadius,
      max: 24,
      decimals: 1,
      onChanged: (value) => set(a.copyWith(blurRadius: value)),
    );
    return [
      if (!own && !widget.tube)
        ChipsControl<GlassContentMode>(
          title: 'Text and icons',
          options: const [
            GlassContentMode.adaptive,
            GlassContentMode.light,
            GlassContentMode.dark,
          ],
          value: _text,
          label: (option) => switch (option) {
            GlassContentMode.light => 'Light',
            GlassContentMode.dark => 'Dark',
            _ => 'Follow the backdrop',
          },
          onChanged: (value) => setState(() => _text = value),
        ),
      ChipsControl<GlassEngineKind>(
        title: 'Drawn by',
        options: [
          for (final kind in GlassEngineKind.values.reversed)
            // A browser can't, and would use the next one.
            if (kind != GlassEngineKind.filter || _hasFilter) kind,
        ],
        value: _engine,
        label: (option) => switch (option) {
          GlassEngineKind.filter => 'Filter',
          GlassEngineKind.capture => 'Capture',
          GlassEngineKind.frosted => 'Plain blur',
          GlassEngineKind.tint => 'Tint only',
        },
        onChanged: (value) => setState(() => _engine = value),
      ),
      const _ShaderState(),
      if (!widget.tube || widget.colored == own)
        SliderControl(
          title: 'Tint',
          value: own ? tweaks.tintAlpha : _tint ?? material.style.backdropTint,
          max: own ? widget.maxTint : 1,
          scale: 100,
          unit: '%',
          onChanged: (value) => setState(() => _tint = value),
        ),
      if (widget.tube) ...[
        if (!own) blur,
      ] else if (widget.shapeSliders || !own) ...[
        SliderControl(
          title: 'Bevel width',
          value: a.bevelWidth,
          max: 40,
          onChanged: (value) => set(a.copyWith(bevelWidth: value)),
        ),
        SliderControl(
          title: 'Extrusion',
          value: a.extrusion,
          max: 16,
          decimals: 1,
          onChanged: (value) => set(a.copyWith(extrusion: value)),
        ),
        SliderControl(
          title: 'Refraction',
          value: a.strength,
          max: 200,
          onChanged: (value) => set(a.copyWith(strength: value)),
        ),
        SliderControl(
          title: 'Color fringe',
          value: a.aberration,
          max: 64,
          onChanged: (value) => set(a.copyWith(aberration: value)),
        ),
        blur,
        SliderControl(
          title: 'Density',
          value: a.refractiveIndex,
          min: 0.4,
          max: 2.4,
          decimals: 2,
          onChanged: (value) => set(a.copyWith(refractiveIndex: value)),
        ),
        SliderControl(
          title: 'Light angle',
          value: a.lightAngle,
          max: 2 * math.pi,
          scale: 180 / math.pi,
          unit: '°',
          onChanged: (value) => set(a.copyWith(lightAngle: value)),
        ),
        SliderControl(
          title: 'Light on the edge',
          value: a.rimStrength,
          max: 2,
          scale: 100,
          unit: '%',
          onChanged: (value) => set(a.copyWith(rimStrength: value)),
        ),
        SliderControl(
          title: 'Color strength',
          value: a.saturation,
          max: 2,
          scale: 100,
          unit: '%',
          onChanged: (value) => set(a.copyWith(saturation: value)),
        ),
        SliderControl(
          title: 'Brightness',
          value: a.brightness,
          min: -0.5,
          max: 0.5,
          scale: 100,
          unit: '%',
          onChanged: (value) => set(a.copyWith(brightness: value)),
        ),
        SliderControl(
          title: 'Shadow',
          value: a.shadowColor.a,
          max: 0.6,
          scale: 100,
          unit: '%',
          onChanged: (value) => set(
            a.copyWith(
              shadowColor: Color.from(alpha: value, red: 0, green: 0, blue: 0),
            ),
          ),
        ),
      ],
      ChipsControl<GlassBlur>(
        title: 'Blur happens',
        options: GlassBlur.values,
        value: _blur,
        label: (option) => switch (option) {
          GlassBlur.none => 'Never',
          GlassBlur.pass => 'In its own pass',
          GlassBlur.shader => 'In the shader',
        },
        onChanged: (value) => setState(() => _blur = value),
      ),
    ];
  }

  Widget _colorSection(SandboxPalette palette) {
    final settings = SandboxSettings.instance;
    return ControlSection(
      title: 'Color',
      children: [
        SwitchControl(
          title: 'Dark theme',
          value: settings.dark,
          onChanged: (value) => settings.dark = value,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < SandboxSettings.seeds.length; i++)
              _SeedDot(index: i, selected: i == settings.seed),
          ],
        ),
      ],
    );
  }
}

class _SeedDot extends StatelessWidget {
  const _SeedDot({required this.index, required this.selected});

  final int index;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    final colors = SandboxPalette(
      hue: SandboxSettings.seeds[index],
      dark: palette.dark,
    ).primary;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Color ${index + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => SandboxSettings.instance.seed = index,
        child: Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 2,
              color: selected ? palette.onSurface : const Color(0x00000000),
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.accent,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// Says when the shader isn't running, so plain glass isn't mistaken for it.
class _ShaderState extends StatelessWidget {
  const _ShaderState();

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    return ListenableBuilder(
      listenable: GlassProgram.instance,
      builder: (context, _) {
        final state = GlassProgram.instance.state;
        if (state == GlassProgramState.ready) return const SizedBox();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            state == GlassProgramState.failed
                ? 'The shader failed to load, so this is the plain look. '
                      '${GlassProgram.instance.error}'
                : 'The shader is loading. Until then this is the plain look.',
            style: TextStyle(fontSize: 13, color: palette.onSurfaceVariant),
          ),
        );
      },
    );
  }
}

/// The settings, closed at first. Tap or drag its top to open it.
class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.title,
    required this.hint,
    required this.children,
  });

  final String title;
  final String hint;
  final List<Widget> children;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    // A keyboard would hide the field that is typed into.
    final keyboard = _open ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final tallest = (MediaQuery.sizeOf(context).height - keyboard) * 0.5;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.only(bottom: keyboard),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(palette),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _open ? 1 : 0),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              builder: (context, open, child) => ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: open,
                  child: child,
                ),
              ),
              child: ExcludeSemantics(
                excluding: !_open,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: tallest),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(SandboxPalette palette) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _open = !_open),
      onVerticalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed != 0) setState(() => _open = speed < 0);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 16, 14),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: palette.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: palette.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SandboxChip(
                  label: _open ? 'Close' : 'Settings',
                  selected: !_open,
                  onTap: () => setState(() => _open = !_open),
                ),
                const SizedBox(width: 8),
                SandboxChip(
                  label: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Always one line, so a new hint never moves the page.
            SizedBox(
              width: double.infinity,
              height: MediaQuery.textScalerOf(context).scale(20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  widget.hint,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DragWithAnything extends ScrollBehavior {
  const _DragWithAnything();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

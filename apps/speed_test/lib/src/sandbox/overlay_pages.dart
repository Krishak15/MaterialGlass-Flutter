import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import '../site/site_bridge.dart';
import 'controls.dart';
import 'glyphs.dart';
import 'palette.dart';
import 'sandbox_backdrops.dart';
import 'sandbox_stage.dart';

final GlassAppearance _panelAppearance = const GlassAppearance().sizedFor(96);

Widget _roleControl(ColorRole value, ValueChanged<ColorRole> onChanged) =>
    ChipsControl<ColorRole>(
      title: 'Color role',
      options: ColorRole.values,
      value: value,
      label: (option) => option.label,
      onChanged: onChanged,
    );

Widget _blurControl(double value, ValueChanged<double> onChanged) =>
    SliderControl(
      title: 'Blur behind it',
      value: value,
      max: 40,
      unit: ' dp',
      onChanged: onChanged,
    );

/// The button that a page starts with. [onPressed] gets its context, for what
/// comes out of it.
class _Opener extends StatelessWidget {
  const _Opener(this.label, this.glyph, this.colors, this.onPressed);

  final String label;
  final Glyph glyph;
  final RoleColors colors;
  final void Function(BuildContext button) onPressed;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (button) => GlassButton(
      onPressed: () => onPressed(button),
      icon: GlyphIcon(glyph),
      containerColor: colors.container,
      contentColor: colors.onContainer,
      child: Text(label),
    ),
  );
}

class DialogPage extends StatefulWidget {
  const DialogPage({super.key});

  @override
  State<DialogPage> createState() => _DialogPageState();
}

class _DialogPageState extends State<DialogPage> {
  bool _fromButton = true;
  bool _icon = true;
  int _actions = 2;
  bool _dismissible = true;
  double _blur = GlassDialogDefaults.panelBlurRadius;
  double _behind = GlassDialogDefaults.barrierBlur;
  ColorRole _role = ColorRole.primary;
  String _hint = 'Tap the button. The dialog comes out of it.';

  Future<void> _ask(BuildContext button, GlassTweaks tweaks) async {
    final colors = SandboxSettings.instance.palette.role(_role);
    final answer = await showGlassDialog<String>(
      context: button,
      from: _fromButton ? button : null,
      icon: _icon ? const GlyphIcon(Glyph.heart, filled: true) : null,
      title: 'Remove from Saved?',
      message: 'The photo stays in your library.',
      dismissible: _dismissible,
      panelBlurRadius: _blur,
      barrierBlur: _behind,
      tintAlpha: tweaks.tintAlpha,
      appearance: tweaks.appearance,
      colors: GlassDialogColors(
        panel: colors.container,
        panelContent: colors.onContainer,
        action: colors.accent,
        actionContent: colors.onAccent,
      ),
      actions: [
        if (_actions > 1)
          const GlassDialogAction(label: 'Cancel', value: 'Cancel'),
        if (_actions > 2)
          const GlassDialogAction(
            label: 'Delete it for good',
            value: 'Delete it for good',
            kind: GlassDialogActionKind.destructive,
          ),
        const GlassDialogAction(
          label: 'Remove',
          value: 'Remove',
          kind: GlassDialogActionKind.main,
        ),
      ],
    );
    if (!mounted) return;
    setState(() => _hint = answer ?? 'Closed without an answer.');
  }

  @override
  Widget build(BuildContext context) => SandboxStage(
    title: 'Dialog',
    usualSpeed: GlassMotion.flowingSpeed,
    hint: _hint,
    defaultAppearance: _panelAppearance,
    controls: [
      SwitchControl(
        title: 'Out of the button',
        value: _fromButton,
        onChanged: (value) => setState(() => _fromButton = value),
      ),
      ChipsControl<int>(
        title: 'Actions',
        options: const [1, 2, 3],
        value: _actions,
        label: (option) => '$option',
        onChanged: (value) => setState(() => _actions = value),
      ),
      SwitchControl(
        title: 'Icon',
        value: _icon,
        onChanged: (value) => setState(() => _icon = value),
      ),
      SwitchControl(
        title: 'Close with a tap outside',
        value: _dismissible,
        onChanged: (value) => setState(() => _dismissible = value),
      ),
      _blurControl(_blur, (value) => setState(() => _blur = value)),
      SliderControl(
        title: 'Blur of the screen',
        value: _behind,
        max: 20,
        unit: ' dp',
        onChanged: (value) => setState(() => _behind = value),
      ),
      _roleControl(_role, (value) => setState(() => _role = value)),
    ],
    stage: (context, tweaks) => _Opener(
      'Remove',
      Glyph.heart,
      SandboxSettings.instance.palette.role(_role),
      (button) => _ask(button, tweaks),
    ),
  );
}

enum _SheetStops {
  content('As its content', []),
  one('Half', [0.55]),
  two('Half and full', [0.5, 0.94]);

  const _SheetStops(this.label, this.stops);
  final String label;
  final List<double> stops;
}

class BottomSheetPage extends StatefulWidget {
  const BottomSheetPage({super.key});

  @override
  State<BottomSheetPage> createState() => _BottomSheetPageState();
}

class _BottomSheetPageState extends State<BottomSheetPage> {
  _SheetStops _stops = _SheetStops.two;
  bool _fromButton = true;
  double _blur = GlassBottomSheetDefaults.panelBlurRadius;
  ColorRole _role = ColorRole.primary;

  static const List<(Glyph, String, String)> _songs = [
    (Glyph.music, 'Low Tide', '3:12'),
    (Glyph.heart, 'Paper Boats', '4:05'),
    (Glyph.sparkle, 'First Light', '2:48'),
    (Glyph.music, 'Salt and Pine', '3:39'),
    (Glyph.mic, 'Harbor Radio', '5:20'),
    (Glyph.heart, 'Long Way Down', '3:01'),
    (Glyph.music, 'Window Seat', '2:57'),
    (Glyph.sparkle, 'Northbound', '4:44'),
    (Glyph.music, 'Quiet Streets', '3:30'),
    (Glyph.mic, 'Last Call', '3:18'),
  ];

  Widget _row((Glyph, String, String) song) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    child: Row(
      spacing: 16,
      children: [
        GlyphIcon(song.$1),
        Expanded(child: Text(song.$2)),
        Text(song.$3),
      ],
    ),
  );

  void _open(BuildContext button, GlassTweaks tweaks) {
    final colors = SandboxSettings.instance.palette.role(_role);
    final stops = _stops.stops;
    showGlassBottomSheet<void>(
      context: button,
      from: _fromButton ? button : null,
      label: 'Up next',
      stops: stops,
      panelColor: colors.container,
      contentColor: colors.onContainer,
      panelBlurRadius: _blur,
      tintAlpha: tweaks.tintAlpha,
      appearance: tweaks.appearance,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 4, 24, 8),
            child: Text(
              'Up next',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
          ),
          if (stops.isEmpty) ...[
            for (final song in _songs.take(3)) _row(song),
            const SizedBox(height: 12),
          ] else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [for (final song in _songs) _row(song)],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SandboxStage(
    title: 'Bottom sheet',
    usualSpeed: GlassMotion.flowingSpeed,
    hint: 'Tap the button, then drag the sheet by its top and throw it.',
    takesDrags: true,
    defaultAppearance: _panelAppearance,
    controls: [
      ChipsControl<_SheetStops>(
        title: 'Rests at',
        options: _SheetStops.values,
        value: _stops,
        label: (option) => option.label,
        onChanged: (value) => setState(() => _stops = value),
      ),
      SwitchControl(
        title: 'Out of the button',
        value: _fromButton,
        onChanged: (value) => setState(() => _fromButton = value),
      ),
      _blurControl(_blur, (value) => setState(() => _blur = value)),
      _roleControl(_role, (value) => setState(() => _role = value)),
    ],
    stage: (context, tweaks) => _Opener(
      'Up next',
      Glyph.music,
      SandboxSettings.instance.palette.role(_role),
      (button) => _open(button, tweaks),
    ),
  );
}

class ToastPage extends StatefulWidget {
  const ToastPage({super.key});

  @override
  State<ToastPage> createState() => _ToastPageState();
}

class _ToastPageState extends State<ToastPage> {
  GlassToastSide _side = GlassToastSide.top;
  bool _undo = true;
  double _seconds = 4;
  ColorRole _role = ColorRole.primary;
  int _saved = 12;

  void _show(BuildContext button, GlassTweaks tweaks) {
    final colors = SandboxSettings.instance.palette.role(_role);
    setState(() => _saved++);
    showGlassToast(
      context: button,
      message: 'Saved to your library',
      icon: const GlyphIcon(Glyph.heart, filled: true),
      actionLabel: _undo ? 'Undo' : null,
      onAction: () {
        if (mounted) setState(() => _saved--);
      },
      side: _side,
      duration: Duration(milliseconds: (_seconds * 1000).round()),
      panelColor: colors.container,
      contentColor: colors.onContainer,
      tintAlpha: tweaks.tintAlpha,
      appearance: tweaks.appearance,
    );
  }

  @override
  Widget build(BuildContext context) => SandboxStage(
    title: 'Toast',
    usualSpeed: GlassMotion.flowingSpeed,
    hint: '$_saved saved. Tap Save, then swipe the toast away or undo.',
    defaultAppearance: GlassToastDefaults.appearance,
    controls: [
      ChipsControl<GlassToastSide>(
        title: 'Comes from',
        options: GlassToastSide.values,
        value: _side,
        label: (option) =>
            option == GlassToastSide.top ? 'The top' : 'The bottom',
        onChanged: (value) => setState(() => _side = value),
      ),
      SwitchControl(
        title: 'Undo',
        value: _undo,
        onChanged: (value) => setState(() => _undo = value),
      ),
      SliderControl(
        title: 'Stays for',
        value: _seconds,
        min: 1,
        max: 10,
        unit: ' s',
        onChanged: (value) => setState(() => _seconds = value),
      ),
      _roleControl(_role, (value) => setState(() => _role = value)),
    ],
    stage: (context, tweaks) => _Opener(
      'Save',
      Glyph.save,
      SandboxSettings.instance.palette.role(_role),
      (button) => _show(button, tweaks),
    ),
  );
}

enum _MagnetRow { buttons, mixed }

class MagnetPage extends StatefulWidget {
  const MagnetPage({super.key});

  @override
  State<MagnetPage> createState() => _MagnetPageState();
}

class _MagnetPageState extends State<MagnetPage> {
  _MagnetRow _row = _MagnetRow.buttons;
  Axis _direction = Axis.horizontal;
  double _spacing = GlassMagnetDefaults.spacing;
  double _pull = GlassMagnetDefaults.pull;
  double _melt = GlassMagnetDefaults.meltRadius;
  ColorRole _role = ColorRole.primary;
  bool _open = false;
  bool _on = true;
  bool _playing = false;

  /// Small enough for an open morph to fit on a phone.
  GlassButtonSize get _size =>
      _row == _MagnetRow.mixed ? GlassButtonSize.small : GlassButtonSize.medium;

  List<Widget> _children(GlassTweaks tweaks) {
    final colors = SandboxSettings.instance.palette.role(_role);
    Widget button(Glyph glyph, String label, {VoidCallback? onPressed}) =>
        GlassIconButton(
          onPressed: onPressed ?? () {},
          icon: GlyphIcon(glyph),
          label: label,
          size: _size,
          containerColor: colors.container,
          contentColor: colors.onContainer,
          tintAlpha: tweaks.tintAlpha,
        );
    if (_row == _MagnetRow.buttons) {
      return [
        button(Glyph.heart, 'Like'),
        button(
          _playing ? Glyph.pause : Glyph.play,
          _playing ? 'Pause' : 'Play',
          onPressed: () => setState(() => _playing = !_playing),
        ),
        button(Glyph.share, 'Share'),
        button(Glyph.save, 'Save'),
      ];
    }
    return [
      GlassSwitch(
        value: _on,
        onChanged: (value) => setState(() => _on = value),
        label: 'Sound',
        tintAlpha: tweaks.tintAlpha,
        colors: GlassSwitchColors(
          track: colors.container,
          thumb: colors.onContainer,
          checkedTrack: colors.accent,
          checkedThumb: colors.onAccent,
        ),
      ),
      GlassMorph(
        expanded: _open,
        onExpandedChanged: (value) => setState(() => _open = value),
        label: 'More',
        size: _size,
        direction: _direction,
        tintAlpha: tweaks.tintAlpha,
        colors: GlassMorphColors(
          container: colors.container,
          content: colors.onContainer,
          openContainer: colors.accent,
          openContent: colors.onAccent,
        ),
        items: [
          for (final (glyph, label) in const [
            (Glyph.edit, 'Edit'),
            (Glyph.share, 'Share'),
          ])
            GlassMorphItem(
              icon: GlyphIcon(glyph),
              label: label,
              onPressed: () {},
            ),
        ],
      ),
      button(Glyph.heart, 'Like'),
    ];
  }

  @override
  Widget build(BuildContext context) => SandboxStage(
    title: 'Magnet',
    hint: _row == _MagnetRow.buttons
        ? 'Hold a button. Its neighbors come over and melt into it.'
        : 'Tap the plus. What pops out pushes and pulls its neighbors.',
    defaultAppearance: _size.appearance,
    controls: [
      ChipsControl<_MagnetRow>(
        title: 'Components',
        options: _MagnetRow.values,
        value: _row,
        label: (option) => option == _MagnetRow.buttons ? 'Buttons' : 'Mixed',
        onChanged: (value) => setState(() => _row = value),
      ),
      ChipsControl<Axis>(
        title: 'Direction',
        options: Axis.values,
        value: _direction,
        label: (option) => option == Axis.horizontal ? 'Row' : 'Column',
        onChanged: (value) => setState(() => _direction = value),
      ),
      SliderControl(
        title: 'Space between',
        value: _spacing,
        min: 6,
        max: 40,
        unit: ' dp',
        onChanged: (value) => setState(() => _spacing = value),
      ),
      SliderControl(
        title: 'Pull',
        value: _pull,
        max: 1,
        scale: 100,
        unit: '%',
        onChanged: (value) => setState(() => _pull = value),
      ),
      SliderControl(
        title: 'Melt',
        value: _melt,
        max: 90,
        unit: ' dp',
        onChanged: (value) => setState(() => _melt = value),
      ),
      _roleControl(_role, (value) => setState(() => _role = value)),
    ],
    stage: (context, tweaks) => GlassMagnet(
      direction: _direction,
      spacing: _spacing,
      pull: _pull,
      meltRadius: _melt,
      appearance: tweaks.appearance,
      children: _children(tweaks),
    ),
  );
}

enum _PhotoLook { none, warm, cool, mono }

/// A small app for editing photos.
class ToolPanelPage extends StatefulWidget {
  const ToolPanelPage({super.key});

  @override
  State<ToolPanelPage> createState() => _ToolPanelPageState();
}

class _ToolPanelPageState extends State<ToolPanelPage> {
  int _selected = 0;
  bool _open = true;
  bool _painted = true;
  double _blur = GlassToolPanelDefaults.panelBlurRadius;
  ColorRole _role = ColorRole.primary;

  double _brightness = 0.5;
  double _contrast = 0.5;
  double _saturation = 0.5;
  double _warmth = 0.5;
  _PhotoLook _look = _PhotoLook.none;
  bool _soft = false;
  double _softness = 0.3;

  static const List<(Glyph, String)> _tools = [
    (Glyph.sparkle, 'Light'),
    (Glyph.palette, 'Color'),
    (Glyph.edit, 'Looks'),
    (Glyph.person, 'Focus'),
  ];

  Widget _slider(
    String name,
    double value,
    RoleColors colors,
    ValueChanged<double> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: Row(
          children: [
            Expanded(child: Text(name)),
            Text('${((value - 0.5) * 200).round()}'),
          ],
        ),
      ),
      GlassSlider(
        value: value,
        onChanged: onChanged,
        label: name,
        colors: GlassSliderColors(
          active: colors.accent,
          inactive: Color.lerp(colors.container, colors.onContainer, 0.2)!,
          handle: colors.accent,
        ),
      ),
    ],
  );

  Widget _tool(int tool) {
    final colors = SandboxSettings.instance.palette.role(_role);
    void set(VoidCallback change) => setState(change);
    return switch (tool) {
      0 => Column(
        spacing: 4,
        children: [
          _slider(
            'Brightness',
            _brightness,
            colors,
            (value) => set(() => _brightness = value),
          ),
          _slider(
            'Contrast',
            _contrast,
            colors,
            (value) => set(() => _contrast = value),
          ),
        ],
      ),
      1 => Column(
        spacing: 4,
        children: [
          _slider(
            'Saturation',
            _saturation,
            colors,
            (value) => set(() => _saturation = value),
          ),
          _slider(
            'Warmth',
            _warmth,
            colors,
            (value) => set(() => _warmth = value),
          ),
        ],
      ),
      2 => Center(
        child: GlassSegmentedButton<_PhotoLook>(
          segments: const [
            GlassSegment(value: _PhotoLook.none, child: Text('None')),
            GlassSegment(value: _PhotoLook.warm, child: Text('Warm')),
            GlassSegment(value: _PhotoLook.cool, child: Text('Cool')),
            GlassSegment(value: _PhotoLook.mono, child: Text('Mono')),
          ],
          selected: _look,
          onSelected: (value) => set(() => _look = value),
          colors: GlassSegmentedButtonColors(
            container: colors.container,
            content: colors.onContainer,
            selectedContainer: colors.accent,
            selectedContent: colors.onAccent,
          ),
        ),
      ),
      _ => Column(
        spacing: 4,
        children: [
          Row(
            children: [
              const Expanded(child: ExcludeSemantics(child: Text('Soft'))),
              GlassSwitch(
                value: _soft,
                onChanged: (value) => set(() => _soft = value),
                label: 'Soft',
                colors: GlassSwitchColors(
                  track: Color.lerp(
                    colors.container,
                    colors.onContainer,
                    0.25,
                  )!,
                  thumb: colors.onContainer,
                  checkedTrack: colors.accent,
                  checkedThumb: colors.onAccent,
                ),
              ),
            ],
          ),
          _slider(
            'Amount',
            _softness,
            colors,
            (value) => set(() {
              _softness = value;
              _soft = true;
            }),
          ),
        ],
      ),
    };
  }

  /// The photo with all changes. The glass sees them at once.
  Widget _photo(SandboxPalette palette) {
    Widget photo = SandboxBackdrop.photo.build(palette);
    if (_soft && _softness > 0.02) {
      final sigma = 14 * _softness;
      photo = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
        child: photo,
      );
    }
    return ColorFiltered(colorFilter: _filter, child: photo);
  }

  ColorFilter get _filter {
    final contrast = 0.5 + _contrast;
    final saturation = _look == _PhotoLook.mono ? 0.0 : 2 * _saturation;
    final light = (_brightness - 0.5) * 160 + 128 * (1 - contrast);
    final warm =
        (_warmth - 0.5) * 90 +
        switch (_look) {
          _PhotoLook.warm => 26,
          _PhotoLook.cool => -26,
          _ => 0,
        };
    const luma = [0.2126, 0.7152, 0.0722];
    List<double> row(int own, double shift) => [
      for (var i = 0; i < 3; i++)
        contrast * (luma[i] * (1 - saturation) + (i == own ? saturation : 0)),
      0,
      light + shift,
    ];
    return ColorFilter.matrix([
      ...row(0, warm),
      ...row(1, warm * 0.2),
      ...row(2, -warm),
      0, 0, 0, 1, 0, //
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final onSite = SiteScope.maybeOf(context) != null;
    return SandboxStage(
      title: 'Tool panel',
      usualSpeed: GlassMotion.flowingSpeed,
      hint: 'Pick a tool and drag its sliders. Tap it again to close.',
      takesDrags: true,
      defaultAppearance: GlassToolPanelDefaults.appearance,
      fullBleed: true,
      backdropBuilder: (context) => _photo(SandboxSettings.instance.palette),
      controls: [
        SwitchControl(
          title: 'Paint the glass on it',
          value: _painted,
          onChanged: (value) => setState(() => _painted = value),
        ),
        _blurControl(_blur, (value) => setState(() => _blur = value)),
        ChipsControl<SandboxPhoto>(
          title: 'Photo',
          options: SandboxPhoto.values,
          value: SandboxSettings.instance.photo,
          label: (option) => option.label,
          onChanged: (value) =>
              setState(() => SandboxSettings.instance.photo = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxSettings.instance.palette.role(_role);
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(12, 0, 12, onSite ? 20 : 130),
          child: GlassToolPanel(
            selected: _open ? _selected : null,
            itemCount: _tools.length,
            label: _tools[_selected].$2,
            panelColor: colors.container,
            contentColor: colors.onContainer,
            panelBlurRadius: _blur,
            tintAlpha: tweaks.tintAlpha,
            appearance: tweaks.appearance,
            builder: (context, tool) =>
                GlassFlat(flat: _painted, child: _tool(tool)),
            bar: GlassNavigationBar(
              items: [
                for (final (glyph, label) in _tools)
                  GlassNavigationItem(
                    icon: GlyphIcon(glyph),
                    selectedIcon: GlyphIcon(glyph, filled: true),
                    label: label,
                  ),
              ],
              selectedIndex: _selected,
              onSelected: (index) => setState(() {
                _open = index != _selected || !_open;
                _selected = index;
              }),
              tintAlpha: tweaks.tintAlpha,
              colors: GlassNavigationBarColors(
                container: colors.container,
                content: colors.onContainer,
                indicator: colors.accent,
                selectedContent: colors.onAccent,
              ),
            ),
          ),
        );
      },
    );
  }
}

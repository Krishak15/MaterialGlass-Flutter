import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'controls.dart';
import 'glyphs.dart';
import 'palette.dart';
import 'sandbox_stage.dart';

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
      ChipsControl<ColorRole>(
        title: 'Color role',
        options: ColorRole.values,
        value: _role,
        label: (option) => option.label,
        onChanged: (value) => setState(() => _role = value),
      ),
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

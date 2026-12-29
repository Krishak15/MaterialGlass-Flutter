import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import '../site/site_bridge.dart';
import 'controls.dart';
import 'glyphs.dart';
import 'palette.dart';
import 'sandbox_backdrops.dart';
import 'sandbox_stage.dart';

/// Spring stiffnesses to choose from, named as in Compose.
enum Speed {
  veryLow('Very slow', 50),
  low('Slow', 200),
  mediumLow('Medium', 400),
  medium('Fast', 1500);

  const Speed(this.label, this.stiffness);
  final String label;
  final double stiffness;
}

Widget _sizeControl(
  GlassButtonSize value,
  ValueChanged<GlassButtonSize> onChanged,
) {
  return ChipsControl<GlassButtonSize>(
    title: 'Size',
    options: GlassButtonSize.values,
    value: value,
    label: (option) => switch (option) {
      GlassButtonSize.extraSmall => 'XS',
      GlassButtonSize.small => 'S',
      GlassButtonSize.medium => 'M',
      GlassButtonSize.large => 'L',
      GlassButtonSize.extraLarge => 'XL',
    },
    onChanged: onChanged,
  );
}

Widget _fabSizeControl(
  GlassFabSize value,
  ValueChanged<GlassFabSize> onChanged,
) {
  return ChipsControl<GlassFabSize>(
    title: 'FAB size',
    options: GlassFabSize.values,
    value: value,
    label: (option) => '${option.containerSize.round()}',
    onChanged: onChanged,
  );
}

Widget _roleControl(ColorRole value, ValueChanged<ColorRole> onChanged) {
  return ChipsControl<ColorRole>(
    title: 'Color role',
    options: ColorRole.values,
    value: value,
    label: (option) => option.label,
    onChanged: onChanged,
  );
}

Widget _speedControl(String title, Speed value, ValueChanged<Speed> onChanged) {
  return ChipsControl<Speed>(
    title: title,
    options: Speed.values,
    value: value,
    label: (option) => option.label,
    onChanged: onChanged,
  );
}

class IconButtonPage extends StatefulWidget {
  const IconButtonPage({super.key});

  @override
  State<IconButtonPage> createState() => _IconButtonPageState();
}

class _IconButtonPageState extends State<IconButtonPage> {
  GlassButtonSize _size = GlassButtonSize.medium;
  GlassIconButtonWidth _width = GlassIconButtonWidth.standard;
  ColorRole _role = ColorRole.primary;
  String _hint = 'Press one, or hold it.';

  static const List<(Glyph, String)> _samples = [
    (Glyph.back, 'Back'),
    (Glyph.heart, 'Favorite'),
    (Glyph.more, 'More options'),
  ];

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Icon button',
      hint: _hint,
      defaultAppearance: _size.appearance,
      controls: [
        _sizeControl(_size, (value) => setState(() => _size = value)),
        ChipsControl<GlassIconButtonWidth>(
          title: 'Width',
          options: GlassIconButtonWidth.values,
          value: _width,
          label: (option) => switch (option) {
            GlassIconButtonWidth.narrow => 'Narrow',
            GlassIconButtonWidth.standard => 'Standard',
            GlassIconButtonWidth.wide => 'Wide',
          },
          onChanged: (value) => setState(() => _width = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            for (final (glyph, label) in _samples)
              GlassIconButton(
                onPressed: () => setState(() => _hint = 'Pressed: $label'),
                icon: GlyphIcon(glyph),
                label: label,
                size: _size,
                width: _width,
                containerColor: colors.container,
                contentColor: colors.onContainer,
                tintAlpha: tweaks.tintAlpha,
                appearance: tweaks.appearance,
              ),
          ],
        );
      },
    );
  }
}

class ButtonGroupPage extends StatefulWidget {
  const ButtonGroupPage({super.key});

  @override
  State<ButtonGroupPage> createState() => _ButtonGroupPageState();
}

class _ButtonGroupPageState extends State<ButtonGroupPage> {
  static const List<String> _labels = ['Day', 'Week', 'Month', 'Year', 'All'];

  GlassButtonSize _size = GlassButtonSize.medium;
  ColorRole _role = ColorRole.primary;
  Speed _speed = Speed.mediumLow;
  int _count = 3;
  bool _single = true;
  double _gap = 4;
  Set<int> _checked = {0};

  void _check(int index, bool checked) {
    setState(() {
      if (_single) {
        _checked = {index};
      } else if (checked) {
        _checked = {..._checked, index};
      } else {
        _checked = {..._checked}..remove(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Button group',
      hint: 'Tap to select. Hold to squeeze the neighbors.',
      defaultAppearance: _size.appearance,
      controls: [
        _sizeControl(_size, (value) => setState(() => _size = value)),
        ChipsControl<int>(
          title: 'Buttons',
          options: const [2, 3, 4, 5],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() {
            _count = value;
            _checked = _checked.where((i) => i < value).toSet();
            if (_checked.isEmpty) _checked = {0};
          }),
        ),
        SwitchControl(
          title: 'Only one at a time',
          value: _single,
          onChanged: (value) => setState(() {
            _single = value;
            if (value) _checked = {_checked.isEmpty ? 0 : _checked.first};
          }),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
        SliderControl(
          title: 'Gap',
          value: _gap,
          max: 16,
          onChanged: (value) => setState(() => _gap = value),
        ),
        _speedControl(
          'Selection speed',
          _speed,
          (value) => setState(() => _speed = value),
        ),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return GlassButtonGroup(
          checked: [for (var i = 0; i < _count; i++) _checked.contains(i)],
          onCheckedChanged: _check,
          singleChoice: _single,
          itemBuilder: (context, index) => Text(_labels[index]),
          size: _size,
          gap: _gap,
          checkedStiffness: _speed.stiffness,
          colors: GlassButtonGroupColors(
            container: colors.container,
            content: colors.onContainer,
            checkedContainer: colors.accent,
            checkedContent: colors.onAccent,
          ),
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
        );
      },
    );
  }
}

enum _SplitStyle {
  primary('Primary'),
  tonal('Tonal'),
  filled('Filled'),
  elevated('Elevated'),
  outlined('Outlined');

  const _SplitStyle(this.label);
  final String label;

  GlassSplitButtonColors colors(SandboxPalette palette) {
    final primary = palette.primary;
    final secondary = palette.role(ColorRole.secondary);
    return switch (this) {
      _SplitStyle.primary => GlassSplitButtonColors.family(
        container: primary.container,
        content: primary.onContainer,
        checkedContainer: primary.accent,
        checkedContent: primary.onAccent,
      ),
      _SplitStyle.tonal => GlassSplitButtonColors.family(
        container: secondary.container,
        content: secondary.onContainer,
      ),
      _SplitStyle.filled => GlassSplitButtonColors.family(
        container: primary.accent,
        content: primary.onAccent,
      ),
      _SplitStyle.elevated => GlassSplitButtonColors.family(
        container: palette.surfaceLow,
        content: primary.accent,
      ),
      _SplitStyle.outlined => GlassSplitButtonColors.family(
        container: const Color(0x00000000),
        content: palette.onSurfaceVariant,
      ),
    };
  }
}

class SplitButtonPage extends StatefulWidget {
  const SplitButtonPage({super.key});

  @override
  State<SplitButtonPage> createState() => _SplitButtonPageState();
}

class _SplitButtonPageState extends State<SplitButtonPage> {
  GlassButtonSize _size = GlassButtonSize.medium;
  _SplitStyle _style = _SplitStyle.primary;
  Speed _speed = Speed.mediumLow;
  bool _label = true;
  bool _checked = false;
  double _gap = 4;
  String _hint = 'Press either side. The right one toggles.';
  final ValueNotifier<double> _collapse = ValueNotifier(0);

  @override
  void dispose() {
    _collapse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Split button',
      hint: _hint,
      defaultAppearance: _size.appearance,
      controls: [
        SwitchControl(
          title: 'Show the label',
          value: _label,
          onChanged: (value) => setState(() => _label = value),
        ),
        _sizeControl(_size, (value) => setState(() => _size = value)),
        ChipsControl<_SplitStyle>(
          title: 'Style',
          options: _SplitStyle.values,
          value: _style,
          label: (option) => option.label,
          onChanged: (value) => setState(() => _style = value),
        ),
        SliderControl(
          title: 'Gap',
          value: _gap,
          max: 16,
          onChanged: (value) => setState(() => _gap = value),
        ),
        SliderControl(
          title: 'Folded into one button',
          value: _collapse.value,
          max: 1,
          scale: 100,
          unit: '%',
          onChanged: (value) => setState(() => _collapse.value = value),
        ),
        _speedControl(
          'Toggle speed',
          _speed,
          (value) => setState(() => _speed = value),
        ),
      ],
      stage: (context, tweaks) {
        final palette = SandboxTheme.of(context);
        return GlassSplitButton(
          onLeadingPressed: () => setState(() => _hint = 'Pressed: Send'),
          checked: _checked,
          onCheckedChanged: (value) => setState(() => _checked = value),
          leadingLabel: _label ? null : 'Send',
          leading: [
            const GlyphIcon(Glyph.send),
            if (_label) const Text('Send'),
          ],
          size: _size,
          gap: _gap,
          collapse: _collapse,
          checkedStiffness: _speed.stiffness,
          colors: _style.colors(palette),
          outline: _style == _SplitStyle.outlined ? palette.outline : null,
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
        );
      },
    );
  }
}

const List<GlassToolbarItem> _toolbarItems = [
  GlassToolbarItem(icon: GlyphIcon(Glyph.home), label: 'Home'),
  GlassToolbarItem(icon: GlyphIcon(Glyph.person), label: 'Profile'),
  GlassToolbarItem(icon: GlyphIcon(Glyph.search), label: 'Search'),
  GlassToolbarItem(icon: GlyphIcon(Glyph.chat), label: 'Chat'),
];

GlassToolbarColors _toolbarColors(RoleColors colors) => GlassToolbarColors(
  container: colors.container,
  content: colors.onContainer,
  selectedContainer: colors.accent,
  selectedContent: colors.onAccent,
  fabContainer: colors.accent,
  fabContent: colors.onAccent,
);

class FloatingToolbarPage extends StatefulWidget {
  const FloatingToolbarPage({super.key});

  @override
  State<FloatingToolbarPage> createState() => _FloatingToolbarPageState();
}

class _FloatingToolbarPageState extends State<FloatingToolbarPage> {
  GlassFabSize _fabSize = GlassFabSize.baseline;
  ColorRole _role = ColorRole.primary;
  Speed _speed = Speed.veryLow;
  int _selected = 0;
  bool _showFab = true;
  bool _recenter = true;
  double _merge = GlassFloatingToolbarDefaults.travelMergeRadius;

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Floating toolbar',
      hint: 'Tap Home to move the FAB. Drag across the icons.',
      defaultAppearance: GlassFloatingToolbarDefaults.appearance(_fabSize),
      alignment: Alignment.bottomCenter,
      controls: [
        SwitchControl(
          title: 'FAB out',
          value: _showFab,
          onChanged: (value) => setState(() => _showFab = value),
        ),
        SwitchControl(
          title: 'Stays centered as the FAB moves',
          value: _recenter,
          onChanged: (value) => setState(() => _recenter = value),
        ),
        _fabSizeControl(_fabSize, (value) => setState(() => _fabSize = value)),
        _roleControl(_role, (value) => setState(() => _role = value)),
        SliderControl(
          title: 'Melting on the way',
          value: _merge,
          max: 120,
          onChanged: (value) => setState(() => _merge = value),
        ),
        _speedControl(
          'FAB speed',
          _speed,
          (value) => setState(() => _speed = value),
        ),
      ],
      stage: (context, tweaks) => GlassFloatingToolbar(
        items: _toolbarItems,
        selectedIndex: _selected,
        onSelected: (index) => setState(() {
          _selected = index;
          if (index == 0) _showFab = !_showFab;
        }),
        showFab: _showFab,
        onFabPressed: () {},
        fabSize: _fabSize,
        recenter: _recenter,
        travelMergeRadius: _merge,
        expansionStiffness: _speed.stiffness,
        colors: _toolbarColors(SandboxTheme.of(context).role(_role)),
        tintAlpha: tweaks.tintAlpha,
        appearance: tweaks.appearance,
      ),
    );
  }
}

const List<(Glyph, String)> _menuEntries = [
  (Glyph.palette, 'Next color'),
  (Glyph.mic, 'Record'),
  (Glyph.music, 'New playlist'),
  (Glyph.edit, 'Edit'),
  (Glyph.share, 'Share'),
  (Glyph.save, 'Save'),
];

GlassFabMenuColors _menuColors(RoleColors colors) => GlassFabMenuColors(
  fabContainer: colors.container,
  fabContent: colors.onContainer,
  closeContainer: colors.accent,
  closeContent: colors.onAccent,
  itemContainer: colors.container,
  itemContent: colors.onContainer,
);

class FabMenuPage extends StatefulWidget {
  const FabMenuPage({super.key});

  @override
  State<FabMenuPage> createState() => _FabMenuPageState();
}

class _FabMenuPageState extends State<FabMenuPage> {
  GlassFabSize _fabSize = GlassFabSize.medium;
  ColorRole _role = ColorRole.primary;
  Speed _speed = Speed.veryLow;
  int _count = 3;
  bool _expanded = false;
  double _merge = GlassFabMenuDefaults.travelMergeRadius;
  double _stagger = 40;
  String _hint = 'Tap the FAB, then slide across the items.';

  void _run(int index) {
    // The first one leaves the menu open, to see the colors change under it.
    if (index == 0) SandboxSettings.instance.seed++;
    setState(() {
      _hint = 'Ran: ${_menuEntries[index].$2}';
      if (index != 0) _expanded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'FAB menu',
      takesDrags: _expanded,
      hint: _hint,
      defaultAppearance: GlassFabMenuDefaults.appearance,
      alignment: Alignment.bottomRight,
      controls: [
        _fabSizeControl(_fabSize, (value) => setState(() => _fabSize = value)),
        ChipsControl<int>(
          title: 'Items',
          options: const [2, 3, 4, 5, 6],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() => _count = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
        SliderControl(
          title: 'Melting on the way',
          value: _merge,
          max: 120,
          onChanged: (value) => setState(() => _merge = value),
        ),
        SliderControl(
          title: 'Delay between items',
          value: _stagger,
          max: 120,
          unit: ' ms',
          onChanged: (value) => setState(() => _stagger = value),
        ),
        _speedControl(
          'Opening speed',
          _speed,
          (value) => setState(() => _speed = value),
        ),
      ],
      stage: (context, tweaks) => GlassFabMenu(
        expanded: _expanded,
        onExpandedChanged: (value) => setState(() => _expanded = value),
        items: [
          for (var i = 0; i < _count; i++)
            GlassFabMenuItem(
              icon: GlyphIcon(_menuEntries[i].$1),
              label: _menuEntries[i].$2,
              onPressed: () => _run(i),
            ),
        ],
        fabSize: _fabSize,
        travelMergeRadius: _merge,
        stagger: Duration(milliseconds: _stagger.round()),
        expansionStiffness: _speed.stiffness,
        colors: _menuColors(SandboxTheme.of(context).role(_role)),
        tintAlpha: tweaks.tintAlpha,
        appearance: tweaks.appearance,
      ),
    );
  }
}

GlassPopoverColors _popoverColors(BuildContext context, ColorRole role) {
  final palette = SandboxTheme.of(context);
  final colors = palette.role(role);
  return GlassPopoverColors(
    button: colors.container,
    buttonContent: colors.onContainer,
    panel: colors.container,
    panelContent: colors.onContainer,
  );
}

/// Where a popover or a menu opens, and how.
@immutable
class _Opening {
  const _Opening({
    this.side = GlassPopoverSide.below,
    required this.align,
    this.covers = false,
    this.attached = false,
    this.showLabel = false,
    this.role = ColorRole.primary,
    this.speed = Speed.mediumLow,
    this.blur = GlassPopoverDefaults.panelBlurRadius,
    this.contentBlur = GlassPopoverDefaults.contentBlur,
  });

  final GlassPopoverSide side;
  final GlassPopoverAlign align;
  final bool covers;
  final bool attached;
  final bool showLabel;
  final ColorRole role;
  final Speed speed;
  final double blur;
  final double contentBlur;

  _Opening copyWith({
    GlassPopoverSide? side,
    GlassPopoverAlign? align,
    bool? covers,
    bool? attached,
    bool? showLabel,
    ColorRole? role,
    Speed? speed,
    double? blur,
    double? contentBlur,
  }) => _Opening(
    side: side ?? this.side,
    align: align ?? this.align,
    covers: covers ?? this.covers,
    attached: attached ?? this.attached,
    showLabel: showLabel ?? this.showLabel,
    role: role ?? this.role,
    speed: speed ?? this.speed,
    blur: blur ?? this.blur,
    contentBlur: contentBlur ?? this.contentBlur,
  );

  List<Widget> controls(ValueChanged<_Opening> onChanged) => [
    ChipsControl<GlassPopoverSide>(
      title: 'Side',
      options: GlassPopoverSide.values,
      value: side,
      label: (option) => switch (option) {
        GlassPopoverSide.above => 'Above',
        GlassPopoverSide.below => 'Below',
      },
      onChanged: (value) => onChanged(copyWith(side: value)),
    ),
    ChipsControl<GlassPopoverAlign>(
      title: 'Lined up at the',
      options: GlassPopoverAlign.values,
      value: align,
      label: (option) => switch (option) {
        GlassPopoverAlign.start => 'Start',
        GlassPopoverAlign.center => 'Center',
        GlassPopoverAlign.end => 'End',
      },
      onChanged: (value) => onChanged(copyWith(align: value)),
    ),
    SwitchControl(
      title: 'Cover the button',
      value: covers,
      onChanged: (value) => onChanged(copyWith(covers: value)),
    ),
    SwitchControl(
      title: 'Stay attached',
      value: attached,
      onChanged: (value) => onChanged(copyWith(attached: value)),
    ),
    SwitchControl(
      title: 'Label on the button',
      value: showLabel,
      onChanged: (value) => onChanged(copyWith(showLabel: value)),
    ),
    _roleControl(role, (value) => onChanged(copyWith(role: value))),
    SliderControl(
      title: 'Blur behind the panel',
      value: blur,
      max: 24,
      onChanged: (value) => onChanged(copyWith(blur: value)),
    ),
    SliderControl(
      title: 'Blur of the text as it opens',
      value: contentBlur,
      max: 24,
      onChanged: (value) => onChanged(copyWith(contentBlur: value)),
    ),
    _speedControl(
      'Opening speed',
      speed,
      (value) => onChanged(copyWith(speed: value)),
    ),
  ];
}

class PopoverPage extends StatefulWidget {
  const PopoverPage({super.key});

  @override
  State<PopoverPage> createState() => _PopoverPageState();
}

class _PopoverPageState extends State<PopoverPage> {
  bool _expanded = false;

  /// The menu that is open in the panel.
  String? _choosing;
  _Opening _opening = const _Opening(
    align: GlassPopoverAlign.center,
    attached: true,
  );

  Widget _choice<T extends Enum>(
    BuildContext context,
    String title,
    List<T> values,
    T value,
    String Function(T value) name,
    ValueChanged<T> onChanged,
  ) => _PanelRow(
    title: title,
    child: GlassMenu(
      expanded: _choosing == title,
      onExpandedChanged: (open) =>
          setState(() => _choosing = open ? title : null),
      label: name(value),
      icon: const GlassChevronIcon(),
      showLabel: true,
      iconAtEnd: true,
      size: GlassButtonSize.extraSmall,
      align: GlassPopoverAlign.end,
      colors: _popoverColors(context, _opening.role),
      items: [
        for (final option in values)
          GlassMenuItem(
            label: name(option),
            selected: option == value,
            onPressed: () => onChanged(option),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final opening = _opening;
    void set(_Opening value) => setState(() => _opening = value);
    final settings = SandboxSettings.instance;
    return SandboxStage(
      title: 'Popover',
      usualSpeed: GlassMotion.flowingSpeed,
      hint: 'Tap the button. The panel has its own settings in it.',
      defaultAppearance: GlassButtonSize.medium.appearance,
      controls: opening.controls(set),
      stage: (context, tweaks) => GlassPopover(
        expanded: _expanded,
        onExpandedChanged: (value) => setState(() => _expanded = value),
        label: 'Settings',
        icon: const GlyphIcon(Glyph.palette),
        showLabel: opening.showLabel,
        side: opening.side,
        align: opening.align,
        coversButton: opening.covers,
        attached: opening.attached,
        colors: _popoverColors(context, opening.role),
        tintAlpha: tweaks.tintAlpha,
        panelBlurRadius: opening.blur,
        contentBlur: opening.contentBlur,
        expansionStiffness: opening.speed.stiffness,
        appearance: tweaks.appearance,
        child: SizedBox(
          width: 272,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _choice(
                context,
                'Material',
                GlassMaterial.values,
                settings.material ?? GlassMaterial.tinted,
                (value) => value.label,
                (value) => settings.material = value,
              ),
              _choice(
                context,
                'Side',
                GlassPopoverSide.values,
                opening.side,
                (value) => value == GlassPopoverSide.above ? 'Above' : 'Below',
                (value) => set(opening.copyWith(side: value)),
              ),
              for (final (title, value, onChanged) in [
                (
                  'Cover the button',
                  opening.covers,
                  (bool value) => set(opening.copyWith(covers: value)),
                ),
                (
                  'Stay attached',
                  opening.attached,
                  (bool value) => set(opening.copyWith(attached: value)),
                ),
              ])
                _PanelRow(
                  title: title,
                  child: GlassSwitch(
                    value: value,
                    onChanged: onChanged,
                    label: title,
                    colors: _onPanel(
                      SandboxTheme.of(context).role(opening.role),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The panel has the color that the track of a switch usually has.
GlassSwitchColors _onPanel(RoleColors colors) => GlassSwitchColors(
  track: Color.lerp(colors.container, colors.onContainer, 0.25)!,
  thumb: colors.onContainer,
  checkedTrack: colors.accent,
  checkedThumb: colors.onAccent,
);

/// A name, and a control at the end of the row.
class _PanelRow extends StatelessWidget {
  const _PanelRow({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        // The control says it too.
        Expanded(child: ExcludeSemantics(child: Text(title))),
        child,
      ],
    ),
  );
}

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  bool _expanded = false;
  int _count = 4;
  String _hint = 'Tap the button, then slide across the rows.';
  _Opening _opening = const _Opening(align: GlassPopoverAlign.start);

  @override
  Widget build(BuildContext context) {
    final opening = _opening;
    return SandboxStage(
      title: 'Menu',
      usualSpeed: GlassMotion.flowingSpeed,
      takesDrags: _expanded,
      hint: _hint,
      defaultAppearance: GlassButtonSize.medium.appearance,
      controls: [
        ChipsControl<int>(
          title: 'Rows',
          options: const [2, 4, 6, 24],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() => _count = value),
        ),
        ...opening.controls((value) => setState(() => _opening = value)),
      ],
      stage: (context, tweaks) => GlassMenu(
        expanded: _expanded,
        onExpandedChanged: (value) => setState(() => _expanded = value),
        label: 'More',
        icon: const GlyphIcon(Glyph.more),
        showLabel: opening.showLabel,
        side: opening.side,
        align: opening.align,
        coversButton: opening.covers,
        attached: opening.attached,
        colors: _popoverColors(context, opening.role),
        tintAlpha: tweaks.tintAlpha,
        panelBlurRadius: opening.blur,
        contentBlur: opening.contentBlur,
        expansionStiffness: opening.speed.stiffness,
        appearance: tweaks.appearance,
        items: [
          for (var i = 0; i < _count; i++)
            GlassMenuItem(
              icon: GlyphIcon(_menuEntries[i % _menuEntries.length].$1),
              label: _menuEntries[i % _menuEntries.length].$2,
              onPressed: () => setState(
                () =>
                    _hint = 'Ran: ${_menuEntries[i % _menuEntries.length].$2}',
              ),
            ),
        ],
      ),
    );
  }
}

class RadialMenuPage extends StatefulWidget {
  const RadialMenuPage({super.key});

  @override
  State<RadialMenuPage> createState() => _RadialMenuPageState();
}

class _RadialMenuPageState extends State<RadialMenuPage>
    with TickerProviderStateMixin {
  static const List<(Glyph, String)> _actions = [
    (Glyph.save, 'Save'),
    (Glyph.share, 'Share'),
    (Glyph.search, 'Find similar'),
    (Glyph.send, 'Send'),
  ];

  ColorRole _role = ColorRole.primary;
  double _scrim = 0.85;
  String _hint = 'Hold a picture, slide to an action, lift.';

  late final GlassRadialMenuController _menu = GlassRadialMenuController(
    vsync: this,
    items: [
      for (final (glyph, label) in _actions)
        GlassRadialMenuItem(
          icon: GlyphIcon(glyph),
          label: label,
          onPressed: () => setState(() => _hint = 'Ran: $label'),
        ),
    ],
  );

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  Widget _tile(int seed) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SceneTile(seed: seed),
  );

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Radial menu',
      usualSpeed: GlassMotion.flowingSpeed,
      takesDrags: true,
      hint: _hint,
      defaultAppearance: GlassRadialMenuDefaults.appearance,
      fullBleed: true,
      controls: [
        _roleControl(_role, (value) => setState(() => _role = value)),
        SliderControl(
          title: 'Dimming',
          value: _scrim,
          max: 1,
          scale: 100,
          unit: '%',
          onChanged: (value) => setState(() => _scrim = value),
        ),
      ],
      backdropBuilder: (context) => Stack(
        fit: StackFit.expand,
        children: [
          GridView.builder(
            padding: EdgeInsets.fromLTRB(
              4,
              MediaQuery.paddingOf(context).top + 4,
              4,
              180,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.8,
            ),
            itemCount: 16,
            itemBuilder: (context, index) => GlassRadialMenuSource(
              controller: _menu,
              liftKey: index,
              child: _tile(index),
            ),
          ),
          GlassRadialMenuLift(
            controller: _menu,
            scrim: const Color(0xFF000000).withValues(alpha: _scrim),
            builder: (context, key) => _tile(key as int),
          ),
        ],
      ),
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return GlassRadialMenu(
          controller: _menu,
          colors: GlassRadialMenuColors(
            container: colors.container,
            content: colors.onContainer,
            selectedContainer: colors.accent,
            selectedContent: colors.onAccent,
            anchor: colors.container,
          ),
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
        );
      },
    );
  }
}

/// The controls tint by a fixed 75%, so the slider sets the color's own
/// strength instead, and stops there.
Widget _mediaControls({
  required bool playing,
  required ValueChanged<bool> onPlayingChanged,
  required RoleColors colors,
  double tintAlpha = GlassMediaControlsDefaults.tintAlpha,
  GlassAppearance? appearance,
  ValueChanged<String>? onPressed,
}) {
  final alpha = tintAlpha / GlassMediaControlsDefaults.tintAlpha;
  Color tint(Color color) => color.withValues(alpha: alpha.clamp(0.0, 1.0));
  return GlassMediaControls(
    playing: playing,
    onPlayingChanged: onPlayingChanged,
    onReplay: () => onPressed?.call('Replay'),
    onForward: () => onPressed?.call('Forward'),
    appearance: appearance,
    colors: GlassMediaControlsColors(
      sideContainer: tint(colors.container),
      pausedContainer: tint(colors.container),
      playingContainer: tint(colors.accent),
    ),
    replayIcon: _MediaIcon(Glyph.replay, size: 32, color: colors.onContainer),
    playIcon: _MediaIcon(Glyph.play, size: 40, color: colors.onContainer),
    pauseIcon: _MediaIcon(Glyph.pause, size: 40, color: colors.onAccent),
    forwardIcon: _MediaIcon(Glyph.forward, size: 32, color: colors.onContainer),
  );
}

/// In its own color, but only where the glass doesn't decide.
class _MediaIcon extends StatelessWidget {
  const _MediaIcon(this.glyph, {required this.size, required this.color});

  final Glyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => GlyphIcon(
    glyph,
    size: size,
    color: GlassTheme.of(context).content == GlassContentMode.themed
        ? color
        : null,
  );
}

class MediaControlsPage extends StatefulWidget {
  const MediaControlsPage({super.key});

  @override
  State<MediaControlsPage> createState() => _MediaControlsPageState();
}

class _MediaControlsPageState extends State<MediaControlsPage> {
  ColorRole _role = ColorRole.primary;
  bool _playing = false;
  String _hint = 'Play to shoot the side buttons out.';

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Media controls',
      hint: _hint,
      defaultAppearance: GlassMediaControlsDefaults.appearance,
      maxTint: GlassMediaControlsDefaults.tintAlpha,
      controls: [_roleControl(_role, (value) => setState(() => _role = value))],
      stage: (context, tweaks) => _mediaControls(
        playing: _playing,
        onPlayingChanged: (value) => setState(() => _playing = value),
        onPressed: (label) => setState(() => _hint = 'Pressed: $label'),
        colors: SandboxTheme.of(context).role(_role),
        tintAlpha: tweaks.tintAlpha,
        appearance: tweaks.appearance,
      ),
    );
  }
}

class ButtonPage extends StatefulWidget {
  const ButtonPage({super.key});

  @override
  State<ButtonPage> createState() => _ButtonPageState();
}

class _ButtonPageState extends State<ButtonPage> {
  GlassButtonSize _size = GlassButtonSize.medium;
  ColorRole _role = ColorRole.primary;
  bool _icon = true;
  int _taps = 0;

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Button',
      hint: _taps == 0 ? 'Press it, or hold it.' : 'Pressed: $_taps',
      defaultAppearance: _size.appearance,
      controls: [
        _sizeControl(_size, (value) => setState(() => _size = value)),
        SwitchControl(
          title: 'Icon',
          value: _icon,
          onChanged: (value) => setState(() => _icon = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return GlassButton(
          onPressed: () => setState(() => _taps++),
          icon: _icon ? const GlyphIcon(Glyph.send) : null,
          size: _size,
          containerColor: colors.container,
          contentColor: colors.onContainer,
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
          child: const Text('Send'),
        );
      },
    );
  }
}

class SwitchPage extends StatefulWidget {
  const SwitchPage({super.key});

  @override
  State<SwitchPage> createState() => _SwitchPageState();
}

class _SwitchPageState extends State<SwitchPage> {
  final List<bool> _on = [true, false, false];

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Switch',
      hint: 'Tap one, or drag across it.',
      defaultAppearance: GlassSwitchDefaults.appearance,
      stage: (context, tweaks) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 24,
        children: [
          for (final (i, role) in ColorRole.values.indexed)
            GlassSwitch(
              value: _on[i],
              onChanged: (value) => setState(() => _on[i] = value),
              label: role.label,
              colors: _switchColors(SandboxTheme.of(context).role(role)),
              tintAlpha: tweaks.tintAlpha,
              appearance: tweaks.appearance,
            ),
        ],
      ),
    );
  }
}

GlassSwitchColors _switchColors(RoleColors colors) => GlassSwitchColors(
  track: colors.container,
  thumb: colors.onContainer,
  checkedTrack: colors.accent,
  checkedThumb: colors.onAccent,
);

class SegmentedButtonPage extends StatefulWidget {
  const SegmentedButtonPage({super.key});

  @override
  State<SegmentedButtonPage> createState() => _SegmentedButtonPageState();
}

class _SegmentedButtonPageState extends State<SegmentedButtonPage> {
  GlassButtonSize _size = GlassButtonSize.small;
  ColorRole _role = ColorRole.primary;
  bool _icons = false;
  String _selected = 'Home';

  static const List<(Glyph, String)> _choices = [
    (Glyph.home, 'Home'),
    (Glyph.chat, 'Chat'),
    (Glyph.music, 'Music'),
  ];

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Segmented button',
      hint: 'Tap one, or drag across them.',
      defaultAppearance: _size.appearance,
      controls: [
        _sizeControl(_size, (value) => setState(() => _size = value)),
        SwitchControl(
          title: 'Icons',
          value: _icons,
          onChanged: (value) => setState(() => _icons = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return GlassSegmentedButton<String>(
          segments: [
            for (final (glyph, label) in _choices)
              GlassSegment(
                value: label,
                label: _icons ? label : null,
                child: _icons ? GlyphIcon(glyph) : Text(label),
              ),
          ],
          selected: _selected,
          onSelected: (value) => setState(() => _selected = value),
          size: _size,
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
          colors: GlassSegmentedButtonColors(
            container: colors.container,
            content: colors.onContainer,
            selectedContainer: colors.accent,
            selectedContent: colors.onAccent,
          ),
        );
      },
    );
  }
}

class SliderPage extends StatefulWidget {
  const SliderPage({super.key});

  @override
  State<SliderPage> createState() => _SliderPageState();
}

class _SliderPageState extends State<SliderPage> {
  ColorRole _role = ColorRole.primary;
  double _value = 0.4;

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Slider',
      hint: 'Hold it to melt it. Now ${(_value * 100).round()}%.',
      defaultAppearance: GlassSliderDefaults.appearance,
      controls: [_roleControl(_role, (value) => setState(() => _role = value))],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return SizedBox(
          width: 300,
          child: GlassSlider(
            value: _value,
            onChanged: (value) => setState(() => _value = value),
            label: 'Amount',
            tintAlpha: tweaks.tintAlpha,
            appearance: tweaks.appearance,
            colors: GlassSliderColors(
              active: colors.accent,
              inactive: colors.container,
              handle: colors.accent,
            ),
          ),
        );
      },
    );
  }
}

class SearchBarPage extends StatefulWidget {
  const SearchBarPage({super.key});

  @override
  State<SearchBarPage> createState() => _SearchBarPageState();
}

class _SearchBarPageState extends State<SearchBarPage> {
  ColorRole _role = ColorRole.primary;
  bool _expanded = false;
  String _hint = 'Tap it to pour out the field.';

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Search bar',
      hint: _hint,
      defaultAppearance: GlassSearchBarDefaults.appearance,
      fullBleed: true,
      controls: [_roleControl(_role, (value) => setState(() => _role = value))],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        // At the top, clear of the keyboard.
        return SafeArea(
          minimum: const EdgeInsets.all(24),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: GlassSearchBar(
              expanded: _expanded,
              onExpandedChanged: (value) => setState(() => _expanded = value),
              onSubmitted: (text) => setState(() => _hint = 'Searched: $text'),
              tintAlpha: tweaks.tintAlpha,
              appearance: tweaks.appearance,
              colors: GlassSearchBarColors(
                button: colors.container,
                buttonContent: colors.onContainer,
                field: colors.container,
                text: colors.onContainer,
                hint: colors.onContainer.withValues(alpha: 0.7),
              ),
            ),
          ),
        );
      },
    );
  }
}

class MorphPage extends StatefulWidget {
  const MorphPage({super.key});

  @override
  State<MorphPage> createState() => _MorphPageState();
}

class _MorphPageState extends State<MorphPage> {
  bool _expanded = false;
  int _count = 3;
  Axis _direction = Axis.horizontal;
  GlassMorphAnchor _anchor = GlassMorphAnchor.center;
  double _gap = GlassMorphDefaults.gap;
  double _merge = GlassMorphDefaults.travelMergeRadius;
  ColorRole _role = ColorRole.primary;
  String _hint = 'Tap the plus. Tap again halfway to turn it around.';

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Morph',
      usualSpeed: GlassMotion.flowingSpeed,
      hint: _hint,
      defaultAppearance: GlassButtonSize.medium.appearance,
      controls: [
        ChipsControl<int>(
          title: 'Buttons',
          options: const [1, 2, 3, 4],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() => _count = value),
        ),
        ChipsControl<Axis>(
          title: 'Direction',
          options: Axis.values,
          value: _direction,
          label: (option) => option == Axis.horizontal ? 'Row' : 'Column',
          onChanged: (value) => setState(() => _direction = value),
        ),
        ChipsControl<GlassMorphAnchor>(
          title: 'Comes out of the',
          options: GlassMorphAnchor.values,
          value: _anchor,
          label: (option) => switch (option) {
            GlassMorphAnchor.start => 'Start',
            GlassMorphAnchor.center => 'Center',
            GlassMorphAnchor.end => 'End',
          },
          onChanged: (value) => setState(() => _anchor = value),
        ),
        SliderControl(
          title: 'Gap',
          value: _gap,
          max: 32,
          onChanged: (value) => setState(() => _gap = value),
        ),
        SliderControl(
          title: 'Melting',
          value: _merge,
          max: 96,
          onChanged: (value) => setState(() => _merge = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return GlassMorph(
          expanded: _expanded,
          onExpandedChanged: (value) => setState(() => _expanded = value),
          label: 'Create',
          direction: _direction,
          anchor: _anchor,
          gap: _gap,
          travelMergeRadius: _merge,
          tintAlpha: tweaks.tintAlpha,
          appearance: tweaks.appearance,
          colors: GlassMorphColors(
            container: colors.container,
            content: colors.onContainer,
            openContainer: colors.accent,
            openContent: colors.onAccent,
          ),
          items: [
            for (final (glyph, label) in _menuEntries.take(_count))
              GlassMorphItem(
                icon: GlyphIcon(glyph),
                label: label,
                onPressed: () => setState(() => _hint = 'Ran: $label'),
              ),
          ],
        );
      },
    );
  }
}

class NavigationBarPage extends StatefulWidget {
  const NavigationBarPage({super.key});

  @override
  State<NavigationBarPage> createState() => _NavigationBarPageState();
}

class _NavigationBarPageState extends State<NavigationBarPage> {
  int _selected = 0;
  int _count = 4;
  bool _labels = true;
  bool _search = true;
  bool _searching = false;
  bool _minimized = false;
  double _magnification = GlassNavigationBarDefaults.magnification;
  ColorRole _role = ColorRole.primary;
  String _hint = 'Tap an item, or slide across them and let go.';

  static const List<(Glyph, String)> _items = [
    (Glyph.home, 'Home'),
    (Glyph.music, 'Listen'),
    (Glyph.heart, 'Saved'),
    (Glyph.chat, 'Chat'),
    (Glyph.person, 'You'),
  ];

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Navigation bar',
      hint: _hint,
      defaultAppearance: const GlassAppearance().sizedFor(
        GlassNavigationBarDefaults.height,
      ),
      fullBleed: true,
      controls: [
        ChipsControl<int>(
          title: 'Items',
          options: const [2, 3, 4, 5],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() {
            _count = value;
            if (_selected >= value) _selected = 0;
          }),
        ),
        SwitchControl(
          title: 'Fold up',
          value: _minimized,
          onChanged: (value) => setState(() => _minimized = value),
        ),
        SwitchControl(
          title: 'Names',
          value: _labels,
          onChanged: (value) => setState(() => _labels = value),
        ),
        SwitchControl(
          title: 'Search beside it',
          value: _search,
          onChanged: (value) => setState(() {
            _search = value;
            _searching = false;
          }),
        ),
        SliderControl(
          title: 'Lens zoom',
          value: _magnification,
          min: 1,
          max: 1.5,
          scale: 100,
          unit: '%',
          onChanged: (value) => setState(() => _magnification = value),
        ),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            SiteScope.maybeOf(context) == null ? 130 : 32,
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GlassNavigationBar(
              items: [
                for (final (glyph, label) in _items.take(_count))
                  GlassNavigationItem(
                    icon: GlyphIcon(glyph),
                    selectedIcon: GlyphIcon(glyph, filled: true),
                    label: label,
                  ),
              ],
              selectedIndex: _selected,
              onSelected: (index) => setState(() {
                _selected = index;
                _hint = 'Went to: ${_items[index].$2}';
              }),
              showLabels: _labels,
              minimized: _minimized,
              onMinimizedChanged: (value) => setState(() => _minimized = value),
              search: _search
                  ? GlassNavigationSearch(
                      icon: const GlyphIcon(Glyph.search),
                      hintText: 'Search your music',
                      active: _searching,
                      onActiveChanged: (value) =>
                          setState(() => _searching = value),
                      onChanged: (text) => setState(
                        () => _hint = text.isEmpty
                            ? 'Tap the round button to go back.'
                            : 'Looking for: $text',
                      ),
                    )
                  : null,
              magnification: _magnification,
              tintAlpha: tweaks.tintAlpha,
              appearance: tweaks.appearance,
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

class PetalWheelPage extends StatefulWidget {
  const PetalWheelPage({super.key});

  @override
  State<PetalWheelPage> createState() => _PetalWheelPageState();
}

class _PetalWheelPageState extends State<PetalWheelPage> {
  /// The one that is chosen before anyone has. Null for none.
  int? _first;
  int? _selected;
  int _count = 8;
  bool _opening = false;
  bool _open = false;
  GlassPetalButtonShape? _button = GlassPetalButtonShape.circle;
  bool _closes = false;
  bool _spins = true;
  bool _labels = false;
  double _gap = GlassPetalWheelDefaults.gap;
  GlassPetalShape _shape = GlassPetalShape.petal;
  double _roundness = GlassPetalWheelDefaults.roundness;
  double _bulge = GlassPetalWheelDefaults.bulge;
  double _hole = 0;
  double _pull = GlassPetalWheelDefaults.pull;
  double _lift = GlassPetalWheelDefaults.selectedLift;
  double _large = GlassPetalWheelDefaults.selectedScale;
  double _bounce = 1 - GlassPetalWheelDefaults.selectSpring.damping;
  double _strength = GlassPetalWheelDefaults.selectedTintAlpha;
  ColorRole _role = ColorRole.primary;
  String _hint = 'Tap the button, then a petal. Or turn the wheel and let go.';

  static const List<(Glyph, String)> _petals = [
    (Glyph.music, 'Music'),
    (Glyph.heart, 'Health'),
    (Glyph.chat, 'Talk'),
    (Glyph.sparkle, 'Create'),
    (Glyph.people, 'People'),
    (Glyph.home, 'Home'),
    (Glyph.book, 'Read'),
    (Glyph.mic, 'Record'),
  ];

  SliderControl _percent(
    String title,
    double value,
    double max,
    ValueChanged<double> change,
  ) => SliderControl(
    title: title,
    value: value,
    max: max,
    scale: 100,
    unit: '%',
    onChanged: (value) => setState(() => change(value)),
  );

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Petal wheel',
      usualSpeed: GlassMotion.flowingSpeed,
      hint: _hint,
      takesDrags: _spins,
      defaultTint: 0.6,
      defaultAppearance: const GlassAppearance(blurRadius: 3),
      fullBleed: true,
      controls: [
        ChipsControl<GlassPetalShape>(
          title: 'Shape',
          options: GlassPetalShape.values,
          value: _shape,
          label: (option) => switch (option) {
            GlassPetalShape.petal => 'Petal',
            GlassPetalShape.round => 'Round',
          },
          onChanged: (value) => setState(() => _shape = value),
        ),
        ChipsControl<int>(
          title: 'Petals',
          options: const [3, 5, 6, 8],
          value: _count,
          label: (option) => '$option',
          onChanged: (value) => setState(() {
            _count = value;
            if ((_selected ?? 0) >= value) _selected = _first;
          }),
        ),
        ChipsControl<GlassPetalButtonShape?>(
          title: 'Opens from a button',
          options: const [null, ...GlassPetalButtonShape.values],
          value: _button,
          label: (option) => switch (option) {
            null => 'No button',
            GlassPetalButtonShape.circle => 'Circle',
            GlassPetalButtonShape.squircle => 'Squircle',
          },
          onChanged: (value) => setState(() {
            _button = value;
            // To see the button.
            _open = value == null;
          }),
        ),
        if (_button != null)
          SwitchControl(
            title: 'Close after a choice',
            value: _closes,
            onChanged: (value) => setState(() => _closes = value),
          ),
        ChipsControl<int?>(
          title: 'Chosen at first',
          options: const [null, 0, 1, 2],
          value: _first,
          label: (option) => option == null ? 'None' : _petals[option].$2,
          onChanged: (value) => setState(() => _first = _selected = value),
        ),
        SwitchControl(
          title: 'Open',
          value: _open,
          onChanged: (value) => setState(() => _open = value),
        ),
        SwitchControl(
          title: 'Leave an opening',
          value: _opening,
          onChanged: (value) => setState(() => _opening = value),
        ),
        SwitchControl(
          title: 'Turns',
          value: _spins,
          onChanged: (value) => setState(() => _spins = value),
        ),
        SwitchControl(
          title: 'Names',
          value: _labels,
          onChanged: (value) => setState(() => _labels = value),
        ),
        SliderControl(
          title: 'Gap',
          value: _gap,
          max: 0.2,
          scale: 100,
          onChanged: (value) => setState(() => _gap = value),
        ),
        if (_shape == GlassPetalShape.petal) ...[
          _percent('Round corners', _roundness, 1, (v) => _roundness = v),
          _percent(
            'Bulge',
            _bulge,
            GlassPetalWheelDefaults.maxBulge,
            (v) => _bulge = v,
          ),
        ],
        _percent(
          'Room in the middle',
          _hole,
          GlassPetalWheelDefaults.maxHole,
          (v) => _hole = v,
        ),
        _percent('Pull on neighbors', _pull, 1, (v) => _pull = v),
        _percent('Chosen: bounce', _bounce, 0.8, (v) => _bounce = v),
        _percent('Chosen: moves out', _lift, 0.15, (v) => _lift = v),
        _percent('Chosen: grows', _large - 1, 0.2, (v) => _large = 1 + v),
        _percent('Chosen: tint', _strength, 1, (v) => _strength = v),
        _roleControl(_role, (value) => setState(() => _role = value)),
      ],
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(_role);
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            SiteScope.maybeOf(context) == null ? 130 : 16,
          ),
          child: Center(
            child: GlassPetalWheel(
              size: 380,
              petals: [
                for (final (glyph, label) in _petals.take(_count))
                  GlassPetal(
                    icon: GlyphIcon(glyph),
                    selectedIcon: GlyphIcon(glyph, filled: true),
                    label: label,
                  ),
              ],
              slots: _opening ? _count + 2 : null,
              selectedIndex: _selected,
              onSelected: (index) => setState(() {
                _selected = index;
                _hint = 'Chose: ${_petals[index].$2}';
              }),
              open: _open,
              button: switch (_button) {
                null => null,
                final shape => GlassPetalWheelButton(
                  icon: const GlyphIcon(Glyph.sparkle, filled: true),
                  label: 'Open the wheel',
                  shape: shape,
                ),
              },
              onOpenChanged: (value) => setState(() => _open = value),
              closesOnSelected: _closes,
              spins: _spins,
              showLabels: _labels,
              gap: _gap,
              shape: _shape,
              roundness: _roundness,
              bulge: _bulge,
              hole: _hole,
              pull: _pull,
              selectedLift: _lift,
              selectedScale: _large,
              selectedTintAlpha: _strength,
              selectSpring: GlassSpring(damping: 1 - _bounce, stiffness: 260),
              tintAlpha: tweaks.tintAlpha,
              appearance: tweaks.appearance,
              colors: GlassPetalWheelColors(
                container: colors.container,
                content: colors.onContainer,
                selectedContainer: colors.accent,
                selectedContent: colors.onAccent,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Clear glass over dark and light, to see what is on it follow them.
class ProgressiveBlurPage extends StatefulWidget {
  const ProgressiveBlurPage({super.key});

  @override
  State<ProgressiveBlurPage> createState() => _ProgressiveBlurPageState();
}

class _ProgressiveBlurPageState extends State<ProgressiveBlurPage> {
  bool _top = true;
  bool _bottom = true;
  double _reach = 150;
  double _sigma = ProgressiveBlur.defaultSigma;
  double _strength = ProgressiveBlur.defaultColorAlpha;
  int _tab = 0;

  /// What the sheet of settings covers in the app while it is folded.
  static double _covered(BuildContext context) =>
      SiteScope.maybeOf(context) == null
      ? 96 + MediaQuery.paddingOf(context).bottom
      : 0;

  /// Dark in the light theme too, for the white title.
  static const Color _ground = Color(0xFF101010);

  static const List<(Glyph, String)> _tabs = [
    (Glyph.home, 'Photos'),
    (Glyph.heart, 'Saved'),
    (Glyph.person, 'You'),
  ];

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Progressive blur',
      hint: 'Scroll the photos under the two bars.',
      defaultAppearance: const GlassAppearance().sizedFor(
        GlassNavigationBarDefaults.height,
      ),
      bestIn: GlassMaterial.clear,
      fullBleed: true,
      takesDrags: true,
      controls: [
        SwitchControl(
          title: 'At the top',
          value: _top,
          onChanged: (value) => setState(() => _top = value),
        ),
        SwitchControl(
          title: 'At the bottom',
          value: _bottom,
          onChanged: (value) => setState(() => _bottom = value),
        ),
        SliderControl(
          title: 'Reach',
          value: _reach,
          min: 40,
          max: 260,
          onChanged: (value) => setState(() => _reach = value),
        ),
        SliderControl(
          title: 'Blur',
          value: _sigma,
          min: 0,
          max: 40,
          onChanged: (value) => setState(() => _sigma = value),
        ),
        SliderControl(
          title: 'Color',
          value: _strength,
          min: 0,
          max: 1,
          scale: 100,
          unit: '%',
          onChanged: (value) => setState(() => _strength = value),
        ),
      ],
      backdropBuilder: (context) {
        return ColoredBox(
          color: _ground,
          child: Padding(
            padding: EdgeInsets.only(bottom: _covered(context)),
            child: ProgressiveBlur(
              top: _top ? MediaQuery.paddingOf(context).top + _reach : 0,
              bottom: _bottom ? _reach : 0,
              sigma: _sigma,
              color: _ground,
              colorAlpha: _strength,
              child: PhotoGrid(shift: _tab * 4),
            ),
          ),
        );
      },
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).role(ColorRole.primary);
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(20, 20, 20, 32 + _covered(context)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: const IgnorePointer(
                  child: Text(
                    'Gallery',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: Color(0xFFFFFFFF),
                      // For a white sky behind it.
                      shadows: [
                        Shadow(color: Color(0x59000000), blurRadius: 12),
                      ],
                    ),
                  ),
                ),
              ),
              GlassNavigationBar(
                items: [
                  for (final (glyph, label) in _tabs)
                    GlassNavigationItem(
                      icon: GlyphIcon(glyph),
                      selectedIcon: GlyphIcon(glyph, filled: true),
                      label: label,
                    ),
                ],
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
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

class ClearGlassPage extends StatefulWidget {
  const ClearGlassPage({super.key});

  @override
  State<ClearGlassPage> createState() => _ClearGlassPageState();
}

class _ClearGlassPageState extends State<ClearGlassPage> {
  int _plan = 1;
  int _tab = 0;
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'Clear glass',
      hint: 'Text and icons turn light or dark with what passes behind them.',
      bestIn: GlassMaterial.clear,
      defaultAppearance: const GlassAppearance(),
      shapeSliders: false,
      fullBleed: true,
      backdropBuilder: (context) =>
          SandboxBackdrop.bands.build(SandboxTheme.of(context)),
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).primary;
        return SafeArea(
          minimum: EdgeInsets.fromLTRB(
            16,
            24,
            16,
            SiteScope.maybeOf(context) == null ? 130 : 32,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 12,
                children: [
                  GlassSegmentedButton<int>(
                    segments: const [
                      GlassSegment(value: 0, child: Text('Basic')),
                      GlassSegment(value: 1, child: Text('Premium')),
                    ],
                    selected: _plan,
                    onSelected: (value) => setState(() => _plan = value),
                    tintAlpha: tweaks.tintAlpha,
                    colors: GlassSegmentedButtonColors(
                      container: colors.container,
                      content: colors.onContainer,
                      selectedContainer: colors.accent,
                      selectedContent: colors.onAccent,
                    ),
                  ),
                  GlassIconButton(
                    onPressed: () => setState(() => _saved = !_saved),
                    icon: GlyphIcon(_saved ? Glyph.save : Glyph.heart),
                    label: 'Save',
                    tintAlpha: tweaks.tintAlpha,
                    containerColor: colors.container,
                    contentColor: colors.onContainer,
                  ),
                ],
              ),
              GlassButton(
                onPressed: () {},
                icon: const GlyphIcon(Glyph.play),
                size: GlassButtonSize.large,
                tintAlpha: tweaks.tintAlpha,
                containerColor: colors.container,
                contentColor: colors.onContainer,
                child: const Text('Start'),
              ),
              GlassNavigationBar(
                items: const [
                  GlassNavigationItem(
                    icon: GlyphIcon(Glyph.home),
                    label: 'Home',
                  ),
                  GlassNavigationItem(
                    icon: GlyphIcon(Glyph.music),
                    label: 'Listen',
                  ),
                  GlassNavigationItem(
                    icon: GlyphIcon(Glyph.person),
                    label: 'You',
                  ),
                ],
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
                tintAlpha: tweaks.tintAlpha,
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

/// Most of the components on one screen, moving together from one switch.
class LineupPage extends StatefulWidget {
  const LineupPage({super.key});

  @override
  State<LineupPage> createState() => _LineupPageState();
}

class _LineupPageState extends State<LineupPage> {
  bool _out = false;
  int _period = 0;
  int _tab = 0;

  void _toggle(bool value) => setState(() => _out = value);

  @override
  Widget build(BuildContext context) {
    return SandboxStage(
      title: 'All together',
      hint: 'Play, Home, the FAB and the arrow move them all.',
      defaultAppearance: const GlassAppearance(),
      // Each component keeps the shape that suits its height.
      shapeSliders: false,
      fullBleed: true,
      stage: (context, tweaks) {
        final colors = SandboxTheme.of(context).primary;
        return SafeArea(
          // Above the settings, which the website has somewhere else.
          minimum: EdgeInsets.only(
            bottom: SiteScope.maybeOf(context) == null ? 130 : 24,
          ),
          child: Stack(
            children: [
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                child: Column(
                  spacing: 24,
                  children: [
                    GlassSplitButton(
                      onLeadingPressed: () {},
                      checked: _out,
                      onCheckedChanged: _toggle,
                      leading: const [GlyphIcon(Glyph.send), Text('Send')],
                      tintAlpha: tweaks.tintAlpha,
                      colors: _SplitStyle.primary.colors(
                        SandboxTheme.of(context),
                      ),
                    ),
                    GlassButtonGroup(
                      checked: [for (var i = 0; i < 3; i++) i == _period],
                      onCheckedChanged: (index, _) =>
                          setState(() => _period = index),
                      singleChoice: true,
                      itemBuilder: (context, index) =>
                          Text(const ['Day', 'Week', 'Month'][index]),
                      tintAlpha: tweaks.tintAlpha,
                      colors: GlassButtonGroupColors(
                        container: colors.container,
                        content: colors.onContainer,
                        checkedContainer: colors.accent,
                        checkedContent: colors.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    // Centers the FAB. The items hang off its right edge.
                    LayoutBuilder(
                      builder: (context, constraints) => Padding(
                        padding: EdgeInsets.only(
                          right: (constraints.maxWidth - 56) / 2,
                        ),
                        child: Align(
                          alignment: Alignment.centerRight,
                          heightFactor: 1,
                          child: OverflowBox(
                            alignment: Alignment.centerRight,
                            fit: OverflowBoxFit.deferToChild,
                            maxWidth: double.infinity,
                            child: GlassFabMenu(
                              expanded: _out,
                              onExpandedChanged: _toggle,
                              fabSize: GlassFabSize.baseline,
                              items: [
                                for (final (glyph, label) in _menuEntries.take(
                                  3,
                                ))
                                  GlassFabMenuItem(
                                    icon: GlyphIcon(glyph),
                                    label: label,
                                    onPressed: () =>
                                        SandboxSettings.instance.seed++,
                                  ),
                              ],
                              tintAlpha: tweaks.tintAlpha,
                              colors: _menuColors(colors),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _mediaControls(
                      playing: _out,
                      onPlayingChanged: _toggle,
                      colors: colors,
                      tintAlpha: tweaks.tintAlpha,
                    ),
                    GlassFloatingToolbar(
                      items: _toolbarItems,
                      selectedIndex: _tab,
                      onSelected: (index) => setState(() {
                        _tab = index;
                        if (index == 0) _out = !_out;
                      }),
                      showFab: _out,
                      onFabPressed: () {},
                      tintAlpha: tweaks.tintAlpha,
                      colors: _toolbarColors(colors),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

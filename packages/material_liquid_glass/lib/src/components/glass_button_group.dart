// Ported from GlassButtonGroup.kt.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';
import 'shared/text_growth.dart';

/// Container colors tint the glass, content colors go on top.
@immutable
class GlassButtonGroupColors {
  /// Creates a set of button group colors.
  const GlassButtonGroupColors({
    required this.container,
    required this.content,
    required this.checkedContainer,
    required this.checkedContent,
  });

  /// Tints a button that isn't checked.
  final Color container;

  /// The label and icon of a button that isn't checked.
  final Color content;

  /// Tints a checked button.
  final Color checkedContainer;

  /// The label and icon of a checked button.
  final Color checkedContent;
}

/// Toggle buttons in a row, all one glass surface.
///
/// A checked button rounds off into a pill. A pressed one grows and takes the
/// room from its neighbors, so the group keeps its width.
///
/// The buttons don't shrink or wrap. With too little width the rest is cut off,
/// and debug builds show Flutter's overflow stripes and an error.
///
/// The caller decides what a tap does. For a single choice, check exactly one
/// and set [singleChoice], which only changes what a screen reader says.
class GlassButtonGroup extends StatefulWidget {
  /// Creates a group. The caller keeps [checked] and changes it in
  /// [onCheckedChanged].
  const GlassButtonGroup({
    super.key,
    required this.checked,
    required this.onCheckedChanged,
    required this.itemBuilder,
    required this.colors,
    this.size = GlassButtonSize.medium,
    this.singleChoice = false,
    this.gap = 4,
    this.tintAlpha = 0.75,
    this.checkedStiffness = 400,
    this.appearance,
  });

  /// One entry for each button.
  final List<bool> checked;

  /// Called for a tap, with the button's index and the state it asks for.
  ///
  /// Null turns it off.
  final void Function(int index, bool checked)? onCheckedChanged;

  /// The content of the button at an index, usually a [Text].
  final IndexedWidgetBuilder itemBuilder;

  /// The colors of the buttons.
  final GlassButtonGroupColors colors;

  /// The height, padding and label size.
  final GlassButtonSize size;

  /// Whether a screen reader presents the buttons as one choice.
  ///
  /// It doesn't uncheck the others. The caller does that.
  final bool singleChoice;

  /// The space between buttons.
  final double gap;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How stiff the spring into and out of checked is.
  final double checkedStiffness;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassButtonGroup> createState() => _GlassButtonGroupState();
}

class _GlassButtonGroupState extends State<GlassButtonGroup>
    with TickerProviderStateMixin {
  final List<GlassPress> _presses = [];
  final List<SpringValue> _checks = [];
  late Listenable _motion;

  @override
  void initState() {
    super.initState();
    _matchCount();
  }

  /// One press and one checked spring for each button.
  void _matchCount() {
    final count = widget.checked.length;
    while (_presses.length < count) {
      _checks.add(SpringValue(this, widget.checked[_presses.length] ? 1 : 0));
      _presses.add(GlassPress(this));
    }
    while (_presses.length > count) {
      _presses.removeLast().dispose();
      _checks.removeLast().dispose();
    }
    _motion = Listenable.merge([
      for (final press in _presses) press.listenable,
      ..._checks,
    ]);
  }

  @override
  void didUpdateWidget(GlassButtonGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.checked.length != _presses.length) _matchCount();
    final spring = GlassSpring(
      damping: 0.9,
      stiffness: widget.checkedStiffness,
    );
    for (var i = 0; i < _checks.length; i++) {
      final target = widget.checked[i] ? 1.0 : 0.0;
      if (_checks[i].target != target) {
        glideTo(context, _checks[i], target, spring);
      }
    }
  }

  @override
  void dispose() {
    for (final press in _presses) {
      press.dispose();
    }
    for (final check in _checks) {
      check.dispose();
    }
    super.dispose();
  }

  // The height of the glass, from the last build.
  late double _height;

  GlassShapeSpec _spec(int index) {
    final colors = widget.colors;
    final full = _height / 2;
    final checked = _checks[index].value;
    // Not clamped: the bounce carries it a little past round and back.
    final inner = mix(widget.size.innerCorner, full, checked);
    final start = index == 0 ? full : inner;
    final end = index == _presses.length - 1 ? full : inner;
    return GlassShapeSpec(
      corners: lerpCorners(
        GlassCorners(
          topStart: start,
          topEnd: end,
          bottomEnd: end,
          bottomStart: start,
        ),
        GlassCorners.all(PressShape.corner(_height)),
        _presses[index].morph.value,
      ),
      tint: glassTint(
        Color.lerp(colors.container, colors.checkedContainer, unit(checked))!,
        widget.tintAlpha,
      ),
      emphasis: unit(checked),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    _height = size.heightFor(MediaQuery.textScalerOf(context));
    return GlassUsable(
      when: widget.onCheckedChanged != null,
      child: GlassGroup(
        appearance:
            widget.appearance ?? kGlassButtonAppearance.sizedFor(_height),
        child: SpringLayout(
          motion: _motion,
          needs: (arranged, _) => Size(arranged.needed.width, 0),
          overflowHint:
              'This GlassButtonGroup has ${_presses.length} buttons, which need '
              'more width than it was given. Use fewer buttons, shorter labels '
              'or a smaller size.',
          arrange: (constraints, naturalWidth) => ComponentGeometry.buttonGroup(
            natural: [
              for (var i = 0; i < _presses.length; i++) naturalWidth(i),
            ],
            press: [for (final press in _presses) press.press.value],
            height: grownHeight(size.height, _height, constraints),
            gap: widget.gap,
            minWidth: constraints.minWidth,
          ),
          children: [
            for (var i = 0; i < _presses.length; i++) _button(context, i),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context, int index) {
    final size = widget.size;
    final colors = widget.colors;
    final checked = widget.checked[index];
    final check = _checks[index];
    return GlassPressable(
      press: _presses[index],
      onTap: () => widget.onCheckedChanged?.call(index, !checked),
      semantics: SemanticsProperties(
        checked: checked,
        inMutuallyExclusiveGroup: widget.singleChoice,
      ),
      child: GlassShape(
        spec: () => _spec(index),
        listenable: _motion,
        child: GlassSpill(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size.leadingStartPadding),
            child: GlassContentColor(
              listenable: check,
              color: () => Color.lerp(
                colors.content,
                colors.checkedContent,
                unit(check.value),
              )!,
              textStyle: size.labelStyle,
              iconSize: size.leadingIconSize,
              child: widget.itemBuilder(context, index),
            ),
          ),
        ),
      ),
    );
  }
}

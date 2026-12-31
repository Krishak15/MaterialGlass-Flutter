import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import '../widgets/glass_ink.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';

/// One of the buttons a [GlassMorph] splits into.
@immutable
class GlassMorphItem {
  /// Creates a button.
  const GlassMorphItem({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon. It takes its color and size from the button.
  final Widget icon;

  /// What a screen reader says for the button.
  final String label;

  /// Called when the button is tapped.
  ///
  /// Null turns this button off.
  final VoidCallback? onPressed;
}

/// Where the closed [GlassMorph] sits in the room its buttons take.
enum GlassMorphAnchor {
  /// Where a line of text starts, or at the top.
  start,

  /// In the middle. It splits both ways.
  center,

  /// Where a line of text ends, or at the bottom.
  end,
}

/// The colors of a [GlassMorph].
@immutable
class GlassMorphColors {
  /// Creates a set of colors.
  const GlassMorphColors({
    required this.container,
    required this.content,
    required this.openContainer,
    required this.openContent,
  });

  /// Tints the buttons, and the first one while it is closed.
  final Color container;

  /// The icons on them.
  final Color content;

  /// Tints the first button while it is open.
  final Color openContainer;

  /// The icon on it.
  final Color openContent;
}

/// The sizes and timing a [GlassMorph] is built from.
abstract final class GlassMorphDefaults {
  /// How far the buttons reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 56;

  /// The space between two buttons.
  static const double gap = 12;

  /// The most buttons it splits into, with the first one. One surface can't melt
  /// more shapes together.
  static const int maxButtons = kMaxGlassShapes;

  /// Splits the first button up.
  static const GlassSpring openSpring = GlassSpring(
    damping: 0.72,
    stiffness: 210,
  );

  /// Gathers them again.
  static const GlassSpring closeSpring = GlassSpring(
    damping: 0.92,
    stiffness: 260,
  );

  /// How much softer the spring of each next button is. It makes them trail one
  /// another, like beads of water.
  static const double trail = 0.88;
}

/// One glass button that splits into a row of them, and gathers them again.
///
/// The buttons pull out of the first one, stay joined by a neck of glass for a
/// while, and pinch off one after the other. Tap the first button to open and
/// close it. It can turn around halfway and keeps its speed.
///
/// It takes up the room of the open row at all times, so nothing around it
/// moves.
class GlassMorph extends StatefulWidget {
  /// Creates a morph. The caller keeps [expanded] and changes it in
  /// [onExpandedChanged].
  const GlassMorph({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.items,
    required this.label,
    required this.colors,
    this.icon,
    this.iconBuilder,
    this.size = GlassButtonSize.medium,
    this.direction = Axis.horizontal,
    this.anchor = GlassMorphAnchor.center,
    this.gap = GlassMorphDefaults.gap,
    this.closesOnPressed = false,
    this.tintAlpha = 0.75,
    this.travelMergeRadius = GlassMorphDefaults.travelMergeRadius,
    this.openSpring = GlassMorphDefaults.openSpring,
    this.closeSpring = GlassMorphDefaults.closeSpring,
    this.appearance,
  });

  /// Whether the buttons are out.
  final bool expanded;

  /// Called with what the user asks for by tapping the first button.
  ///
  /// Null turns the whole component off.
  final ValueChanged<bool>? onExpandedChanged;

  /// The buttons that come out of the first one, in order.
  final List<GlassMorphItem> items;

  /// What a screen reader says for the first button.
  final String label;

  /// The colors of the glass and the icons.
  final GlassMorphColors colors;

  /// The icon on the first button. A plus that turns into a cross if neither
  /// this nor [iconBuilder] is given.
  final Widget? icon;

  /// Builds an icon that follows the move, from 0 (closed) to 1 (open). A bounce
  /// takes it a little past 1. Used instead of [icon].
  final Widget Function(BuildContext context, double progress)? iconBuilder;

  /// The size of the buttons.
  final GlassButtonSize size;

  /// Whether they come out in a row or in a column.
  final Axis direction;

  /// Where the closed button sits in the room of the open ones.
  final GlassMorphAnchor anchor;

  /// The space between two buttons.
  final double gap;

  /// Whether tapping one of [items] also asks to close it.
  final bool closesOnPressed;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How far the buttons reach to melt into each other halfway through a move.
  final double travelMergeRadius;

  /// Splits the first button up.
  final GlassSpring openSpring;

  /// Gathers them again.
  final GlassSpring closeSpring;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassMorph> createState() => _GlassMorphState();
}

class _GlassMorphState extends State<GlassMorph> with TickerProviderStateMixin {
  /// How far out each button is. The first one moves too, unless it is at an end.
  final List<SpringValue> _out = [];
  final List<GlassPress> _presses = [];
  late Listenable _motion;

  int get _count =>
      math.min(widget.items.length + 1, GlassMorphDefaults.maxButtons);

  @override
  void initState() {
    super.initState();
    _addButtons();
  }

  @override
  void didUpdateWidget(GlassMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _addButtons();
    if (widget.expanded == oldWidget.expanded) return;
    final spring = widget.expanded ? widget.openSpring : widget.closeSpring;
    var stiffness = spring.stiffness;
    for (final out in _out) {
      glideTo(
        context,
        out,
        widget.expanded ? 1 : 0,
        GlassSpring(damping: spring.damping, stiffness: stiffness),
      );
      stiffness *= GlassMorphDefaults.trail;
    }
  }

  /// A button that is gone keeps its springs, for when it comes back.
  void _addButtons() {
    if (_out.length >= _count) return;
    while (_out.length < _count) {
      _out.add(SpringValue.flowing(this, widget.expanded ? 1 : 0));
      _presses.add(GlassPress(this));
    }
    _motion = Listenable.merge([
      ..._out,
      for (final press in _presses) press.listenable,
    ]);
  }

  @override
  void dispose() {
    for (final out in _out) {
      out.dispose();
    }
    for (final press in _presses) {
      press.dispose();
    }
    super.dispose();
  }

  double get _side => widget.size.height;

  PieceArrangement _arrange(BoxConstraints constraints, _) =>
      _arrangeAt([for (final out in _out) out.value]);

  /// Every button in its slot, and the first one where it is going to be.
  PieceArrangement _arrangeSettled(BoxConstraints constraints, _) =>
      _arrangeAt([_out.first.target, for (var i = 1; i < _count; i++) 1]);

  PieceArrangement _arrangeAt(List<double> out) {
    final step = _side + widget.gap;
    final last = step * (_count - 1);
    final home = switch (widget.anchor) {
      GlassMorphAnchor.start => 0.0,
      GlassMorphAnchor.center => last / 2,
      GlassMorphAnchor.end => last,
    };
    final across = widget.direction == Axis.horizontal;
    // The first button stays at its own end, so that a second tap finds it.
    Offset at(int i) {
      final place = widget.anchor == GlassMorphAnchor.end ? _count - 1 - i : i;
      final along = mix(home, step * place, out[i]);
      return across ? Offset(along, 0) : Offset(0, along);
    }

    return PieceArrangement(
      across ? Size(last + _side, _side) : Size(_side, last + _side),
      [for (var i = _count - 1; i >= 0; i--) at(i) & Size.square(_side)],
    );
  }

  /// Zero at both ends of the move, so the buttons are crisp at rest.
  double _merge(int index) {
    final t = unit(_out[index].value);
    return widget.travelMergeRadius * 4 * t * (1 - t) * _scale(index);
  }

  /// A button grows to its size early, while it is still in the first one.
  double _scale(int index) {
    if (index == 0) return 1;
    final left = 1 - unit(_out[index].value);
    return 1 - left * left;
  }

  GlassShapeSpec _spec(int index) {
    final press = _presses[index];
    final grown = PressShape.scale(press.press.value);
    final colors = widget.colors;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(_side / 2, PressShape.corner(_side), press.morph.value) / grown,
      ),
      tint: glassTint(
        index == 0
            ? Color.lerp(
                colors.container,
                colors.openContainer,
                unit(_out[0].value),
              )!
            : colors.container,
        widget.tintAlpha,
      ),
      emphasis: index == 0 ? unit(_out[0].value) : 0,
      scale: grown * _scale(index),
      mergeRadius: index == 0
          ? math.max(_merge(0), _count > 1 ? _merge(1) : 0)
          : _merge(index),
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      if (widget.items.length < GlassMorphDefaults.maxButtons) return true;
      throw FlutterError(
        'GlassMorph has ${widget.items.length} items, but can show no more '
        'than ${GlassMorphDefaults.maxButtons - 1}.\n'
        'Release builds leave out the rest.',
      );
    }());
    final across = widget.direction == Axis.horizontal;
    return GlassUsable(
      when: widget.onExpandedChanged != null,
      child: GlassGroup(
        evensMelt: true,
        appearance: widget.appearance ?? widget.size.appearance,
        child: SpringLayout(
          motion: _motion,
          mirror: across,
          needs: (arranged, _) => across
              ? Size(arranged.size.width, 0)
              : Size(0, arranged.size.height),
          overflowHint:
              'This GlassMorph has $_count buttons, which need more room than '
              'it was given. Use fewer items, a smaller size or a smaller gap.',
          arrange: _arrange,
          settled: _arrangeSettled,
          // The first button is on top, so it gets the touches while the others
          // are in it.
          children: [for (var i = _count - 1; i >= 0; i--) _button(i)],
        ),
      ),
    );
  }

  Widget _button(int index) {
    final first = index == 0;
    final item = first ? null : widget.items[index - 1];
    final press = _presses[index];
    final size = widget.size.iconButtonIconSize;
    final colors = widget.colors;
    return GlassShapeInk(
      key: ValueKey(index),
      builder: (context, ink) => GlassPressable(
        press: press,
        enabled: first || (widget.expanded && item!.onPressed != null),
        onTap: () {
          if (first) {
            widget.onExpandedChanged?.call(!widget.expanded);
            return;
          }
          item!.onPressed?.call();
          if (widget.closesOnPressed) widget.onExpandedChanged?.call(false);
        },
        semantics: SemanticsProperties(
          button: true,
          label: first ? widget.label : item!.label,
          expanded: first ? widget.expanded : null,
        ),
        child: GlassShape(
          spec: () => _spec(index),
          listenable: _motion,
          ink: ink,
          child: Center(
            child: GlassContentFade(
              listenable: Listenable.merge([_out[index], press.press]),
              // Once the glass has mostly come out.
              opacity: () => first
                  ? 1
                  : unit((_out[index].value - 0.3) / 0.45) *
                        (item!.onPressed == null ? 0.38 : 1),
              scale: () => PressShape.scale(press.press.value) * _scale(index),
              child: GlassContentColor(
                listenable: _out[0],
                color: () => first
                    ? Color.lerp(
                        colors.content,
                        colors.openContent,
                        unit(_out[0].value),
                      )!
                    : colors.content,
                iconSize: size,
                child: SizedBox.square(
                  dimension: size,
                  child: first ? _firstIcon() : item!.icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _firstIcon() {
    final icon = widget.icon;
    final build = widget.iconBuilder;
    if (build == null && icon != null) return icon;
    return ListenableBuilder(
      listenable: _out[0],
      builder: (context, _) => build == null
          ? GlassAddIcon(progress: _out[0].value)
          : build(context, _out[0].value),
    );
  }
}

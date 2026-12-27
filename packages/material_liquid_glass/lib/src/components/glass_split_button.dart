// Ported from GlassSplitButton.kt.
import 'package:flutter/foundation.dart';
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
import '../widgets/glass_ink.dart';

/// Container colors tint the glass, content colors go on top.
@immutable
class GlassSplitButtonColors {
  /// Creates a set of split button colors.
  const GlassSplitButtonColors({
    required this.leadingContainer,
    required this.leadingContent,
    required this.trailingContainer,
    required this.trailingContent,
    required this.checkedContainer,
    required this.checkedContent,
  });

  /// One color family for both sides. Unless [checkedContainer] is given, the
  /// checked side is its container with a little of the content color over it.
  /// A clear [container] leaves the glass clear.
  factory GlassSplitButtonColors.family({
    required Color container,
    required Color content,
    Color? checkedContainer,
    Color? checkedContent,
  }) {
    return GlassSplitButtonColors(
      leadingContainer: container,
      leadingContent: content,
      trailingContainer: container,
      trailingContent: content,
      checkedContainer:
          checkedContainer ??
          Color.alphaBlend(content.withValues(alpha: 0.12), container),
      checkedContent: checkedContent ?? content,
    );
  }

  /// Tints the leading side.
  final Color leadingContainer;

  /// The label and icon on the leading side.
  final Color leadingContent;

  /// Tints the trailing side while it isn't checked.
  final Color trailingContainer;

  /// The icon on the trailing side while it isn't checked.
  final Color trailingContent;

  /// Tints the trailing side while checked.
  final Color checkedContainer;

  /// The icon on the trailing side while checked.
  final Color checkedContent;
}

/// A leading action and a trailing toggle, two pieces of one glass surface.
///
/// A pressed side grows and squeezes the seam before the other side gives
/// way. Checked, the trailing side rounds off and changes color.
class GlassSplitButton extends StatefulWidget {
  /// Creates a split button. The caller keeps [checked] and changes it in
  /// [onCheckedChanged].
  const GlassSplitButton({
    super.key,
    required this.onLeadingPressed,
    required this.checked,
    required this.onCheckedChanged,
    required this.leading,
    required this.colors,
    this.leadingLabel,
    this.trailingLabel = 'More options',
    this.trailingBuilder,
    this.size = GlassButtonSize.medium,
    this.gap = 4,
    this.tintAlpha = 0.75,
    this.checkedStiffness = 400,
    this.outline,
    this.collapse,
    this.appearance,
  });

  /// Called when the leading side is tapped.
  ///
  /// Null turns it off.
  final VoidCallback? onLeadingPressed;

  /// Whether the trailing side is checked.
  final bool checked;

  /// Called with the state a tap on the trailing side asks for.
  ///
  /// Null turns it off.
  final ValueChanged<bool>? onCheckedChanged;

  /// What is on the leading side: an icon, a label, or both in this order.
  final List<Widget> leading;

  /// The colors of both sides.
  final GlassSplitButtonColors colors;

  /// What a screen reader says for the leading side, if [leading] is only an
  /// icon.
  final String? leadingLabel;

  /// What a screen reader says for the trailing side.
  final String trailingLabel;

  /// Builds the trailing content for how checked it is, from 0 to 1. A
  /// chevron that turns, if not given.
  final Widget Function(BuildContext context, double progress)? trailingBuilder;

  /// The height, padding and label size.
  final GlassButtonSize size;

  /// The space between the two sides.
  final double gap;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How stiff the spring into and out of checked is. Higher is faster.
  final double checkedStiffness;

  /// Draws an outline on the glass. For clear glass.
  final Color? outline;

  /// Folds the button into its trailing side, from 0 (split) to 1 (a wide
  /// icon button). The trailing edge stays put.
  final ValueListenable<double>? collapse;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassSplitButton> createState() => _GlassSplitButtonState();
}

class _GlassSplitButtonState extends State<GlassSplitButton>
    with TickerProviderStateMixin {
  /// How far the leading side reaches to melt into the other as it folds.
  static const double _collapseMergeRadius = 12;

  static final ValueNotifier<double> _never = ValueNotifier(0);

  GlassPress _newPress() => GlassPress(
    this,
    pressSpring: GlassStandardMotion.slowSpatial,
    shoveSpring: GlassStandardMotion.shove,
    morphSpring: GlassStandardMotion.fastSpatial,
  );

  late final GlassPress _leading = _newPress();
  late final GlassPress _trailing = _newPress();
  late final SpringValue _checked = SpringValue(this, widget.checked ? 1 : 0);
  late Listenable _motion = _mergeMotion();

  ValueListenable<double> get _collapse => widget.collapse ?? _never;
  double get _fold => unit(_collapse.value);

  Listenable _mergeMotion() => Listenable.merge([
    _leading.listenable,
    _trailing.listenable,
    _checked,
    _collapse,
  ]);

  @override
  void didUpdateWidget(GlassSplitButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.collapse != oldWidget.collapse) _motion = _mergeMotion();
    if (widget.checked != oldWidget.checked) {
      glideTo(
        context,
        _checked,
        widget.checked ? 1 : 0,
        GlassSpring(damping: 0.9, stiffness: widget.checkedStiffness),
      );
    }
  }

  @override
  void dispose() {
    _leading.dispose();
    _trailing.dispose();
    _checked.dispose();
    super.dispose();
  }

  // The height of the glass, from the last build.
  late double _height;

  GlassShapeSpec _leadingSpec() {
    final full = _height / 2;
    final inner = widget.size.innerCorner;
    return GlassShapeSpec(
      corners: lerpCorners(
        GlassCorners(
          topStart: full,
          topEnd: inner,
          bottomEnd: inner,
          bottomStart: full,
        ),
        GlassCorners.all(PressShape.corner(_height)),
        _leading.morph.value,
      ),
      tint: glassTint(widget.colors.leadingContainer, widget.tintAlpha),
      scale: 1 - _fold,
      mergeRadius: _collapseMergeRadius * _fold,
    );
  }

  GlassShapeSpec _trailingSpec() {
    final colors = widget.colors;
    final full = _height / 2;
    final checked = _checked.value;
    final inner = mix(mix(widget.size.innerCorner, full, checked), full, _fold);
    return GlassShapeSpec(
      corners: lerpCorners(
        GlassCorners(
          topStart: inner,
          topEnd: full,
          bottomEnd: full,
          bottomStart: inner,
        ),
        GlassCorners.all(PressShape.corner(_height)),
        _trailing.morph.value,
      ),
      tint: glassTint(
        Color.lerp(
          colors.trailingContainer,
          colors.checkedContainer,
          unit(checked),
        )!,
        _tintAlpha(off: _leadingOff),
      ),
      emphasis: unit(checked),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    _height = size.heightFor(MediaQuery.textScalerOf(context));
    return GlassUsable(
      when: widget.onLeadingPressed != null || widget.onCheckedChanged != null,
      child: GlassGroup(
        appearance:
            widget.appearance ?? kGlassButtonAppearance.sizedFor(_height),
        child: SpringLayout(
          motion: _motion,
          needs: (arranged, _) => Size(arranged.needed.width, 0),
          overflowHint:
              'This GlassSplitButton needs more width than it was given. Use a '
              'shorter label or a smaller size.',
          arrange: (constraints, naturalWidth) {
            final height = grownHeight(size.height, _height, constraints);
            return ComponentGeometry.splitButton(
              leadingNatural: naturalWidth(0),
              trailingNatural: naturalWidth(1),
              collapsedWidth:
                  size.iconButtonWidth(GlassIconButtonWidth.wide) +
                  (height - size.height),
              press: [_leading.press.value, _trailing.press.value],
              shove: [_leading.shove.value, _trailing.shove.value],
              height: height,
              gap: widget.gap,
              collapse: _fold,
            );
          },
          children: [_leadingSide(), _trailingSide()],
        ),
      ),
    );
  }

  /// Whether one side is off while the other one isn't. If all of it is off, the
  /// group dims it.
  bool _isOff(Object? callback, Object? other) =>
      callback == null && other != null && GlassEnabled.of(context);

  bool get _leadingOff =>
      _isOff(widget.onLeadingPressed, widget.onCheckedChanged);

  bool get _trailingOff =>
      _isOff(widget.onCheckedChanged, widget.onLeadingPressed);

  double _tintAlpha({required bool off}) =>
      widget.tintAlpha * (off ? GlassEnabled.tintOpacity : 1);

  /// Turns one side off by itself.
  Widget _side({required bool on, required Widget child}) =>
      GlassUsable(when: on, child: child);

  Widget _dim({required bool off, required Widget child}) =>
      Opacity(opacity: off ? GlassEnabled.contentOpacity : 1, child: child);

  Widget _leadingSide() {
    final size = widget.size;
    final color = widget.colors.leadingContent;
    return ListenableBuilder(
      listenable: _collapse,
      builder: (context, child) => _side(
        on: widget.onLeadingPressed != null,
        child: GlassPressable(
          press: _leading,
          enabled: _fold < 0.5,
          onTap: () => widget.onLeadingPressed?.call(),
          semantics: SemanticsProperties(
            button: true,
            label: widget.leadingLabel,
          ),
          child: child!,
        ),
      ),
      child: _glass(
        spec: _leadingSpec,
        child: _dim(
          off: _leadingOff,
          child: GlassContentFade(
            listenable: _collapse,
            opacity: () => 1 - _fold * 2,
            scale: () => 1 - _fold,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: size.leadingStartPadding,
                end: size.leadingEndPadding,
              ),
              child: GlassContentColor(
                listenable: _collapse,
                color: () => color,
                textStyle: size.labelStyle,
                iconSize: size.leadingIconSize,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: size.iconLabelSpacing,
                  children: widget.leading,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _trailingSide() {
    final size = widget.size;
    final colors = widget.colors;
    return _side(
      on: widget.onCheckedChanged != null,
      child: GlassPressable(
        press: _trailing,
        onTap: () => widget.onCheckedChanged?.call(!widget.checked),
        semantics: SemanticsProperties(
          button: true,
          label: widget.trailingLabel,
          value: widget.checked ? 'Expanded' : 'Collapsed',
        ),
        child: _glass(
          spec: _trailingSpec,
          child: _dim(
            off: _trailingOff,
            child: Padding(
              // As much wider as it is higher, so that it still turns round.
              padding: EdgeInsets.symmetric(
                horizontal: size.trailingPadding + (_height - size.height) / 2,
              ),
              child: GlassContentColor(
                listenable: _checked,
                color: () => Color.lerp(
                  colors.trailingContent,
                  colors.checkedContent,
                  unit(_checked.value),
                )!,
                textStyle: size.labelStyle,
                iconSize: size.trailingIconSize,
                child: ListenableBuilder(
                  listenable: _checked,
                  builder: (context, _) {
                    final build = widget.trailingBuilder;
                    if (build != null) return build(context, _checked.value);
                    return SizedBox.square(
                      dimension: size.trailingIconSize,
                      child: GlassChevronIcon(progress: _checked.value),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glass({
    required ValueGetter<GlassShapeSpec> spec,
    required Widget child,
  }) {
    final outline = widget.outline;
    return GlassShape(
      spec: spec,
      listenable: _motion,
      child: outline == null
          ? GlassSpill(child: child)
          : CustomPaint(
              foregroundPainter: _OutlinePainter(
                spec: spec,
                color: outline,
                direction: Directionality.of(context),
                repaint: _motion,
              ),
              child: GlassSpill(child: child),
            ),
    );
  }
}

/// A thin line along the edge of the glass.
class _OutlinePainter extends CustomPainter {
  _OutlinePainter({
    required this.spec,
    required this.color,
    required this.direction,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ValueGetter<GlassShapeSpec> spec;
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = GlassShapeData.place(Offset.zero & size, spec(), direction);
    if (shape.isEmpty) return;
    canvas.drawRRect(
      shape.rrect.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) => true;
}

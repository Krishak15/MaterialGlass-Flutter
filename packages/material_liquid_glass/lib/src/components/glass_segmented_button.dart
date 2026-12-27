import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'glass_floating_toolbar.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';

/// The colors of a [GlassSegmentedButton].
@immutable
class GlassSegmentedButtonColors {
  /// Creates a set of segmented button colors.
  const GlassSegmentedButtonColors({
    required this.container,
    required this.content,
    required this.selectedContainer,
    required this.selectedContent,
  });

  /// Tints the glass behind every segment.
  final Color container;

  /// The icons and labels that aren't selected.
  final Color content;

  /// The solid pill behind the selected segment. Not glass.
  final Color selectedContainer;

  /// The selected icon and label.
  final Color selectedContent;
}

/// One choice in a [GlassSegmentedButton].
@immutable
class GlassSegment<T> {
  /// Creates a choice that stands for [value].
  const GlassSegment({required this.value, required this.child, this.label});

  /// What the button reports when this is picked. Unique in its button.
  final T value;

  /// The content, usually a [Text] or an icon.
  final Widget child;

  /// What a screen reader says, if [child] is only an icon.
  final String? label;
}

/// A single choice from a few, in one glass pill.
///
/// The mark behind the choice slides to the next one. Its front edge moves
/// faster than its back edge, so it stretches on the way. Tap a segment, or
/// drag across them.
///
/// Every segment is as wide as the widest. With too little width, text is cut
/// short, and debug builds show Flutter's overflow stripes and an error. For more than one choice at a
/// time, use `GlassButtonGroup`.
class GlassSegmentedButton<T> extends StatefulWidget {
  /// Creates a segmented button. The caller keeps [selected] and changes it in
  /// [onSelected].
  const GlassSegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    required this.colors,
    this.size = GlassButtonSize.small,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// The space between the glass's edge and the mark.
  static const double inset = 4;

  /// The choices, from start to end.
  final List<GlassSegment<T>> segments;

  /// The [GlassSegment.value] of the current choice. It has to be one of
  /// [segments].
  final T selected;

  /// Called when another segment is tapped or dragged onto.
  ///
  /// Null turns it off.
  final ValueChanged<T>? onSelected;

  /// The colors of the glass, the mark and the content.
  final GlassSegmentedButtonColors colors;

  /// The height, padding and label size.
  final GlassButtonSize size;

  /// The strength of the glass's tint, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassSegmentedButton<T>> createState() =>
      _GlassSegmentedButtonState<T>();
}

class _GlassSegmentedButtonState<T> extends State<GlassSegmentedButton<T>>
    with TickerProviderStateMixin {
  // The mark's two edges, counted in segments.
  late final SpringValue _start = SpringValue(this, _index.toDouble());
  late final SpringValue _end = SpringValue(this, _index + 1);
  late final GlassPress _press = GlassPress(this);
  late final Listenable _edges = Listenable.merge([_start, _end]);

  int get _index {
    final index = widget.segments.indexWhere(
      (segment) => segment.value == widget.selected,
    );
    assert(
      index >= 0 || widget.segments.isEmpty,
      'selected has to be the value of one of the segments.',
    );
    return math.max(0, index);
  }

  @override
  void didUpdateWidget(GlassSegmentedButton<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = _index.toDouble();
    if (index == _start.target) return;
    final ahead = index > _start.target;
    const front = GlassFloatingToolbarDefaults.selectionLeading;
    const back = GlassFloatingToolbarDefaults.selectionTrailing;
    glideTo(context, _start, index, ahead ? back : front);
    glideTo(context, _end, index + 1, ahead ? front : back);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _press.dispose();
    super.dispose();
  }

  void _select(int index) {
    final value = widget.segments[index].value;
    if (value != widget.selected) widget.onSelected?.call(value);
  }

  // What the drag last asked for. Several touches can land in one frame,
  // before the caller's answer is built.
  late int _asked;

  void _drag(Offset finger) {
    final width = context.size!.width;
    final x = Directionality.of(context) == TextDirection.ltr
        ? finger.dx
        : width - finger.dx;
    final count = widget.segments.length;
    final index = (x / width * count).floor().clamp(0, count - 1);
    if (index == _asked) return;
    _asked = index;
    widget.onSelected?.call(widget.segments[index].value);
  }

  /// How much of a segment the mark covers, from 0 to 1.
  double _coverage(int index) => unit(
    math.min(index + 1.0, _end.value) -
        math.max(index.toDouble(), _start.value),
  );

  @override
  Widget build(BuildContext context) {
    assert(() {
      if (widget.segments.isNotEmpty) return true;
      throw FlutterError(
        'GlassSegmentedButton has no segments.\n'
        'Give it at least one, or leave the button out until there are any.',
      );
    }());
    if (widget.segments.isEmpty) return const SizedBox.shrink();
    final size = widget.size;
    final height = size.heightFor(MediaQuery.textScalerOf(context));
    final colors = widget.colors;
    return GlassUsable(
      when: widget.onSelected != null,
      child: GlassGroup(
        appearance:
            widget.appearance ?? kGlassButtonAppearance.sizedFor(height),
        child: GlassShape(
          spec: () => GlassShapeSpec(
            corners: GlassCorners.all(height / 2),
            tint: glassTint(colors.container, widget.tintAlpha),
          ),
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: (details) {
              _asked = _index;
              _drag(details.localPosition);
            },
            onHorizontalDragUpdate: (details) => _drag(details.localPosition),
            child: GlassInkBuilder(
              builder: (context, mark, _, _) => CustomPaint(
                painter: _MarkPainter(
                  start: _start,
                  end: _end,
                  press: _press.morph,
                  count: widget.segments.length,
                  color: mark(colors.selectedContainer),
                  flipped: Directionality.of(context) == TextDirection.rtl,
                ),
                child: SizedBox(
                  height: height,
                  child: WidthCheck(
                    hint:
                        'This GlassSegmentedButton has ${widget.segments.length} '
                        'segments, all as wide as the widest, which need more '
                        'width than it was given. Use fewer segments or shorter '
                        'labels.',
                    child: IntrinsicWidth(
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.segments.length; i++)
                            Expanded(child: _segment(i)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _segment(int index) {
    final segment = widget.segments[index];
    final size = widget.size;
    return GlassPressable(
      press: _press,
      onTap: () => _select(index),
      semantics: SemanticsProperties(
        button: true,
        selected: segment.value == widget.selected,
        inMutuallyExclusiveGroup: true,
        label: segment.label,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: size.leadingStartPadding),
        child: Center(
          child: GlassContentColor(
            listenable: _edges,
            color: () => Color.lerp(
              widget.colors.content,
              widget.colors.selectedContent,
              _coverage(index),
            )!,
            marked: () => _coverage(index),
            textStyle: size.labelStyle,
            iconSize: size.leadingIconSize,
            overflow: TextOverflow.ellipsis,
            child: segment.child,
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.start,
    required this.end,
    required this.press,
    required this.count,
    required this.color,
    required this.flipped,
  }) : super(repaint: Listenable.merge([start, end, press]));

  final SpringValue start;
  final SpringValue end;
  final SpringValue press;
  final int count;
  final Color color;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = GlassSegmentedButton.inset;
    final step = (size.width - 2 * inset) / count;
    // A spring may carry an edge past the glass. Stop at its inside.
    final left = math.max(0.0, start.value) * step + inset;
    final right = math.min(count.toDouble(), end.value) * step + inset;
    if (right <= left) return;
    if (flipped) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final height = size.height - 2 * inset;
    canvas.drawRRect(
      RRect.fromLTRBR(
        left,
        inset,
        right,
        size.height - inset,
        Radius.circular(
          mix(height / 2, PressShape.corner(height), unit(press.value)),
        ),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.color != color ||
      oldDelegate.flipped != flipped;
}

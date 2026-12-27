import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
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
import '../model/glass_style.dart';

/// The colors of a [GlassSearchBar].
@immutable
class GlassSearchBarColors {
  /// Creates a set of search bar colors.
  const GlassSearchBarColors({
    required this.button,
    required this.buttonContent,
    required this.field,
    required this.text,
    required this.hint,
  });

  /// Tints the round button.
  final Color button;

  /// The search and close icons.
  final Color buttonContent;

  /// Tints the field.
  final Color field;

  /// The typed text, the cursor and the clear icon.
  final Color text;

  /// The hint, shown while the field is empty.
  final Color hint;
}

/// The sizes and springs a [GlassSearchBar] is built from.
abstract final class GlassSearchBarDefaults {
  /// The height, and the width while closed.
  static const double height = 56;

  /// The space between the button and the open field.
  static const double gap = 8;

  /// The most room the open bar takes, button included.
  static const double maxWidth = 360;

  /// The least width an open bar needs, to show a few letters.
  static const double minWidth = 176;

  /// The height of the bar, for how large the user wants text. It grows as much
  /// as a line of text does.
  static double heightFor(TextScaler textScaler) =>
      height + textGrowth(kGlassItemLabelStyle, textScaler);

  /// The least width an open bar needs, for how large the user wants text.
  /// [minWidth] at the normal text size.
  static double minWidthFor(TextScaler textScaler) {
    final fontSize = kGlassItemLabelStyle.fontSize!;
    final letters = 44 * math.max(1, textScaler.scale(fontSize) / fontSize);
    return heightFor(textScaler) + gap + _textStart + _textEnd + letters;
  }

  // The space around the text. The clear button goes after it.
  static const double _textStart = 20;
  static const double _textEnd = 48;

  /// How far the field and the button melt together halfway.
  static const double travelMergeRadius = 60;

  /// How far open the bar is when its text starts to show, from 0 to 1.
  static const double contentFadeStart = 0.6;

  /// Pushes the field out, with a small bounce.
  static const GlassSpring openSpring = GlassSpring(
    damping: 0.75,
    stiffness: 180,
  );

  /// Pulls the field back in, without a bounce.
  static const GlassSpring closeSpring = GlassSpring(
    damping: 1,
    stiffness: 220,
  );

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    height,
  );

  /// Where the field and the button go in a bar that opens [openWidth] wide.
  static PieceArrangement arrange({
    required double openWidth,
    required double expansion,
    double height = GlassSearchBarDefaults.height,
  }) {
    final e = math.max(0.0, expansion);
    final start = e * (height + gap);
    final end = mix(height, math.max(height, openWidth), e);
    return PieceArrangement(Size(math.max(height, end), height), [
      Rect.fromLTWH(start, 0, math.max(0, end - start), height),
      Rect.fromLTWH(0, 0, height, height),
    ]);
  }
}

/// A round search button that a glass text field oozes out of.
///
/// Opening, the field leaves the button like a drop: it stretches, thins at
/// the neck and pinches off. The button turns into a close button. Closing
/// runs it backward and leaves the text as it was.
///
/// The open field takes the focus, which brings up the keyboard. The bar grows
/// toward the end of the line, so align it to the start of its space.
class GlassSearchBar extends StatefulWidget {
  /// Creates a search bar. The caller keeps [expanded] and changes it in
  /// [onExpandedChanged].
  const GlassSearchBar({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.colors,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.hintText = 'Search',
    this.searchLabel = 'Search',
    this.closeLabel = 'Close search',
    this.clearLabel = 'Clear',
    this.searchIcon = const GlassSearchIcon(),
    this.maxWidth = GlassSearchBarDefaults.maxWidth,
    this.contextMenuBuilder,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// Whether the field is out.
  final bool expanded;

  /// Called with what the user asks for by tapping the round button.
  final ValueChanged<bool> onExpandedChanged;

  /// The colors of the glass and what is on it.
  final GlassSearchBarColors colors;

  /// Holds the text. The bar makes its own if this isn't given.
  final TextEditingController? controller;

  /// The field's focus. The bar makes its own if this isn't given.
  final FocusNode? focusNode;

  /// Called for each change the user makes, clearing included.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard's search key is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Shown while the field is empty.
  final String hintText;

  /// What a screen reader says for the button while closed.
  final String searchLabel;

  /// What a screen reader says for the button while open.
  final String closeLabel;

  /// What a screen reader says for the button that empties the field.
  final String clearLabel;

  /// The button's icon while closed.
  final Widget searchIcon;

  /// The most room the open bar takes, button included. It never takes more
  /// than its parent allows.
  final double maxWidth;

  /// Builds the menu for cut, copy and paste. There is none if this isn't
  /// given, because the platform's own belong to the Material and Cupertino
  /// libraries.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. [GlassSearchBarDefaults.appearance] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassSearchBar> createState() => _GlassSearchBarState();
}

class _GlassSearchBarState extends State<GlassSearchBar>
    with TickerProviderStateMixin
    implements TextSelectionGestureDetectorBuilderDelegate {
  late final SpringValue _expansion = SpringValue(
    this,
    widget.expanded ? 1 : 0,
  );
  late final GlassPress _press = GlassPress(this);
  late final Listenable _motion = Listenable.merge([
    _expansion,
    _press.listenable,
  ]);
  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);

  TextEditingController? _ownText;
  FocusNode? _ownFocus;

  TextEditingController get _text =>
      widget.controller ?? (_ownText ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  final GlobalKey<EditableTextState> editableTextKey = GlobalKey();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  @override
  void didUpdateWidget(GlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded == widget.expanded) return;
    if (widget.expanded) {
      glideTo(context, _expansion, 1, GlassSearchBarDefaults.openSpring);
      // The field can only take the focus once it is built as open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.expanded) _focus.requestFocus();
      });
    } else {
      glideTo(context, _expansion, 0, GlassSearchBarDefaults.closeSpring);
      _focus.unfocus();
    }
  }

  @override
  void dispose() {
    _expansion.dispose();
    _press.dispose();
    _ownText?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.onChanged?.call('');
    _focus.requestFocus();
  }

  /// Melting only while it travels: zero at both ends.
  double get _merge {
    final e = _expansion.value;
    return GlassSearchBarDefaults.travelMergeRadius * unit(4 * e * (1 - e));
  }

  // The height of the glass, from the last build.
  late double _height;

  GlassShapeSpec _fieldSpec() => GlassShapeSpec(
    corners: GlassCorners.all(_height / 2),
    tint: glassTint(
      Color.lerp(
        widget.colors.button,
        widget.colors.field,
        unit(_expansion.value),
      )!,
      widget.tintAlpha,
    ),
    mergeRadius: _merge,
  );

  GlassShapeSpec _buttonSpec() {
    final height = _height;
    final scale = PressShape.scale(_press.press.value);
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(height / 2, PressShape.corner(height), _press.morph.value) / scale,
      ),
      tint: glassTint(widget.colors.button, widget.tintAlpha),
      scale: scale,
      mergeRadius: _merge,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final minWidth = GlassSearchBarDefaults.minWidthFor(textScaler);
    _height = GlassSearchBarDefaults.heightFor(textScaler);
    return GlassUsable(
      when: true,
      child: GlassGroup(
        appearance:
            widget.appearance ??
            GlassSearchBarDefaults.appearance.sizedFor(_height),
        child: SpringLayout(
          motion: _motion,
          needs: (_, _) => widget.expanded && arrived(_expansion)
              ? Size(minWidth, 0)
              : Size.zero,
          overflowHint:
              'This GlassSearchBar is open and has no room for text. Give it at '
              'least ${minWidth.ceil()} of width.',
          arrange: (constraints, _) => GlassSearchBarDefaults.arrange(
            openWidth: math.min(
              constraints.maxWidth,
              // Large text may need more than the caller had in mind.
              _height > GlassSearchBarDefaults.height
                  ? math.max(widget.maxWidth, minWidth)
                  : widget.maxWidth,
            ),
            expansion: _expansion.value,
            height: grownHeight(
              GlassSearchBarDefaults.height,
              _height,
              constraints,
            ),
          ),
          // The button is on top, so it gets the touches while the field is
          // tucked behind it.
          children: [
            GlassShape(spec: _fieldSpec, listenable: _motion, child: _field()),
            _button(),
          ],
        ),
      ),
    );
  }

  Widget _button() {
    final expanded = widget.expanded;
    return GlassPressable(
      press: _press,
      onTap: () => widget.onExpandedChanged(!expanded),
      semantics: SemanticsProperties(
        button: true,
        expanded: expanded,
        label: expanded ? widget.closeLabel : widget.searchLabel,
      ),
      child: GlassShape(
        spec: _buttonSpec,
        listenable: _motion,
        child: GlassContentColor(
          color: () => widget.colors.buttonContent,
          iconSize: 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              GlassContentFade(
                listenable: _expansion,
                opacity: () => 1 - 2 * _expansion.value,
                child: widget.searchIcon,
              ),
              GlassContentFade(
                listenable: _expansion,
                opacity: () => 2 * _expansion.value - 1,
                child: const GlassAddIcon(progress: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field() {
    final colors = widget.colors;
    final style = kGlassItemLabelStyle.copyWith(fontWeight: FontWeight.w400);
    return IgnorePointer(
      ignoring: !widget.expanded,
      child: ExcludeFocus(
        excluding: !widget.expanded,
        child: ExcludeSemantics(
          excluding: !widget.expanded,
          child: GlassContentFade(
            listenable: _expansion,
            opacity: () =>
                (_expansion.value - GlassSearchBarDefaults.contentFadeStart) /
                (1 - GlassSearchBarDefaults.contentFadeStart),
            child: GlassInkBuilder(
              builder: (context, _, content, _) {
                final text = content(colors.text);
                // Where the glass picks the color, text and hint get the same.
                final look = GlassInkScope.of(context)?.style;
                final themed =
                    look == null || look.content == GlassContentMode.themed;
                final hint = themed
                    ? content(colors.hint)
                    : text.withValues(alpha: text.a * 0.7);
                return ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _text,
                  // A stack, because the field starts out narrower than its
                  // content and a row would overflow.
                  builder: (context, value, editable) => Stack(
                    children: [
                      // Always first. If it moved when the hint goes, a browser would
                      // lose the text while a screen reader is on.
                      PositionedDirectional(
                        start: GlassSearchBarDefaults._textStart,
                        end: GlassSearchBarDefaults._textEnd,
                        top: 0,
                        bottom: 0,
                        child: editable!,
                      ),
                      if (value.text.isEmpty)
                        PositionedDirectional(
                          start: GlassSearchBarDefaults._textStart,
                          end: GlassSearchBarDefaults._textStart,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                widget.hintText,
                                style: style.copyWith(color: hint),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      if (value.text.isNotEmpty)
                        PositionedDirectional(
                          end: 0,
                          top: 0,
                          bottom: 0,
                          width: GlassSearchBarDefaults._textEnd,
                          child: Semantics(
                            button: true,
                            enabled: GlassEnabled.of(context) ? null : false,
                            label: widget.clearLabel,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _clear,
                              child: Center(
                                child: IconTheme.merge(
                                  data: IconThemeData(color: text, size: 20),
                                  child: const GlassAddIcon(progress: 1),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  child: _gestures.buildGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      // Without this, browsers switch the field off while a screen
                      // reader is on.
                      child: Semantics(
                        enabled: GlassEnabled.of(context),
                        child: EditableText(
                          key: editableTextKey,
                          controller: _text,
                          focusNode: _focus,
                          readOnly: !GlassEnabled.of(context),
                          style: style.copyWith(color: text),
                          cursorColor: text,
                          backgroundCursorColor: hint,
                          selectionColor: text.withValues(alpha: 0.25),
                          rendererIgnoresPointer: true,
                          textInputAction: TextInputAction.search,
                          contextMenuBuilder: widget.contextMenuBuilder,
                          onChanged: widget.onChanged,
                          onSubmitted: widget.onSubmitted,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A magnifying glass, drawn in code so no icon font is needed.
class GlassSearchIcon extends StatelessWidget {
  /// Creates an icon with the color and size of its [IconTheme].
  const GlassSearchIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _SearchPainter(theme.color ?? const Color(0xFF000000)),
    );
  }
}

class _SearchPainter extends CustomPainter {
  const _SearchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..scale(size.shortestSide / 24)
      ..drawCircle(const Offset(10.5, 10.5), 6, line)
      ..drawLine(const Offset(15, 15), const Offset(20, 20), line);
  }

  @override
  bool shouldRepaint(_SearchPainter oldDelegate) => oldDelegate.color != color;
}

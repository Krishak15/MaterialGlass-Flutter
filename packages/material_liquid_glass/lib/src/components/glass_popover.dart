import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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
import '../widgets/glass_ink.dart';

/// The side of its button a [GlassPopover] opens on.
enum GlassPopoverSide {
  /// Over the button.
  above,

  /// Under the button.
  below,
}

/// Which edges of a [GlassPopover] and its button line up.
enum GlassPopoverAlign {
  /// The edges where a line of text starts.
  start,

  /// The middles.
  center,

  /// The edges where a line of text ends.
  end,
}

/// The colors of a [GlassPopover].
///
/// Container colors tint the glass, content colors go on top.
@immutable
class GlassPopoverColors {
  /// Creates a set of popover colors.
  const GlassPopoverColors({
    required this.button,
    required this.buttonContent,
    required this.panel,
    required this.panelContent,
  });

  /// Tints the button.
  final Color button;

  /// The icon and the label of the button.
  final Color buttonContent;

  /// Tints the panel.
  final Color panel;

  /// The text and icons in the panel, unless they set their own.
  final Color panelContent;
}

/// The sizes and timing a [GlassPopover] is built from.
abstract final class GlassPopoverDefaults {
  /// How far the pieces reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 60;

  /// The space between the button and the panel.
  static const double gap = 8;

  /// The least space between the panel and the edges of the screen.
  static const double screenMargin = 8;

  /// The corner radius of the panel.
  static const double corner = 24;

  /// The space around what is in the panel.
  static const EdgeInsets padding = EdgeInsets.all(16);

  /// The most a panel is wide.
  static const double maxWidth = 320;

  /// How much the backdrop is blurred behind an open panel.
  static const double panelBlurRadius = 8;

  /// How stiff the spring that opens and closes it is. It is on its way within
  /// a frame and open in about a quarter of a second.
  static const double expansionStiffness = 320;

  /// The style of text in the panel, without a color.
  static const TextStyle textStyle = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    letterSpacing: 0.5,
    fontWeight: FontWeight.w400,
    decoration: TextDecoration.none,
  );
}

/// A glass button that grows a panel, with anything you like in it.
///
/// The panel comes out of the button, stretches, pinches off and settles beside
/// it. With [coversButton] the button itself turns into the panel. A tap
/// outside, the back button or Escape asks to close it.
///
/// It takes up the space of the button alone. The panel is drawn over the rest
/// of the screen, on the [Overlay] that every `WidgetsApp` and `MaterialApp`
/// has. It stays on the screen, and scrolls if it is too tall for it.
///
/// For a list of actions, use `GlassMenu`.
class GlassPopover extends StatefulWidget {
  /// Creates a button with a panel. The caller keeps [expanded] and changes it
  /// in [onExpandedChanged].
  const GlassPopover({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.label,
    this.icon,
    this.showLabel = false,
    required this.colors,
    required this.child,
    this.size = GlassButtonSize.medium,
    this.side = GlassPopoverSide.below,
    this.align = GlassPopoverAlign.center,
    this.coversButton = false,
    this.attached = false,
    this.gap = GlassPopoverDefaults.gap,
    this.maxWidth = GlassPopoverDefaults.maxWidth,
    this.corner = GlassPopoverDefaults.corner,
    this.padding = GlassPopoverDefaults.padding,
    this.closeLabel = 'Close',
    this.tintAlpha = 0.75,
    this.panelBlurRadius = GlassPopoverDefaults.panelBlurRadius,
    this.travelMergeRadius = GlassPopoverDefaults.travelMergeRadius,
    this.expansionStiffness = GlassPopoverDefaults.expansionStiffness,
    this.appearance,
  }) : assert(icon != null || showLabel, 'Give it an icon or show its label.');

  /// Whether the panel is open.
  final bool expanded;

  /// Called with what the user asks for by tapping the button, or outside the
  /// panel.
  final ValueChanged<bool> onExpandedChanged;

  /// What a screen reader says for the button and the panel. With [showLabel]
  /// it is also on the button.
  final String label;

  /// The icon on the button. It takes its color and size from the button.
  final Widget? icon;

  /// Whether [label] is on the button. If not, the button is round.
  final bool showLabel;

  /// The colors of the button and the panel.
  final GlassPopoverColors colors;

  /// What is in the panel.
  final Widget child;

  /// The size of the button.
  final GlassButtonSize size;

  /// The side the panel opens on. It takes the other one if it doesn't fit and
  /// there is more room there.
  final GlassPopoverSide side;

  /// How the panel lines up with the button. It moves over to stay on the
  /// screen.
  final GlassPopoverAlign align;

  /// Whether the button turns into the panel, which then lies where the button
  /// was.
  final bool coversButton;

  /// Whether a neck of glass keeps the open panel on its button. If not, the
  /// two pinch off. With [coversButton] it does nothing.
  final bool attached;

  /// The space between the button and the panel.
  final double gap;

  /// The most the panel is wide. It is as wide as [child], up to this.
  final double maxWidth;

  /// The corner radius of the panel.
  final double corner;

  /// The space around [child].
  final EdgeInsetsGeometry padding;

  /// What a screen reader calls the area outside the panel, which closes it.
  final String closeLabel;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How much the backdrop is blurred behind the open panel. More makes text on
  /// it easier to read.
  final double panelBlurRadius;

  /// How far the pieces reach to melt into each other halfway through a move.
  final double travelMergeRadius;

  /// How stiff the spring that opens and closes it is. Higher is faster.
  final double expansionStiffness;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassPopover> createState() => _GlassPopoverState();
}

class _GlassPopoverState extends State<GlassPopover>
    with TickerProviderStateMixin {
  /// 0 = behind the button, 1 = open.
  late final SpringValue _progress = SpringValue(this, widget.expanded ? 1 : 0);
  late final GlassPress _press = GlassPress(
    this,
    pressSpring: GlassStandardMotion.slowSpatial,
    shoveSpring: GlassStandardMotion.shove,
    morphSpring: GlassStandardMotion.fastSpatial,
  );
  late final Listenable _motion = Listenable.merge([
    _progress,
    _press.listenable,
  ]);

  final OverlayPortalController _overlay = OverlayPortalController();
  final FocusScopeNode _focus = FocusScopeNode(debugLabel: 'GlassPopover');
  final FocusNode _buttonFocus = FocusNode(debugLabel: 'GlassPopover button');
  FocusNode? _focusBefore;

  /// Whether it was opened with a keyboard.
  bool _byKey = false;

  /// Whether the overlay draws the button and the panel. If not, the button is
  /// drawn in its own place.
  late bool _shown = widget.expanded;

  // The height of the button, from the last build.
  late double _height;

  @override
  void initState() {
    super.initState();
    _progress.addListener(_sync);
    if (_shown) {
      _overlay.show();
      _takeFocus();
    }
  }

  bool _usable = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final usable = GlassEnabled.of(context);
    if (_usable && !usable && widget.expanded) {
      // Turned off while open: nothing in it can be used, so it closes.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.expanded && !_usable) {
          widget.onExpandedChanged(false);
        }
      });
    }
    _usable = usable;
  }

  @override
  void didUpdateWidget(GlassPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (widget.expanded) _byKey = _buttonFocus.hasFocus;
    glideTo(
      context,
      _progress,
      widget.expanded ? 1 : 0,
      GlassSpring(
        damping: widget.expanded ? 0.75 : 1,
        stiffness: widget.expansionStiffness,
      ),
    );
    if (!widget.expanded) _giveFocusBack();
    _sync();
  }

  /// Moves the glass to the overlay as it opens, and back once it has closed.
  void _sync() {
    final wanted = widget.expanded || _progress.value.abs() > 0.002;
    if (wanted == _shown) return;
    // The overlay can't change while widgets are built.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync();
      });
      return;
    }
    setState(() => _shown = wanted);
    if (wanted) {
      _overlay.show();
      _takeFocus();
    } else {
      _overlay.hide();
    }
  }

  // The panel has the focus while it is open, so that Escape reaches it.

  void _takeFocus() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.expanded) return;
      _focusBefore = FocusManager.instance.primaryFocus;
      _focus.requestFocus();
      if (_byKey) _focus.nextFocus();
    });
  }

  void _giveFocusBack() {
    final before = _focusBefore;
    _focusBefore = null;
    if (!_focus.hasFocus) return;
    if (_byKey) {
      // Once the button can take it again.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _buttonFocus.requestFocus();
      });
      return;
    }
    if (before != null && before.context != null) {
      before.requestFocus();
    } else {
      _focus.unfocus();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !widget.expanded) {
      return KeyEventResult.ignored;
    }
    widget.onExpandedChanged(false);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _focus.dispose();
    _buttonFocus.dispose();
    _progress.dispose();
    _press.dispose();
    super.dispose();
  }

  /// What is in the panel appears once the glass is under most of it.
  double get _contentOpacity => unit((_progress.value - 0.45) / 0.4);

  double get _buttonOpacity =>
      widget.coversButton ? unit(1 - _progress.value / 0.3) : 1;

  /// The button's corner now. The glass scales its corners with its size, which
  /// this undoes, to land on exactly the pressed corner.
  double get _buttonCorner =>
      mix(_height / 2, PressShape.corner(_height), _press.morph.value) /
      PressShape.scale(_press.press.value);

  double get _merge {
    if (widget.coversButton) return 0;
    final t = unit(_progress.value);
    final travel = widget.travelMergeRadius * 4 * t * (1 - t);
    if (!widget.attached) return travel;
    // Two pieces bridge a gap from twice its size. A little more is a neck.
    final hold = 3 * widget.gap * unit(2 * t - 1);
    return math.max(travel, hold);
  }

  GlassShapeSpec _buttonSpec() => GlassShapeSpec(
    corners: GlassCorners.all(_buttonCorner),
    tint: glassTint(widget.colors.button, widget.tintAlpha),
    scale: PressShape.scale(_press.press.value),
    mergeRadius: _merge,
  );

  /// Nothing, for the button while something else draws it.
  static GlassShapeSpec _noGlass() =>
      const GlassShapeSpec(corners: GlassCorners.all(0), scale: 0);

  GlassShapeSpec _panelSpec() {
    final progress = _progress.value;
    final t = unit(progress);
    final colors = widget.colors;
    return GlassShapeSpec(
      corners: GlassCorners.all(mix(_buttonCorner, widget.corner, t)),
      tint: glassTint(
        widget.coversButton
            ? Color.lerp(colors.button, colors.panel, t)!
            : colors.panel,
        widget.tintAlpha,
      ),
      scale: widget.coversButton
          // It is the button until it leaves.
          ? mix(PressShape.scale(_press.press.value), 1, t)
          // It goes away behind the button, over the last part of the way in.
          : unit(t / 0.4),
      mergeRadius: _merge,
    );
  }

  GlassAppearance get _appearance =>
      widget.appearance ?? kGlassButtonAppearance.sizedFor(_height);

  @override
  Widget build(BuildContext context) {
    _height = widget.showLabel
        ? widget.size.heightFor(MediaQuery.textScalerOf(context))
        : widget.size.height;
    return GlassUsable(
      when: true,
      child: PopScope<Object?>(
        canPop: !widget.expanded,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) widget.onExpandedChanged(false);
        },
        child: OverlayPortal.overlayChildLayoutBuilder(
          controller: _overlay,
          overlayChildBuilder: _buildOverlay,
          child: GlassGroup(
            appearance: _appearance,
            child: _button(
              glass: !_shown,
              content: !_shown,
              // While it closes, a tap on its way back opens it again.
              live: !_shown || !widget.expanded,
              focusNode: _buttonFocus,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context, OverlayChildLayoutInfo info) {
    // From the view: a SafeArea around the button hides the insets.
    final view = MediaQueryData.fromView(View.of(context));
    final insets = EdgeInsets.fromLTRB(
      view.viewPadding.left,
      view.viewPadding.top,
      view.viewPadding.right,
      math.max(
        view.viewPadding.bottom,
        MediaQuery.viewInsetsOf(context).bottom,
      ),
    );
    final room = insets.deflateRect(Offset.zero & info.overlaySize);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.expanded)
          // Not a ModalBarrier: from an OverlayPortal, that hides the panel
          // from screen readers along with the rest of the screen.
          Semantics(
            button: true,
            label: widget.closeLabel,
            onTap: () => widget.onExpandedChanged(false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => widget.onExpandedChanged(false),
              // Or a drag would scroll what is behind it.
              onPanStart: (_) => widget.onExpandedChanged(false),
            ),
          ),
        ListenableBuilder(
          listenable: _progress,
          builder: (context, child) {
            final look = _appearance;
            return GlassGroup(
              appearance: look.copyWith(
                blurRadius: mix(
                  look.blurRadius,
                  widget.panelBlurRadius,
                  unit(_progress.value),
                ),
              ),
              child: child!,
            );
          },
          child: _PopoverLayout(
            progress: _progress,
            button: MatrixUtils.transformRect(
              info.childPaintTransform,
              Offset.zero & info.childSize,
            ),
            room: room.deflate(
              math.min(
                GlassPopoverDefaults.screenMargin,
                math.max(0, room.shortestSide / 2),
              ),
            ),
            side: widget.side,
            align: widget.align,
            covers: widget.coversButton,
            gap: widget.gap,
            maxWidth: widget.maxWidth,
            textDirection: Directionality.of(context),
            children: [
              GlassShape(spec: _panelSpec, listenable: _motion),
              _panelContent(),
              // The overlay isn't inside the GlassUsable for touches.
              AbsorbPointer(
                absorbing: !_usable,
                child: _button(
                  glass: !widget.coversButton,
                  content: true,
                  live: widget.expanded && !widget.coversButton,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _panelContent() {
    return ListenableBuilder(
      listenable: _progress,
      builder: (context, child) {
        final enabled = widget.expanded && _contentOpacity > 0;
        return IgnorePointer(
          ignoring: !enabled,
          child: ExcludeSemantics(
            excluding: !enabled,
            child: Opacity(opacity: _contentOpacity, child: child),
          ),
        );
      },
      child: FocusScope(
        node: _focus,
        onKeyEvent: _onKey,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: widget.label,
          onDismiss: () => widget.onExpandedChanged(false),
          // Taps between the things in the panel don't close it.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () {},
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.corner),
              child: SingleChildScrollView(
                primary: false,
                padding: widget.padding,
                child: GlassContentColor(
                  color: () => widget.colors.panelContent,
                  textStyle: GlassPopoverDefaults.textStyle,
                  iconSize: 24,
                  wraps: true,
                  child: AbsorbPointer(
                    absorbing: !_usable,
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The button is in two places: its own, and the overlay. One of them at a
  /// time draws it, and one takes touches.
  Widget _button({
    required bool glass,
    required bool content,
    required bool live,
    FocusNode? focusNode,
  }) {
    final size = widget.size;
    final icon = widget.icon;
    final iconSize = widget.showLabel
        ? size.leadingIconSize
        : size.iconButtonIconSize;
    return SizedBox(
      height: _height,
      width: widget.showLabel ? null : _height,
      child: GlassPressable(
        press: _press,
        enabled: live,
        focusNode: focusNode,
        onTap: () => widget.onExpandedChanged(!widget.expanded),
        semantics: SemanticsProperties(
          button: true,
          label: widget.label,
          expanded: widget.expanded,
        ),
        child: GlassShape(
          spec: glass ? _buttonSpec : _noGlass,
          listenable: _motion,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: widget.showLabel ? size.leadingStartPadding : 0,
            ),
            child: Center(
              widthFactor: 1,
              child: ExcludeSemantics(
                child: GlassContentFade(
                  listenable: _motion,
                  opacity: () => content ? _buttonOpacity : 0,
                  scale: () => PressShape.scale(_press.press.value),
                  child: GlassContentColor(
                    listenable: _press.press,
                    color: () => widget.colors.buttonContent,
                    textStyle: size.labelStyle,
                    iconSize: iconSize,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: size.iconLabelSpacing,
                      children: [
                        if (icon != null)
                          SizedBox.square(dimension: iconSize, child: icon),
                        if (widget.showLabel)
                          Flexible(
                            child: Text(
                              widget.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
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
}

/// Places the panel's glass, what is in the panel, and the button, in that
/// order.
///
/// What is in the panel is laid out once, at its open size. Only the glass
/// changes size on the way, so nothing reflows.
class _PopoverLayout extends MultiChildRenderObjectWidget {
  const _PopoverLayout({
    required this.progress,
    required this.button,
    required this.room,
    required this.side,
    required this.align,
    required this.covers,
    required this.gap,
    required this.maxWidth,
    required this.textDirection,
    required super.children,
  });

  final SpringValue progress;
  final Rect button;
  final Rect room;
  final GlassPopoverSide side;
  final GlassPopoverAlign align;
  final bool covers;
  final double gap;
  final double maxWidth;
  final TextDirection textDirection;

  /// Where a panel that would like to be [size] goes.
  Rect place(Size size) {
    final under = below;
    final fits = under ? size.height <= roomBelow : size.height <= roomAbove;
    final goesUnder = fits ? under : roomBelow >= roomAbove;
    final double top;
    if (goesUnder) {
      top = covers ? button.top : button.bottom + gap;
    } else {
      top = (covers ? button.bottom : button.top - gap) - size.height;
    }
    final toLeft = switch (align) {
      GlassPopoverAlign.center => null,
      GlassPopoverAlign.start => textDirection == TextDirection.ltr,
      GlassPopoverAlign.end => textDirection == TextDirection.rtl,
    };
    final left = switch (toLeft) {
      null => button.center.dx - size.width / 2,
      true => button.left,
      false => button.right - size.width,
    };
    // Whole pixels, so text at rest is sharp.
    return Offset(
          _within(left, room.left, room.right - size.width).roundToDouble(),
          _within(top, room.top, room.bottom - size.height).roundToDouble(),
        ) &
        size;
  }

  static double _within(double value, double least, double most) =>
      math.max(least, math.min(value, most));

  bool get below => side == GlassPopoverSide.below;

  double get roomBelow =>
      math.max(0, room.bottom - (covers ? button.top : button.bottom + gap));

  double get roomAbove =>
      math.max(0, (covers ? button.bottom : button.top - gap) - room.top);

  @override
  _RenderPopoverLayout createRenderObject(BuildContext context) =>
      _RenderPopoverLayout(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopoverLayout renderObject,
  ) {
    renderObject.update(this);
  }
}

class _PopoverParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderPopoverLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PopoverParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PopoverParentData> {
  _RenderPopoverLayout(this._widget);

  _PopoverLayout _widget;

  void update(_PopoverLayout widget) {
    if (!identical(widget.progress, _widget.progress) && attached) {
      _widget.progress.removeListener(markNeedsLayout);
      widget.progress.addListener(markNeedsLayout);
    }
    _widget = widget;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PopoverParentData) {
      child.parentData = _PopoverParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widget.progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _widget.progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final glass = firstChild!;
    final content = childAfter(glass)!;
    final button = lastChild!;

    content.layout(
      BoxConstraints(
        maxWidth: math.max(0, math.min(_widget.maxWidth, _widget.room.width)),
        maxHeight: math.max(_widget.roomAbove, _widget.roomBelow),
      ),
      parentUsesSize: true,
    );
    final open = _widget.place(content.size);
    // The bounce goes on past the open size.
    final now = Rect.lerp(_widget.button, open, _widget.progress.value)!;
    glass.layout(
      BoxConstraints.tightFor(
        width: math.max(0, now.width),
        height: math.max(0, now.height),
      ),
    );
    button.layout(BoxConstraints.tight(_widget.button.size));

    _dataOf(glass).offset = now.topLeft;
    _dataOf(content).offset =
        content.size.center(Offset.zero) * -1 + now.center;
    _dataOf(button).offset = _widget.button.topLeft;
  }

  static _PopoverParentData _dataOf(RenderBox child) =>
      child.parentData! as _PopoverParentData;

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

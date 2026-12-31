import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_motion.dart';
import '../motion/glass_spring.dart';
import 'glass_popover.dart' show GlassPopoverDefaults;
import 'shared/glass_pane.dart';
import 'shared/glass_piece.dart';

/// The sizes and timing a [GlassToolPanel] is built from.
abstract final class GlassToolPanelDefaults {
  /// The space between the bar and the panel.
  static const double gap = 8;

  /// How far the sides of the panel are in from those of the bar.
  static const double margin = 12;

  /// The least a panel is wide, if there is room. It is wider than a short bar
  /// then, and comes up in its place instead of from behind the bar.
  static const double minWidth = 300;

  /// The most a panel is wide.
  static const double maxWidth = 520;

  /// The corner radius.
  static const double corner = 32;

  /// How much the backdrop is blurred behind the glass. Little, so that the
  /// picture that is worked on stays in view.
  static const double panelBlurRadius = 8;

  /// How stiff the spring is that opens and closes it.
  static const double expansionStiffness = 340;

  /// How long new tools take to come in, at `GlassMotion.defaultSpeed`.
  static const Duration change = Duration(milliseconds: 260);

  /// The look of the glass.
  static final GlassAppearance appearance = paneAppearance(80)
      .copyWith(shadowBlur: 18, shadowOffset: const Offset(0, 4));
}

/// A bar with a panel of tools that slides up from behind it, as in an app for editing
/// photos.
///
/// Tapping an item of the [bar] opens the panel for it. Another item slides its
/// tools in from its side, and the panel takes on their size. Nothing around it
/// is dimmed or blocked, so the picture behind it can be worked on.
///
/// The panel is one pane of glass, about as wide as the bar. Glass components on
/// it, such as `GlassSlider`, are painted, as in a `GlassFlat`: ten of them cost
/// no more than one. It fills its parent, with the bar at the bottom.
class GlassToolPanel extends StatefulWidget {
  /// Creates a bar with a panel. The caller keeps [selected] and changes it from
  /// the bar.
  const GlassToolPanel({
    super.key,
    required this.selected,
    required this.builder,
    required this.bar,
    required this.panelColor,
    required this.contentColor,
    required this.label,
    this.padding = GlassPopoverDefaults.padding,
    this.maxHeight = 320,
    this.gap = GlassToolPanelDefaults.gap,
    this.maxWidth = GlassToolPanelDefaults.maxWidth,
    this.corner = GlassToolPanelDefaults.corner,
    this.tintAlpha = 0.75,
    this.panelBlurRadius = GlassToolPanelDefaults.panelBlurRadius,
    this.expansionStiffness = GlassToolPanelDefaults.expansionStiffness,
    this.appearance,
  });

  /// The item whose tools are shown. Null closes the panel.
  final int? selected;

  /// Makes the tools for an item.
  final Widget Function(BuildContext context, int item) builder;

  /// What the panel slides up from behind, such as a `GlassNavigationBar`.
  final Widget bar;

  /// Tints the panel.
  final Color panelColor;

  /// The text and icons on the panel, unless they set their own.
  final Color contentColor;

  /// What a screen reader calls the panel.
  final String label;

  /// The space around the tools.
  final EdgeInsetsGeometry padding;

  /// The most the panel is high. Tools that need more scroll.
  final double maxHeight;

  /// The space between the bar and the panel.
  final double gap;

  /// The most the panel is wide.
  final double maxWidth;

  /// The corner radius of the panel.
  final double corner;

  /// The strength of [panelColor], from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How much the backdrop is blurred behind the panel.
  final double panelBlurRadius;

  /// How stiff the spring that opens and closes it is. Higher is faster.
  final double expansionStiffness;

  /// The look of the glass.
  final GlassAppearance? appearance;

  @override
  State<GlassToolPanel> createState() => _GlassToolPanelState();
}

class _GlassToolPanelState extends State<GlassToolPanel> {
  /// What is on the panel, which stays there while it closes.
  late int? _item = widget.selected;

  /// The side new tools come from: 1 is where a line of text ends.
  int _side = 1;

  @override
  void didUpdateWidget(GlassToolPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.selected;
    if (next == null || next == _item) return;
    _side = next > (_item ?? next) ? 1 : -1;
    _item = next;
  }

  // From the last layout.
  double _barWidth = 0;

  /// Goes up when the bar changes its width under an open panel.
  final ValueNotifier<int> _barChanged = ValueNotifier<int>(0);

  void _measured(double bar) {
    if (bar == _barWidth) return;
    _barWidth = bar;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _barChanged.value++;
      })
      ..scheduleFrame();
  }

  @override
  void dispose() {
    _barChanged.dispose();
    super.dispose();
  }

  /// Whether the bar is wide enough for the panel to come from behind it.
  bool get _hides =>
      _barWidth - 2 * GlassToolPanelDefaults.margin >=
      math.min(widget.maxWidth, GlassToolPanelDefaults.minWidth);

  double _width(Rect room) => math.max(
    0,
    math.min(
      math.min(widget.maxWidth, room.width),
      math.max(
        GlassToolPanelDefaults.minWidth,
        _barWidth - 2 * GlassToolPanelDefaults.margin,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return CustomMultiChildLayout(
      delegate: _BarAndPanel(_measured),
      children: [
        LayoutId(
          id: _Part.panel,
          child: item == null
              ? const SizedBox.shrink()
              : _behindBar(
                  GlassPane(
                    open: widget.selected != null,
                    onClosed: _dropTools,
                    away: (rest, _) => Offset(
                      0,
                      _hides
                          ? rest.height + widget.gap + _hem + _look.shadowReach
                          : math.min(rest.height, 64),
                    ),
                    appearsBy: () => _hides ? 0 : 0.8,
                    moves: _barChanged,
                    place: (content, room) => Rect.fromLTWH(
                      room.center.dx - content.width / 2,
                      room.bottom - widget.gap - content.height,
                      content.width,
                      content.height,
                    ),
                    room: (room) => BoxConstraints(
                      minWidth: _width(room),
                      maxWidth: _width(room),
                      maxHeight: math.max(
                        0,
                        math.min(widget.maxHeight, room.height - widget.gap),
                      ),
                    ),
                    corner: widget.corner,
                    tint: glassTint(widget.panelColor, widget.tintAlpha),
                    content: widget.contentColor,
                    textStyle: GlassPopoverDefaults.textStyle,
                    blurRadius: widget.panelBlurRadius,
                    appearance: _look,
                    enter: GlassSpring(
                      damping: 0.8,
                      stiffness: widget.expansionStiffness,
                    ),
                    leave: GlassSpring(
                      damping: 1,
                      stiffness: 1.3 * widget.expansionStiffness,
                    ),
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: widget.label,
                      child: _tools(item),
                    ),
                  ),
                ),
        ),
        LayoutId(id: _Part.bar, child: widget.bar),
      ],
    );
  }

  /// How far the panel goes on behind the edge of the bar.
  static const double _hem = 8;

  GlassAppearance get _look =>
      widget.appearance ?? GlassToolPanelDefaults.appearance;

  /// Has nothing of the panel shine through the bar, or stick out under it.
  Widget _behindBar(Widget panel) =>
      ClipRect(clipper: _ToBar(this, _barChanged), child: panel);

  Widget _tools(int item) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final speed = GlassMotion.speedOf(context, usual: GlassMotion.flowingSpeed);
    final time = still
        ? Duration.zero
        : GlassToolPanelDefaults.change * (1 / speed);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return LayoutBuilder(
      builder: (context, room) {
        final tools = _switcher(item, time, ltr, room.maxHeight);
        // One that takes no time marks itself while it is laid out.
        if (still) return tools;
        return AnimatedSize(
          duration: time,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: tools,
        );
      },
    );
  }

  Widget _switcher(
    int item,
    Duration time,
    bool ltr,
    double most,
  ) => AnimatedSwitcher(
    duration: time,
    // The old ones are out of the way first.
    switchInCurve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    switchOutCurve: const Interval(0.65, 1),
    layoutBuilder: (now, before) => Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        for (final tools in [...before, ?now])
          // The same widgets around them before and after, so that they keep
          // their state. Only the new tools set the size.
          Positioned(
            key: tools.key,
            left: identical(tools, now) ? null : 0,
            right: identical(tools, now) ? null : 0,
            top: identical(tools, now) ? null : 0,
            child: IgnorePointer(
              ignoring: !identical(tools, now),
              child: ExcludeSemantics(
                excluding: !identical(tools, now),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: most),
                  child: tools,
                ),
              ),
            ),
          ),
      ],
    ),
    transitionBuilder: (child, animation) {
      // The old ones leave at the other side.
      final side = (child.key == ValueKey(item) ? _side : -_side) * 0.07;
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(ltr ? side : -side, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );
    },
    child: SingleChildScrollView(
      key: ValueKey(item),
      primary: false,
      padding: widget.padding,
      child: Builder(builder: (context) => widget.builder(context, item)),
    ),
  );

  void _dropTools() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.selected == null) setState(() => _item = null);
    });
    WidgetsBinding.instance.scheduleFrame();
  }
}

class _ToBar extends CustomClipper<Rect> {
  _ToBar(this.state, Listenable changes) : super(reclip: changes);

  final _GlassToolPanelState state;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -1000,
    -1000,
    size.width + 1000,
    size.height + (state._hides ? _GlassToolPanelState._hem : 1000),
  );

  @override
  bool shouldReclip(_ToBar oldClipper) => false;
}

enum _Part { panel, bar }

class _BarAndPanel extends MultiChildLayoutDelegate {
  _BarAndPanel(this.measured);

  /// Gets the width of the bar, before the panel is laid out.
  final ValueSetter<double> measured;

  @override
  void performLayout(Size size) {
    final bar = layoutChild(_Part.bar, BoxConstraints.loose(size));
    measured(bar.width);
    positionChild(
      _Part.bar,
      Offset((size.width - bar.width) / 2, size.height - bar.height),
    );
    layoutChild(
      _Part.panel,
      BoxConstraints.tight(
        Size(size.width, math.max(0, size.height - bar.height)),
      ),
    );
    positionChild(_Part.panel, Offset.zero);
  }

  @override
  bool shouldRelayout(_BarAndPanel oldDelegate) => false;
}

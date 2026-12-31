import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import 'glass_popover.dart' show GlassPopoverDefaults;
import 'glass_sizes.dart';
import 'shared/glass_flow.dart';
import 'shared/glass_piece.dart';

/// The sizes and timing a [GlassToolPanel] is built from.
abstract final class GlassToolPanelDefaults {
  /// The space between the bar and the panel.
  static const double gap = 8;

  /// The space between the panel and the edges of its room.
  static const double margin = 12;

  /// The most a panel is wide.
  static const double maxWidth = 520;

  /// The corner radius.
  static const double corner = 28;

  /// How much the backdrop is blurred behind the glass. Little, so that the
  /// picture that is worked on stays in view.
  static const double panelBlurRadius = 8;

  /// How stiff the spring is that opens and closes it.
  static const double expansionStiffness = 300;

  /// The look of the glass.
  static final GlassAppearance appearance = kGlassButtonAppearance.sizedFor(80);
}

/// A bar with a panel of tools that rises out of it, as in an app for editing
/// photos.
///
/// Tapping an item of the [bar] opens the panel for it, and another item changes
/// what is on the panel, which takes on its size. Nothing around it is dimmed or
/// blocked, so the picture behind it can be worked on.
///
/// The panel is one pane of glass. Glass components on it, such as `GlassSlider`,
/// are painted, as in a `GlassFlat`: ten of them cost no more than one. It fills
/// its parent, with the bar at the bottom.
class GlassToolPanel extends StatefulWidget {
  /// Creates a bar with a panel. The caller keeps [selected] and changes it from
  /// the bar.
  const GlassToolPanel({
    super.key,
    required this.selected,
    required this.itemCount,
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
  }) : assert(itemCount > 0, 'The bar needs an item.');

  /// The item whose tools are shown. Null closes the panel.
  final int? selected;

  /// How many items the [bar] has. The panel comes out of the selected one.
  final int itemCount;

  /// Makes the tools for an item.
  final Widget Function(BuildContext context, int item) builder;

  /// What the panel rises out of, such as a `GlassNavigationBar`.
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

  @override
  void didUpdateWidget(GlassToolPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _item = widget.selected ?? _item;
  }

  double _width(Rect room) => math.max(
    0,
    math.min(widget.maxWidth, room.width - 2 * GlassToolPanelDefaults.margin),
  );

  Rect _from(Rect room) {
    // Behind the item in the bar.
    final width = _width(room);
    final share = ((_item ?? 0) + 0.5) / widget.itemCount;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final across = (ltr ? share : 1 - share) - 0.5;
    return Rect.fromCenter(
      center: Offset(room.center.dx + across * width * 0.8, room.bottom + 28),
      width: 56,
      height: 40,
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final time = Duration(milliseconds: still ? 0 : 260);
    return CustomMultiChildLayout(
      delegate: _BarAndPanel(),
      children: [
        LayoutId(
          id: _Part.panel,
          child: item == null
              ? const SizedBox.shrink()
              : GlassFlow(
                  open: widget.selected != null,
                  onClosed: _dropTools,
                  neck: true,
                  from: _from,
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
                  anchor: Alignment.bottomCenter,
                  corner: widget.corner,
                  tint: glassTint(widget.panelColor, widget.tintAlpha),
                  content: widget.contentColor,
                  textStyle: GlassPopoverDefaults.textStyle,
                  blurRadius: widget.panelBlurRadius,
                  appearance:
                      widget.appearance ?? GlassToolPanelDefaults.appearance,
                  stiffness: widget.expansionStiffness,
                  damping: 0.76,
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    label: widget.label,
                    child: AnimatedSize(
                      duration: time,
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.bottomCenter,
                      child: AnimatedSwitcher(
                        duration: time,
                        // Only the new tools set the size.
                        layoutBuilder: (child, before) => Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            for (final old in before)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: IgnorePointer(
                                  child: ExcludeSemantics(child: old),
                                ),
                              ),
                            ?child,
                          ],
                        ),
                        child: SingleChildScrollView(
                          key: ValueKey(item),
                          primary: false,
                          padding: widget.padding,
                          child: Builder(
                            builder: (context) => widget.builder(context, item),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        LayoutId(id: _Part.bar, child: widget.bar),
      ],
    );
  }

  void _dropTools() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.selected == null) setState(() => _item = null);
    });
    WidgetsBinding.instance.scheduleFrame();
  }
}

enum _Part { panel, bar }

class _BarAndPanel extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final bar = layoutChild(_Part.bar, BoxConstraints.loose(size));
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

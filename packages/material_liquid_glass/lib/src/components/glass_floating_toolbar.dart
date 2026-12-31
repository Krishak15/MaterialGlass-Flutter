// Ported from GlassFloatingToolbar.kt.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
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
import '../widgets/glass_ink.dart';

/// The colors of a [GlassFloatingToolbar].
@immutable
class GlassToolbarColors {
  /// Creates a set of toolbar colors.
  const GlassToolbarColors({
    required this.container,
    required this.content,
    required this.selectedContainer,
    required this.selectedContent,
    required this.fabContainer,
    required this.fabContent,
  });

  /// Tints the pill.
  final Color container;

  /// The icons that aren't selected.
  final Color content;

  /// The solid pill behind the selected item. Not glass.
  final Color selectedContainer;

  /// The selected icon.
  final Color selectedContent;

  /// Tints the FAB.
  final Color fabContainer;

  /// The icon on the FAB.
  final Color fabContent;
}

/// One button in a [GlassFloatingToolbar].
@immutable
class GlassToolbarItem {
  /// Creates a toolbar button.
  const GlassToolbarItem({required this.icon, required this.label});

  /// The button's icon. Any widget works, such as an [Icon], an [ImageIcon] or
  /// an SVG from another package.
  ///
  /// The color and size to use are in [IconTheme], and the color changes with
  /// the selection. [Icon] and [ImageIcon] follow it by themselves.
  final Widget icon;

  /// What a screen reader says.
  final String label;
}

/// The sizes and springs a [GlassFloatingToolbar] is built from.
abstract final class GlassFloatingToolbarDefaults {
  /// The least height of the whole toolbar, which leaves room for a press.
  static const double minHeight = 80;

  /// The height of the pill.
  static const double pillHeight = 64;

  /// The space between the pill's edge and its items.
  static const double pillPadding = 4;

  /// The height of an item.
  static const double itemHeight = 56;

  /// The width of an item that isn't selected.
  static const double itemWidth = 48;

  /// The width of the selected item.
  static const double selectedItemWidth = 72;

  /// The space between the pill and the FAB.
  static const double fabGap = 8;

  /// How far the pieces reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 60;

  /// The part of the tuck the FAB slides at full size before it shrinks.
  static const double shrinkDelay = 0.35;

  /// The part of the tuck over which its icon fades out.
  static const double contentFadeEnd = 0.2;

  /// Widens and narrows the items as the selection moves.
  static const GlassSpring itemSpring = GlassSpring(
    damping: 0.8,
    stiffness: 380,
  );

  /// The edge that leads the way is stiffer than the one that follows, so the
  /// selection stretches toward where it is going.
  static const GlassSpring selectionLeading = GlassSpring(
    damping: 0.7,
    stiffness: 700,
  );

  /// Moves the edge that follows. See [selectionLeading].
  static const GlassSpring selectionTrailing = GlassSpring(
    damping: 0.8,
    stiffness: 300,
  );

  /// How wide a toolbar with [itemCount] items is, to check that it fits.
  ///
  /// Counts the FAB and its gap unless [withFab] is false.
  static double widthFor(
    int itemCount, {
    GlassFabSize fabSize = GlassFabSize.baseline,
    bool withFab = true,
  }) {
    final items = itemCount == 0
        ? 0.0
        : selectedItemWidth + (itemCount - 1) * itemWidth;
    return 2 * pillPadding +
        items +
        (withFab ? fabGap + fabSize.containerSize : 0);
  }

  /// The look of the glass for a FAB of this size, if none is given.
  static GlassAppearance appearance(GlassFabSize fabSize) =>
      const GlassAppearance().sizedFor(
        math.min(pillHeight, fabSize.containerSize),
      );
}

/// A glass pill of icons with a FAB beside it.
///
/// The FAB shoots out of the pill and slides back in, melting into it on the
/// way. Tap an item, or drag across them, to move the selection.
///
/// Three to five items suit a phone. There is no set limit, but the toolbar
/// doesn't shrink or scroll: with more than fit, the rest is cut off, and
/// debug builds show Flutter's overflow stripes and an error. See
/// [GlassFloatingToolbarDefaults.widthFor].
class GlassFloatingToolbar extends StatefulWidget {
  /// Creates a toolbar. The caller keeps [selectedIndex] and changes it in
  /// [onSelected].
  const GlassFloatingToolbar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.showFab,
    required this.onFabPressed,
    required this.colors,
    this.fabIcon = const GlassAddIcon(),
    this.fabLabel = 'Add',
    this.fabSize = GlassFabSize.baseline,
    this.recenter = true,
    this.tintAlpha = 0.75,
    this.travelMergeRadius = GlassFloatingToolbarDefaults.travelMergeRadius,
    this.expansionStiffness = 50,
    this.appearance,
  });

  /// The buttons, from start to end. Three to five suit a phone.
  final List<GlassToolbarItem> items;

  /// Which of [items] is selected. It has to be one of them.
  final int selectedIndex;

  /// Called for a tap, also on the selected item, and for each item a drag
  /// crosses into.
  final ValueChanged<int> onSelected;

  /// Whether the FAB is out. If not, it hides behind the pill.
  final bool showFab;

  /// Called when the FAB is tapped.
  final VoidCallback onFabPressed;

  /// The colors of the pill, the selection and the FAB.
  final GlassToolbarColors colors;

  /// The icon on the FAB.
  final Widget fabIcon;

  /// What a screen reader says for the FAB.
  final String fabLabel;

  /// The size of the FAB.
  final GlassFabSize fabSize;

  /// Whether the toolbar's width follows the FAB, which keeps it centered.
  /// If not, the pill never moves.
  final bool recenter;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How far the pieces reach to melt into each other halfway through a move.
  final double travelMergeRadius;

  /// How stiff the spring that moves the FAB in and out is. Higher is faster.
  final double expansionStiffness;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassFloatingToolbar> createState() => _GlassFloatingToolbarState();
}

class _GlassFloatingToolbarState extends State<GlassFloatingToolbar>
    with TickerProviderStateMixin {
  late final GlassPress _press = GlassPress(this);

  /// 0 = tucked into the pill, 1 = out beside it.
  late final SpringValue _expansion = SpringValue(this, widget.showFab ? 1 : 0);

  /// How selected each item is, which sets its width.
  final List<SpringValue> _selectedness = [];

  /// The selection's edges, from the row's start.
  late final SpringValue _start = SpringValue(this, _restStart);
  late final SpringValue _end = SpringValue(this, _restEnd);

  late final Listenable _fabMotion = Listenable.merge([
    _press.listenable,
    _expansion,
  ]);
  late Listenable _rowMotion;

  static bool _hasSelection(GlassFloatingToolbar toolbar) =>
      toolbar.selectedIndex >= 0 &&
      toolbar.selectedIndex < toolbar.items.length;

  double get _restStart =>
      widget.selectedIndex * GlassFloatingToolbarDefaults.itemWidth;
  double get _restEnd =>
      _restStart + GlassFloatingToolbarDefaults.selectedItemWidth;

  @override
  void initState() {
    super.initState();
    _matchCount();
  }

  void _matchCount() {
    while (_selectedness.length < widget.items.length) {
      final selected = _selectedness.length == widget.selectedIndex;
      _selectedness.add(SpringValue(this, selected ? 1 : 0));
    }
    while (_selectedness.length > widget.items.length) {
      _selectedness.removeLast().dispose();
    }
    _rowMotion = Listenable.merge([..._selectedness, _start, _end]);
  }

  @override
  void didUpdateWidget(GlassFloatingToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    const d = GlassFloatingToolbarDefaults.itemSpring;
    if (widget.items.length != _selectedness.length) _matchCount();
    if (widget.showFab != oldWidget.showFab) {
      glideTo(
        context,
        _expansion,
        widget.showFab ? 1 : 0,
        GlassSpring(
          damping: widget.showFab ? 0.75 : 1,
          stiffness: widget.expansionStiffness,
        ),
      );
    }
    final had = _hasSelection(oldWidget);
    final has = _hasSelection(widget);
    if (widget.selectedIndex != oldWidget.selectedIndex || had != has) {
      for (var i = 0; i < _selectedness.length; i++) {
        glideTo(
          context,
          _selectedness[i],
          i == widget.selectedIndex ? 1 : 0,
          d,
        );
      }
      // Without a selection there is no mark to move, or none to move from.
      if (!has) return;
      if (!had) {
        _start.jumpTo(_restStart);
        _end.jumpTo(_restEnd);
        return;
      }
      final onward = widget.selectedIndex > oldWidget.selectedIndex;
      const leading = GlassFloatingToolbarDefaults.selectionLeading;
      const trailing = GlassFloatingToolbarDefaults.selectionTrailing;
      glideTo(context, _start, _restStart, onward ? trailing : leading);
      glideTo(context, _end, _restEnd, onward ? leading : trailing);
    }
  }

  @override
  void dispose() {
    _press.dispose();
    _expansion.dispose();
    for (final value in _selectedness) {
      value.dispose();
    }
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  double _itemWidth(int index) => mix(
    GlassFloatingToolbarDefaults.itemWidth,
    GlassFloatingToolbarDefaults.selectedItemWidth,
    math.max(0.0, _selectedness[index].value),
  );

  /// Where an item begins, from the row's start.
  double _itemStart(int index) {
    var start = 0.0;
    for (var i = 0; i < index; i++) {
      start += _itemWidth(i);
    }
    return start;
  }

  /// How much of an item the selection covers, from 0 to 1.
  double _coverage(int index) {
    if (!_hasSelection(widget)) return 0;
    final start = _itemStart(index);
    final width = _itemWidth(index);
    final overlap =
        math.min(start + width, _end.value) - math.max(start, _start.value);
    return unit(overlap / width);
  }

  GlassShapeSpec _pillSpec() {
    return GlassShapeSpec(
      corners: const GlassCorners.all(
        GlassFloatingToolbarDefaults.pillHeight / 2,
      ),
      tint: glassTint(widget.colors.container, widget.tintAlpha),
    );
  }

  GlassShapeSpec _fabSpec() {
    const delay = GlassFloatingToolbarDefaults.shrinkDelay;
    final collapse = 1 - _expansion.value;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(
          widget.fabSize.corner,
          PressShape.corner(widget.fabSize.containerSize),
          _press.morph.value,
        ),
      ),
      tint: glassTint(widget.colors.fabContainer, widget.tintAlpha),
      scale: 1 - unit((collapse - delay) / (1 - delay)),
      // Melting only while it travels: zero at both ends.
      mergeRadius:
          widget.travelMergeRadius * unit(4 * _expansion.value * collapse),
    );
  }

  bool _debugCheckItems() {
    final count = widget.items.length;
    if (count == 0) {
      throw FlutterError(
        'GlassFloatingToolbar has no items.\n'
        'Give it at least one, or leave the toolbar out until there are any.',
      );
    }
    if (!_hasSelection(widget)) {
      throw FlutterError(
        'GlassFloatingToolbar.selectedIndex is ${widget.selectedIndex}, but '
        'items has $count.\n'
        'It has to be from 0 to ${count - 1}. If items can change, change '
        'selectedIndex along with them.',
      );
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckItems());
    const d = GlassFloatingToolbarDefaults.pillHeight;
    final fabSize = widget.fabSize;
    return GlassUsable(
      when: true,
      child: GlassGroup(
        appearance:
            widget.appearance ??
            GlassFloatingToolbarDefaults.appearance(fabSize),
        child: SpringLayout(
          motion: _fabMotion,
          needs: (arranged, constraints) =>
              !arrived(_expansion) ||
                  arranged.needed.width <= constraints.maxWidth
              ? Size.zero
              : Size(
                  GlassFloatingToolbarDefaults.widthFor(
                    widget.items.length,
                    fabSize: fabSize,
                    withFab: widget.showFab || !widget.recenter,
                  ),
                  0,
                ),
          overflowHint:
              'This GlassFloatingToolbar has ${widget.items.length} items, '
              'which need more width than it was given. Use fewer items, a '
              'smaller fabSize or less space around it.',
          arrange: (constraints, naturalWidth) => ComponentGeometry.toolbar(
            pillWidth: naturalWidth(1),
            pillHeight: d,
            fabSize: fabSize.containerSize,
            gap: GlassFloatingToolbarDefaults.fabGap,
            minHeight: GlassFloatingToolbarDefaults.minHeight,
            expansion: _expansion.value,
            press: _press.press.value,
            shove: _press.shove.value,
            recenter: widget.recenter,
          ),
          // The pill is on top, so it gets the touches while the FAB is tucked
          // behind it.
          children: [_fab(), _pill()],
        ),
      ),
    );
  }

  Widget _fab() {
    final size = widget.fabSize;
    return GlassPressable(
      press: _press,
      ringCorner: size.corner,
      enabled: widget.showFab,
      onTap: widget.onFabPressed,
      semantics: SemanticsProperties(button: true, label: widget.fabLabel),
      child: GlassShape(
        spec: _fabSpec,
        listenable: _fabMotion,
        child: GlassContentFade(
          listenable: _expansion,
          opacity: () =>
              1 -
              (1 - _expansion.value) /
                  GlassFloatingToolbarDefaults.contentFadeEnd,
          child: GlassSpill(
            child: SizedBox.square(
              dimension: size.iconSize,
              child: GlassContentColor(
                color: () => widget.colors.fabContent,
                iconSize: size.iconSize,
                child: widget.fabIcon,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill() {
    return GlassShape(
      spec: _pillSpec,
      // Keeps the items inside when a FAB press narrows the pill.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          GlassFloatingToolbarDefaults.pillHeight / 2,
        ),
        child: GlassSpill(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GlassFloatingToolbarDefaults.pillPadding,
            ),
            child: _ItemRow(
              count: widget.items.length,
              itemAt: _itemAt,
              onSelected: widget.onSelected,
              child: GlassInkBuilder(
                builder: (context, mark, _, _) => CustomPaint(
                  painter: _SelectionPainter(
                    start: _start,
                    end: _end,
                    visible: _hasSelection(widget),
                    color: mark(widget.colors.selectedContainer),
                    direction: Directionality.of(context),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.items.length; i++) _item(i),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int index) {
    final item = widget.items[index];
    return Semantics(
      container: true,
      button: true,
      enabled: GlassEnabled.of(context) ? null : false,
      selected: index == widget.selectedIndex,
      label: item.label,
      onTap: () => widget.onSelected(index),
      child: GlassFocusable(
        onActivate: () => widget.onSelected(index),
        outset: -2,
        child: ListenableBuilder(
          listenable: _rowMotion,
          builder: (context, child) => SizedBox(
            width: _itemWidth(index),
            height: GlassFloatingToolbarDefaults.itemHeight,
            child: child,
          ),
          child: Center(
            child: GlassContentColor(
              listenable: _rowMotion,
              color: () => Color.lerp(
                widget.colors.content,
                widget.colors.selectedContent,
                _coverage(index),
              )!,
              marked: () => _coverage(index),
              iconSize: 24,
              child: item.icon,
            ),
          ),
        ),
      ),
    );
  }

  /// The item [distance] from the row's start, or [current] past the ends.
  int _itemAt(double distance, int current) {
    var start = 0.0;
    for (var i = 0; i < _selectedness.length; i++) {
      final end = start + _itemWidth(i);
      if (distance >= start && distance < end) return i;
      start = end;
    }
    return current;
  }
}

/// Taps an item, or selects each one a drag crosses into.
class _ItemRow extends StatefulWidget {
  const _ItemRow({
    required this.count,
    required this.itemAt,
    required this.onSelected,
    required this.child,
  });

  final int count;
  final int Function(double distance, int current) itemAt;
  final ValueChanged<int> onSelected;
  final Widget child;

  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  int _current = -1;
  bool _crossed = false;
  late final GlassPressNotice _notice = GlassPressNotice(() => context);

  @override
  void dispose() {
    _notice.end();
    super.dispose();
  }

  @override
  void didUpdateWidget(_ItemRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The item under the finger is gone.
    if (_current >= widget.count) _current = -1;
  }

  int _hit(Offset local, int current) {
    final width = context.size?.width ?? 0;
    final flipped = Directionality.of(context) == TextDirection.rtl;
    return widget.itemAt(flipped ? width - local.dx : local.dx, current);
  }

  void _dragTo(Offset local) {
    final hit = _hit(local, _current);
    if (hit < 0 || hit == _current) return;
    _current = hit;
    _crossed = true;
    widget.onSelected(hit);
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Each item has its own action for screen readers.
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: (details) {
        final hit = _hit(details.localPosition, -1);
        if (hit >= 0) widget.onSelected(hit);
      },
      onHorizontalDragDown: (details) {
        _current = _hit(details.localPosition, -1);
        _crossed = false;
        _notice.begin();
      },
      onHorizontalDragCancel: _notice.end,
      onHorizontalDragUpdate: (details) => _dragTo(details.localPosition),
      onHorizontalDragEnd: (_) {
        _notice.end();
        // A tap that wandered a little is still a tap.
        if (!_crossed && _current >= 0) widget.onSelected(_current);
      },
      child: widget.child,
    );
  }
}

/// The solid pill behind the selected item.
class _SelectionPainter extends CustomPainter {
  _SelectionPainter({
    required this.start,
    required this.end,
    required this.visible,
    required this.color,
    required this.direction,
  }) : super(repaint: Listenable.merge([start, end]));

  final SpringValue start;
  final SpringValue end;
  final bool visible;
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final width = end.value - start.value;
    if (!visible || width <= 0) return;
    final left = direction == TextDirection.ltr
        ? start.value
        : size.width - end.value;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, width, size.height),
        Radius.circular(size.height / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SelectionPainter oldDelegate) => true;
}

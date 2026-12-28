import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import 'glass_popover.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';
import 'shared/sweep_gesture.dart';

/// One row in a [GlassMenu].
@immutable
class GlassMenuItem {
  /// Creates a row.
  const GlassMenuItem({
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
  });

  /// The text on the row, which a screen reader also says.
  final String label;

  /// Called after the menu is asked to close. The row is dim and can't be
  /// picked if null.
  final VoidCallback? onPressed;

  /// Goes before the label.
  final Widget? icon;

  /// Whether the row is marked as the current choice.
  final bool selected;
}

/// The sizes a [GlassMenu] is built from.
abstract final class GlassMenuDefaults {
  /// The space around the rows.
  static const double padding = 8;

  /// The least a menu is wide, with its [padding].
  static const double minWidth = 160;

  /// The most a menu is wide, with its [padding].
  static const double maxWidth = 280;

  /// The height of a row, at the normal text size.
  static const double itemHeight = 48;

  /// The space at both ends of a row.
  static const double itemPadding = 12;

  /// The size of a row's icon.
  static const double itemIconSize = 24;

  /// The space between a row's icon and its label.
  static const double itemSpacing = 12;

  /// How far the menu has unrolled when the first row shows, and how much further
  /// when the last one does.
  static const double firstRow = 0.12;

  /// See [firstRow].
  static const double lastRow = 0.4;

  /// How strong the mark on a pressed row is, from 0 to 1.
  static const double pressedOpacity = 0.16;

  /// How strong the mark on the current choice is, from 0 to 1.
  static const double selectedOpacity = 0.1;

  /// How strong the content of a row that can't be picked is, from 0 to 1.
  static const double disabledOpacity = 0.38;
}

/// A glass button that opens into a menu of actions.
///
/// It is a [GlassPopover] with rows in it, and opens the same way. A press can
/// slide from one row to the next, and lifting runs the one under the finger. A
/// menu that is too tall for the screen scrolls instead.
///
/// Picking a row asks to close the menu.
class GlassMenu extends StatelessWidget {
  /// Creates a menu. The caller keeps [expanded] and changes it in
  /// [onExpandedChanged].
  const GlassMenu({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.items,
    required this.label,
    this.icon,
    this.showLabel = false,
    this.iconAtEnd = false,
    required this.colors,
    this.size = GlassButtonSize.medium,
    this.side = GlassPopoverSide.below,
    this.align = GlassPopoverAlign.start,
    this.coversButton = false,
    this.attached = false,
    this.gap = GlassPopoverDefaults.gap,
    this.closeLabel = 'Close menu',
    this.tintAlpha = 0.75,
    this.panelBlurRadius = GlassPopoverDefaults.panelBlurRadius,
    this.travelMergeRadius = GlassPopoverDefaults.travelMergeRadius,
    this.expansionStiffness = GlassPopoverDefaults.expansionStiffness,
    this.appearance,
  }) : assert(icon != null || showLabel, 'Give it an icon or show its label.');

  /// Whether the menu is open.
  final bool expanded;

  /// Called with what the user asks for by tapping the button, a row, or
  /// outside the menu.
  final ValueChanged<bool> onExpandedChanged;

  /// The rows, from the top down.
  final List<GlassMenuItem> items;

  /// What a screen reader says for the button and the menu. With [showLabel] it
  /// is also on the button.
  final String label;

  /// The icon on the button. It takes its color and size from the button.
  final Widget? icon;

  /// Whether [label] is on the button. If not, the button is round.
  final bool showLabel;

  /// Whether [icon] goes after the label, such as a `GlassChevronIcon` on a
  /// button that shows the current choice.
  final bool iconAtEnd;

  /// The colors of the button and the menu.
  final GlassPopoverColors colors;

  /// The size of the button.
  final GlassButtonSize size;

  /// The side the menu opens on. It takes the other one if it doesn't fit and
  /// there is more room there.
  final GlassPopoverSide side;

  /// How the menu lines up with the button. It moves over to stay on the
  /// screen.
  final GlassPopoverAlign align;

  /// Whether the button turns into the menu, which then lies where the button
  /// was.
  final bool coversButton;

  /// Whether a neck of glass keeps the open menu on its button. If not, the two
  /// pinch off. With [coversButton] it does nothing.
  final bool attached;

  /// The space between the button and the menu.
  final double gap;

  /// What a screen reader calls the area outside the menu, which closes it.
  final String closeLabel;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How much the backdrop is blurred behind the open menu. More makes the
  /// labels easier to read.
  final double panelBlurRadius;

  /// How far the pieces reach to melt into each other halfway through a move.
  final double travelMergeRadius;

  /// How stiff the spring that opens and closes it is. Higher is faster.
  final double expansionStiffness;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  Widget build(BuildContext context) {
    return GlassPopover(
      expanded: expanded,
      onExpandedChanged: onExpandedChanged,
      label: label,
      icon: icon,
      showLabel: showLabel,
      iconAtEnd: iconAtEnd,
      colors: colors,
      size: size,
      side: side,
      align: align,
      coversButton: coversButton,
      attached: attached,
      gap: gap,
      maxWidth: GlassMenuDefaults.maxWidth,
      padding: const EdgeInsets.all(GlassMenuDefaults.padding),
      closeLabel: closeLabel,
      tintAlpha: tintAlpha,
      panelBlurRadius: panelBlurRadius,
      travelMergeRadius: travelMergeRadius,
      expansionStiffness: expansionStiffness,
      appearance: appearance,
      child: _MenuRows(
        items: items,
        color: colors.panelContent,
        onPicked: (item) {
          onExpandedChanged(false);
          item.onPressed?.call();
        },
      ),
    );
  }
}

class _MenuRows extends StatefulWidget {
  const _MenuRows({
    required this.items,
    required this.color,
    required this.onPicked,
  });

  final List<GlassMenuItem> items;
  final Color color;
  final ValueChanged<GlassMenuItem> onPicked;

  @override
  State<_MenuRows> createState() => _MenuRowsState();
}

class _MenuRowsState extends State<_MenuRows> with TickerProviderStateMixin {
  final List<GlobalKey> _keys = [];
  final List<GlassPress> _presses = [];
  int _pressed = -1;

  @override
  void initState() {
    super.initState();
    _addRows();
  }

  @override
  void didUpdateWidget(_MenuRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    _addRows();
    if (_pressed >= 0 && !_enabled(_pressed)) _release(tap: false);
  }

  /// A row that is gone keeps its springs, for when it comes back.
  void _addRows() {
    while (_presses.length < widget.items.length) {
      _keys.add(GlobalKey());
      _presses.add(GlassPress(this));
    }
  }

  @override
  void dispose() {
    for (final press in _presses) {
      press.dispose();
    }
    super.dispose();
  }

  bool _enabled(int index) =>
      index < widget.items.length && widget.items[index].onPressed != null;

  int _rowAt(Offset global) {
    for (var i = 0; i < widget.items.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          box.size.contains(box.globalToLocal(global))) {
        return _enabled(i) ? i : -1;
      }
    }
    return -1;
  }

  /// A menu that scrolls needs the drag for that, so its rows only take taps.
  bool get _scrolls {
    final position = Scrollable.maybeOf(context)?.position;
    return position != null &&
        position.hasContentDimensions &&
        position.maxScrollExtent > 0;
  }

  void _down(int index) {
    if (index < 0) return;
    _pressed = index;
    _presses[index].down();
  }

  void _slideTo(Offset global) {
    final hit = _rowAt(global);
    if (hit == _pressed) return;
    _release(tap: false);
    if (hit < 0) return;
    _down(hit);
    HapticFeedback.selectionClick();
  }

  void _release({required bool tap}) {
    final index = _pressed;
    if (index < 0) return;
    _pressed = -1;
    _presses[index].up();
    if (tap && _enabled(index)) widget.onPicked(widget.items[index]);
  }

  @override
  Widget build(BuildContext context) {
    return SweepGesture(
      canStart: (global) => !_scrolls && _rowAt(global) >= 0,
      onDown: (global) => _down(_rowAt(global)),
      onMove: _slideTo,
      onUp: () => _release(tap: true),
      onCancel: () => _release(tap: false),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: GlassMenuDefaults.minWidth - 2 * GlassMenuDefaults.padding,
        ),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (var i = 0; i < widget.items.length; i++) _row(i)],
          ),
        ),
      ),
    );
  }

  /// The rows drop in one after the other as the menu unrolls.
  Widget _row(int index) {
    final unroll = PopoverUnroll.maybeOf(context);
    final row = _rowContent(index);
    if (unroll == null) return row;
    final start =
        GlassMenuDefaults.firstRow +
        GlassMenuDefaults.lastRow * index / widget.items.length;
    return KeyedSubtree(
      key: ValueKey(index),
      child: ListenableBuilder(
        listenable: unroll,
        builder: (context, child) {
          final t = unit((unroll.value - start) / 0.4);
          final left = (1 - t) * (1 - t);
          return Opacity(
            opacity: t,
            child: Transform.scale(
              scale: 1 - 0.18 * left,
              alignment: AlignmentDirectional.centerStart.resolve(
                Directionality.of(context),
              ),
              child: child,
            ),
          );
        },
        child: row,
      ),
    );
  }

  Widget _rowContent(int index) {
    final item = widget.items[index];
    final enabled = item.onPressed != null;
    Color faint(Color color) => enabled
        ? color
        : color.withValues(alpha: color.a * GlassMenuDefaults.disabledOpacity);
    final press = _presses[index].press;
    return MergeSemantics(
      key: _keys[index],
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: item.selected ? true : null,
        onTap: enabled ? () => widget.onPicked(item) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          // For a menu that scrolls. If not, the sweep takes the touch.
          onTapDown: enabled ? (_) => _down(index) : null,
          onTapUp: enabled ? (_) => _release(tap: true) : null,
          onTapCancel: enabled ? _cancelTap : null,
          child: GlassFocusable(
            enabled: enabled,
            corner: GlassPopoverDefaults.corner - GlassMenuDefaults.padding,
            outset: -2,
            onActivate: () => widget.onPicked(item),
            onHover: (inside) => _presses[index].hover(inside: inside),
            child: GlassInkBuilder(
              builder: (context, _, content, _) => CustomPaint(
                painter: _MarkPainter(
                  press: press,
                  color: content(widget.color),
                  selected: item.selected,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: GlassMenuDefaults.itemHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: GlassMenuDefaults.itemPadding,
                      vertical: 8,
                    ),
                    child: Row(
                      spacing: GlassMenuDefaults.itemSpacing,
                      children: [
                        if (item.icon case final icon?)
                          IconTheme.merge(
                            data: IconThemeData(
                              color: faint(content(widget.color)),
                              size: GlassMenuDefaults.itemIconSize,
                            ),
                            child: SizedBox.square(
                              dimension: GlassMenuDefaults.itemIconSize,
                              child: icon,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: kGlassItemLabelStyle.copyWith(
                              color: faint(content(widget.color)),
                            ),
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

  void _cancelTap() {
    // The sweep cancels the tap it wins over, and goes on with the same press.
    if (_scrolls) _release(tap: false);
  }
}

/// The mark behind a row that is pressed or chosen.
class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.press,
    required this.color,
    required this.selected,
  }) : super(repaint: press);

  final SpringValue press;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = mix(
      selected ? GlassMenuDefaults.selectedOpacity : 0,
      GlassMenuDefaults.pressedOpacity,
      unit(press.value),
    );
    if (opacity == 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        // In line with the corner of the menu around it.
        const Radius.circular(
          GlassPopoverDefaults.corner - GlassMenuDefaults.padding,
        ),
      ),
      Paint()..color = color.withValues(alpha: color.a * opacity),
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      !identical(oldDelegate.press, press) ||
      oldDelegate.color != color ||
      oldDelegate.selected != selected;
}

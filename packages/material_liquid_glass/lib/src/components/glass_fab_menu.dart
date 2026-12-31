// Ported from GlassFabMenu.kt.
import 'dart:async';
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
import 'shared/sweep_gesture.dart';
import 'shared/text_growth.dart';
import '../widgets/glass_ink.dart';

/// The colors of a [GlassFabMenu].
///
/// Container colors tint the glass, content colors go on top.
@immutable
class GlassFabMenuColors {
  /// Creates a set of FAB menu colors.
  const GlassFabMenuColors({
    required this.fabContainer,
    required this.fabContent,
    required this.closeContainer,
    required this.closeContent,
    required this.itemContainer,
    required this.itemContent,
  });

  /// Tints the closed FAB.
  final Color fabContainer;

  /// The icon on the closed FAB.
  final Color fabContent;

  /// What the FAB's color turns into as it becomes the close button.
  final Color closeContainer;

  /// The icon on the close button.
  final Color closeContent;

  /// Tints the items.
  final Color itemContainer;

  /// The icons and labels of the items.
  final Color itemContent;
}

/// One action in a [GlassFabMenu].
@immutable
class GlassFabMenuItem {
  /// Creates an action.
  const GlassFabMenuItem({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// Goes before the label.
  final Widget icon;

  /// The text on the item, which a screen reader also says.
  final String label;

  /// The menu stays open unless this closes it.
  final VoidCallback onPressed;
}

/// The sizes and timing a [GlassFabMenu] is built from.
abstract final class GlassFabMenuDefaults {
  /// The most items a menu can have, as in Material 3.
  static const int maxItems = 6;

  /// How far the pieces reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 60;

  /// The wait between one item setting off and the next.
  static const Duration stagger = Duration(milliseconds: 40);

  /// The part of closing spent sliding at full size, before the pieces shrink.
  static const double shrinkDelay = 0.35;

  /// The part of closing over which the content fades out, from 0 to 1.
  static const double contentFadeEnd = 0.2;

  /// The space at both ends of an item.
  static const double itemPadding = 24;

  /// The size of an item's icon.
  static const double itemIconSize = 24;

  /// The space between an item's icon and its label.
  static const double itemSpacing = 8;

  /// The size of the close button's icon.
  static const double closeIconSize = 20;

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    ComponentGeometry.fabMenuItemHeight,
  );
}

/// A FAB that opens into a stack of labeled glass actions.
///
/// The items bead out of the FAB while it turns into a close button, travel
/// up, pinch off and unroll. A press can slide from one item to the next, and
/// lifting runs the one under the finger.
///
/// A label that is too long for the width is cut short. The stack doesn't
/// scroll: with too little height the far items are cut off, and debug builds
/// show Flutter's overflow stripes and an error.
///
/// It takes up the space of the open stack, so align it to the bottom end. It
/// can only fit itself to a parent that says how much room there is, such as an
/// [Align] in a [Positioned.fill]. A [Positioned] with just `right` and `bottom`
/// doesn't.
class GlassFabMenu extends StatefulWidget {
  /// Creates a FAB menu. The caller keeps [expanded] and changes it in
  /// [onExpandedChanged].
  const GlassFabMenu({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.items,
    required this.colors,
    this.fabSize = GlassFabSize.medium,
    this.fabIconBuilder,
    this.fabLabel = 'Toggle menu',
    this.closeLabel = 'Close menu',
    this.tintAlpha = 0.75,
    this.travelMergeRadius = GlassFabMenuDefaults.travelMergeRadius,
    this.stagger = GlassFabMenuDefaults.stagger,
    this.expansionStiffness = 50,
    this.appearance,
  });

  /// Whether the menu is open.
  final bool expanded;

  /// Called with what the user asks for with the FAB, the back button or Escape.
  final ValueChanged<bool> onExpandedChanged;

  /// Nearest the FAB first, and no more than
  /// [GlassFabMenuDefaults.maxItems].
  final List<GlassFabMenuItem> items;

  /// The colors of the FAB, the close button and the items.
  final GlassFabMenuColors colors;

  /// The size of the closed FAB.
  final GlassFabSize fabSize;

  /// Builds the FAB's icon for how open the menu is, from 0 to 1. A plus that
  /// turns into a cross, if not given.
  final Widget Function(BuildContext context, double progress)? fabIconBuilder;

  /// What a screen reader says for the FAB, with whether it is open.
  final String fabLabel;

  /// What a screen reader calls the action on the top item that closes the
  /// menu.
  final String closeLabel;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// How far the pieces reach to melt into each other halfway through a move.
  final double travelMergeRadius;

  /// Between one item setting off and the next.
  final Duration stagger;

  /// How stiff the spring that opens and closes it is. Higher is faster.
  final double expansionStiffness;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassFabMenu> createState() => _GlassFabMenuState();
}

class _GlassFabMenuState extends State<GlassFabMenu>
    with TickerProviderStateMixin {
  /// 0 = FAB, 1 = close button.
  late final SpringValue _progress = SpringValue(this, widget.expanded ? 1 : 0);
  late final GlassPress _fab = GlassPress(this);

  /// For each item from the bottom up: 0 = behind the FAB, 1 = in its slot.
  late final List<SpringValue> _expansions = [
    for (var i = 0; i < GlassFabMenuDefaults.maxItems; i++)
      SpringValue(this, widget.expanded ? 1 : 0),
  ];
  late final List<GlassPress> _presses = [
    for (var i = 0; i < GlassFabMenuDefaults.maxItems; i++) GlassPress(this),
  ];

  late final Listenable _motion = Listenable.merge([
    _progress,
    _fab.listenable,
    ..._expansions,
    for (final press in _presses) press.listenable,
  ]);

  final List<Timer> _waiting = [];

  /// Where each piece landed, for a press that slides across the items.
  List<Rect> _placed = const [];
  int _pressed = -1;

  /// The width it was last given. An item's label is cut short to fit.
  double _room = double.infinity;

  int get _count =>
      math.min(widget.items.length, GlassFabMenuDefaults.maxItems);
  final GlobalKey _stackKey = GlobalKey();

  @override
  void didUpdateWidget(GlassFabMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pressed >= _count) _release(tap: false);
    if (widget.expanded != oldWidget.expanded) {
      _move();
      widget.expanded ? _takeFocus() : _giveFocusBack();
    }
  }

  // It has the focus while it is open, so that Escape reaches it.

  final FocusNode _focus = FocusNode(
    debugLabel: 'GlassFabMenu',
    skipTraversal: true,
  );
  final FocusNode _fabFocus = FocusNode(debugLabel: 'GlassFabMenu button');
  FocusNode? _focusBefore;

  void _takeFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // With a keyboard, the button has it already.
      if (!mounted || !widget.expanded || _focus.hasFocus) return;
      if (!GlassEnabled.of(context)) return;
      _focusBefore = FocusManager.instance.primaryFocus;
      _focus.requestFocus();
    });
  }

  void _giveFocusBack() {
    final before = _focusBefore;
    _focusBefore = null;
    // Something else took it in the meantime.
    if (!_focus.hasFocus) return;
    if (!_focus.hasPrimaryFocus) {
      // A keyboard went to an item, which goes away.
      _fabFocus.requestFocus();
    } else if (before != null &&
        before is! FocusScopeNode &&
        before.context != null) {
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

  /// Bottom item first on the way out, top one first on the way in.
  void _move() {
    _cancelWaiting();
    final open = widget.expanded;
    final target = open ? 1.0 : 0.0;
    final spring = GlassSpring(
      damping: open ? 0.75 : 1,
      stiffness: widget.expansionStiffness,
    );
    glideTo(context, _progress, target, spring);
    for (var i = 0; i < _expansions.length; i++) {
      final expansion = _expansions[i];
      final turn = open ? i : math.max(0, _count - 1 - i);
      // Only an item still at its start waits. One caught on the way turns
      // around at once and keeps its speed.
      final atStart = (expansion.value - (1 - target)).abs() < 0.05;
      if (!atStart || turn == 0) {
        glideTo(context, expansion, target, spring);
      } else {
        _waiting.add(
          Timer(widget.stagger * (turn / _progress.speed), () {
            if (mounted) glideTo(context, expansion, target, spring);
          }),
        );
      }
    }
  }

  void _cancelWaiting() {
    for (final timer in _waiting) {
      timer.cancel();
    }
    _waiting.clear();
  }

  @override
  void dispose() {
    _cancelWaiting();
    _progress.dispose();
    _fab.dispose();
    _focus.dispose();
    _fabFocus.dispose();
    for (final expansion in _expansions) {
      expansion.dispose();
    }
    for (final press in _presses) {
      press.dispose();
    }
    super.dispose();
  }

  double _contentOpacity(int index) => unit(
    1 - (1 - _expansions[index].value) / GlassFabMenuDefaults.contentFadeEnd,
  );

  bool _enabled(int index) => widget.expanded && _contentOpacity(index) > 0;

  // Pressing and sliding across the items.

  int _itemAt(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return -1;
    final position = box.globalToLocal(global);
    final count = math.min(_count, _placed.length);
    // The pressed item keeps the press in the gaps around it, so sliding
    // between neighbors doesn't flicker.
    if (_pressed >= 0 && _pressed < count && _enabled(_pressed)) {
      final rect = _placed[_pressed];
      final held = Rect.fromLTRB(
        rect.left,
        rect.top - ComponentGeometry.fabMenuItemGap,
        rect.right,
        rect.bottom + ComponentGeometry.fabMenuItemGap,
      );
      if (held.contains(position)) return _pressed;
    }
    for (var i = 0; i < count; i++) {
      if (_enabled(i) && _placed[i].contains(position)) return i;
    }
    return -1;
  }

  void _slideTo(Offset global) {
    final hit = _itemAt(global);
    if (hit == _pressed) return;
    _release(tap: false);
    if (hit < 0) return;
    _pressed = hit;
    _presses[hit].down();
    HapticFeedback.selectionClick();
  }

  void _release({required bool tap}) {
    final index = _pressed;
    if (index < 0) return;
    _pressed = -1;
    _presses[index].up();
    if (tap && index < _count && _enabled(index)) {
      widget.items[index].onPressed();
    }
  }

  /// How far every piece melts now: as far as the item that melts most.
  ///
  /// The shader joins a pixel by the radius of its nearest shape. With a
  /// radius for each item, the edge breaks where the nearest one changes.
  double get _merge {
    var most = 0.0;
    for (var i = 0; i < _count; i++) {
      final expansion = _expansions[i].value;
      most = math.max(most, unit(4 * expansion * (1 - expansion)));
    }
    return widget.travelMergeRadius * most;
  }

  // The height of an item, from the last build.
  late double _itemHeight;

  GlassShapeSpec _itemSpec(int index) {
    const delay = GlassFabMenuDefaults.shrinkDelay;
    final height = _itemHeight;
    final expansion = _expansions[index].value;
    final collapse = 1 - expansion;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(height / 2, PressShape.corner(height), _presses[index].morph.value),
      ),
      tint: glassTint(widget.colors.itemContainer, widget.tintAlpha),
      scale: 1 - unit((collapse - delay) / (1 - delay)),
      // Melting only on the way, so it pinches off before it lands.
      mergeRadius: _merge,
    );
  }

  GlassShapeSpec _fabSpec() {
    const close = ComponentGeometry.fabMenuCloseSize;
    final progress = _progress.value;
    final settled = unit(progress);
    final size = widget.fabSize;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(
          mix(size.corner, close / 2, progress),
          PressShape.corner(mix(size.containerSize, close, settled)),
          _fab.morph.value,
        ),
      ),
      tint: glassTint(
        Color.lerp(
          widget.colors.fabContainer,
          widget.colors.closeContainer,
          settled,
        )!,
        widget.tintAlpha,
      ),
      mergeRadius: _merge,
    );
  }

  PieceArrangement _arrange(
    BoxConstraints constraints,
    double Function(int index) naturalWidth,
  ) {
    final room = _room = constraints.maxWidth;
    return ComponentGeometry.fabMenu(
      fabSize: widget.fabSize.containerSize,
      progress: _progress.value,
      natural: [
        for (var i = 0; i < _count; i++) math.min(naturalWidth(i), room),
      ],
      expansions: [for (final value in _expansions) value.value],
      itemPress: [for (final press in _presses) press.press.value],
      itemShove: [for (final press in _presses) press.shove.value],
      fabPress: _fab.press.value,
      fabShove: _fab.shove.value,
      open: widget.expanded,
      itemHeight: _itemHeight,
    );
  }

  /// The button as it is going to be, and every item in its slot.
  PieceArrangement _arrangeSettled(
    BoxConstraints constraints,
    double Function(int index) naturalWidth,
  ) {
    final none = List.filled(_count, 0.0);
    return ComponentGeometry.fabMenu(
      fabSize: widget.fabSize.containerSize,
      progress: _progress.target,
      natural: [
        for (var i = 0; i < _count; i++)
          math.min(naturalWidth(i), constraints.maxWidth),
      ],
      expansions: List.filled(_count, 1),
      itemPress: none,
      itemShove: none,
      fabPress: 0,
      fabShove: 0,
      open: widget.expanded,
      itemHeight: _itemHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      final given = widget.items.length;
      if (given <= GlassFabMenuDefaults.maxItems) return true;
      throw FlutterError(
        'GlassFabMenu has $given items, but can show no more than '
        '${GlassFabMenuDefaults.maxItems}.\n'
        'Release builds leave out the rest.',
      );
    }());
    final count = _count;
    _itemHeight =
        ComponentGeometry.fabMenuItemHeight +
        textGrowth(kGlassItemLabelStyle, MediaQuery.textScalerOf(context));
    return PopScope<Object?>(
      canPop: !widget.expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onExpandedChanged(false);
      },
      child: Focus(
        focusNode: _focus,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: GlassUsable(
          when: true,
          child: GlassGroup(
            evensMelt: true,
            appearance: widget.appearance ?? GlassFabMenuDefaults.appearance,
            child: SweepGesture(
              canStart: (global) => _itemAt(global) >= 0,
              onDown: (global) {
                _pressed = _itemAt(global);
                if (_pressed >= 0) _presses[_pressed].down();
              },
              onMove: _slideTo,
              onUp: () => _release(tap: true),
              onCancel: () => _release(tap: false),
              child: SpringLayout(
                key: _stackKey,
                motion: _motion,
                onPlaced: (rects) => _placed = rects,
                // Too tall, the far items run off and the close button stays.
                keepLast: true,
                needs: (arranged, _) =>
                    widget.expanded &&
                        arrived(_progress) &&
                        _expansions.take(count).every(arrived)
                    ? Size(0, arranged.needed.height)
                    : Size.zero,
                overflowHint:
                    'This GlassFabMenu has $count items, which need more height '
                    'than it was given. Use fewer items or give it more height.',
                arrange: _arrange,
                settled: _arrangeSettled,
                children: [
                  for (var i = 0; i < count; i++) _item(i),
                  // Last, so it is on top while the items are behind it.
                  _fabButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int index) {
    final item = widget.items[index];
    final isTop = index == _count - 1;
    return GlassShapeInk(
      builder: (context, ink) => GlassShape(
        spec: () => _itemSpec(index),
        listenable: _motion,
        ink: ink,
        child: ListenableBuilder(
          listenable: _expansions[index],
          builder: (context, child) {
            final enabled = _enabled(index);
            return IgnorePointer(
              ignoring: !enabled,
              child: ExcludeFocus(
                excluding: !enabled,
                child: ExcludeSemantics(
                  excluding: !enabled,
                  child: Opacity(opacity: _contentOpacity(index), child: child),
                ),
              ),
            );
          },
          child: MergeSemantics(
            child: Semantics(
              button: true,
              enabled: GlassEnabled.of(context) ? null : false,
              onTap: item.onPressed,
              // Lets a screen reader close the menu from its far end.
              customSemanticsActions: isTop
                  ? {
                      CustomSemanticsAction(label: widget.closeLabel): () =>
                          widget.onExpandedChanged(false),
                    }
                  : null,
              // Takes the touches for the sweep.
              child: GlassFocusable(
                onActivate: item.onPressed,
                onHover: (inside) => _presses[index].hover(inside: inside),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  child: GlassRoomSpill(
                    room: () => _room,
                    // While the glass is still a circle, the content spills past
                    // its leading edge, faded out.
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: GlassFabMenuDefaults.itemPadding,
                      ),
                      child: GlassContentColor(
                        color: () => widget.colors.itemContent,
                        textStyle: kGlassItemLabelStyle,
                        iconSize: GlassFabMenuDefaults.itemIconSize,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: GlassFabMenuDefaults.itemSpacing,
                          children: [
                            SizedBox.square(
                              dimension: GlassFabMenuDefaults.itemIconSize,
                              child: item.icon,
                            ),
                            Flexible(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                softWrap: false,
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
        ),
      ),
    );
  }

  Widget _fabButton() {
    return GlassShapeInk(
      builder: (context, ink) => GlassPressable(
        press: _fab,
        focusNode: _fabFocus,
        ringCorner: widget.expanded ? null : widget.fabSize.corner,
        onTap: () => widget.onExpandedChanged(!widget.expanded),
        semantics: SemanticsProperties(
          button: true,
          label: widget.fabLabel,
          value: widget.expanded ? 'Expanded' : 'Collapsed',
        ),
        child: GlassShape(
          spec: _fabSpec,
          listenable: _motion,
          ink: ink,
          child: GlassSpill(
            child: ListenableBuilder(
              listenable: _progress,
              builder: (context, _) {
                final progress = _progress.value;
                final settled = unit(progress);
                final size = mix(
                  widget.fabSize.iconSize,
                  GlassFabMenuDefaults.closeIconSize,
                  settled,
                );
                final build = widget.fabIconBuilder;
                return SizedBox.square(
                  dimension: size,
                  child: GlassContentColor(
                    iconSize: size,
                    color: () => Color.lerp(
                      widget.colors.fabContent,
                      widget.colors.closeContent,
                      settled,
                    )!,
                    child: build == null
                        ? GlassAddIcon(progress: progress)
                        : Builder(
                            builder: (context) => build(context, progress),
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

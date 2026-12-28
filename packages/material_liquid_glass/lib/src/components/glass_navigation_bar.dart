import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../engine/glass_engine.dart';
import '../engine/glass_underlay.dart';
import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../model/glass_style.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../shader/glass_program.dart';
import '../widgets/glass_group.dart';
import '../widgets/glass_ink.dart';
import '../widgets/glass_scope.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'glass_search_bar.dart' show GlassSearchIcon;
import 'shared/glass_piece.dart';
import 'shared/glass_search_field.dart';
import 'shared/text_growth.dart';

/// One place a [GlassNavigationBar] goes to.
@immutable
class GlassNavigationItem {
  /// Creates a destination.
  const GlassNavigationItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// The icon. It takes its color and size from the bar.
  final Widget icon;

  /// The icon while it is chosen, such as a filled one. [icon] if not given.
  final Widget? selectedIcon;

  /// The name under the icon, and for a screen reader.
  final String label;
}

/// A round button beside a [GlassNavigationBar], such as for search.
@immutable
class GlassNavigationAction {
  /// Creates a button.
  const GlassNavigationAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon.
  final Widget icon;

  /// What a screen reader says for the button.
  final String label;

  /// Called when the button is tapped.
  final VoidCallback onPressed;
}

/// The search button beside a [GlassNavigationBar], which grows into a text field.
///
/// The bar folds to a circle with the current item to make room. A tap on that
/// circle, the back button or Escape asks to close the field.
@immutable
class GlassNavigationSearch {
  /// Creates a search button. The caller keeps [active] and changes it in
  /// [onActiveChanged].
  const GlassNavigationSearch({
    required this.active,
    required this.onActiveChanged,
    this.icon = const GlassSearchIcon(),
    this.label = 'Search',
    this.hintText = 'Search',
    this.closeLabel = 'Close search',
    this.clearLabel = 'Clear',
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.contextMenuBuilder,
  });

  /// Whether the text field is open.
  final bool active;

  /// Called with what the user asks for by tapping the button, or the bar while
  /// it is folded.
  final ValueChanged<bool> onActiveChanged;

  /// The icon on the button. It stays at the start of the field.
  final Widget icon;

  /// What a screen reader says for the button.
  final String label;

  /// Shown while the field is empty.
  final String hintText;

  /// What a screen reader says for the folded bar, after the current item.
  final String closeLabel;

  /// What a screen reader says for the button that empties the field.
  final String clearLabel;

  /// Holds the text. The bar keeps its own if not given.
  final TextEditingController? controller;

  /// The field's focus. The bar keeps its own if not given.
  final FocusNode? focusNode;

  /// Called with the text whenever it changes.
  final ValueChanged<String>? onChanged;

  /// Called with the text when the user is done, such as with Enter.
  final ValueChanged<String>? onSubmitted;

  /// Builds the menu to cut, copy and paste. There is none if not given.
  final EditableTextContextMenuBuilder? contextMenuBuilder;
}

/// The colors of a [GlassNavigationBar].
@immutable
class GlassNavigationBarColors {
  /// Creates a set of colors.
  const GlassNavigationBarColors({
    required this.container,
    required this.content,
    required this.indicator,
    required this.selectedContent,
  });

  /// Tints the bar and the button beside it.
  final Color container;

  /// The icons and names.
  final Color content;

  /// The mark under the chosen item.
  final Color indicator;

  /// The icon and the name of the chosen item.
  final Color selectedContent;
}

/// The sizes and timing a [GlassNavigationBar] is built from.
abstract final class GlassNavigationBarDefaults {
  /// The height of the bar with text at its normal size.
  static const double height = 64;

  /// The space between the edge of the bar and the mark.
  static const double inset = 4;

  /// The space between the bar and the button beside it.
  static const double gap = 10;

  /// The size of the icons.
  static const double iconSize = 24;

  /// The most an item is wide.
  static const double maxItemWidth = 112;

  /// How much the lens grows past the mark on every side.
  static const double lensGrowth = 10;

  /// How much larger things look in the lens.
  static const double magnification = 1.16;

  /// The style of the names, without a color.
  static const TextStyle labelStyle = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.5,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );

  /// Takes the lens to a finger that starts beside it, and has it stretch with
  /// the finger's speed.
  static const GlassSpring follow = GlassSpring(damping: 0.9, stiffness: 900);

  /// Takes the lens to an item that is touched, or that it was let go near.
  static const GlassSpring settle = GlassSpring(damping: 0.82, stiffness: 260);

  /// Turns the mark into a lens.
  static const GlassSpring lift = GlassSpring(damping: 0.78, stiffness: 620);

  /// Turns the lens back into a mark.
  static const GlassSpring drop = GlassSpring(damping: 0.9, stiffness: 260);

  /// How far the bar and the search field reach to melt into each other halfway
  /// through a move.
  static const double travelMergeRadius = 40;

  /// Has the mark stretch with its speed.
  static const GlassSpring stretch = GlassSpring(damping: 0.5, stiffness: 300);

  /// Has the lens stretch with a finger, whose speed is never even.
  static const GlassSpring dragStretch = GlassSpring(
    damping: 0.6,
    stiffness: 240,
  );

  /// How far a finger slides before the lens goes with it. Less than usual, as
  /// all there is to do here is to slide.
  static const double dragSlop = 6;

  /// Folds the bar up, and opens it.
  static const GlassSpring fold = GlassSpring(damping: 0.82, stiffness: 260);

  /// The furthest the bar stretches after a finger that slides past its end.
  static const double maxPull = 18;

  /// How much the bar grows on every side while a finger is on it.
  static const double swell = 2;

  /// Takes a stretched bar back.
  static const GlassSpring pull = GlassSpring(damping: 0.5, stiffness: 420);

  /// The look of the lens. It bends outward, so the edge of the bar and what is
  /// around it squeeze together along its rim.
  static const GlassAppearance lensAppearance = GlassAppearance(
    bevelWidth: 15,
    extrusion: 8,
    strength: 60,
    aberration: 6,
    blurRadius: 0,
    refractiveIndex: 0.75,
    rimStrength: 1.1,
    rimFloor: 0.25,
    rimFalloff: 1.6,
    shadowColor: Color(0x38000000),
    shadowBlur: 12,
    shadowOffset: Offset(0, 3),
  );
}

/// A floating glass bar at the bottom of a screen, to go between its parts.
///
/// Touch it and the mark rises into a lens of clear glass, which bends the bar and
/// what is on it. It glides to the item under the finger, stretching with its
/// speed, and follows a slide. Let go and it falls on the nearest item.
///
/// With a [search] there is a button beside it that grows into a text field,
/// while the bar folds to a circle. Keep the bar above the keyboard, as in the
/// body of a `Scaffold`.
///
/// Set [minimized] to fold it to a circle with the current item, such as while
/// the user scrolls down. It is as wide as its parent lets it, up to
/// [GlassNavigationBarDefaults.maxItemWidth] for each item.
class GlassNavigationBar extends StatefulWidget {
  /// Creates a bar. The caller keeps [selectedIndex] and changes it in
  /// [onSelected].
  const GlassNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.colors,
    this.action,
    this.search,
    this.showLabels = true,
    this.minimized = false,
    this.onMinimizedChanged,
    this.expandLabel = 'Show navigation',
    this.tintAlpha = 0.75,
    this.appearance,
    this.lensAppearance = GlassNavigationBarDefaults.lensAppearance,
    this.magnification = GlassNavigationBarDefaults.magnification,
  }) : assert(items.length >= 2, 'A navigation bar needs two items or more.'),
       assert(
         action == null || search == null,
         'There is room for an action or a search, not both.',
       );

  /// The places to go, from start to end. Three to five work best.
  final List<GlassNavigationItem> items;

  /// The place in [items] of the current one.
  final int selectedIndex;

  /// Called when another item is tapped or slid onto. Also called with the
  /// current one when it is tapped again, such as to scroll to the top.
  ///
  /// Null turns the bar off.
  final ValueChanged<int>? onSelected;

  /// The colors of the glass, the mark and the content.
  final GlassNavigationBarColors colors;

  /// A button beside the bar.
  final GlassNavigationAction? action;

  /// A search button beside the bar, in place of an [action].
  final GlassNavigationSearch? search;

  /// Whether the names are under the icons. A screen reader says them anyway.
  final bool showLabels;

  /// Whether the bar is folded to a circle.
  final bool minimized;

  /// Called with false when the folded bar is tapped.
  final ValueChanged<bool>? onMinimizedChanged;

  /// What a screen reader says for the folded bar, after the current item.
  final String expandLabel;

  /// The strength of the glass's tint, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  /// The look of the lens.
  final GlassAppearance lensAppearance;

  /// How much larger things look in the lens. 1 is as they are.
  final double magnification;

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<GlassNavigationBar>
    with TickerProviderStateMixin {
  /// Where the lens is, counted in items.
  late final SpringValue _at = SpringValue(
    this,
    widget.selectedIndex.toDouble(),
  )..addListener(_land);

  /// Where the finger is, counted in items.
  double _finger = 0;

  /// How far the lens still is from the finger. It starts where the lens was.
  late final SpringValue _behind = SpringValue.ofFinger(this)
    ..addListener(_follow);

  /// Goes after the finger, for its smooth speed.
  late final SpringValue _trail = SpringValue.ofFinger(this)
    ..addListener(_land);

  /// 0 = a mark, 1 = a lens.
  late final SpringValue _lift = SpringValue(this)..addListener(_land);

  /// How fast it goes, on a spring of its own, so it wobbles after a stop.
  late final SpringValue _stretch = SpringValue(this);

  /// 1 = folded.
  late final SpringValue _fold = SpringValue(this, _isFolded ? 1 : 0);

  /// 1 = the search field is open.
  late final SpringValue _search = SpringValue(this, _searching ? 1 : 0);

  /// How far the bar is stretched, below 0 past its start.
  late final SpringValue _pull = SpringValue(this);
  late final GlassPress _press = GlassPress(this);

  /// Where things under the lens are doesn't depend on the lens, but for the bar
  /// folding.
  late final Listenable _stillMotion = Listenable.merge([_fold, _pull]);
  final GlassUnderlay _underlay = GlassUnderlay();
  late final Listenable _rowMotion = Listenable.merge([_at, _fold, _pull]);
  late final Listenable _motion = Listenable.merge([
    _at,
    _lift,
    _stretch,
    _fold,
    _search,
    _pull,
    _press.listenable,
  ]);

  bool _held = false;
  double _width = 0;
  late double _height;

  @override
  void didUpdateWidget(GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final folded = _isFolded ? 1.0 : 0.0;
    if (folded != _fold.target) {
      glideTo(context, _fold, folded, GlassNavigationBarDefaults.fold);
      // The finger can't choose any more.
      if (_isFolded) _cancel();
    }
    final searching = _searching ? 1.0 : 0.0;
    if (searching != _search.target) {
      glideTo(context, _search, searching, GlassNavigationBarDefaults.fold);
    }
    if (!_held && widget.selectedIndex != _at.target) {
      _goTo(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _at.dispose();
    _behind.dispose();
    _trail.dispose();
    _lift.dispose();
    _stretch.dispose();
    _fold.dispose();
    _search.dispose();
    _pull.dispose();
    _press.dispose();
    super.dispose();
  }

  void _goTo(int index, {double? velocity}) {
    if (_pull.target != 0) {
      glideTo(context, _pull, 0, GlassNavigationBarDefaults.pull);
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _at.jumpTo(index.toDouble());
      _lift.jumpTo(0);
      return;
    }
    _at.animateTo(
      index.toDouble(),
      GlassNavigationBarDefaults.settle,
      // As slow as the rest of the move, or it would shoot far past.
      velocity: velocity == null ? null : velocity * math.min(1, _at.speed),
    );
    _land();
  }

  /// Follows the speed, and lets the lens down once it has arrived.
  void _land() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final moving = _dragging ? _trail : _at;
    final most = _dragging ? 0.18 : 0.26;
    final speed = (moving.velocity.abs() * 0.04 / moving.speed).clamp(
      0.0,
      most,
    );
    if ((speed - _stretch.target).abs() > 0.02 || speed == 0) {
      _stretch.animateTo(
        speed,
        _dragging
            ? GlassNavigationBarDefaults.dragStretch
            : GlassNavigationBarDefaults.stretch,
      );
    }
    // Even a quick tap shows the lens.
    if (_held || _lift.target == 0 || _lift.value < 0.96) return;
    if ((_at.value - _at.target).abs() < 0.08) {
      _lift.animateTo(0, GlassNavigationBarDefaults.drop);
    }
  }

  // Where things go, in the space of the bar, left to right.

  int get _count => widget.items.length;

  double get _folded => _fold.value;

  double get _action => widget.action == null && widget.search == null
      ? 0
      : _height + GlassNavigationBarDefaults.gap;

  double get _openWidth => math.max(
    _height,
    math.min(
      _width - _action,
      _count * GlassNavigationBarDefaults.maxItemWidth +
          2 * GlassNavigationBarDefaults.inset,
    ),
  );

  double get _barWidth =>
      math.max(0, mix(_openWidth + _stretched, _height, _folded));

  /// The bar itself, which gives way to a finger on it.
  Rect get _bar => Rect.fromLTWH(_shift, 0, _barWidth, _height).inflate(
    GlassNavigationBarDefaults.swell *
        math.max(0, _lift.value) *
        (1 - unit(_folded)),
  );

  /// How much wider the bar is for being pulled. The other end comes along a
  /// little.
  double get _stretched => 0.7 * _pull.value.abs() * (1 - unit(_folded));

  /// How far the start of the bar has moved.
  double get _shift =>
      (_pull.value > 0 ? 0.3 : 1) * _pull.value * (1 - unit(_folded));

  /// The button beside the bar, or the search field that it grows into.
  Rect get _side {
    final folded = _height + GlassNavigationBarDefaults.gap;
    final start = mix(
      _openWidth + GlassNavigationBarDefaults.gap,
      folded,
      _search.value,
    );
    return Rect.fromLTRB(
      math.min(start, _openWidth + _action - _height),
      0,
      _openWidth + _action,
      _height,
      // Keeps its distance.
    ).translate(math.max(0, _shift + _stretched), 0);
  }

  /// Zero at both ends of the move, so the pieces are crisp at rest.
  double get _merge {
    final t = unit(_search.value);
    return GlassNavigationBarDefaults.travelMergeRadius * 4 * t * (1 - t);
  }

  /// How much of the lens an item has.
  double _share(int index) => unit(1 - (index - _at.value).abs());

  /// Folding, the other items make way for the current one.
  double _cellWidth(int index) {
    const inset = 2 * GlassNavigationBarDefaults.inset;
    final folded = unit(_folded);
    final whole = mix(
      (_openWidth + _stretched - inset) / _count,
      _height - inset,
      folded,
    );
    return whole * (1 - folded * (1 - _share(index)));
  }

  List<Rect> get _cells {
    var x = GlassNavigationBarDefaults.inset;
    return [
      for (var i = 0; i < _count; i++)
        () {
          final width = _cellWidth(i);
          final cell = Rect.fromLTWH(x, 0, width, _height);
          x += width;
          return cell;
        }(),
    ];
  }

  /// The mark or the lens.
  Rect get _lens {
    final cells = _cells;
    final at = _at.value.clamp(0.0, _count - 1.0);
    final low = at.floor();
    final high = math.min(low + 1, _count - 1);
    final spot = Rect.lerp(cells[low], cells[high], at - low)!;
    // Past the ends it gives a little.
    final over = (_at.value - at) * spot.width * 0.2;
    final lift = math.max(0.0, _lift.value);
    final grow = GlassNavigationBarDefaults.lensGrowth * lift;
    final stretch = math.max(-0.2, _stretch.value) * (1 - unit(_folded));
    final lens = Rect.fromCenter(
      center: spot.center.translate(over, 0),
      width: (spot.width + 2 * grow) * (1 + stretch),
      height:
          (_height - 2 * GlassNavigationBarDefaults.inset + 2 * grow) *
          (1 - 0.4 * stretch),
    );
    // A bounce squashes it against the end of the bar.
    final least = GlassNavigationBarDefaults.inset - grow;
    final most = _barWidth - least;
    return Rect.fromLTRB(
      math.max(lens.left, least),
      lens.top,
      math.min(lens.right, most),
      lens.bottom,
    );
  }

  double _along(Offset finger) {
    final x = Directionality.of(context) == TextDirection.ltr
        ? finger.dx
        : mix(_openWidth, _height, _folded) - finger.dx;
    final cell = (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count;
    return (x - GlassNavigationBarDefaults.inset) / cell - 0.5;
  }

  int _nearest(double at) => at.round().clamp(0, _count - 1);

  bool get _searching => widget.search?.active ?? false;
  bool get _isFolded => widget.minimized || _searching;

  void _unfold() {
    if (_searching) {
      widget.search!.onActiveChanged(false);
    } else {
      widget.onMinimizedChanged?.call(false);
    }
  }

  void _down(Offset finger, {bool drags = false}) {
    if (_isFolded || widget.onSelected == null) return;
    _held = true;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) return;
    _lift.animateTo(1, GlassNavigationBarDefaults.lift);
    if (!drags) {
      final index = _nearest(_along(finger)).toDouble();
      if (index != _at.target) {
        _at.animateTo(index, GlassNavigationBarDefaults.settle);
      }
    }
  }

  void _drag(Offset finger) {
    if (_isFolded || !_held) return;
    final before = _nearest(_finger);
    final along = _along(finger);
    _finger = along.clamp(-0.4, _count - 0.6);
    _pullTo(along);
    if (_nearest(_finger) != before) HapticFeedback.selectionClick();
    _follow();
    glideTo(context, _trail, _finger, GlassNavigationBarDefaults.follow);
  }

  void _dragStart(Offset finger) {
    _down(finger, drags: true);
    if (!_held || _isFolded) return;
    // From here on it is under the finger in the same frame. On a spring it would
    // lag behind.
    _finger = _along(finger).clamp(-0.4, _count - 0.6);
    _dragging = true;
    _trail.jumpTo(_at.value);
    _behind.jumpTo(_at.value - _finger);
    glideTo(context, _behind, 0, GlassNavigationBarDefaults.follow);
    _drag(finger);
  }

  /// Stretches the bar less and less, the further the finger is past its end.
  void _pullTo(double along) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final cell = (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count;
    final past = (along - along.clamp(0.0, _count - 1.0)) * cell;
    if (past == 0 && _pull.value == 0) return;
    const most = GlassNavigationBarDefaults.maxPull;
    _pull.jumpTo(past.sign * most * (1 - math.exp(-past.abs() / 80)));
  }

  bool _isPulled() => _pull.value != 0;

  void _follow() {
    if (_dragging && _held) _at.jumpTo(_finger + _behind.value);
  }

  void _letGo({double velocity = 0}) {
    if (!_held) return;
    _held = false;
    // Where it would end up if it slid on for a moment.
    final next = _nearest(_finger + velocity * 0.09);
    _goTo(next, velocity: velocity == 0 ? null : velocity);
    if (next != widget.selectedIndex) {
      widget.onSelected?.call(next);
      _checkAnswer();
    }
  }

  /// Goes back if the caller has kept the item it had.
  void _checkAnswer() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || _held || _at.target == widget.selectedIndex) return;
        _goTo(widget.selectedIndex);
      })
      ..ensureVisualUpdate();
  }

  void _tap(Offset finger) {
    _held = false;
    if (_isFolded) {
      _unfold();
      return;
    }
    _pick(_nearest(_along(finger)));
  }

  void _pick(int index) {
    if (index != widget.selectedIndex) HapticFeedback.selectionClick();
    // A key or a screen reader has no finger that would have raised it. A click
    // in a browser may come without one, too.
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!still && !_isFolded && (_at.value - index).abs() > 0.5) {
      _lift.animateTo(1, GlassNavigationBarDefaults.lift);
    }
    _goTo(index);
    widget.onSelected?.call(index);
    _checkAnswer();
  }

  void _cancel() {
    if (!_held) return;
    _held = false;
    _goTo(widget.selectedIndex);
  }

  /// The gestures below don't hear of a finger that something else took over.
  void _lifted(PointerEvent _) => scheduleMicrotask(() {
    if (mounted && !_dragging) _cancel();
  });

  /// A drag takes over from the tap that began it.
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    _height =
        GlassNavigationBarDefaults.height +
        (widget.showLabels
            ? textGrowth(GlassNavigationBarDefaults.labelStyle, scaler)
            : 0);
    final action = widget.action;
    final search = widget.search;
    final colors = widget.colors;
    final tint = glassTint(colors.container, widget.tintAlpha);
    final bar = GlassUsable(
      when: widget.onSelected != null,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: scaler,
          gestureSettings: const DeviceGestureSettings(
            touchSlop: GlassNavigationBarDefaults.dragSlop,
          ),
        ),
        child: GlassGroup(
          appearance:
              widget.appearance ?? const GlassAppearance().sizedFor(_height),
          child: SpringLayout(
            motion: _motion,
            arrange: (constraints, _) {
              _width = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : _count * GlassNavigationBarDefaults.maxItemWidth + _action;
              final row = Rect.fromLTWH(_shift, 0, _barWidth, _height);
              return PieceArrangement(Size(_openWidth + _action, _height), [
                _bar,
                if (action != null || search != null) _side,
                if (search != null)
                  Rect.fromLTWH(_side.left, 0, _height, _height),
                row,
                row,
                _lens.translate(_shift, 0),
                row,
              ]);
            },
            children: [
              GlassShape(
                spec: () => GlassShapeSpec(
                  corners: GlassCorners.all(_bar.height / 2),
                  tint: tint,
                  mergeRadius: _merge,
                ),
                listenable: _motion,
              ),
              if (action != null) _actionButton(action, tint),
              if (search != null) ...[
                _searchField(search, tint),
                _searchButton(search),
              ],
              _behindGlass(_row((i) => _item(i, _Part.around))),
              _inLens(),
              _lensGlass(),
              _content(),
            ],
          ),
        ),
      ),
    );
    if (search == null) return bar;
    return PopScope<Object?>(
      canPop: !search.active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) search.onActiveChanged(false);
      },
      child: bar,
    );
  }

  GlassShapeSpec _sideSpec(Color tint) {
    final scale = PressShape.scale(_press.press.value);
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(_height / 2, PressShape.corner(_height), _press.morph.value) /
            scale,
      ),
      tint: tint,
      // Only the button grows. The field is too wide for it.
      scale: mix(scale, 1, unit(_search.value)),
      mergeRadius: _merge,
    );
  }

  /// The button's glass, which grows into the field.
  Widget _searchField(GlassNavigationSearch search, Color tint) {
    final colors = widget.colors;
    return GlassShape(
      listenable: _motion,
      spec: () => _sideSpec(tint),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.escape ||
              !search.active) {
            return KeyEventResult.ignored;
          }
          search.onActiveChanged(false);
          return KeyEventResult.handled;
        },
        child: GlassSearchField(
          open: search.active,
          progress: _search,
          fadeStart: 0.5,
          text: colors.content,
          hint: colors.content.withValues(alpha: colors.content.a * 0.7),
          hintText: search.hintText,
          clearLabel: search.clearLabel,
          textStart: _height - 8,
          textEnd: _height - 12,
          hintEnd: 20,
          controller: search.controller,
          focusNode: search.focusNode,
          onChanged: search.onChanged,
          onSubmitted: search.onSubmitted,
          contextMenuBuilder: search.contextMenuBuilder,
        ),
      ),
    );
  }

  Widget _searchButton(GlassNavigationSearch search) {
    return IgnorePointer(
      ignoring: search.active,
      child: ExcludeSemantics(
        excluding: search.active,
        child: GlassPressable(
          press: _press,
          enabled: !search.active,
          onTap: () => search.onActiveChanged(true),
          semantics: SemanticsProperties(button: true, label: search.label),
          child: _sideIcon(search.icon),
        ),
      ),
    );
  }

  Widget _sideIcon(Widget icon) => Center(
    child: GlassContentFade(
      listenable: _press.press,
      opacity: () => 1,
      scale: () => PressShape.scale(_press.press.value),
      child: GlassContentColor(
        color: () => widget.colors.content,
        iconSize: GlassNavigationBarDefaults.iconSize,
        child: icon,
      ),
    ),
  );

  Widget _actionButton(GlassNavigationAction action, Color tint) {
    return GlassPressable(
      press: _press,
      onTap: action.onPressed,
      semantics: SemanticsProperties(button: true, label: action.label),
      child: GlassShape(
        listenable: _motion,
        spec: () => _sideSpec(tint),
        child: _sideIcon(action.icon),
      ),
    );
  }

  static Widget _behindGlass(Widget row) =>
      IgnorePointer(child: ExcludeSemantics(child: row));

  /// The items as the lens shows them. A browser hands them to the lens alone,
  /// once. Elsewhere they are on the screen, and the lens bends the screen.
  Widget _inLens() {
    return ListenableBuilder(
      listenable: GlassProgram.instance,
      builder: (context, _) {
        final offscreen =
            glassEngineAt(GlassScopeData.of(context)) ==
            GlassEngineKind.capture;
        final part = offscreen ? _Part.shown : _Part.through;
        return GlassUnderContent(
          underlay: _underlay,
          offscreen: offscreen,
          child: _behindGlass(
            _row(
              (i) => _item(i, part),
              motion: offscreen ? _stillMotion : _rowMotion,
            ),
          ),
        );
      },
    );
  }

  /// Clear glass of its own that lies on the bar, and must not melt into it.
  Widget _lensGlass() => GlassTheme(
    style: const GlassStyle.tinted(),
    child: ListenableBuilder(
      listenable: _lift,
      builder: (context, child) {
        final lift = unit(_lift.value);
        final look = widget.lensAppearance;
        return GlassGroup(
          underlay: _underlay,
          // Glass can't fade in, so it bends more and more.
          appearance: look.copyWith(
            strength: look.strength * lift,
            aberration: look.aberration * lift,
            rimStrength: look.rimStrength * lift,
            shadowColor: look.shadowColor.withValues(
              alpha: look.shadowColor.a * lift,
            ),
          ),
          child: child!,
        );
      },
      child: GlassShape(
        key: const ValueKey('lens'),
        listenable: _motion,
        spec: () => GlassShapeSpec(
          corners: GlassCorners.all(_lens.height / 2),
          tint: const Color(0x00000000),
          // The mark covers it until then.
          scale: _lift.value < 0.02 ? 0 : 1,
        ),
      ),
    ),
  );

  /// The color of an item in the lens, where there is no mark under it.
  Color _lensContent(GlassInk? ink) {
    final colors = widget.colors;
    if (ink != null) {
      if (ink.style.takesColor) return ink.mark(colors.indicator);
      if (ink.style.content != GlassContentMode.themed) {
        return ink.content(colors.content);
      }
    }
    final behind = colors.container.computeLuminance() + 0.05;
    for (final color in [colors.indicator, colors.selectedContent]) {
      final light = color.computeLuminance() + 0.05;
      if (math.max(light, behind) / math.min(light, behind) >= 3) {
        return ink?.content(color) ?? color;
      }
    }
    return ink?.content(colors.content) ?? colors.content;
  }

  Widget _content() {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final chosen = _row((i) => _item(i, _Part.marked));
    final gestures = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: (details) => _tap(details.localPosition),
      onTapCancel: () {
        if (!_dragging) _cancel();
      },
      onHorizontalDragDown: (_) => _dragging = false,
      onHorizontalDragStart: (details) {
        _dragStart(details.localPosition);
      },
      onHorizontalDragUpdate: (details) => _drag(details.localPosition),
      onHorizontalDragEnd: (details) {
        _dragging = false;
        final cell =
            (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count;
        final speed = details.velocity.pixelsPerSecond.dx / cell;
        _letGo(velocity: rtl ? -speed : speed);
      },
      onHorizontalDragCancel: () {
        _dragging = false;
        _cancel();
      },
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          GlassInkBuilder(
            builder: (context, mark, _, _) {
              GlassInkScope.of(context)?.isAway = _isPulled;
              return CustomPaint(
                painter: _MarkPainter(this, mark(widget.colors.indicator), rtl),
              );
            },
          ),
          ExcludeSemantics(child: IgnorePointer(child: chosen)),
          // On top, or the ring around the current item would be clipped.
          _row(_target),
        ],
      ),
    );
    // A tap waits to see whether it is one. The lens shouldn't.
    return Listener(
      onPointerDown: (event) => _down(event.localPosition),
      onPointerUp: _lifted,
      onPointerCancel: _lifted,
      child: gestures,
    );
  }

  /// Where the lens is for the item at [index], in that item's own space.
  Rect _lensOver(int index, bool rtl) {
    final cell = _cells[index];
    final lens = _lens;
    final left = rtl ? cell.right - lens.right : lens.left - cell.left;
    return Rect.fromLTWH(left, lens.top, lens.width, lens.height);
  }

  /// The most room an item has.
  double get _room => math.max(
    0,
    (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count - 8,
  );

  Widget _row(Widget Function(int index) item, {Listenable? motion}) {
    return SpringLayout(
      motion: motion ?? _rowMotion,
      arrange: (constraints, _) =>
          PieceArrangement(Size(_barWidth, _height), _cells),
      children: [for (var i = 0; i < _count; i++) item(i)],
    );
  }

  Widget _item(int index, _Part part) {
    final item = widget.items[index];
    final colors = widget.colors;
    final selected = part != _Part.around;
    final lensed = part == _Part.shown || part == _Part.through;
    return GlassRoomSpill(
      // As wide as it is when open, so a name isn't squeezed as it fades.
      room: () => _room,
      child: _LensSlice(
        state: this,
        index: index,
        part: part,
        flipped: Directionality.of(context) == TextDirection.rtl,
        child: Builder(
          builder: (context) {
            final ink = GlassInkScope.of(context);
            return GlassContentColor(
              // Folded, there is no mark under the current item any more.
              listenable: _fold,
              own: lensed,
              color: () => lensed
                  ? _lensContent(ink)
                  : selected
                  ? Color.lerp(
                      colors.selectedContent,
                      colors.content,
                      unit(_folded),
                    )!
                  : colors.content,
              marked: () => selected ? 1 - unit(_folded) : 0,
              textStyle: GlassNavigationBarDefaults.labelStyle,
              iconSize: GlassNavigationBarDefaults.iconSize,
              child: _ItemColumn(
                fold: _fold,
                icon: selected ? item.selectedIcon ?? item.icon : item.icon,
                label: widget.showLabels ? item.label : null,
              ),
            );
          },
        ),
      ),
    );
  }

  /// What a finger, a key or a screen reader finds of an item.
  Widget _target(int index) {
    final item = widget.items[index];
    final usable = widget.onSelected != null && GlassEnabled.of(context);
    final current = index == widget.selectedIndex;
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        enabled: usable ? null : false,
        selected: current,
        label: _isFolded && current
            ? '${item.label}, '
                  '${_searching ? widget.search!.closeLabel : widget.expandLabel}'
            : item.label,
        hidden: _isFolded && !current,
        onTap: usable ? () => _activate(index) : null,
        child: ExcludeSemantics(
          child: GlassFocusable(
            enabled: !_isFolded || current,
            onActivate: () => _activate(index),
            outset: -6,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  void _activate(int index) {
    if (_isFolded) {
      _unfold();
    } else {
      _pick(index);
    }
  }
}

/// An icon over its name. The name goes as the bar folds, and the icon moves to
/// the middle.
class _ItemColumn extends StatelessWidget {
  const _ItemColumn({
    required this.fold,
    required this.icon,
    required this.label,
  });

  final SpringValue fold;
  final Widget icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    final icon = SizedBox.square(
      dimension: GlassNavigationBarDefaults.iconSize,
      child: this.icon,
    );
    if (label == null) return icon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        ListenableBuilder(
          listenable: fold,
          builder: (context, child) {
            final open = 1 - unit(fold.value);
            return ClipRect(
              clipper: open == 1 ? const _NoClip() : null,
              child: Align(
                heightFactor: open,
                child: GlassContentFade(
                  listenable: fold,
                  opacity: () => 2 * unit(1 - fold.value) - 1,
                  child: child!,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _NoClip extends CustomClipper<Rect> {
  const _NoClip();

  @override
  Rect getClip(Size size) => Rect.largest;

  @override
  bool shouldReclip(_NoClip oldClipper) => false;
}

/// The mark under the current item. It clears up as it turns into a lens.
class _MarkPainter extends CustomPainter {
  _MarkPainter(this.state, this.color, this.flipped)
    : super(repaint: state._motion);

  final _GlassNavigationBarState state;
  final Color color;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = 1 - unit(state._lift.value);
    // The folded bar is the mark.
    final open = 1 - unit(state._folded);
    if (opacity * open <= 0) return;
    var lens = state._lens;
    if (flipped) {
      lens = Rect.fromLTRB(
        size.width - lens.right,
        lens.top,
        size.width - lens.left,
        lens.bottom,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(lens, Radius.circular(lens.height / 2)),
      Paint()..color = color.withValues(alpha: color.a * opacity * open),
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.flipped != flipped;
}

/// Which part of an item to paint.
enum _Part {
  /// What the lens or the mark doesn't cover.
  around,

  /// What is on the mark. It goes as the mark turns into a lens.
  marked,

  /// What is under the lens, for a lens that bends what is on the screen.
  through,

  /// All of it, for a lens that is handed a picture.
  shown,
}

/// The part of an item that is in the lens, or the part that is out of it.
///
/// Out of the lens it cuts straight down, a little in from its round ends. Cutting
/// around them would have browsers draw a mask on every frame.
class _LensSlice extends SingleChildRenderObjectWidget {
  const _LensSlice({
    required this.state,
    required this.index,
    required this.part,
    required this.flipped,
    super.child,
  });

  final _GlassNavigationBarState state;
  final int index;
  final _Part part;
  final bool flipped;

  @override
  _RenderLensSlice createRenderObject(BuildContext context) =>
      _RenderLensSlice(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLensSlice renderObject,
  ) => renderObject.update(this);
}

class _RenderLensSlice extends RenderProxyBox {
  _RenderLensSlice(this._widget);

  _LensSlice _widget;
  double _opacity = 1;

  void update(_LensSlice widget) {
    _widget = widget;
    _moved();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widget.state._motion.addListener(_moved);
    _moved();
  }

  @override
  void detach() {
    _widget.state._motion.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    final layered = alwaysNeedsCompositing;
    final state = _widget.state;
    // Folding, the other items fade.
    final lift = unit(state._lift.value);
    final before = _opacity;
    _opacity =
        unit(1 - unit(state._folded) * 2 * (1 - state._share(_widget.index))) *
        switch (_widget.part) {
          _Part.marked => 1 - lift,
          // Under the lens from the first frame that there is one.
          _Part.through => unit(lift * 4),
          _ => 1,
        };
    if (layered != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    if (_widget.part == _Part.shown && _opacity == before) return;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing =>
      child != null && _opacity > 0 && _opacity < 1;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _opacity == 0) return;
    if (_opacity == 1) {
      _paintSlice(context, offset);
    } else {
      context.pushOpacity(offset, (_opacity * 255).round(), _paintSlice);
    }
  }

  void _paintZoomed(
    PaintingContext context,
    Offset offset,
    Offset about,
    double zoom,
  ) {
    if (zoom == 1) {
      super.paint(context, offset);
      return;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.translationValues(about.dx * (1 - zoom), about.dy * (1 - zoom), 0)
        ..scaleByDouble(zoom, zoom, 1, 1),
      super.paint,
    );
  }

  void _paintSlice(PaintingContext context, Offset offset) {
    final _LensSlice(:state, :index, :part, :flipped) = _widget;
    final lift = unit(state._lift.value);
    // This is in the middle of its cell, and can be wider or narrower.
    if (part == _Part.shown) {
      _paintZoomed(
        context,
        offset,
        size.center(Offset.zero),
        state.widget.magnification,
      );
      return;
    }
    final cell = state._cells[index];
    final shift = Offset(
      (size.width - cell.width) / 2,
      (size.height - cell.height) / 2,
    );
    final lens = state._lensOver(index, flipped).shift(shift);
    final slice = Rect.fromLTRB(
      lens.left + 4,
      -size.height,
      math.max(lens.left + 4, lens.right - 4),
      2 * size.height,
    );
    final apart = slice.right <= 0 || slice.left >= size.width;
    if (part != _Part.around) {
      if (apart) return;
      final zoom = mix(1, state.widget.magnification, lift);
      final outline = RRect.fromRectAndRadius(
        lens,
        Radius.circular(lens.height / 2),
      );
      context.pushClipRRect(needsCompositing, offset, lens, outline, (
        context,
        offset,
      ) {
        // About its own middle, as glass right on top of it would show it.
        _paintZoomed(context, offset, size.center(Offset.zero), zoom);
      });
      return;
    }
    if (apart) {
      super.paint(context, offset);
      return;
    }
    // What is left of the lens, and what is right of it.
    for (final rest in [
      Rect.fromLTRB(-size.width, slice.top, slice.left, slice.bottom),
      Rect.fromLTRB(slice.right, slice.top, 2 * size.width, slice.bottom),
    ]) {
      if (rest.right <= 0 || rest.left >= size.width) continue;
      context.pushClipRect(needsCompositing, offset, rest, super.paint);
      // A layer can't be in two places.
      if (needsCompositing) return;
    }
  }
}

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../engine/glass_engine.dart';
import '../engine/glass_underlay.dart';
import '../model/glass_appearance.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import '../model/glass_style.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/lens_machine.dart';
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
import 'shared/lens_motion.dart';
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

  /// The space between the edge of the bar and the first item. The mark reaches
  /// past its item by the rest of it.
  static const double padding = 8;

  /// The most an item is wide.
  static const double maxItemWidth = 96;

  /// How much the lens grows past the mark on every side.
  static const double lensGrowth = LensMachine.outset / 2;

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

  /// How far the bar and the search field reach to melt into each other halfway
  /// through a move.
  static const double travelMergeRadius = 40;

  /// Folds the bar up, and opens it.
  static const GlassSpring fold = GlassSpring(damping: 0.82, stiffness: 260);

  /// The look of the lens.
  static const GlassLensAppearance lensAppearance = GlassLensAppearance();
}

/// A floating glass bar at the bottom of a screen, to go between its parts.
///
/// Touch it and the mark rises into a lens of clear glass, which bends the bar and
/// what is on it. The lens goes after the finger, gets longer as it speeds up and
/// higher as it brakes, and the whole bar grows and leans along. Let go and it falls
/// on the item under the finger. The motion and the optics are those of the tab bar
/// of unzoid's liquid-glass, at its own pace at the usual `GlassMotion` speed.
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
  final GlassLensAppearance lensAppearance;

  /// How much larger things look in the lens. 1 is as they are.
  final double magnification;

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<GlassNavigationBar>
    with TickerProviderStateMixin {
  /// Moves the bar and the lens.
  late final LensMotion _glide = LensMotion(
    this,
    selected: widget.selectedIndex,
  )..addListener(_glided);

  LensMachine get _machine => _glide.machine;

  /// 1 = folded.
  late final SpringValue _fold = SpringValue(this, _isFolded ? 1 : 0);

  /// 1 = the search field is open.
  late final SpringValue _search = SpringValue(this, _searching ? 1 : 0);

  late final GlassPress _press = GlassPress(this);

  /// The lens has a motion of its own, and no [GlassPress].
  late final GlassPressNotice _notice = GlassPressNotice(() => context);

  final GlassUnderlay _underlay = GlassUnderlay();

  /// The items keep their places in the bar, but for it folding.
  late final _Call _rowMotion = _Call();
  late final Listenable _motion = Listenable.merge([
    _glide,
    _fold,
    _search,
    _press.listenable,
  ]);

  double _width = 0;
  late double _height;

  @override
  void initState() {
    super.initState();
    _fold.addListener(_rowMotion.call);
  }

  void _glided() {
    // The current item makes way for the next one.
    if (_fold.value != 0) _rowMotion.call();
  }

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
    if (!_machine.isHeld && widget.selectedIndex != _machine.selected) {
      _goTo(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _glide.dispose();
    _fold.dispose();
    _search.dispose();
    _rowMotion.dispose();
    _press.dispose();
    _notice.end();
    super.dispose();
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Takes the lens to an item. With [raise] it flies there as a lens.
  void _goTo(int index, {bool raise = false}) {
    _glide.tell(
      () => _machine.select(index, raise: raise && !_still),
      still: _still,
    );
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
          2 * GlassNavigationBarDefaults.padding,
    ),
  );

  double get _barWidth => math.max(0, mix(_openWidth, _height, _folded));

  /// Where the bar is, as it grows and leans under a finger. It has none to give
  /// way to while it is folded.
  Rect get _bar {
    final rest = Rect.fromLTWH(0, 0, _barWidth, _height);
    final open = 1 - unit(_folded);
    final bar = _machine.bar;
    if (open == 0 || bar.isEmpty || _openWidth == 0) return rest;
    return Rect.fromLTWH(
      bar.left * open,
      bar.top * open,
      rest.width * mix(1, bar.width / _openWidth, open),
      rest.height * mix(1, bar.height / _height, open),
    );
  }

  /// Moves something from the bar at rest to where the bar is.
  Rect _carried(Rect rect) {
    final bar = _bar;
    final sx = _barWidth == 0 ? 1.0 : bar.width / _barWidth;
    final sy = bar.height / _height;
    return Rect.fromLTWH(
      bar.left + rect.left * sx,
      bar.top + rect.top * sy,
      rect.width * sx,
      rect.height * sy,
    );
  }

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
    ).translate(math.max(0, _bar.right - _barWidth), 0);
  }

  /// Zero at both ends of the move, so the pieces are crisp at rest.
  double get _merge {
    final t = unit(_search.value);
    return GlassNavigationBarDefaults.travelMergeRadius * 4 * t * (1 - t);
  }

  /// Where the lens is, counted in items.
  double get _at {
    const start = GlassNavigationBarDefaults.padding;
    final cell = (_openWidth - 2 * start) / _count;
    return cell <= 0 ? 0 : (_machine.x - start) / cell - 0.5;
  }

  /// How much of the lens an item has.
  double _share(int index) => unit(1 - (index - _at).abs());

  /// The space before the first item.
  double get _start => mix(
    GlassNavigationBarDefaults.padding,
    GlassNavigationBarDefaults.inset,
    unit(_folded),
  );

  /// Folding, the other items make way for the current one.
  double _cellWidth(int index) {
    final folded = unit(_folded);
    final whole = mix(
      (_openWidth - 2 * GlassNavigationBarDefaults.padding) / _count,
      _height - 2 * GlassNavigationBarDefaults.inset,
      folded,
    );
    return math.max(0, whole * (1 - folded * (1 - _share(index))));
  }

  List<Rect> get _cells {
    var x = _start;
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

  /// How much the mark has made way for the lens. It is gone before the lens is
  /// at its strongest, or everything on it would show twice.
  double get _cleared => unit(4 * _machine.progress);

  /// The mark or the lens, in the bar at rest.
  Rect get _lens {
    final cells = _cells;
    final at = _at.clamp(0.0, _count - 1.0);
    final low = at.floor();
    final high = math.min(low + 1, _count - 1);
    final spot = Rect.lerp(cells[low], cells[high], at - low)!;
    // Dragged on past the first or the last item.
    final over = (_at - at) * spot.width;
    final wider = 2 * (_start - GlassNavigationBarDefaults.inset);
    final grown = LensMachine.outset * _machine.expansion;
    return Rect.fromCenter(
      center: spot.center.translate(over + _machine.drift, 0),
      width: (spot.width + wider + grown) * _machine.stretch,
      height:
          (_height - 2 * GlassNavigationBarDefaults.inset + grown) *
          _machine.squash,
    );
  }

  /// Tells the machine where the bar and the marks are when it is open.
  void _measure() {
    const start = GlassNavigationBarDefaults.padding;
    const inset = GlassNavigationBarDefaults.inset;
    final cell = math.max(0.0, (_openWidth - 2 * start) / _count);
    _machine.layout(Size(_openWidth, _height), [
      for (var i = 0; i < _count; i++)
        Rect.fromLTWH(
          start + i * cell - (start - inset),
          inset,
          cell + 2 * (start - inset),
          _height - 2 * inset,
        ),
    ]);
  }

  /// A place on the screen in the space of the open bar, from its start.
  Offset _along(Offset finger) =>
      Directionality.of(context) == TextDirection.ltr
      ? finger
      : Offset(_barWidth - finger.dx, finger.dy);

  bool get _searching => widget.search?.active ?? false;
  bool get _isFolded => widget.minimized || _searching;

  void _unfold() {
    if (_searching) {
      widget.search!.onActiveChanged(false);
    } else {
      widget.onMinimizedChanged?.call(false);
    }
  }

  void _down(Offset finger) {
    if (_isFolded || widget.onSelected == null) return;
    _notice.begin();
    final at = _along(finger);
    final index =
        _machine.hit(at.dx) ?? (at.dx < _openWidth / 2 ? 0 : _count - 1);
    _glide.tell(() => _machine.press(index, at), still: _still);
  }

  void _move(Offset finger) {
    if (!_machine.isHeld) return;
    final before = _machine.highlighted;
    _glide.tell(() => _machine.move(_along(finger)), still: _still);
    if (_machine.highlighted != before) HapticFeedback.selectionClick();
  }

  void _up(bool slid) {
    _notice.end();
    if (_isFolded) {
      if (!slid) _unfold();
      return;
    }
    if (!_machine.isHeld) return;
    final next = _machine.highlighted;
    _glide.tell(() => _machine.release(commit: true), still: _still);
    if (next == widget.selectedIndex) {
      // A tap on the current one counts, such as to scroll to the top.
      if (!slid) widget.onSelected?.call(next);
      return;
    }
    if (!slid) HapticFeedback.selectionClick();
    widget.onSelected?.call(next);
    _checkAnswer();
  }

  /// Goes back if the caller has kept the item it had.
  void _checkAnswer() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted ||
            _machine.isHeld ||
            _machine.selected == widget.selectedIndex) {
          return;
        }
        _goTo(widget.selectedIndex);
      })
      ..ensureVisualUpdate();
  }

  /// Chooses an item without a finger: by key, or by voice. A click in a browser
  /// may come this way, too.
  void _pick(int index) {
    if (index != widget.selectedIndex) HapticFeedback.selectionClick();
    _goTo(index, raise: !_isFolded && index != _machine.selected);
    widget.onSelected?.call(index);
    _checkAnswer();
  }

  void _cancel() {
    _notice.end();
    if (!_machine.isHeld) return;
    _glide.tell(_machine.cancel, still: _still);
  }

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
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: GlassGroup(
          appearance:
              widget.appearance ?? const GlassAppearance().sizedFor(_height),
          child: SpringLayout(
            motion: _motion,
            arrange: (constraints, _) {
              _width = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : _count * GlassNavigationBarDefaults.maxItemWidth + _action;
              _measure();
              final row = Rect.fromLTWH(0, 0, _barWidth, _height);
              return PieceArrangement(Size(_openWidth + _action, _height), [
                _bar,
                if (action != null || search != null) _side,
                if (search != null)
                  Rect.fromLTWH(_side.left, 0, _height, _height),
                row,
                row,
                _carried(_lens),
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
              _aroundLens(),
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

  /// Has the items grow and lean with the bar.
  Widget _carry(Widget row) =>
      Carried(motion: _motion, place: (_) => _bar, child: row);

  static Widget _behindGlass(Widget row) =>
      IgnorePointer(child: ExcludeSemantics(child: row));

  /// The items as the lens shows them. They are handed to the lens alone, which
  /// bends them more than the bar. Without shaders they are on the screen.
  Widget _inLens() => _onEngine((engine) {
    final offscreen = engine.usesShader;
    final part = offscreen ? _Part.shown : _Part.through;
    return _carry(
      GlassUnderContent(
        underlay: _underlay,
        offscreen: offscreen,
        child: _behindGlass(_row((i) => _item(i, part))),
      ),
    );
  });

  /// The items out of the lens.
  Widget _aroundLens() => _onEngine((engine) {
    final part = engine == GlassEngineKind.filter
        ? _Part.outside
        : _Part.around;
    return _carry(_behindGlass(_row((i) => _item(i, part))));
  });

  Widget _onEngine(Widget Function(GlassEngineKind engine) builder) =>
      ListenableBuilder(
        listenable: GlassProgram.instance,
        builder: (context, _) =>
            builder(glassEngineAt(GlassScopeData.of(context))),
      );

  /// How much larger things look in the lens now.
  double get _zoom => 1 + (widget.magnification - 1) * _machine.expansion;

  /// Only tells how far the lens reads and draws past its edge. Its shader has
  /// the rest of its look.
  static const GlassAppearance _lensRoom = GlassAppearance(
    strength: 40,
    aberration: 0,
    blurRadius: 0,
    shadowColor: Color(0xFF000000),
    shadowBlur: 17,
    shadowOffset: Offset.zero,
  );

  /// Clear glass of its own that lies on the bar, and must not melt into it.
  Widget _lensGlass() => GlassTheme(
    style: const GlassStyle.tinted(),
    child: ListenableBuilder(
      listenable: _glide,
      builder: (context, child) {
        return GlassGroup(
          underlay: _underlay,
          lens: GlassLensOptics(
            appearance: widget.lensAppearance,
            // Glass can't fade in, so it bends more and more.
            lift: _machine.progress,
            expansion: _machine.expansion,
            magnification: _zoom,
          ),
          appearance: _lensRoom,
          child: child!,
        );
      },
      child: GlassShape(
        key: const ValueKey('lens'),
        listenable: _motion,
        spec: () => GlassShapeSpec(
          corners: GlassCorners.all(_carried(_lens).height / 2),
          tint: const Color(0x00000000),
          // The mark covers it until then.
          scale: _machine.progress < 0.02 ? 0 : 1,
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
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        LensFingerRecognizer:
            GestureRecognizerFactoryWithHandlers<LensFingerRecognizer>(
              () => LensFingerRecognizer(debugOwner: this),
              (finger) => finger
                ..onDown = _down
                ..onMove = _move
                ..onUp = _up
                ..onLost = _cancel,
            ),
      },
      child: _carry(
        Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            GlassInkBuilder(
              builder: (context, mark, _, _) {
                GlassInkScope.of(context)?.isAway = _isAway;
                return CustomPaint(
                  painter: _MarkPainter(
                    this,
                    mark(widget.colors.indicator),
                    rtl,
                  ),
                );
              },
            ),
            ExcludeSemantics(child: IgnorePointer(child: chosen)),
            // On top, or the ring around the current item would be clipped.
            _row(_target),
          ],
        ),
      ),
    );
  }

  /// Whether the bar isn't where it was laid out.
  bool _isAway() => _bar != Rect.fromLTWH(0, 0, _barWidth, _height);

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
    (_openWidth - 2 * GlassNavigationBarDefaults.padding) / _count - 4,
  );

  Widget _row(Widget Function(int index) item) {
    return SpringLayout(
      motion: _rowMotion,
      arrange: (constraints, _) =>
          PieceArrangement(Size(_barWidth, _height), _cells),
      children: [for (var i = 0; i < _count; i++) item(i)],
    );
  }

  Widget _item(int index, _Part part) {
    final item = widget.items[index];
    final colors = widget.colors;
    final selected = part != _Part.around && part != _Part.outside;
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
    final opacity = 1 - state._cleared;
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

/// Something that others can wait for.
class _Call extends ChangeNotifier {
  void call() => notifyListeners();
}

/// Which part of an item to paint.
enum _Part {
  /// What the lens or the mark doesn't cover.
  around,

  /// The same, cut right along the edge of the lens. For a lens that also sees what
  /// is on the screen, which must not have them twice.
  outside,

  /// What is on the mark. It goes as the mark turns into a lens.
  marked,

  /// What is under the lens, for a lens that only covers it.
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
  double _zoom = 1;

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
    final before = _opacity;
    _zoom = state._zoom;
    _opacity =
        unit(1 - unit(state._folded) * 2 * (1 - state._share(_widget.index))) *
        switch (_widget.part) {
          _Part.marked => 1 - state._cleared,
          _Part.through || _Part.shown => state._cleared,
          _Part.around || _Part.outside => 1,
        };
    if (layered != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    // The lens takes care of the rest.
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
    // This is in the middle of its cell, and can be wider or narrower.
    if (part == _Part.shown) {
      super.paint(context, offset);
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
    // At rest the mark covers it, and there is nothing to cut around.
    final outside = part == _Part.outside && state._machine.progress >= 0.02;
    if (outside && !apart) {
      final around = Rect.fromLTRB(
        -size.width,
        -size.height,
        2 * size.width,
        2 * size.height,
      );
      context.pushClipPath(
        needsCompositing,
        offset,
        around,
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(around)
          ..addRRect(
            RRect.fromRectAndRadius(lens, Radius.circular(lens.height / 2)),
          ),
        super.paint,
      );
      return;
    }
    if (part != _Part.around && part != _Part.outside) {
      if (apart) return;
      final outline = RRect.fromRectAndRadius(
        lens,
        Radius.circular(lens.height / 2),
      );
      context.pushClipRRect(needsCompositing, offset, lens, outline, (
        context,
        offset,
      ) {
        // About its own middle, as glass right on top of it would show it.
        _paintZoomed(context, offset, size.center(Offset.zero), _zoom);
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

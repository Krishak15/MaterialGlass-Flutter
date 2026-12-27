// Ported from GlassMediaControls.kt.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';
import '../widgets/glass_ink.dart';

/// Plain colors, so no version of the Material library is needed here. The
/// Material adapter will fill them in from a color scheme.
@immutable
class GlassMediaControlsColors {
  /// Creates a set of media control colors.
  const GlassMediaControlsColors({
    required this.sideContainer,
    required this.pausedContainer,
    required this.playingContainer,
  });

  /// Tints the replay and forward buttons.
  final Color sideContainer;

  /// Tints the play button while paused.
  final Color pausedContainer;

  /// Tints the play button while playing.
  final Color playingContainer;
}

/// The sizes and timing [GlassMediaControls] is built from.
abstract final class GlassMediaControlsDefaults {
  /// The height of every button.
  static const double height = 96;

  /// The width of the replay and forward buttons.
  static const double sideWidth = 64;

  /// The width of the play button.
  static const double playWidth = 128;

  /// The space between the buttons.
  static const double spacing = 8;

  /// The corners of the replay and forward buttons.
  static const double sideCorner = height / 2;

  /// The play button's corners while paused.
  static const double pausedCorner = height / 2;

  /// The play button's corners while playing.
  static const double playingCorner = 24;

  /// How far the pieces reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 60;

  /// The part of the collapse spent sliding before the sides shrink.
  static const double shrinkDelay = 0.35;

  /// The part of the collapse over which the side icons fade out.
  static const double iconFadeEnd = 0.2;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  static const double tintAlpha = 0.75;

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    height,
  );
}

/// Play and pause between replay and forward, all one glass surface.
///
/// While paused, the side buttons hide behind play. Playing shoots them out,
/// and they melt into play while they travel. A pressed button grows and
/// takes its room from its neighbors, so the total width stays the same.
class GlassMediaControls extends StatefulWidget {
  /// Creates media controls. The caller keeps [playing] and changes it in
  /// [onPlayingChanged].
  const GlassMediaControls({
    super.key,
    required this.playing,
    required this.onPlayingChanged,
    required this.onReplay,
    required this.onForward,
    required this.colors,
    required this.replayIcon,
    required this.playIcon,
    required this.pauseIcon,
    required this.forwardIcon,
    this.appearance,
    this.replayLabel = 'Replay',
    this.playLabel = 'Play',
    this.pauseLabel = 'Pause',
    this.forwardLabel = 'Forward',
  });

  /// Whether something is playing, which brings the side buttons out.
  final bool playing;

  /// Called with what the user asks for by tapping play or pause.
  final ValueChanged<bool> onPlayingChanged;

  /// Called when the replay button is tapped.
  final VoidCallback onReplay;

  /// Called when the forward button is tapped.
  final VoidCallback onForward;

  /// The tints of the buttons. The icons bring their own colors.
  final GlassMediaControlsColors colors;

  /// The icon on the replay button.
  final Widget replayIcon;

  /// The icon on the play button while paused.
  final Widget playIcon;

  /// The icon on the play button while playing.
  final Widget pauseIcon;

  /// The icon on the forward button.
  final Widget forwardIcon;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  /// What a screen reader says for the replay button.
  final String replayLabel;

  /// What a screen reader says for the play button while paused.
  final String playLabel;

  /// What a screen reader says for the play button while playing.
  final String pauseLabel;

  /// What a screen reader says for the forward button.
  final String forwardLabel;

  @override
  State<GlassMediaControls> createState() => _GlassMediaControlsState();
}

class _GlassMediaControlsState extends State<GlassMediaControls>
    with TickerProviderStateMixin {
  late final GlassPress _replay = GlassPress(this);
  late final GlassPress _play = GlassPress(this);
  late final GlassPress _forward = GlassPress(this);

  /// 0 = sides tucked behind play, 1 = out.
  late final SpringValue _expansion = SpringValue(this, widget.playing ? 1 : 0);

  /// 0 = the paused color and corner, 1 = the playing ones.
  late final SpringValue _playing = SpringValue(this, widget.playing ? 1 : 0);
  late final SpringValue _playCorner = SpringValue(
    this,
    _restingPlayCorner(widget.playing),
  );

  late final Listenable _motion = Listenable.merge([
    _replay.listenable,
    _play.listenable,
    _forward.listenable,
    _expansion,
    _playing,
    _playCorner,
  ]);

  static double _restingPlayCorner(bool playing) => playing
      ? GlassMediaControlsDefaults.playingCorner
      : GlassMediaControlsDefaults.pausedCorner;

  @override
  void didUpdateWidget(GlassMediaControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing == oldWidget.playing) return;
    final target = widget.playing ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _expansion.jumpTo(target);
      _playing.jumpTo(target);
      _playCorner.jumpTo(_restingPlayCorner(widget.playing));
      return;
    }
    // Bouncy out, calm in.
    _expansion.animateTo(
      target,
      widget.playing ? GlassSpring.expand : GlassSpring.collapse,
    );
    _playing.animateTo(target, GlassSpring.defaultEffects);
    _playCorner.animateTo(
      _restingPlayCorner(widget.playing),
      GlassSpring.expressiveFastSpatial,
    );
  }

  @override
  void dispose() {
    _replay.dispose();
    _play.dispose();
    _forward.dispose();
    _expansion.dispose();
    _playing.dispose();
    _playCorner.dispose();
    super.dispose();
  }

  double get _collapse => 1 - _expansion.value;

  /// How much the sides have shrunk away.
  double get _shrink {
    const delay = GlassMediaControlsDefaults.shrinkDelay;
    return ((_collapse - delay) / (1 - delay)).clamp(0.0, 1.0);
  }

  double get _sideIconOpacity =>
      (1 - _collapse / GlassMediaControlsDefaults.iconFadeEnd).clamp(0.0, 1.0);

  /// Melting only while traveling: zero at both ends.
  double get _merge =>
      GlassMediaControlsDefaults.travelMergeRadius *
      (4 * _expansion.value * _collapse).clamp(0.0, 1.0);

  static final double _pressedCorner = PressShape.corner(
    GlassMediaControlsDefaults.height,
  );

  static Color _tinted(Color color) =>
      color.withValues(alpha: color.a * GlassMediaControlsDefaults.tintAlpha);

  GlassShapeSpec _sideSpec(GlassPress press) {
    return GlassShapeSpec(
      corners: GlassCorners.all(
        lerpDouble(
          GlassMediaControlsDefaults.sideCorner,
          _pressedCorner,
          press.morph.value,
        )!,
      ),
      tint: _tinted(widget.colors.sideContainer),
      scale: 1 - _shrink,
      mergeRadius: _merge,
    );
  }

  GlassShapeSpec _playSpec() {
    final colors = widget.colors;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        lerpDouble(_playCorner.value, _pressedCorner, _play.morph.value)!,
      ),
      tint: _tinted(
        Color.lerp(
          colors.pausedContainer,
          colors.playingContainer,
          _playing.value.clamp(0.0, 1.0),
        )!,
      ),
      emphasis: _playing.value.clamp(0.0, 1.0),
      mergeRadius: _merge,
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = widget.playing;
    return GlassUsable(
      when: true,
      child: GlassGroup(
        appearance: widget.appearance ?? GlassMediaControlsDefaults.appearance,
        child: _MediaControlsLayout(
          motion: _motion,
          needed: () => arrived(_expansion)
              ? MediaControlsGeometry.resolve(expansion: playing ? 1 : 0)
                    .size
                    .width
              : 0,
          geometry: () => MediaControlsGeometry.resolve(
            expansion: _expansion.value,
            replayPress: _replay.press.value,
            playPress: _play.press.value,
            forwardPress: _forward.press.value,
            replayShove: _replay.shove.value,
            playShove: _play.shove.value,
            forwardShove: _forward.shove.value,
          ),
          children: [
            _button(
              press: _replay,
              spec: () => _sideSpec(_replay),
              enabled: playing,
              label: widget.replayLabel,
              onTap: widget.onReplay,
              child: _side(widget.replayIcon),
            ),
            _button(
              press: _forward,
              spec: () => _sideSpec(_forward),
              enabled: playing,
              label: widget.forwardLabel,
              onTap: widget.onForward,
              child: _side(widget.forwardIcon),
            ),
            // Last, so it gets the touches while the sides hide behind it.
            _button(
              press: _play,
              spec: _playSpec,
              enabled: true,
              label: playing ? widget.pauseLabel : widget.playLabel,
              onTap: () => widget.onPlayingChanged(!playing),
              child: playing ? widget.pauseIcon : widget.playIcon,
            ),
          ],
        ),
      ),
    );
  }

  Widget _side(Widget icon) {
    return ListenableBuilder(
      listenable: _expansion,
      builder: (context, child) =>
          Opacity(opacity: _sideIconOpacity, child: child),
      child: icon,
    );
  }

  Widget _button({
    required GlassPress press,
    required ValueGetter<GlassShapeSpec> spec,
    required bool enabled,
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) {
    // No ripple: the glass itself shows the press.
    return ExcludeSemantics(
      excluding: !enabled,
      child: Semantics(
        button: true,
        enabled: GlassEnabled.of(context) ? null : false,
        label: label,
        child: GlassFocusable(
          corner: GlassMediaControlsDefaults.playingCorner,
          enabled: enabled,
          onActivate: () {
            press
              ..down()
              ..up();
            onTap();
          },
          onHover: (inside) => press.hover(inside: inside),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => press.down() : null,
            onTapUp: enabled ? (_) => press.up() : null,
            onTapCancel: enabled ? press.up : null,
            onTap: enabled ? onTap : null,
            child: GlassShape(
              spec: spec,
              listenable: _motion,
              child: GlassContentTint(child: Center(child: child)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the three buttons go. Pure math, so it can be tested alone.
@immutable
class MediaControlsGeometry {
  /// Creates a layout from finished places.
  const MediaControlsGeometry({
    required this.size,
    required this.replay,
    required this.play,
    required this.forward,
  });

  /// Places the buttons, left to right.
  ///
  /// A pressed button grows by its press. Its neighbors give up the room with
  /// its slower shove, and until that catches up the growth eats the gap.
  factory MediaControlsGeometry.resolve({
    required double expansion,
    double replayPress = 0,
    double playPress = 0,
    double forwardPress = 0,
    double replayShove = 0,
    double playShove = 0,
    double forwardShove = 0,
  }) {
    const height = GlassMediaControlsDefaults.height;
    const side = GlassMediaControlsDefaults.sideWidth;
    const spacing = GlassMediaControlsDefaults.spacing;
    final growth = PressShape.growth(side);
    final playGrowth = PressShape.growth(GlassMediaControlsDefaults.playWidth);
    // Only presses take room. Shoves may dip below zero: that is the
    // neighbors bouncing back.
    final r = math.max(0.0, replayPress);
    final p = math.max(0.0, playPress);
    final f = math.max(0.0, forwardPress);

    final replayWidth = side + r * growth - playShove * playGrowth / 2;
    final forwardWidth = side + f * growth - playShove * playGrowth / 2;
    final playWidth = math.max(
      0.0,
      GlassMediaControlsDefaults.playWidth +
          p * playGrowth -
          (replayShove + forwardShove) * growth,
    );
    final playGap = (p - playShove) * playGrowth / 2;
    final leftGap = spacing - (r - replayShove) * growth - playGap;
    final rightGap = spacing - (f - forwardShove) * growth - playGap;

    // Tucked, each side sits just inside play's matching edge.
    final e = math.max(0.0, expansion);
    final playX = e * (replayWidth + leftGap);
    final forwardX =
        playX + playWidth - forwardWidth + e * (forwardWidth + rightGap);

    Rect place(double x, double width, double press) {
      final h = height * PressShape.scale(press);
      return Rect.fromLTWH(x, (height - h) / 2, math.max(0, width), h);
    }

    return MediaControlsGeometry(
      size: Size(math.max(playX + playWidth, forwardX + forwardWidth), height),
      replay: place(0, replayWidth, r),
      play: place(playX, playWidth, p),
      forward: place(forwardX, forwardWidth, f),
    );
  }

  /// The size of all three together.
  final Size size;

  /// Where the replay button goes.
  final Rect replay;

  /// Where the play button goes.
  final Rect play;

  /// Where the forward button goes.
  final Rect forward;
}

/// Lays the buttons out from springs, without rebuilding any widget.
class _MediaControlsLayout extends MultiChildRenderObjectWidget {
  const _MediaControlsLayout({
    required this.motion,
    required this.needed,
    required this.geometry,
    required super.children,
  });

  final Listenable motion;

  /// How wide it is once nothing moves. 0 while it opens or closes.
  final ValueGetter<double> needed;
  final ValueGetter<MediaControlsGeometry> geometry;

  @override
  _RenderMediaControls createRenderObject(BuildContext context) =>
      _RenderMediaControls(motion, geometry, Directionality.of(context))
        ..needed = needed;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMediaControls renderObject,
  ) {
    renderObject
      ..needed = needed
      ..update(motion, geometry, Directionality.of(context));
  }
}

class _MediaControlsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMediaControls extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MediaControlsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MediaControlsParentData>,
        DebugOverflowIndicatorMixin,
        RoomCheck {
  _RenderMediaControls(this._motion, this._geometry, this._textDirection);

  Listenable _motion;
  ValueGetter<MediaControlsGeometry> _geometry;
  TextDirection _textDirection;

  // Set along with [update], which lays out again.
  ValueGetter<double> needed = () => 0;
  double _needed = 0;

  void update(
    Listenable motion,
    ValueGetter<MediaControlsGeometry> geometry,
    TextDirection textDirection,
  ) {
    if (!identical(motion, _motion)) {
      if (attached) _motion.removeListener(markNeedsLayout);
      _motion = motion;
      if (attached) _motion.addListener(markNeedsLayout);
    }
    _geometry = geometry;
    _textDirection = textDirection;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MediaControlsParentData) {
      child.parentData = _MediaControlsParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _motion.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _geometry().size.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _geometry().size.width;

  @override
  double computeMinIntrinsicHeight(double width) => _geometry().size.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _geometry().size.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_geometry().size);

  @override
  void performLayout() {
    final geometry = _geometry();
    size = constraints.constrain(geometry.size);
    _needed = geometry.size.width <= constraints.maxWidth ? 0 : needed();
    // Replay, forward, play: the order they are built in.
    final rects = [geometry.replay, geometry.forward, geometry.play];
    var child = firstChild;
    for (final rect in rects) {
      if (child == null) return;
      final data = child.parentData! as _MediaControlsParentData;
      child.layout(BoxConstraints.tight(rect.size));
      data.offset = _textDirection == TextDirection.ltr
          ? rect.topLeft
          : Offset(size.width - rect.right, rect.top);
      child = data.nextSibling;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    assert(() {
      debugPaintNoRoom(
        context,
        offset,
        Size(_needed, 0),
        'GlassMediaControls needs ${_needed.round()} of width here.',
        fromRight: _textDirection == TextDirection.rtl,
      );
      return true;
    }());
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

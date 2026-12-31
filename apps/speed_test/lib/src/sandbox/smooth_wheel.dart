import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Lets a mouse wheel or a trackpad move what is scrolled smoothly, as a finger
/// does, in place of one jump per step.
///
/// Goes around the scroll view that has the [controller].
class SmoothWheel extends StatefulWidget {
  const SmoothWheel({
    super.key,
    this.pages = false,
    required this.controller,
    required this.child,
  });

  /// Whether it is a [PageView], which then turns to the next page.
  final bool pages;

  final ScrollController controller;
  final Widget child;

  @override
  State<SmoothWheel> createState() => _SmoothWheelState();
}

class _SmoothWheelState extends State<SmoothWheel>
    with SingleTickerProviderStateMixin {
  /// A longer pause than this ends a turn of the wheel.
  static const Duration _pause = Duration(milliseconds: 140);

  /// How fast it follows: this much of the way a second.
  static const double _speed = 16;

  late final Ticker _ticker = createTicker(_tick);
  Drag? _drag;
  double _left = 0;
  Duration _before = Duration.zero;

  Duration _lastEvent = Duration.zero;

  /// Seconds without the wheel.
  double _quiet = 0;
  double _way = 0;
  double _lastStep = 0;
  double _strongest = 0;

  /// The page that this turn started on. It goes no further than the next.
  int _from = 0;

  /// What a trackpad still sends after a swipe is over.
  bool _ignoresRest = false;

  @override
  void dispose() {
    _ticker.dispose();
    _drag?.cancel();
    super.dispose();
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final position = widget.controller.position;
    final step = event.scrollDelta.dy;
    final paused = event.timeStamp - _lastEvent > _pause;
    // Nowhere to go: the page around this scrolls.
    if (paused &&
        _drag == null &&
        (step > 0
            ? position.pixels >= position.maxScrollExtent
            : position.pixels <= position.minScrollExtent)) {
      return;
    }
    if (step == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _move(position, step, event.timeStamp, paused: paused),
    );
  }

  void _move(
    ScrollPosition position,
    double step,
    Duration time, {
    required bool paused,
  }) {
    final size = step.abs();
    // Stronger again, so a new swipe.
    final stronger = size > _lastStep * 1.5 + 4;
    _lastEvent = time;
    _quiet = 0;
    _lastStep = size;
    // What a trackpad sends by itself gets weaker, and a mouse wheel doesn't.
    if (paused || stronger || size >= _strongest * 0.9) _ignoresRest = false;
    if (_ignoresRest) return;
    _way = step;
    if (_drag == null) {
      _strongest = 0;
      if (widget.pages) {
        _from = (position.pixels / position.viewportDimension).round();
      }
      _left = 0;
      _drag = position.drag(DragStartDetails(), () => _drag = null);
      _before = Duration.zero;
      _ticker
        ..stop()
        ..start();
    }
    _strongest = math.max(_strongest, size);
    var first = position.minScrollExtent;
    var last = position.maxScrollExtent;
    if (widget.pages) {
      final page = position.viewportDimension;
      first = math.max(first, (_from - 1) * page);
      last = math.min(last, (_from + 1) * page);
      if (position.pixels + _left + step case final end
          when end <= first || end >= last) {
        _ignoresRest = true;
      }
    }
    _left = (_left + step).clamp(
      math.min(0, first - position.pixels),
      math.max(0, last - position.pixels),
    );
    // A swipe that runs out would creep on for a second.
    if (widget.pages && _strongest > 12 && size < _strongest * 0.25) {
      _ignoresRest = true;
    }
  }

  void _tick(Duration now) {
    final drag = _drag;
    if (drag == null) return _ticker.stop();
    final seconds = (now - _before).inMicroseconds / 1e6;
    _before = now;
    _quiet += seconds;
    final step = _left * (1 - math.exp(-_speed * seconds));
    _left -= step;
    if (step != 0) {
      drag.update(
        DragUpdateDetails(
          globalPosition: Offset.zero,
          delta: Offset(0, -step),
          primaryDelta: -step,
        ),
      );
    }
    final over = _ignoresRest || _quiet > _pause.inMicroseconds / 1e6;
    if (over && _left.abs() < (widget.pages ? 24 : 0.5)) _end(drag);
  }

  void _end(Drag drag) {
    _ticker.stop();
    _drag = null;
    _ignoresRest = widget.pages;
    var velocity = 0.0;
    if (widget.pages) {
      final position = widget.controller.position;
      final page = position.pixels / position.viewportDimension;
      final away = page - page.round();
      // Which way it went, unless it is about there.
      if (away.abs() > 0.06) velocity = _way > 0 ? -400 : 400;
    }
    drag.end(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: Offset(0, velocity)),
        primaryVelocity: velocity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      // On top, so that it hears the wheel before the scroll view does. Around the
      // content it would hear nothing while that moves.
      Listener(
        behavior: HitTestBehavior.translucent,
        onPointerSignal: _onSignal,
      ),
    ],
  );
}

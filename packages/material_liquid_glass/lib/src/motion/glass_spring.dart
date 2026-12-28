import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

import 'glass_motion.dart';

/// A spring given the way Compose gives it: a damping ratio and a stiffness,
/// with a mass of 1.
@immutable
class GlassSpring {
  /// Creates a spring.
  const GlassSpring({required this.damping, required this.stiffness});

  /// How fast it stops swinging. Below 1 it bounces, from 1 it doesn't.
  final double damping;

  /// How hard it pulls. Higher is faster.
  final double stiffness;

  // Material 3's expressive motion scheme.

  /// Material 3 Expressive's fast spring for things that move. It bounces.
  static const expressiveFastSpatial = GlassSpring(
    damping: 0.6,
    stiffness: 800,
  );

  /// Material 3 Expressive's slow spring for things that move.
  static const expressiveSlowSpatial = GlassSpring(
    damping: 0.8,
    stiffness: 200,
  );

  /// Material 3's spring for color and opacity, without a bounce.
  static const defaultEffects = GlassSpring(damping: 1, stiffness: 1600);

  // The original's own springs.

  /// Pushes the neighbors of a pressed piece away.
  static const shove = GlassSpring(damping: 0.45, stiffness: 60);

  /// Shoots pieces out.
  static const expand = GlassSpring(damping: 0.75, stiffness: 50);

  /// Pulls pieces back in, without a bounce.
  static const collapse = GlassSpring(damping: 1, stiffness: 50);

  /// The same move, [speed] times as fast.
  GlassSpring at(double speed) => speed == 1
      ? this
      : GlassSpring(damping: damping, stiffness: stiffness * speed * speed);

  /// This spring in the form Flutter's physics take.
  SpringDescription get description => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: stiffness,
    ratio: damping,
  );
}

/// One value on a spring. Changing its target keeps its velocity.
class SpringValue extends ChangeNotifier {
  /// Creates a value that rests at [initial].
  ///
  /// If the ticker provider is a widget's state, it follows the [GlassMotion] above that.
  SpringValue(TickerProvider vsync, [double initial = 0])
    : this._(vsync, initial, GlassMotion.defaultSpeed);

  /// Creates a value for glass that opens up, which rests at [initial].
  ///
  /// It takes its time, at [GlassMotion.flowingSpeed], unless a [GlassMotion]
  /// says otherwise.
  SpringValue.flowing(TickerProvider vsync, [double initial = 0])
    : this._(vsync, initial, GlassMotion.flowingSpeed);

  /// Creates a value that a finger holds or throws, which rests at [initial].
  ///
  /// It keeps to the pace of the finger, whatever the [GlassMotion] says.
  SpringValue.ofFinger(TickerProvider vsync, [double initial = 0])
    : this._(vsync, initial, null);

  SpringValue._(this._vsync, double initial, this._usualSpeed)
    : _controller = AnimationController.unbounded(
        vsync: _vsync,
        value: initial,
      ),
      _target = initial {
    _controller.addListener(notifyListeners);
  }

  /// The original's visibility threshold, so the tail doesn't snap.
  static const Tolerance _tolerance = Tolerance(
    distance: 0.0001,
    velocity: 0.001,
  );

  final TickerProvider _vsync;

  /// How fast it goes if nothing says otherwise. Null if a finger says so.
  final double? _usualSpeed;
  final AnimationController _controller;
  double _target;

  /// Where the value is now. A bounce can take it past [target].
  double get value => _controller.value;

  /// Where the value is going.
  double get target => _target;

  /// How fast the value is moving, per second.
  double get velocity => _controller.velocity;

  /// How fast its moves go. 1 is as their springs say.
  double get speed => switch (_usualSpeed) {
    null => 1,
    final usual => GlassMotion.speedFor(_vsync, usual: usual),
  };

  /// Whether the value is still moving.
  bool get isAnimating => _controller.isAnimating;

  /// Moves toward [target] on [spring], starting at the current speed, or at
  /// [velocity] per second, such as that of a finger letting go.
  void animateTo(double target, GlassSpring spring, {double? velocity}) {
    if (target == _target &&
        !_controller.isAnimating &&
        value == target &&
        (velocity ?? 0) == 0) {
      return;
    }
    _target = target;
    _controller.animateWith(
      SpringSimulation(
        spring.at(speed).description,
        _controller.value,
        target,
        velocity ?? _controller.velocity,
        snapToEnd: true,
        tolerance: _tolerance,
      ),
    );
  }

  /// Goes to [value] at once. For reduced motion and for tests.
  void jumpTo(double value) {
    _target = value;
    _controller.stop();
    _controller.value = value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

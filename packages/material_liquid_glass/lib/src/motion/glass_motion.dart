import 'package:flutter/widgets.dart';

/// Sets how fast the glass below it moves.
///
/// Every glass component follows it, so one of these over an app changes them
/// all, and one around a component only that. The motion keeps its shape: it
/// bounces as far as before, just sooner or later. What a finger holds or throws
/// keeps to the pace of the finger.
class GlassMotion extends InheritedWidget {
  /// Has the glass in [child] move at [speed].
  const GlassMotion({super.key, required this.speed, required super.child})
    : assert(speed > 0, 'The speed has to be more than 0.');

  /// The speed where no [GlassMotion] says otherwise. Buttons, bars and whatever
  /// else answers a finger go at it.
  static const double defaultSpeed = 1;

  /// The speed of glass that opens up, where no [GlassMotion] says otherwise. It
  /// is slow enough to watch the glass flow.
  ///
  /// This is how popovers, menus, morphs, petal wheels and radial menus open and
  /// close. A press on one still goes at [defaultSpeed].
  static const double flowingSpeed = 0.75;

  /// 1 is as the springs of the components say, 2 is twice as fast and 0.5 half
  /// as fast. It goes for all of them, [flowingSpeed] or not.
  final double speed;

  /// The speed at [context]. [usual] if nothing says otherwise.
  static double speedOf(BuildContext context, {double usual = defaultSpeed}) =>
      context.dependOnInheritedWidgetOfExactType<GlassMotion>()?.speed ?? usual;

  /// The speed for something that [vsync] drives, if that is a widget's state.
  /// [usual] if nothing says otherwise.
  ///
  /// It asks when a move starts, so it doesn't need to depend on it.
  static double speedFor(TickerProvider vsync, {double usual = defaultSpeed}) {
    final Object state = vsync;
    if (state is! State || !state.mounted) return usual;
    final context = state.context;
    var active = true;
    assert(() {
      // A press can end while its widget is being taken away.
      active = (context as Element).debugIsActive;
      return true;
    }());
    if (!active) return usual;
    return context.getInheritedWidgetOfExactType<GlassMotion>()?.speed ?? usual;
  }

  @override
  bool updateShouldNotify(GlassMotion oldWidget) => speed != oldWidget.speed;
}

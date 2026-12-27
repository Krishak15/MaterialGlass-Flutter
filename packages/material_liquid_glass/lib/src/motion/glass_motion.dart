import 'package:flutter/widgets.dart';

/// Sets how fast the glass below it moves.
///
/// Every glass component follows it, so one of these over an app changes them
/// all, and one around a component only that. The motion keeps its shape: it
/// bounces as far as before, just sooner or later.
class GlassMotion extends InheritedWidget {
  /// Has the glass in [child] move at [speed].
  const GlassMotion({super.key, required this.speed, required super.child})
    : assert(speed > 0, 'The speed has to be more than 0.');

  /// 1 is as designed, 2 is twice as fast and 0.5 half as fast.
  final double speed;

  /// The speed at [context]. 1 if nothing says otherwise.
  static double speedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassMotion>()?.speed ?? 1;

  /// The speed for something that [vsync] drives, if that is a widget's state.
  ///
  /// It asks when a move starts, so it doesn't need to depend on it.
  static double speedFor(TickerProvider vsync) {
    final Object state = vsync;
    if (state is! State || !state.mounted) return 1;
    final context = state.context;
    var active = true;
    assert(() {
      // A press can end while its widget is being taken away.
      active = (context as Element).debugIsActive;
      return true;
    }());
    if (!active) return 1;
    return context.getInheritedWidgetOfExactType<GlassMotion>()?.speed ?? 1;
  }

  @override
  bool updateShouldNotify(GlassMotion oldWidget) => speed != oldWidget.speed;
}

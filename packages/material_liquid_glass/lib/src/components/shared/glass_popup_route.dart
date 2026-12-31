// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../motion/glass_motion.dart';
import 'glass_flow.dart';

/// Shows glass over the whole screen. The glass moves on its own springs, and
/// the route only waits for it.
class GlassPopupRoute<T> extends PopupRoute<T> {
  GlassPopupRoute({
    required BuildContext context,
    required this.builder,
    required this.dismissible,
    required this.closeLabel,
    required this.dim,
    required this.dimBlur,
  }) : _around = glassSurroundings(context),
       _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false,
       _pace =
           context.getInheritedWidgetOfExactType<GlassMotion>()?.speed ??
           GlassMotion.flowingSpeed,
       super(settings: const RouteSettings(name: 'GlassPopupRoute'));

  final Widget Function(Widget child) _around;
  final bool _still;
  final double _pace;

  /// Gets whether it is open.
  final Widget Function(BuildContext context, bool open) builder;
  final bool dismissible;
  final String closeLabel;
  final Color dim;
  final double dimBlur;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => dismissible;

  @override
  String? get barrierLabel => dismissible ? closeLabel : null;

  Duration _time(int milliseconds) => _still
      ? Duration.zero
      : Duration(milliseconds: milliseconds) * (1 / _pace);

  @override
  Duration get transitionDuration => _time(280);

  // As long as the springs need to go back in.
  @override
  Duration get reverseTransitionDuration => _time(480);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _around(
    PopScope<Object?>(
      canPop: dismissible,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(child: _dimmed(animation)),
          AnimatedBuilder(
            animation: animation,
            builder: (context, _) =>
                builder(context, animation.isForwardOrCompleted),
          ),
        ],
      ),
    ),
  );

  Widget _dimmed(Animation<double> animation) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOut,
      // Gone before the glass is.
      reverseCurve: const Interval(0.35, 1, curve: Curves.easeIn),
    );
    final color = FadeTransition(
      opacity: fade,
      child: ColoredBox(color: dim, child: const SizedBox.expand()),
    );
    if (dimBlur <= 0) return color;
    return AnimatedBuilder(
      animation: fade,
      builder: (context, child) {
        final sigma = dimBlur * fade.value;
        return BackdropFilter(
          enabled: sigma > 0.1,
          filter: ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.clamp,
          ),
          child: child,
        );
      },
      child: color,
    );
  }
}

/// Where the widget of [context] is on the screen of [navigator], or null.
Rect? placeOf(BuildContext? context, NavigatorState navigator) {
  final box = context?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  final screen = navigator.context.findRenderObject();
  return MatrixUtils.transformRect(
    box.getTransformTo(screen),
    Offset.zero & box.size,
  );
}

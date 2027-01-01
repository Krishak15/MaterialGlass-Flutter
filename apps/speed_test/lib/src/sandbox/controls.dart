import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'palette.dart';

const TextStyle _label = TextStyle(
  fontSize: 14,
  height: 1.4,
  fontWeight: FontWeight.w400,
  decoration: TextDecoration.none,
);

/// A control that something other than Flutter can show, such as a web page.
abstract interface class PortableControl {
  /// What it takes to show it, in types that JSON has.
  Map<String, Object?> toJson();

  /// Takes what the user picked: a number for a choice, an action or a slider, a
  /// bool for a switch, or what was typed.
  void pick(Object value);
}

/// A titled block of controls.
class ControlSection extends StatelessWidget {
  const ControlSection({
    super.key,
    required this.title,
    this.action,
    required this.children,
  });

  final String title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: _label.copyWith(
                      color: palette.primary.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?action,
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// One choice out of a few.
class ChipsControl<T> extends StatelessWidget implements PortableControl {
  const ChipsControl({
    super.key,
    this.title,
    required this.options,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final String? title;
  final List<T> options;
  final T value;
  final String Function(T option) label;
  final ValueChanged<T> onChanged;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'choice',
    'title': title,
    'options': [for (final option in options) label(option)],
    'value': options.indexOf(value),
  };

  @override
  void pick(Object value) => onChanged(options[(value as num).round()]);

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    final title = this.title;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                title,
                style: _label.copyWith(color: palette.onSurface),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                SandboxChip(
                  label: label(option),
                  selected: option == value,
                  onTap: () => onChanged(option),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class SandboxChip extends StatelessWidget {
  const SandboxChip({
    super.key,
    required this.label,
    this.selected = false,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    final colors = palette.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? colors.accent : palette.surfaceHigh,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            label,
            style: _label.copyWith(
              color: selected ? colors.onAccent : palette.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// A number between [min] and [max].
class SliderControl extends StatelessWidget implements PortableControl {
  const SliderControl({
    super.key,
    required this.title,
    required this.value,
    this.min = 0,
    required this.max,
    this.unit = '',
    this.decimals = 0,
    this.scale = 1,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final String unit;
  final int decimals;

  /// Multiplies the number shown, as for a percentage.
  final double scale;

  final ValueChanged<double> onChanged;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'slider',
    'title': title,
    'min': min,
    'max': max,
    'value': value,
    'shown': _shown(value),
  };

  @override
  void pick(Object value) =>
      onChanged((value as num).toDouble().clamp(min, max));

  String _shown(double value) =>
      '${(value * scale).toStringAsFixed(decimals)}$unit';

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    final step = (max - min) / 20;
    final up = math.min(max, value + step);
    final down = math.max(min, value - step);
    return Semantics(
      container: true,
      slider: true,
      label: title,
      value: _shown(value),
      increasedValue: _shown(up),
      decreasedValue: _shown(down),
      onIncrease: () => onChanged(up),
      onDecrease: () => onChanged(down),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: _label.copyWith(color: palette.onSurface),
                    ),
                  ),
                  Text(
                    _shown(value),
                    style: _label.copyWith(color: palette.onSurfaceVariant),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  void pick(Offset local) {
                    final at =
                        (local.dx - _SliderPainter.inset) /
                        math.max(1, width - 2 * _SliderPainter.inset);
                    onChanged(min + (max - min) * at.clamp(0.0, 1.0));
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) => pick(details.localPosition),
                    onHorizontalDragUpdate: (details) =>
                        pick(details.localPosition),
                    child: CustomPaint(
                      size: Size(width, 36),
                      painter: _SliderPainter(
                        at: ((value - min) / (max - min)).clamp(0.0, 1.0),
                        track: palette.surfaceHigh,
                        active: palette.primary.accent,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter({
    required this.at,
    required this.track,
    required this.active,
  });

  static const double inset = 10;

  final double at;
  final Color track;
  final Color active;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final start = Offset(inset, middle);
    final end = Offset(size.width - inset, middle);
    final thumb = Offset(inset + (size.width - 2 * inset) * at, middle);
    final line = Paint()
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(start, end, line..color = track)
      ..drawLine(start, thumb, line..color = active)
      ..drawCircle(thumb, inset, Paint()..color = active);
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.at != at ||
      oldDelegate.track != track ||
      oldDelegate.active != active;
}

class SwitchControl extends StatelessWidget implements PortableControl {
  const SwitchControl({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.color,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// The color of the title.
  final Color? color;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'switch',
    'title': title,
    'value': value,
  };

  @override
  void pick(Object value) => onChanged(value as bool);

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: _label.copyWith(color: color ?? palette.onSurface),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 48,
                  height: 28,
                  padding: EdgeInsets.all(value ? 4 : 3),
                  alignment: value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: value ? palette.primary.accent : palette.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: value
                        ? null
                        : Border.all(color: palette.onSurfaceVariant),
                  ),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: value
                          ? palette.primary.onAccent
                          : palette.onSurfaceVariant,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buttons that do something at once.
class ActionsControl extends StatelessWidget implements PortableControl {
  const ActionsControl({super.key, this.title, required this.actions});

  final String? title;
  final List<(String, VoidCallback)> actions;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'actions',
    'title': title,
    'options': [for (final (label, _) in actions) label],
  };

  @override
  void pick(Object value) => actions[(value as num).round()].$2();

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    final title = this.title;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                title,
                style: _label.copyWith(color: palette.onSurface),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, onTap) in actions)
                SandboxChip(label: label, onTap: onTap),
            ],
          ),
        ],
      ),
    );
  }
}

/// A short text to type.
class TextControl extends StatefulWidget implements PortableControl {
  const TextControl({
    super.key,
    required this.title,
    required this.value,
    this.hint = '',
    required this.maxLength,
    required this.onChanged,
  });

  final String title;
  final String value;

  /// Shows while nothing is typed.
  final String hint;
  final int maxLength;
  final ValueChanged<String> onChanged;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'text',
    'title': title,
    'value': value,
    'hint': hint,
    'maxLength': maxLength,
  };

  @override
  void pick(Object value) =>
      onChanged((value as String).characters.take(maxLength).string);

  @override
  State<TextControl> createState() => _TextControlState();
}

class _TextControlState extends State<TextControl> {
  late final TextEditingController _typed = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(TextControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _typed.text) _typed.text = widget.value;
  }

  @override
  void dispose() {
    _typed.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SandboxTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ExcludeSemantics(
              child: Text(
                widget.title,
                style: _label.copyWith(color: palette.onSurface),
              ),
            ),
          ),
          Semantics(
            label: widget.title,
            hint: widget.hint,
            onTap: _focus.requestFocus,
            onFocus: _focus.requestFocus,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _focus.requestFocus,
              child: Container(
                height: MediaQuery.textScalerOf(context).scale(20) + 24,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: palette.surfaceHigh,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    if (widget.value.isEmpty)
                      ExcludeSemantics(
                        child: Text(
                          widget.hint,
                          maxLines: 1,
                          style: _label.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ),
                    EditableText(
                      controller: _typed,
                      focusNode: _focus,
                      style: _label.copyWith(color: palette.onSurface),
                      cursorColor: palette.primary.accent,
                      backgroundCursorColor: palette.outline,
                      selectionColor: palette.primary.accent.withValues(
                        alpha: 0.3,
                      ),
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(widget.maxLength),
                      ],
                      onChanged: widget.onChanged,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

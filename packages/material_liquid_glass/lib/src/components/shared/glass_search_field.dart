// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../model/glass_style.dart';
import '../../motion/glass_spring.dart';
import '../../widgets/glass_ink.dart';
import '../glass_sizes.dart';
import 'glass_piece.dart';

/// The text, the hint and the clear button on a glass field that opens.
///
/// It takes the focus when [open] turns true and lets it go when it is false.
class GlassSearchField extends StatefulWidget {
  const GlassSearchField({
    super.key,
    required this.open,
    required this.progress,
    required this.fadeStart,
    required this.text,
    required this.hint,
    required this.hintText,
    required this.clearLabel,
    required this.textStart,
    required this.textEnd,
    this.hintEnd,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.contextMenuBuilder,
  });

  final bool open;

  /// How open it is. The text shows from [fadeStart] on.
  final SpringValue progress;
  final double fadeStart;

  final Color text;
  final Color hint;
  final String hintText;
  final String clearLabel;

  /// The room beside the text.
  final double textStart;
  final double textEnd;

  /// The room after the hint, if not [textStart].
  final double? hintEnd;

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  @override
  State<GlassSearchField> createState() => _GlassSearchFieldState();
}

class _GlassSearchFieldState extends State<GlassSearchField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);

  TextEditingController? _ownText;
  FocusNode? _ownFocus;

  TextEditingController get _text =>
      widget.controller ?? (_ownText ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  final GlobalKey<EditableTextState> editableTextKey = GlobalKey();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  @override
  void didUpdateWidget(GlassSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    if (widget.open) {
      // The field can only take the focus once it is built as open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.open) _focus.requestFocus();
      });
    } else {
      _focus.unfocus();
    }
  }

  @override
  void dispose() {
    _ownText?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.onChanged?.call('');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final style = kGlassItemLabelStyle.copyWith(fontWeight: FontWeight.w400);
    return IgnorePointer(
      ignoring: !widget.open,
      child: ExcludeFocus(
        excluding: !widget.open,
        child: ExcludeSemantics(
          excluding: !widget.open,
          child: GlassContentFade(
            listenable: widget.progress,
            opacity: () =>
                (widget.progress.value - widget.fadeStart) /
                (1 - widget.fadeStart),
            child: GlassInkBuilder(
              builder: (context, _, content, _) {
                final text = content(widget.text);
                // Where the glass picks the color, text and hint get the same.
                final look = GlassInkScope.of(context)?.style;
                final themed =
                    look == null || look.content == GlassContentMode.themed;
                final hint = themed
                    ? content(widget.hint)
                    : text.withValues(alpha: text.a * 0.7);
                return ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _text,
                  // A stack, because the field starts out narrower than its
                  // content and a row would overflow.
                  builder: (context, value, editable) => Stack(
                    children: [
                      // Always first. If it moved when the hint goes, a browser would
                      // lose the text while a screen reader is on.
                      PositionedDirectional(
                        start: widget.textStart,
                        end: widget.textEnd,
                        top: 0,
                        bottom: 0,
                        child: editable!,
                      ),
                      if (value.text.isEmpty)
                        PositionedDirectional(
                          start: widget.textStart,
                          end: widget.hintEnd ?? widget.textStart,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                widget.hintText,
                                style: style.copyWith(color: hint),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      if (value.text.isNotEmpty)
                        PositionedDirectional(
                          end: 0,
                          top: 0,
                          bottom: 0,
                          width: widget.textEnd,
                          child: Semantics(
                            button: true,
                            enabled: GlassEnabled.of(context) ? null : false,
                            label: widget.clearLabel,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _clear,
                              child: Center(
                                child: IconTheme.merge(
                                  data: IconThemeData(color: text, size: 20),
                                  child: const GlassAddIcon(progress: 1),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  child: _gestures.buildGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      // Without this, browsers switch the field off while a screen
                      // reader is on.
                      child: Semantics(
                        enabled: GlassEnabled.of(context),
                        child: EditableText(
                          key: editableTextKey,
                          controller: _text,
                          focusNode: _focus,
                          readOnly: !GlassEnabled.of(context),
                          style: style.copyWith(color: text),
                          cursorColor: text,
                          backgroundCursorColor: hint,
                          selectionColor: text.withValues(alpha: 0.25),
                          rendererIgnoresPointer: true,
                          textInputAction: TextInputAction.search,
                          contextMenuBuilder: widget.contextMenuBuilder,
                          onChanged: widget.onChanged,
                          onSubmitted: widget.onSubmitted,
                        ),
                      ),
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

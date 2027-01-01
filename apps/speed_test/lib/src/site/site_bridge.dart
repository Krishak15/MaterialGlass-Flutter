import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../sandbox/controls.dart';
import '../sandbox/palette.dart';
import '../sandbox/sandbox_backdrops.dart';

/// Lets a web page show a sandbox page's settings around the component.
///
/// It has no web code in it, so that it can be tested anywhere.
class SiteBridge extends ChangeNotifier {
  SiteBridge(this.send) {
    SandboxSettings.instance.addListener(_sendSoon);
  }

  /// Gets the state as JSON, after the frame in which it changed.
  final void Function(String json) send;

  String? get page => _page;
  String? _page;

  SandboxBackdrop get backdrop => _backdrop;
  SandboxBackdrop _backdrop = SandboxBackdrop.photo;

  String _hint = '';
  bool _takesDrags = false;
  bool _choosesBackdrop = true;
  SandboxPhoto _photo = SandboxPhoto.peaks;
  List<PortableControl> _component = const [];
  List<PortableControl> _glass = const [];
  VoidCallback? _onReset;
  bool _waiting = false;
  String? _sent;

  // What the page calls.

  void open(String page) {
    if (page == _page) return;
    _page = page;
    notifyListeners();
  }

  /// Sets a control by its place among those of the component and the glass.
  void pick(int index, Object value) {
    final controls = [..._component, ..._glass];
    if (index < 0 || index >= controls.length) return;
    controls[index].pick(value);
  }

  void reset() => _onReset?.call();

  void setBackdrop(int index) {
    _backdrop = SandboxBackdrop.values[index];
    notifyListeners();
    _sendSoon();
  }

  // What the stage calls, while it builds.

  void show({
    required String hint,
    required bool takesDrags,
    required bool choosesBackdrop,
    required SandboxPhoto photo,
    required List<Widget> component,
    required List<Widget> glass,
    required VoidCallback? onReset,
  }) {
    _hint = hint;
    _takesDrags = takesDrags;
    _choosesBackdrop = choosesBackdrop;
    _photo = photo;
    _component = [...component.whereType<PortableControl>()];
    _glass = [...glass.whereType<PortableControl>()];
    _onReset = onReset;
    _sendSoon();
  }

  void _sendSoon() {
    if (_waiting) return;
    _waiting = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _waiting = false;
        final json = jsonEncode(_state());
        if (json == _sent) return;
        _sent = json;
        send(json);
      })
      ..ensureVisualUpdate();
  }

  Map<String, Object?> _state() {
    final settings = SandboxSettings.instance;
    return {
      'page': _page,
      'hint': _hint,
      'takesDrags': _takesDrags,
      'dark': settings.dark,
      'seed': settings.seed,
      'seeds': [
        for (final hue in SandboxSettings.seeds)
          _css(SandboxPalette(hue: hue, dark: settings.dark).primary.accent),
      ],
      'seedNames': SandboxSettings.seedNames,
      'backdrop': _backdrop.index,
      'backdrops': [
        if (_choosesBackdrop)
          for (final backdrop in SandboxBackdrop.values) backdrop.label,
      ],
      'photo': _photo.index,
      'photos': [
        if (_choosesBackdrop && _backdrop == SandboxBackdrop.photo)
          // Where a web build puts them.
          for (final photo in SandboxPhoto.values) 'assets/${photo.small}',
      ],
      'photoNames': [for (final photo in SandboxPhoto.values) photo.label],
      'component': [for (final control in _component) control.toJson()],
      'glass': [for (final control in _glass) control.toJson()],
      'canReset': _onReset != null,
    };
  }

  static String _css(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  void dispose() {
    SandboxSettings.instance.removeListener(_sendSoon);
    super.dispose();
  }
}

/// Tells a stage that a web page shows its settings.
class SiteScope extends InheritedNotifier<SiteBridge> {
  const SiteScope({
    super.key,
    required SiteBridge bridge,
    required super.child,
  }) : super(notifier: bridge);

  static SiteBridge? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SiteScope>()?.notifier;
}

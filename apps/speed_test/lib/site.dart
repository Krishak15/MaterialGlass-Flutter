// The preview on the website. The page around it is made by
// tool/build_site.dart, and web/site.js talks to it.
//
//   flutter build web --wasm -t lib/site.dart
import 'dart:js_interop';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'src/sandbox/palette.dart';
import 'src/site/site_app.dart';
import 'src/site/site_bridge.dart';

@JS('glassSite')
external _Site? get _site;

/// What web/site.js offers.
extension type _Site._(JSObject _) implements JSObject {
  external void update(String json);
  external void ready(_Demo demo);
}

/// What it gets back.
extension type _Demo._(JSObject _) implements JSObject {
  external factory _Demo({
    JSFunction open,
    JSFunction pick,
    JSFunction reset,
    JSFunction backdrop,
    JSFunction photo,
    JSFunction dark,
    JSFunction seed,
  });
}

Future<void> main() async {
  // The page has its own address and history.
  setUrlStrategy(null);
  WidgetsFlutterBinding.ensureInitialized();
  // The web page has readers who would never find the button that turns it on.
  SemanticsBinding.instance.ensureSemantics();
  await MaterialGlass.ensureInitialized();
  final site = _site;
  final bridge = SiteBridge((json) => site?.update(json));
  final settings = SandboxSettings.instance;
  site?.ready(
    _Demo(
      open: ((String page) => bridge.open(page)).toJS,
      pick: ((int index, JSAny value) =>
          bridge.pick(index, value.dartify()!)).toJS,
      reset: (() => bridge.reset()).toJS,
      backdrop: ((int index) => bridge.setBackdrop(index)).toJS,
      photo: ((int index) {
        settings.photo = SandboxPhoto.values[index];
      }).toJS,
      dark: ((bool value) {
        settings.dark = value;
      }).toJS,
      seed: ((int value) {
        settings.seed = value;
      }).toJS,
    ),
  );
  runApp(SiteApp(bridge: bridge));
}

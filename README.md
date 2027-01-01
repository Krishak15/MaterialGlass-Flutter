<p align="center">
  <img src="packages/material_liquid_glass/doc/media/banner.webp" alt="Material Glass: liquid glass components for Flutter" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-6A35D9" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/version-0.8.0-6A35D9" alt="Version 0.8.0">
  <img src="https://img.shields.io/badge/Flutter-3.47%2B-6A35D9?logo=flutter&logoColor=white" alt="Flutter 3.47 or newer">
  <img src="https://img.shields.io/badge/shader%20glass-Android%20%7C%20iOS%20%7C%20web%20%7C%20desktop-6A35D9" alt="Shader glass on Android, iOS, web and desktop">
</p>

<p align="center">
  Material liquid glass for Flutter: nineteen Material 3 Expressive components made
  of glass that bends, blurs and tints what is behind it.
</p>

<p align="center">
  <a href="https://krishak15.github.io/MaterialGlass-Flutter/"><img src="packages/material_liquid_glass/doc/media/live_demo.webp" alt="Go on, touch the glass. A finger opens a wheel of clear glass petals over a mountain, picks one and spins it. Open the playground." width="100%"></a>
</p>

<p align="center">
  <b><a href="https://krishak15.github.io/MaterialGlass-Flutter/">Press it, drag it, spin it: all 19 components are live in your browser →</a></b>
</p>

<p align="center">
  <a href="#examples">Examples</a> ·
  <a href="#install">Install</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#components">Components</a> ·
  <a href="#documentation">Documentation</a> ·
  <a href="#credits">Credits</a>
</p>

A Flutter port of [MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by
**Rikin Marfatia**.

## Examples

Screen recordings of the components running on a phone.

| Floating toolbar | FAB menu |
| :---: | :---: |
| <img src="packages/material_liquid_glass/doc/media/floating_toolbar.webp" alt="A glass toolbar tucks its FAB in and shoots it back out, then the selection slides across the icons" width="440"> | <img src="packages/material_liquid_glass/doc/media/fab_menu.webp" alt="A glass FAB opens into three actions, changes color and closes again" width="260"> |
| The FAB melts out of the pill, and the selection slides across the icons | A FAB opens into a stack of glass actions |

Run the [example app](packages/material_liquid_glass/example), or open the [sandbox](SANDBOX.md), which has a page for every component.

## Features

- **Real refraction.** A shader bends the backdrop at the edges, with a color
  fringe and a lit rim.
- **Pieces that melt together.** Shapes that come close join into one surface and
  pinch off again.
- **Springs everywhere.** Every press, slide and toggle moves on a spring.
- **Accessible.** Components speak to screen readers, follow right-to-left
  layouts and respect the reduced-motion setting.
- **Never blank.** Where the shader can't run, the glass becomes a tinted blur in
  the same shapes.
- **No extra dependencies.** Only Flutter itself.

## Install

You need Flutter 3.47 or newer.

```sh
flutter pub add material_liquid_glass
```

The shader comes with the package, so there is nothing to add to your own assets.

## Quick start

Glass needs a `GlassScope`. Its `backdrop` is what the glass bends, and its
`child` holds the glass.

```dart
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_ui/material_ui.dart';

GlassScope(
  backdrop: Image.asset('assets/photo.jpg', fit: BoxFit.cover),
  child: Center(
    child: GlassIconButton(
      onPressed: () {},
      icon: const Icon(Icons.favorite),
      label: 'Favorite',
      containerColor: Theme.of(context).colorScheme.primaryContainer,
      contentColor: Theme.of(context).colorScheme.onPrimaryContainer,
    ),
  ),
)
```

If glass is on your first screen, [warm up the shader](packages/material_liquid_glass/README.md#warm-up-the-shader)
before `runApp`.

## Components

| Buttons | Controls | Menus and bars | Text |
| --- | --- | --- | --- |
| `GlassButton` | `GlassSwitch` | `GlassFloatingToolbar` | `GlassText` |
| `GlassIconButton` | `GlassSlider` | `GlassFabMenu` | |
| `GlassButtonGroup` | `GlassSegmentedButton` | `GlassRadialMenu` | |
| `GlassSplitButton` | `GlassMediaControls` | `GlassSearchBar` | |
| `GlassMorph` | `GlassPetalWheel` | `GlassPopover` | |
| `GlassMagnet` | | `GlassMenu` | |
| | | `GlassNavigationBar` | |

You can also turn [any widget into glass](packages/material_liquid_glass/README.md#make-your-own-glass).

## Platforms

| Platform | What you get |
| --- | --- |
| Android, iOS | Shader glass |
| Web | Shader glass, drawn over a copy of what is behind it |
| macOS, Windows, Linux | Shader glass. Not yet tried on a real Windows PC |

This is an early release, so the API can still change. See the
[known limits](packages/material_liquid_glass/README.md#known-limits).

## Documentation

| Page | What's in it |
| --- | --- |
| [Package guide](packages/material_liquid_glass/README.md) | Setup, looks, engines, performance and testing |
| [Component reference](packages/material_liquid_glass/doc/components.md) | Every parameter of every component |
| [Live demo](https://krishak15.github.io/MaterialGlass-Flutter/) | Every component live in your browser, with code and parameters |
| [Sandbox](SANDBOX.md) | Try every component on a phone |
| [Speed test](apps/speed_test/README.md) | Measure the glass on a phone |
| [Changelog](packages/material_liquid_glass/CHANGELOG.md) | What changed in each version |

<details>
<summary><b>How the repository is laid out</b></summary>

    packages/material_liquid_glass/
      lib/src/model/       sizes, corners, shapes       shared by all platforms
      lib/src/motion/      springs, presses             shared
      lib/src/components/  the nineteen components       shared
      lib/src/widgets/     scope, group, warm-up        shared
      lib/src/text/        the strokes of glass text    shared
      lib/src/shader/      loading, uniforms            shared
      lib/src/engine/      how pixels get behind the glass
        engine_policy.dart the one file that knows about platforms
      shaders/glass.frag   made from the original's shader
      example/             a small app for phones, web, macOS and Windows
    apps/speed_test/       the test app
      lib/sandbox.dart     opens the sandbox on its own
      lib/site.dart        the preview on the website
      tool/build_site.dart makes the pages of the website
    app/                   the original Kotlin app
    tool/glass_fonts/      makes the font files of glass text
    tool/upstream/         tracks the original

To take changes from the original, see
[UPSTREAM.md](tool/upstream/UPSTREAM.md).

</details>

## Contributing

Bug reports and ideas are welcome in the
[issues](https://github.com/Krishak15/MaterialGlass-Flutter/issues). Please
include your Flutter version and device.

## Credits

The glass, its shader and seven of the nineteen components are ported from
[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by **Rikin Marfatia**,
who shared it under the MIT License. The other twelve are built on that glass.

The strokes of `GlassText` come from four open fonts: Borel, Playwrite, Tilt Neon and
Poiret One.

## License

MIT. See [LICENSE](LICENSE). The strokes of the fonts in the package are under the SIL
Open Font License 1.1, which is in
[the package's LICENSE](packages/material_liquid_glass/LICENSE).

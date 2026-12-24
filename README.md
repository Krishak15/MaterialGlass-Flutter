# MaterialGlass for Flutter

Liquid glass surfaces and Material 3 Expressive components for Flutter, ported
from [MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by Rikin
Marfatia.

| Floating toolbar | FAB menu |
| --- | --- |
| ![A glass toolbar tucks its FAB in and shoots it back out](packages/material_glass/doc/media/floating_toolbar.webp) | ![A glass FAB opens into three actions and closes again](packages/material_glass/doc/media/fab_menu.webp) |

## Where to start

- **Use the package:** [packages/material_glass](packages/material_glass/README.md)
  has the install steps, a quick start and the warm-up.
- **Look up a parameter:**
  [doc/components.md](packages/material_glass/doc/components.md)
- **Try every component on a phone:** [SANDBOX.md](SANDBOX.md)
- **Measure the glass on a phone:** [apps/speed_test](apps/speed_test/README.md)
- **Take changes from the original:**
  [tool/upstream/UPSTREAM.md](tool/upstream/UPSTREAM.md)

## How it is laid out

    packages/material_glass/
      lib/src/model/       sizes, corners, shapes       shared by all platforms
      lib/src/motion/      springs, presses             shared
      lib/src/components/  the twelve components        shared
      lib/src/widgets/     scope, group, warm-up        shared
      lib/src/shader/      loading, uniforms            shared
      lib/src/engine/      how pixels get behind the glass
        engine_policy.dart the one file that knows about platforms
      shaders/glass.frag   made from the original's shader
      example/             a small app for Android and iOS
    apps/speed_test/       the test app
      lib/sandbox.dart     opens the sandbox on its own
    packages/material_glass/README.md   how to use the package
    tool/upstream/         tracks the original, see UPSTREAM.md

Android and iOS get the shader glass. Any other platform gets a tinted blur in
the same shapes until it is switched on in `engine_policy.dart`.

## Credits and license

The glass, its shader and seven of the twelve components are ported from
[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by **Rikin Marfatia**,
who shared it under the MIT License. The other five components are built on that
glass. This project is under the same license. See [LICENSE](LICENSE).

# Taking changes from the original

This port is based on MaterialGlass by Rikin Marfatia (MIT), commit
`b7e7b6789a5365057dfdd83413ad056561f81bfe`. `upstream.json` lists every glass
file in it, its hash, and the Dart or shader files it was ported to.

These scripts work on files you already have. They never go online and never
change your copy of the original.

## When the original changes

1. Update your own copy of the original, then ask what changed:

       python3 tool/upstream/check_upstream.py path/to/MaterialGlass-Flutter

   It lists each changed, new or removed file and where its port lives.

2. Sort each change:

   | What changed | Where it goes |
   | --- | --- |
   | The shader | Copy `GlassShader.kt` into `snapshot/`, then step 3 |
   | Sizes, corners, merging | `lib/src/model/` |
   | Springs and presses | `lib/src/motion/` |
   | How the backdrop is captured or cached | `lib/src/engine/`, one engine at a time |
   | A component | `lib/src/components/` |
   | Android or Compose plumbing only | Nothing. Say so in the commit message |

3. For the shader, port it again and check that it draws the same:

       python3 tool/upstream/port_shader.py
       python3 tool/upstream/compare_shader.py --node-modules path/to/node_modules

   The porter stops at anything it doesn't know. Add a rule for it, or port
   that part by hand. The comparison draws the original and the port with the
   same inputs. No channel may differ by more than 2 out of 255.

   `compare_shader.py` needs the Python packages `moderngl` and `numpy`, and
   `canvaskit-wasm` from npm.

4. Run the tests in `packages/material_liquid_glass`.

5. Run the speed test before and after, on the same phones. A change goes in
   only if no phone misses more frames than before. If a change makes the
   original faster on Android but not this port, leave it out and write down
   why here.

6. Record the new base:

       python3 tool/upstream/check_upstream.py path/to/MaterialGlass-Flutter --accept

## Where the port differs on purpose

- `strength` and `aberration` follow the pixel ratio. In the original they are
  raw pixels, so its glass bends less on denser screens.
- The host part of the shader, `glass_host.glsl`, is ours. It lines the texture
  up and can blur inside the shader. Everything between `BEGIN UPSTREAM` and
  `END UPSTREAM` in `glass.frag` comes from the original.
- The toolbar and the FAB menu take lists of items. The original takes any
  content, and each item reports where it is.
- The FAB menu's and the radial menu's pieces all melt by one radius. In the
  original each item has its own, which breaks the edge where the nearest item
  changes.
- The toolbar's items show no ripple, since that needs the Material library.
- The radial menu's dimming and lifted copy go in the backdrop, so every engine
  bends them too. The menu itself goes in the child.
- `GlassButton`, `GlassSwitch`, `GlassSegmentedButton`, `GlassSlider`,
  `GlassSearchBar`, `GlassPopover`, `GlassMenu`, `GlassMorph`,
  `GlassNavigationBar` and `GlassPetalWheel` are ours. The original has none of
  them, so nothing upstream maps to them.
- Glass styles (`glass_style.dart`), text that follows the backdrop
  (`glass_legibility.dart`, `glass_ink.dart`, `glass_backdrop_sampler.dart`),
  petals, the glow, the shadow and the colors behind the glass are ours too.
  `port_shader.py` adds their part of the shader.
- Glass works in a scaled or turned parent (`glass_affine.dart`). `GlassShrink`
  scales the canvas, and the glass follows that.
- `GlassScope` takes the backdrop and the glass apart, so each engine can reach
  the backdrop in its own way.

# Speed test and sandbox

A speed test for Android phones and a sandbox with all twelve glass components,
both built on the `material_glass` package. The sandbox has its own page,
[SANDBOX.md](../../SANDBOX.md).

**Compiles and passes its tests** on Flutter 3.47.7, and the shader loads through
Flutter's own shader compiler. The shader also drew the same picture as the
original in standard shader tools. The tests don't cover speed or how the glass
looks on a phone, so check those on one.

## Run it

You need Flutter 3.47 or newer (`flutter --version`) and an Android phone with
USB debugging on. An emulator's numbers mean nothing.

1. Open a terminal in `apps/speed_test` and add the Android project files. This
   keeps the files that are already there:

       flutter create --platforms=android --project-name speed_test .
       flutter pub get

2. Check it before the first run, and send me anything these print as an error:

       flutter analyze
       flutter test

3. Get the phone ready: battery saver off, screen kept awake, not hot from
   charging, and the highest refresh rate if it has a setting for it.

4. Run it in profile mode. Debug numbers mean nothing:

       flutter run --profile

5. In the app, open the three pages in order:
   1. **Check the alignment.** The dots must run straight through the glass,
      and the tint must fill the red outlines. If not, tap **Origin** until it
      does, and note which one worked. Then tap **Engine** and look again.
      Take a screenshot of each.
   2. **Try the glass.** Tap the play button and hold the buttons. Compare it
      with the original app if you have it.
   3. **Run the speed test.** It takes 159 seconds. Leave the phone alone, then
      tap **Copy the results**.

## Send back

- The copied results. They are also in the terminal, between
  `MATERIAL_GLASS_RESULTS_START` and `MATERIAL_GLASS_RESULTS_END`.
- The phone's model.
- The line in the terminal that says which Impeller backend is in use, Vulkan
  or OpenGL ES.
- The alignment screenshots, and which Origin worked.

One recent phone and one cheap or older one tell the most.

## What the numbers mean

- `missed_pct`: frames that didn't make it, out of all. The main number. Take
  the "No glass" run in the same scene away from it to get the cost of glass.
- `fps`: against `refresh_hz` at the top.
- `raster_p95`: processor time on the drawing thread. It can look fine while
  the graphics chip is too slow, so read it together with missed frames.
- `first_raster_max`: the slowest frame in the first second after the glass
  appears. This is the first-use stall that the warm-up is there to prevent.

## Two extra runs, if you have time

- Without the warm-up, to see what it saves. Close the app fully first:

      flutter run --profile --dart-define=WARM_UP=false

- On OpenGL ES, which older phones use. Check that `flutter run --help` lists
  this option in your version:

      flutter run --profile --impeller-backend=opengles

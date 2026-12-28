{{flutter_js}}
{{flutter_build_config}}

// On the website the app goes in the page, and else it fills the window.
_flutter.loader
  .load({
    onEntrypointLoaded: async (initializer) => {
      const engine = await initializer.initializeEngine({
        hostElement: document.querySelector('#app') ?? undefined,
      });
      await engine.runApp();
    },
  })
  .catch((error) => {
    console.error(error);
    window.glassSite?.failed();
  });

// Flutter doesn't hear of a mouse that is let go outside its part of the page, so
// a slide that ends there would never end. A tap must not be captured: a screen
// reader's click has to reach the element that it is on.
const app = document.querySelector('#app');
let from;
app?.addEventListener('pointerdown', (event) => {
  from = event;
}, true);
app?.addEventListener('pointermove', (event) => {
  if (event.pointerType !== 'mouse' || !event.buttons || !from) return;
  if (Math.hypot(event.x - from.x, event.y - from.y) < 8) return;
  from = undefined;
  app.querySelector('flutter-view')?.setPointerCapture(event.pointerId);
}, true);

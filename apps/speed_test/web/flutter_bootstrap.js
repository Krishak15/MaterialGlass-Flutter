{{flutter_js}}
{{flutter_build_config}}

// The app goes inside the page and not over it, so the text beside it stays.
const status = document.querySelector('#status');
_flutter.loader
  .load({
    onEntrypointLoaded: async (initializer) => {
      const engine = await initializer.initializeEngine({
        hostElement: document.querySelector('#app'),
      });
      await engine.runApp();
      status.remove();
    },
  })
  .catch((error) => {
    console.error(error);
    status.textContent =
      "The demo couldn't start. Try a newer browser, with WebGL switched on.";
  });

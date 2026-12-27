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

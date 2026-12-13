{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async function(engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
    const skel = document.getElementById('cl-boot-skeleton');
    if (skel) {
      skel.classList.add('cl-fade-out');
      setTimeout(function() {
        skel.remove();
      }, 240);
    }
  }
});

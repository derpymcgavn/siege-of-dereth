"use strict";

window.siegeLoadModels = async (path, done) => {
  let loaded = false;
  try {
    const response = await fetch(new URL("native-art.pck", document.baseURI));
    if (!response.ok) throw new Error("The 3D model pack is unavailable.");
    engine.copyToFS(path, await response.arrayBuffer());
    loaded = true;
  } catch (error) {
    console.warn("Siege model download:", error);
  }
  done(loaded);
};

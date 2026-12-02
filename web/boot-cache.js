"use strict";

window.SiegeBootCache = {
  async prepare(version) {
    if (!navigator.serviceWorker || !/^[0-9a-f]{20}$/.test(version)) return null;
    try {
      const registration = await navigator.serviceWorker.register("/play/cache-worker.js?v=" + version);
      if (registration.active?.scriptURL.endsWith("?v=" + version)) return registration.active;
      return await new Promise(resolve => {
        const finish = () => {
          clearTimeout(timeout);
          navigator.serviceWorker.removeEventListener("controllerchange", check);
          resolve(registration.active?.scriptURL.endsWith("?v=" + version) ? registration.active : null);
        };
        const check = () => {
          if (navigator.serviceWorker.controller?.scriptURL.endsWith("?v=" + version)) finish();
        };
        const timeout = setTimeout(finish, 1500);
        navigator.serviceWorker.addEventListener("controllerchange", check);
      });
    } catch {
      return null;
    }
  },
};

import { mountDrawer, syncDrawerTitle } from "./client/drawer.js";
import { mountFooter } from "./client/footer.js";
import { holdLoading, mountLoader, setLoading } from "./client/loader.js";
import { applyLocale, mountLocales } from "./client/locale.js";
import { ensureNotice } from "./client/notice.js";
import { paint } from "./client/paint.js";
import { bindRouter } from "./client/router.js";

setLoading(true);
mountLoader(document);
mountFooter(document);
ensureNotice(document);
mountLocales(document);
mountDrawer(document);
bindRouter();
paint(document, new URL(location.href)).finally(async () => {
  applyLocale(document);
  syncDrawerTitle(document);
  await holdLoading();
  document.body.dataset.ready = "1";
  setLoading(false);
});

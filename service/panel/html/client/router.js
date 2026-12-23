import { mountFooter } from "./footer.js";
import { mountDrawer, syncDrawerTitle } from "./drawer.js";
import { rebalanceLive } from "./balance.js";
import { applyLocale, mountLocales, phrase } from "./locale.js";
import { cleanPath } from "./paths.js";
import { holdLoading, mountLoader, setLoading } from "./loader.js";
import { announceNotice, ensureNotice, notify } from "./notice.js";
import { paint } from "./paint.js";

let busy = false;

function modified(event) {
  return event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey;
}

function localLink(event) {
  const link = event.target.closest("a");
  if (!link || link.target || link.hasAttribute("download")) {
    return null;
  }
  // These links choose an alert on the same page.
  if (link.closest(".alert-list")) {
    return null;
  }
  const url = new URL(link.href, location.href);
  if (url.origin !== location.origin) {
    return null;
  }
  return url;
}

function onClick(event) {
  if (modified(event)) {
    return;
  }
  const url = localLink(event);
  if (!url) {
    return;
  }
  const target = new URL(cleanPath(url.pathname) + url.search + url.hash, url.origin);
  const samePage = target.pathname === cleanPath(location.pathname) && target.search === location.search;
  if (samePage && target.hash !== location.hash) {
    return;
  }
  event.preventDefault();
  open(target.href, !samePage);
}

function formUrl(form) {
  if (form.method.toLowerCase() !== "get") {
    return null;
  }
  const url = new URL(form.action, location.href);
  if (url.origin !== location.origin) {
    return null;
  }
  return url;
}

function onSubmit(event) {
  const url = formUrl(event.target);
  if (!url) {
    return;
  }
  event.preventDefault();
  open(url.href, true);
}

function replaceMain(doc) {
  const next = doc.querySelector("main, .main");
  const current = document.querySelector("main, .main");
  if (next && current) {
    current.replaceWith(document.importNode(next, true));
  }
}

function replaceBody(doc) {
  const nodes = [...doc.body.childNodes].filter((node) => node.nodeName !== "SCRIPT");
  const scripts = [...document.querySelectorAll("body > script")];
  const fresh = nodes.map((node) => document.importNode(node, true));
  document.body.replaceChildren(...fresh);
  scripts.forEach((script) => document.body.appendChild(script));
}

function setCurrent(link, pathname) {
  const href = link.getAttribute("href");
  if (!href || href.startsWith("#")) {
    return;
  }
  const linkPath = cleanPath(new URL(href, location.href).pathname);
  link.classList.toggle("current", linkPath === cleanPath(pathname));
}

function markCurrent(pathname) {
  document.querySelectorAll(".nav a[href]").forEach((link) => setCurrent(link, pathname));
}

function copyPanel(doc) {
  const panel = doc.body.dataset.panel;
  if (panel) {
    document.body.dataset.panel = panel;
    return;
  }
  delete document.body.dataset.panel;
}

function apply(doc, url) {
  document.title = doc.title;
  if (document.querySelector(".shell") && doc.querySelector(".shell")) {
    replaceMain(doc);
    markCurrent(url.pathname);
  } else {
    replaceBody(doc);
  }
  document.body.className = doc.body.className;
  copyPanel(doc);
  mountFooter(document);
  rebalanceLive(document);
  mountLoader(document);
  ensureNotice(document);
  announceNotice(document);
  mountLocales(document);
  mountDrawer(document);
  applyLocale(document);
  syncDrawerTitle(document);
  document.body.dataset.ready = "1";
}

async function show(href, push) {
  const url = new URL(href, location.href);
  url.pathname = cleanPath(url.pathname);
  const shown = url.pathname + url.search;
  setLoading(true);
  try {
    const response = await fetch(shown);
    if (!response.ok) {
      notify(document, "Page indisponible.");
      return;
    }
    const doc = new DOMParser().parseFromString(await response.text(), "text/html");
    await paint(doc, url);
    await holdLoading();
    apply(doc, url);
    if (push) {
      history.pushState(null, "", shown);
    } else if (shown !== location.pathname + location.search) {
      history.replaceState(null, "", shown);
    }
  } catch {
    notify(document, "Page indisponible.");
  } finally {
    await holdLoading();
    setLoading(false);
  }
}

function open(href, push) {
  if (busy) {
    return;
  }
  busy = true;
  show(href, push).finally(() => {
    busy = false;
  });
}

export function bindRouter() {
  document.addEventListener("click", onClick);
  document.addEventListener("submit", onSubmit);
  window.addEventListener("popstate", () => open(location.href, false));
}

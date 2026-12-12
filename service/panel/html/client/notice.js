import { applyLocale, forgetPhrase, writePhrase } from "./locale.js";

const bound = new WeakSet();

function pageHead(root) {
  const body = root.body || root;
  return body.querySelector(".page-head");
}

function bindClose(region) {
  const close = region.querySelector(".notice-close");
  if (!close || bound.has(close)) {
    return;
  }
  bound.add(close);
  close.addEventListener("click", () => dismiss(region));
}

function dismiss(region) {
  const head = region.closest(".page-head");
  const text = region.querySelector(".notice-text");
  region.hidden = true;
  if (text) {
    forgetPhrase(text);
    text.textContent = "";
  }
  const title = head && head.querySelector("h1");
  if (!title) {
    return;
  }
  if (!title.hasAttribute("tabindex")) {
    title.tabIndex = -1;
  }
  title.focus();
}

function buildNotice(doc) {
  const region = doc.createElement("div");
  region.className = "notice";
  region.hidden = true;
  region.setAttribute("role", "region");
  region.setAttribute("aria-label", "Notifications");
  const text = doc.createElement("p");
  text.className = "notice-text";
  const close = doc.createElement("button");
  close.type = "button";
  close.className = "notice-close";
  writePhrase(close, "Fermer");
  region.append(text, close);
  applyLocale(region);
  bindClose(region);
  return region;
}

function ensureLive() {
  let live = document.getElementById("panel-live");
  if (live) {
    return live;
  }
  live = document.createElement("div");
  live.id = "panel-live";
  live.className = "visually-hidden";
  live.setAttribute("aria-live", "polite");
  document.body.append(live);
  return live;
}

function announce(message) {
  const live = ensureLive();
  if (typeof live.ariaNotify === "function") {
    live.ariaNotify(message);
    return;
  }
  live.textContent = "";
  window.setTimeout(() => {
    live.textContent = message;
  }, 30);
}

export function ensureNotice(root) {
  const head = pageHead(root);
  if (!head) {
    return;
  }
  const region = head.querySelector(".notice");
  if (!region) {
    head.append(buildNotice(head.ownerDocument));
    return;
  }
  bindClose(region);
}

export function clearNotice(root) {
  const head = pageHead(root);
  const region = head && head.querySelector(".notice");
  if (!region) {
    return;
  }
  region.hidden = true;
  const text = region.querySelector(".notice-text");
  if (text) {
    forgetPhrase(text);
    text.textContent = "";
  }
}

export function notify(root, message) {
  const head = pageHead(root);
  if (!head) {
    return;
  }
  ensureNotice(root);
  const region = head.querySelector(".notice");
  const text = region.querySelector(".notice-text");
  region.hidden = false;
  writePhrase(text, message);
  applyLocale(region);
  if ((root.body || root) === document.body) {
    announce(text.textContent);
  }
}

export function announceNotice(root) {
  const body = root.body || root;
  const text = body.querySelector(".notice:not([hidden]) .notice-text");
  if (!text || !text.textContent) {
    return;
  }
  announce(text.textContent);
}

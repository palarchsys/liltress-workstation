import { applyLocale } from "./locale.js";

const PHONE = "(max-width: 900px)";
let bound = false;

function phoneMedia() {
  return window.matchMedia(PHONE);
}

function shellNode(root) {
  const body = root.body || root;
  return body ? body.querySelector(".shell") : null;
}

function pageTitle(shell) {
  const heading = shell.querySelector(".main h1");
  return heading ? heading.textContent.trim() : "";
}

export function syncDrawerTitle(root) {
  const shell = shellNode(root);
  const title = shell && shell.querySelector(".panel-bar-title");
  if (!title) {
    return;
  }
  title.textContent = pageTitle(shell);
}

function setInert(node, on) {
  if (node) {
    node.inert = on;
  }
}

function drawerOpen(shell) {
  return shell.classList.contains("is-drawer-open");
}

function markMenu(shell, open) {
  const menu = shell.querySelector(".panel-menu");
  if (menu) {
    menu.setAttribute("aria-expanded", open ? "true" : "false");
  }
}

function markLayer(shell, open) {
  const phone = phoneMedia().matches;
  setInert(shell.querySelector(".nav"), phone && !open);
  setInert(shell.querySelector(".main"), phone && open);
  setInert(shell.querySelector(".panel-foot"), phone && open);
}

function closeDrawer(shell) {
  const back = shell.querySelector(".nav-backdrop");
  shell.classList.remove("is-drawer-open");
  markMenu(shell, false);
  markLayer(shell, false);
  if (back) {
    back.hidden = true;
  }
}

function openDrawer(shell) {
  const back = shell.querySelector(".nav-backdrop");
  const nav = shell.querySelector(".nav");
  shell.classList.add("is-drawer-open");
  markMenu(shell, true);
  markLayer(shell, true);
  if (back) {
    back.hidden = false;
  }
  const first = nav && nav.querySelector("a");
  if (first) {
    first.focus();
  }
}

function onMenu() {
  const shell = document.querySelector(".shell");
  if (!shell || !phoneMedia().matches) {
    return;
  }
  if (drawerOpen(shell)) {
    closeDrawer(shell);
    return;
  }
  openDrawer(shell);
}

function onBack() {
  const shell = document.querySelector(".shell");
  if (shell) {
    closeDrawer(shell);
  }
}

function onNav(event) {
  const link = event.target.closest?.(".nav a");
  const shell = document.querySelector(".shell");
  if (!link || !shell || !phoneMedia().matches) {
    return;
  }
  closeDrawer(shell);
}

function onKey(event) {
  const shell = document.querySelector(".shell");
  if (event.key !== "Escape" || !shell || !drawerOpen(shell)) {
    return;
  }
  closeDrawer(shell);
  const menu = shell.querySelector(".panel-menu");
  if (menu) {
    menu.focus();
  }
}

function onMedia() {
  const shell = document.querySelector(".shell");
  if (!shell) {
    return;
  }
  closeDrawer(shell);
}

function ensureBack(shell) {
  let back = shell.querySelector(":scope > .nav-backdrop");
  if (back) {
    return back;
  }
  back = document.createElement("button");
  back.type = "button";
  back.className = "nav-backdrop";
  back.hidden = true;
  back.setAttribute("aria-label", "Fermer");
  shell.append(back);
  applyLocale(back);
  return back;
}

function onClick(event) {
  if (event.target.closest?.(".panel-menu")) {
    onMenu();
    return;
  }
  if (event.target.closest?.(".nav-backdrop")) {
    onBack();
    return;
  }
  onNav(event);
}

function onLocale() {
  syncDrawerTitle(document);
  const back = document.querySelector(".nav-backdrop");
  if (back) {
    applyLocale(back);
  }
}

function bindOnce() {
  if (bound) {
    return;
  }
  bound = true;
  document.addEventListener("click", onClick);
  document.addEventListener("keydown", onKey);
  phoneMedia().addEventListener("change", onMedia);
  document.addEventListener("liltress-locale", onLocale);
}

export function mountDrawer(root) {
  const shell = shellNode(root);
  if (!shell) {
    return;
  }
  const nav = shell.querySelector(".nav");
  if (nav && !nav.id) {
    nav.id = "panel-nav";
  }
  ensureBack(shell);
  bindOnce();
  document.body.dataset.drawer = "1";
  closeDrawer(shell);
  syncDrawerTitle(root);
}

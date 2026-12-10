import { applyLocale, phrase } from "./locale.js";
import { notify } from "./notice.js";
const NAME = /^[a-z0-9][a-z0-9-]{0,31}$/;

const NOTICE_ALIAS = {
  "Contournement rechargé.": "Règle réseau rechargée.",
  "Bypass reloaded.": "Règle réseau rechargée.",
  "Umgehung neu geladen.": "Règle réseau rechargée.",
  "Desvío recargado.": "Règle réseau rechargée.",
  "Contournement.": "Règle réseau.",
  "Le profil actif ne peut pas être retiré.": "Le profil actif ne peut pas être supprimé.",
  "Extrémité active mise à jour.": "Adresse active mise à jour.",
  "Active endpoint updated.": "Adresse active mise à jour.",
  "Aktiver Endpunkt aktualisiert.": "Adresse active mise à jour.",
  "Extremo activo actualizado.": "Adresse active mise à jour.",
};

function noticeShape(line) {
  const connected = line.match(
    /^(?:Connecté à|Bascule vers|Switched to|Gewechselt zu|Cambio a) ([a-z0-9][a-z0-9-]{0,31})\.$/,
  );
  if (connected) {
    return phrase("Connecté à {1}.").replace("{1}", connected[1]);
  }
  const fresh = line.match(/^Adresse de ([a-z0-9][a-z0-9-]{0,31}) actualisée\.$/);
  const legacy = line.match(/^Extrémité recalculée pour ([a-z0-9][a-z0-9-]{0,31})\.$/);
  const address = fresh?.[1] || legacy?.[1];
  if (address) {
    return phrase("Adresse de {1} actualisée.").replace("{1}", address);
  }
  const removed = line.match(
    /^(?:Profil|Profile|Perfil) ([a-z0-9][a-z0-9-]{0,31}) (?:supprimé|retiré|gelöscht|deleted|removed|eliminado|retirado|entfernt)\.$/,
  );
  if (removed) {
    return phrase("Profil {1} supprimé.").replace("{1}", removed[1]);
  }
  return "";
}

function noticePhrase(text) {
  const line = String(text || "").trim();
  if (!line) {
    return phrase("Commande exécutée.");
  }
  if (NOTICE_ALIAS[line]) {
    return phrase(NOTICE_ALIAS[line]);
  }
  return noticeShape(line) || phrase(line);
}

let networkState = { mode: "off", killswitch: false, active: "", startup: "" };

function readProfiles(body) {
  const node = body.querySelector("#vpn-data");
  if (!node) {
    return [];
  }
  try {
    const parsed = JSON.parse(node.textContent || "[]");
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function currentName(body) {
  return body.querySelector("#vpn-list a[aria-current='true']")?.dataset.name || "";
}

function setSide(body, shown) {
  const side = body.querySelector(".alert-side");
  if (side) {
    side.hidden = !shown;
  }
}

function showEmpty(body) {
  const list = body.querySelector("#vpn-list");
  const view = body.querySelector(".alert-view");
  if (list) {
    list.replaceChildren();
  }
  setSide(body, false);
  if (view) {
    view.hidden = true;
  }
}

function detailCard(doc, heading, text, level) {
  const card = doc.createElement("article");
  card.className = "card alert-block";
  const title = doc.createElement(level);
  title.className = "label";
  title.textContent = heading;
  const body = doc.createElement("p");
  body.className = "frame alert-text";
  body.textContent = text;
  card.append(title, body);
  return card;
}

function showProfile(body, profile) {
  const view = body.querySelector(".alert-view");
  const blocks = body.querySelector("#vpn-blocks");
  if (blocks) {
    const doc = body.ownerDocument;
    blocks.replaceChildren(
      detailCard(doc, profile.name, `${profile.proto} · ${profile.brand}`, "h2"),
      detailCard(doc, phrase("Dossier"), profile.path, "h3"),
    );
  }
  if (view) {
    view.hidden = false;
  }
  renderProfileActions(body);
}

function renderMode(body) {
  const mode = body.querySelector("#vpn-mode");
  if (!mode) {
    return;
  }
  const on = networkState.mode === "on";
  mode.textContent = phrase(on ? "Désactiver Mode VPN" : "Activer Mode VPN");
  mode.dataset.vpnOp = on ? "mode-off" : "mode-on";
}

// A profile is usable after a successful test. Import alone leaves valid false.
function renderGates(body) {
  const ready = readProfiles(body).some((item) => item.valid === true);
  const mode = body.querySelector("#vpn-mode");
  if (mode) {
    mode.disabled = mode.dataset.vpnOp !== "mode-off" && !ready;
  }
  const bypass = body.querySelector("#vpn-bypass");
  if (bypass) {
    bypass.disabled = !ready;
  }
  const browse = body.querySelector("#vpn-browse");
  if (browse) {
    browse.disabled = false;
  }
}

function renderProfileActions(body) {
  const name = currentName(body);
  const connect = body.querySelector("#vpn-switch");
  const startup = body.querySelector("#vpn-default");
  if (connect) {
    connect.hidden = !name || name === networkState.active;
  }
  if (startup) {
    startup.hidden = !name || name === networkState.startup;
  }
}

function renderNetwork(body) {
  const host = body.querySelector("#vpn-state");
  if (!host) {
    return;
  }
  const doc = body.ownerDocument;
  const network = networkState.mode === "on" ? phrase("Tunnel") : phrase("Réseau direct");
  const kill = networkState.killswitch ? phrase("Armé") : phrase("Désarmé");
  const active = networkState.active || phrase("Aucun");
  const startup = networkState.startup || phrase("Aucun");
  host.replaceChildren(
    detailCard(doc, phrase("Réseau"), network, "h2"),
    detailCard(doc, phrase("Killswitch"), kill, "h2"),
    detailCard(doc, phrase("Profil actif"), active, "h2"),
    detailCard(doc, phrase("Profil de démarrage"), startup, "h2"),
  );
  renderMode(body);
  renderGates(body);
  renderProfileActions(body);
}

function fillPlaceholders(body) {
  const name = body.querySelector("#vpn-name");
  const folder = body.querySelector("#vpn-chosen");
  if (name) {
    name.placeholder = phrase("nom du profil");
  }
  if (folder) {
    folder.placeholder = phrase("choisir un dossier");
  }
}

function renderProfiles(body) {
  const list = body.querySelector("#vpn-list");
  if (!list) {
    return;
  }
  const profiles = readProfiles(body);
  const previous = currentName(body);
  if (!profiles.length) {
    showEmpty(body);
    return;
  }
  setSide(body, true);
  const doc = body.ownerDocument;
  list.replaceChildren();
  for (const profile of profiles) {
    const link = doc.createElement("a");
    link.className = "alert-item";
    link.href = `#${profile.name}`;
    link.dataset.name = profile.name;
    const title = doc.createElement("span");
    title.className = "title";
    title.textContent = profile.name;
    const kind = doc.createElement("span");
    kind.className = "kind";
    kind.textContent = `${profile.proto} · ${profile.brand}`;
    link.append(title, kind);
    list.append(link);
  }
  const chosen = profiles.some((item) => item.name === previous) ? previous : profiles[0].name;
  const link = list.querySelector(`a[data-name="${chosen}"]`);
  if (link) {
    link.setAttribute("aria-current", "true");
  }
  const profile = profiles.find((item) => item.name === chosen);
  if (profile) {
    showProfile(body, profile);
  }
}

async function reloadProfiles(body) {
  const response = await fetch("/api/vpn");
  if (!response.ok) {
    notify(body, phrase("Lecture indisponible."));
    return;
  }
  const data = await response.json();
  const node = body.querySelector("#vpn-data");
  if (node) {
    node.textContent = JSON.stringify(data.profiles || []);
  }
  const state = data.state;
  if (state && typeof state === "object") {
    networkState = {
      mode: state.mode === "on" ? "on" : "off",
      killswitch: state.killswitch === true,
      active: typeof state.active === "string" ? state.active : "",
      startup: typeof state.startup === "string" ? state.startup : "",
    };
  }
  renderNetwork(body);
  renderProfiles(body);
}

async function runOp(body, op) {
  const named = op === "switch" || op === "test" || op === "default";
  const name = currentName(body);
  if (named && !name) {
    return;
  }
  const response = await fetch("/api/vpn/act", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(named ? { op, name } : { op }),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    notify(body, noticePhrase(data.message || "Enregistrement indisponible."));
    return;
  }
  notify(body, noticePhrase(data.text));
  await reloadProfiles(body);
}

function dirsUrl(_body, folder) {
  return `/api/vpn/dirs?path=${encodeURIComponent(folder)}`;
}

function parentFolder(folder) {
  if (!folder.startsWith("/") || folder === "/") {
    return "";
  }
  const cut = folder.lastIndexOf("/");
  return cut > 0 ? folder.slice(0, cut) : "/";
}

function folderLabel(folder, current) {
  const start = current === "/" ? 1 : current.length + 1;
  return folder.slice(start) || folder;
}

function folderButton(label, folder) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "btn vpn-dir";
  button.dataset.folder = folder;
  button.textContent = label;
  return button;
}

function paintPicker(body, folder, dirs) {
  const path = body.querySelector("#vpn-picker-path");
  const list = body.querySelector("#vpn-picker-list");
  if (path) {
    path.textContent = folder;
  }
  if (!list) {
    return;
  }
  const parent = parentFolder(folder);
  const buttons = [];
  if (parent) {
    buttons.push(folderButton("Dossier parent", parent));
  }
  dirs.forEach((dir) => buttons.push(folderButton(folderLabel(dir, folder), dir)));
  list.replaceChildren(...buttons);
  if (!buttons.length) {
    const empty = document.createElement("p");
    empty.className = "vpn-picker-empty";
    empty.textContent = "Aucun dossier.";
    list.append(empty);
  }
  const first = list.querySelector("button");
  if (first) {
    first.autofocus = true;
  }
  applyLocale(list);
}

function armPickerDismiss(dialog) {
  if (!dialog || dialog.dataset.dismiss === "1") {
    return;
  }
  dialog.dataset.dismiss = "1";
  dialog.addEventListener("close", onPickerClose);
  if ("closedBy" in HTMLDialogElement.prototype) {
    return;
  }
  let pressedOutside = false;
  const outside = (event) => {
    const rect = dialog.getBoundingClientRect();
    return (
      event.clientX < rect.left || event.clientX > rect.right || event.clientY < rect.top || event.clientY > rect.bottom
    );
  };
  dialog.addEventListener("pointerdown", (event) => {
    pressedOutside = outside(event);
  });
  dialog.addEventListener("pointerup", (event) => {
    if (pressedOutside && outside(event)) {
      dialog.close();
    }
  });
}

async function showPicker(body, folder) {
  const dialog = body.querySelector("#vpn-picker");
  if (!dialog) {
    return false;
  }
  const response = await fetch(dirsUrl(body, folder));
  if (!response.ok) {
    return false;
  }
  const data = await response.json().catch(() => ({}));
  const next = typeof data.path === "string" ? data.path : folder;
  const dirs = Array.isArray(data.dirs) ? data.dirs.filter((dir) => typeof dir === "string") : [];
  paintPicker(body, next, dirs);
  armPickerDismiss(dialog);
  if (!dialog.open) {
    dialog.showModal();
  } else {
    dialog.querySelector("#vpn-picker-list button")?.focus();
  }
  return true;
}

async function openPicker(body, folder) {
  if (await showPicker(body, folder)) {
    return;
  }
  if (folder !== "/" && (await showPicker(body, "/"))) {
    return;
  }
  notify(body, phrase("Le dossier est introuvable."));
}

function usePicker(body) {
  const path = body.querySelector("#vpn-picker-path");
  const folder = path?.textContent || "";
  if (!folder.startsWith("/")) {
    return;
  }
  body.dataset.vpnPath = folder;
  const chosen = body.querySelector("#vpn-chosen");
  if (chosen) {
    chosen.value = folder;
  }
}

function onPickerClose(event) {
  const dialog = event.target;
  if (!(dialog instanceof HTMLDialogElement) || dialog.id !== "vpn-picker") {
    return;
  }
  if (dialog.returnValue === "use") {
    usePicker(document.body);
  }
  dialog.returnValue = "";
}

async function addProfile(body, form) {
  const payload = {
    proto: form.proto.value,
    brand: form.brand.value,
    name: form.name.value.trim(),
    path: body.dataset.vpnPath || "",
  };
  if (!NAME.test(payload.name)) {
    notify(body, phrase("Ce nom est refusé."));
    return;
  }
  if (!payload.path.startsWith("/")) {
    notify(body, phrase("Le dossier est introuvable."));
    return;
  }
  const response = await fetch("/api/vpn/import", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!response.ok) {
    const data = await response.json().catch(() => ({}));
    notify(body, phrase(data.message || "Enregistrement indisponible."));
    return;
  }
  form.name.value = "";
  body.dataset.vpnPath = "";
  const chosen = body.querySelector("#vpn-chosen");
  if (chosen) {
    chosen.value = "";
  }
  await reloadProfiles(body);
}

async function removeProfile(body) {
  const name = currentName(body);
  if (!name) {
    return;
  }
  const response = await fetch("/api/vpn/delete", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ name }),
  });
  if (!response.ok) {
    notify(body, phrase("Enregistrement indisponible."));
    return;
  }
  await reloadProfiles(body);
}

function onClick(event) {
  const body = document.body;
  if (body.dataset.panel !== "vpn") {
    return;
  }
  const link = event.target.closest("#vpn-list a");
  if (link) {
    event.preventDefault();
    body.querySelectorAll("#vpn-list a").forEach((item) => item.removeAttribute("aria-current"));
    link.setAttribute("aria-current", "true");
    const profile = readProfiles(body).find((item) => item.name === link.dataset.name);
    if (profile) {
      showProfile(body, profile);
    }
  }
  const dir = event.target.closest("#vpn-picker [data-folder]");
  if (dir) {
    openPicker(body, dir.dataset.folder || "/");
    return;
  }
  if (event.target.closest("#vpn-browse")) {
    openPicker(body, body.dataset.vpnPath || "/");
  }
  const button = event.target.closest("[data-vpn-op]");
  if (button && !button.disabled) {
    runOp(body, button.dataset.vpnOp);
  }
  if (event.target.closest("#vpn-delete")) {
    removeProfile(body);
  }
}

function onSubmit(event) {
  const form = event.target;
  if (!(form instanceof HTMLFormElement)) {
    return;
  }
  if (form.closest("#vpn-picker")) {
    if (event.submitter?.value === "use") {
      usePicker(document.body);
    }
    return;
  }
  if (form.id !== "vpn-add") {
    return;
  }
  event.preventDefault();
  addProfile(document.body, form);
}

let watching = false;

export function watchVpn() {
  if (watching) {
    return;
  }
  watching = true;
  document.addEventListener("click", onClick);
  document.addEventListener("submit", onSubmit);
  document.addEventListener("liltress-locale", () => {
    if (document.body.dataset.panel === "vpn") {
      fillPlaceholders(document.body);
      renderNetwork(document.body);
      renderProfiles(document.body);
    }
  });
}

export async function loadVpn(body) {
  fillPlaceholders(body);
  await reloadProfiles(body);
}

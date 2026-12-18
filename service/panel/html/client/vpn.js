import { beginAction, endAction, noteAction } from "./action.js";
import { finishCommand } from "./stream.js";
import { refreshFooter } from "./footer.js";
import { applyLocale, phrase } from "./locale.js";
import { notify } from "./notice.js";
const NAME_PART = "[A-Za-z0-9_-]{1,32}";
const NAME = new RegExp(`^${NAME_PART}$`);
const NOTICE_CONNECTED = new RegExp(`^(?:Bascule vers|Switched to|Gewechselt zu|Cambio a) (${NAME_PART})\\.$`);
const NOTICE_LEGACY = new RegExp(`^Extrémité recalculée pour (${NAME_PART})\\.$`);
const NOTICE_REMOVED = new RegExp(`^(?:Profil|Profile|Perfil) (${NAME_PART}) (?:retiré|removed|retirado|entfernt)\\.$`);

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
  const connected = line.match(NOTICE_CONNECTED);
  if (connected) {
    return `Connecté à ${connected[1]}.`;
  }
  const legacy = line.match(NOTICE_LEGACY);
  if (legacy) {
    return `Adresse de ${legacy[1]} actualisée.`;
  }
  const removed = line.match(NOTICE_REMOVED);
  if (removed) {
    return `Profil ${removed[1]} supprimé.`;
  }
  return "";
}

function noticePhrase(text) {
  const line = String(text || "").trim();
  if (!line) {
    return "Commande exécutée.";
  }
  if (NOTICE_ALIAS[line]) {
    return NOTICE_ALIAS[line];
  }
  return noticeShape(line) || line;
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
  if (name) {
    name.placeholder = phrase("nom du profil");
  }
}

function renderProfiles(body, focus) {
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
  let chosen = profiles[0].name;
  if (previous && profiles.some((item) => item.name === previous)) {
    chosen = previous;
  }
  if (focus && profiles.some((item) => item.name === focus)) {
    chosen = focus;
  }
  const link = list.querySelector(`a[data-name="${chosen}"]`);
  if (link) {
    link.setAttribute("aria-current", "true");
    if (focus && link.dataset.name === focus) {
      link.scrollIntoView({ block: "nearest" });
    }
  }
  const profile = profiles.find((item) => item.name === chosen);
  if (profile) {
    showProfile(body, profile);
  }
}

async function timed(path, init) {
  const started = performance.now();
  // A stored list would keep hiding a profile that was just imported.
  const response = await fetch(path, { ...init, cache: "no-store" });
  const elapsed = Math.round(performance.now() - started);
  console.info(`vpn ${path} ${elapsed}ms`);
  return response;
}

function applyVpnPage(body, data, focus) {
  const node = body.querySelector("#vpn-data");
  if (node) {
    node.textContent = JSON.stringify(data.profiles || []);
  }
  const state = data.state;
  if (state && typeof state === "object") {
    const mode = state.mode === "on" ? "on" : "off";
    const active = typeof state.active === "string" ? state.active : "";
    const changed = networkState.mode !== mode || networkState.active !== active;
    networkState = {
      mode,
      killswitch: state.killswitch === true,
      active,
      startup: typeof state.startup === "string" ? state.startup : "",
    };
    if (changed) {
      refreshFooter();
    }
  }
  renderNetwork(body);
  renderProfiles(body, focus);
}

async function reloadProfiles(body, focus) {
  const response = await timed("/api/vpn");
  if (!response.ok) {
    notify(body, "Lecture indisponible.");
    return false;
  }
  applyVpnPage(body, await response.json(), focus);
  return true;
}

function waitVpnTick() {
  return new Promise((resolve) => {
    setTimeout(resolve, 2000);
  });
}

async function readVpnPage() {
  try {
    const response = await timed("/api/vpn");
    if (!response.ok) {
      return null;
    }
    return await response.json();
  } catch {
    return null;
  }
}

function vpnJobSettled(data, id) {
  const job = data && data.job;
  if (!job || Number(job.id) !== id || job.running) {
    return null;
  }
  return job;
}

async function waitVpnJob(body, id, focus) {
  const limit = performance.now() + 180000;
  while (performance.now() < limit) {
    await waitVpnTick();
    const data = await readVpnPage();
    const job = vpnJobSettled(data, id);
    if (!job) {
      continue;
    }
    applyVpnPage(body, data, focus);
    return job.ok === true;
  }
  return false;
}

function readVpnJob(response) {
  const raw = Number(response.headers.get("x-vpn-job"));
  return Number.isInteger(raw) && raw > 0 ? raw : 0;
}

let vpnLeave = 0;

function armVpnLeave(id) {
  vpnLeave = id || 0;
}

function disarmVpnLeave() {
  vpnLeave = 0;
}

function sendVpnLeave() {
  if (!vpnLeave) {
    return;
  }
  const body = new Blob([JSON.stringify({ id: vpnLeave })], { type: "application/json" });
  navigator.sendBeacon("/api/vpn/cancel", body);
}

async function finishVpnAction(body, response, okText, focus) {
  const id = readVpnJob(response);
  armVpnLeave(id);
  let state;
  try {
    state = await finishCommand(response, okText, true);
  } catch {
    state = { ok: false, timeout: false, finished: false };
  }
  if (state.timeout || state.ok) {
    if (state.ok) {
      await reloadProfiles(body, focus);
    }
    disarmVpnLeave();
    return state.ok === true;
  }
  if (state.finished) {
    disarmVpnLeave();
    return false;
  }
  noteAction("Réseau", "Cela peut prendre une minute, le temps de refaire et de vérifier les règles réseau.");
  const settled = await waitVpnJob(body, id, focus);
  disarmVpnLeave();
  if (settled) {
    noteAction("Résultat", okText);
    return true;
  }
  noteAction("Résultat", "Enregistrement indisponible.");
  return false;
}

async function runOp(body, op) {
  const named = op === "switch" || op === "test" || op === "default";
  const name = currentName(body);
  if (named && !name) {
    return;
  }
  beginAction("Commande VPN");
  if (named && name) {
    noteAction("Nom", name);
  }
  try {
    const response = await timed("/api/vpn/act", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(named ? { op, name } : { op }),
    });
    await finishVpnAction(body, response, "Commande exécutée.", "");
  } finally {
    endAction();
  }
}

async function addProfile(body, form) {
  const name = form.name.value.trim();
  const file = form.archive?.files?.[0];
  if (!NAME.test(name)) {
    notify(body, "Ce nom est refusé.");
    return;
  }
  if (!file || !file.name.toLowerCase().endsWith(".zip")) {
    notify(body, "L'archive est refusée.");
    return;
  }
  const query = new URLSearchParams({ proto: form.proto.value, brand: form.brand.value, name });
  beginAction("Importer");
  noteAction("Nom", name);
  noteAction("Archive", file.name);
  try {
    const response = await timed(`/api/vpn/import?${query}`, {
      method: "POST",
      headers: { "content-type": "application/zip" },
      body: file,
    });
    const saved = await finishVpnAction(body, response, "L'archive est importée.", name);
    if (saved) {
      form.name.value = "";
      form.archive.value = "";
    }
  } finally {
    endAction();
  }
}

async function removeProfile(body) {
  const name = currentName(body);
  if (!name) {
    return;
  }
  beginAction("Supprimer");
  noteAction("Nom", name);
  try {
    const response = await timed("/api/vpn/delete", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ name }),
    });
    await finishVpnAction(body, response, "Le profil est supprimé.", "");
  } finally {
    endAction();
  }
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
  if (!(form instanceof HTMLFormElement) || form.id !== "vpn-add") {
    return;
  }
  // This form creates a profile. The router must not reload the page over that result.
  event.preventDefault();
  event.stopImmediatePropagation();
  addProfile(document.body, form);
}

function clipVpnName(value) {
  return String(value || "")
    .replace(/[^A-Za-z0-9_-]/g, "")
    .slice(0, 32);
}

// A refused character never reaches the field. A paste keeps only the allowed characters.
function onNameBefore(event) {
  const field = event.target;
  if (!(field instanceof HTMLInputElement) || field.id !== "vpn-name") {
    return;
  }
  const raw = event.data;
  if (!raw || !/[^A-Za-z0-9_-]/.test(raw)) {
    return;
  }
  event.preventDefault();
  const kept = raw.replace(/[^A-Za-z0-9_-]/g, "");
  if (!kept) {
    return;
  }
  const start = field.selectionStart ?? field.value.length;
  const end = field.selectionEnd ?? start;
  field.setRangeText(kept, start, end, "end");
}

function onNameInput(event) {
  const field = event.target;
  if (!(field instanceof HTMLInputElement) || field.id !== "vpn-name") {
    return;
  }
  const cleaned = clipVpnName(field.value);
  if (cleaned === field.value) {
    return;
  }
  const at = field.selectionStart ?? cleaned.length;
  field.value = cleaned;
  field.setSelectionRange(Math.min(at, cleaned.length), Math.min(at, cleaned.length));
}

let watching = false;

export function watchVpn() {
  if (watching) {
    return;
  }
  watching = true;
  document.addEventListener("click", onClick);
  document.addEventListener("submit", onSubmit);
  document.addEventListener("beforeinput", onNameBefore);
  document.addEventListener("input", onNameInput);
  window.addEventListener("pagehide", sendVpnLeave);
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

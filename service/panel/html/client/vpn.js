import { beginAction, endAction, noteAction, noteCommands } from "./action.js";
import { refreshFooter } from "./footer.js";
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
  const connected = line.match(/^(?:Bascule vers|Switched to|Gewechselt zu|Cambio a) ([a-z0-9][a-z0-9-]{0,31})\.$/);
  if (connected) {
    return `Connecté à ${connected[1]}.`;
  }
  const legacy = line.match(/^Extrémité recalculée pour ([a-z0-9][a-z0-9-]{0,31})\.$/);
  if (legacy) {
    return `Adresse de ${legacy[1]} actualisée.`;
  }
  const removed = line.match(/^(?:Profil|Profile|Perfil) ([a-z0-9][a-z0-9-]{0,31}) (?:retiré|removed|retirado|entfernt)\.$/);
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

async function reloadProfiles(body, focus) {
  const response = await timed("/api/vpn");
  if (!response.ok) {
    notify(body, "Lecture indisponible.");
    return;
  }
  const data = await response.json();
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
    const data = await response.json().catch(() => ({}));
    noteCommands(data.commands);
    const text = data.message || data.text || (response.ok ? "Commande exécutée." : "Enregistrement indisponible.");
    noteAction("Résultat", noticePhrase(text));
    if (response.ok) {
      await reloadProfiles(body);
    }
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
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
    const data = await response.json().catch(() => ({}));
    noteCommands(data.commands);
    if (!response.ok) {
      noteAction("Résultat", data.message || "Enregistrement indisponible.");
      return;
    }
    noteAction("Résultat", data.text || "L'archive est importée.");
    form.name.value = "";
    form.archive.value = "";
    await reloadProfiles(body, name);
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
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
    const data = await response.json().catch(() => ({}));
    noteCommands(data.commands);
    if (!response.ok) {
      noteAction("Résultat", data.message || "Enregistrement indisponible.");
      return;
    }
    noteAction("Résultat", "Le profil est supprimé.");
    await reloadProfiles(body);
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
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

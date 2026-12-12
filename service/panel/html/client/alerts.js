import { beginAction, endAction, noteAction, noteCommands } from "./action.js";
import { applyLocale, phrase } from "./locale.js";
import { notify } from "./notice.js";
const KINDS = { chain: "Chaîne", clamonacc: "ClamOnAcc" };

function dayOf(time) {
  return String(time || "").slice(0, 10);
}

function readAlerts(body) {
  const node = body.querySelector("#alert-data");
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

function filtered(alerts, from, to) {
  return alerts.filter((item) => {
    const day = dayOf(item.time);
    if (from && day < from) {
      return false;
    }
    if (to && day > to) {
      return false;
    }
    return true;
  });
}

function currentId(body) {
  return body.querySelector("#alert-list a[aria-current='true']")?.dataset.id || "";
}

function mailParts(html) {
  const doc = new DOMParser().parseFromString(String(html || ""), "text/html");
  const cells = [...doc.querySelectorAll("td")];
  let title = "";
  let subtitle = "";
  const blocks = [];
  for (let index = 0; index < cells.length; index += 1) {
    const style = cells[index].getAttribute("style") || "";
    const text = cells[index].textContent.trim();
    if (style.includes("font-size: 22px")) {
      title = text;
      continue;
    }
    if (style.includes("#44aae6")) {
      subtitle = text;
      continue;
    }
    if (!style.includes("font-size: 16px")) {
      continue;
    }
    const detail = cells[index + 1]?.textContent.trim() || "";
    if (text && detail) {
      blocks.push({ heading: text, text: detail });
    }
  }
  return { title: title || doc.title.trim(), subtitle, blocks };
}

function infoCard(doc, heading, text, level) {
  const card = doc.createElement("article");
  card.className = "card alert-block";
  const title = doc.createElement(level);
  title.className = "label";
  title.textContent = heading;
  card.append(title);
  if (text) {
    const body = doc.createElement("p");
    body.className = "frame alert-text";
    body.textContent = text;
    card.append(body);
  }
  return card;
}

function paintSheet(body, html) {
  const sheet = body.querySelector("#alert-sheet");
  const blocks = sheet?.querySelector(".alert-blocks");
  if (!sheet || !blocks) {
    return;
  }
  const parts = mailParts(html);
  const doc = body.ownerDocument;
  blocks.replaceChildren();
  if (parts.title || parts.subtitle) {
    blocks.append(infoCard(doc, parts.title || "Alerte", parts.subtitle, "h2"));
  }
  for (const block of parts.blocks) {
    blocks.append(infoCard(doc, block.heading, block.text, "h3"));
  }
  sheet.hidden = false;
}

function hideDetail(body) {
  const sheet = body.querySelector("#alert-sheet");
  const archive = body.querySelector("#alert-archive");
  const remove = body.querySelector("#alert-delete");
  if (sheet) {
    sheet.hidden = true;
    sheet.querySelector(".alert-blocks")?.replaceChildren();
  }
  if (archive) {
    archive.hidden = true;
    archive.removeAttribute("href");
  }
  if (remove) {
    remove.hidden = true;
  }
}

function alertLink(doc, item) {
  const link = doc.createElement("a");
  link.className = "alert-item";
  link.href = `#${item.id}`;
  link.dataset.id = item.id;
  const time = doc.createElement("span");
  time.className = "time";
  time.textContent = item.time;
  const kind = doc.createElement("span");
  kind.className = "kind";
  kind.dataset.kind = item.kind;
  kind.textContent = phrase(KINDS[item.kind] || item.kind);
  const title = doc.createElement("span");
  title.className = "title";
  title.textContent = item.title;
  link.append(time, kind, title);
  return link;
}

function markCurrent(list, id) {
  let chosen = null;
  for (const link of list.querySelectorAll("a")) {
    if (link.dataset.id === id) {
      link.setAttribute("aria-current", "true");
      chosen = link;
    } else {
      link.removeAttribute("aria-current");
    }
  }
  chosen?.scrollIntoView({ block: "nearest" });
  return chosen;
}

function clearDates(body) {
  const from = body.querySelector("#alert-from");
  const to = body.querySelector("#alert-to");
  if (from) {
    from.value = "";
  }
  if (to) {
    to.value = "";
  }
}

function spanDates(body) {
  const days = readAlerts(body)
    .map((item) => dayOf(item.time))
    .filter(Boolean)
    .sort();
  const from = body.querySelector("#alert-from");
  const to = body.querySelector("#alert-to");
  if (!from || !to) {
    return;
  }
  if (!days.length) {
    from.value = "";
    to.value = "";
    return;
  }
  from.value = days[0];
  to.value = days[days.length - 1];
}

function setSide(body, shown) {
  const side = body.querySelector(".alert-side");
  if (side) {
    side.hidden = !shown;
  }
}

function hideBlank(body) {
  const view = body.querySelector(".alert-view");
  setSide(body, true);
  if (view) {
    view.hidden = false;
  }
}

function showBlank(body) {
  const list = body.querySelector("#alert-list");
  const view = body.querySelector(".alert-view");
  if (list) {
    list.replaceChildren();
  }
  setSide(body, false);
  if (view) {
    view.hidden = true;
  }
}

function syncClear(body) {
  const button = body.querySelector("#alert-clear");
  if (button) {
    button.hidden = readAlerts(body).length === 0;
  }
}

function newestFirst(alerts) {
  return alerts.sort((left, right) => String(right.time).localeCompare(String(left.time)));
}

async function renderList(body) {
  const list = body.querySelector("#alert-list");
  if (!list) {
    return;
  }
  if (!readAlerts(body).length) {
    clearDates(body);
  }
  syncClear(body);
  const from = body.querySelector("#alert-from")?.value || "";
  const to = body.querySelector("#alert-to")?.value || "";
  const previous = currentId(body);
  const alerts = newestFirst(filtered(readAlerts(body), from, to));
  if (!alerts.length) {
    hideDetail(body);
    showBlank(body);
    return;
  }
  hideBlank(body);
  list.replaceChildren();
  const doc = body.ownerDocument;
  for (const item of alerts) {
    list.append(alertLink(doc, item));
  }
  const kept = alerts.some((item) => item.id === previous) ? previous : alerts[0].id;
  markCurrent(list, kept);
  // The load promise stays open until the selected alert is on the page.
  await showSelected(body);
}

async function showSelected(body) {
  const id = currentId(body);
  const sheet = body.querySelector("#alert-sheet");
  const archive = body.querySelector("#alert-archive");
  const remove = body.querySelector("#alert-delete");
  if (!id || !sheet) {
    hideDetail(body);
    return;
  }
  const response = await fetch(`/api/alerts/${id}`);
  if (!response.ok) {
    notify(body, "Lecture indisponible.");
    hideDetail(body);
    return;
  }
  const data = await response.json();
  paintSheet(body, data.html || "");
  // A detached page is translated after import, while the French source is still intact.
  if (body.ownerDocument === document) {
    applyLocale(document);
  }
  if (archive) {
    archive.hidden = false;
    archive.href = `/api/alerts/${id}/archive`;
  }
  if (remove) {
    remove.hidden = false;
  }
}

async function reload(body) {
  const response = await fetch("/api/alerts");
  if (!response.ok) {
    notify(body, "Lecture indisponible.");
    return;
  }
  const data = await response.json();
  const node = body.querySelector("#alert-data");
  if (node) {
    node.textContent = JSON.stringify(data.alerts || []);
  }
  spanDates(body);
  await renderList(body);
}

async function removeCurrent(body) {
  const id = currentId(body);
  if (!id) {
    return;
  }
  beginAction("Supprimer l'alerte");
  noteAction("Identifiant", id);
  try {
    const response = await fetch(`/api/alerts/${id}/delete`, { method: "POST" });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      noteCommands(data.commands);
      noteAction("Résultat", "Enregistrement indisponible.");
      return;
    }
    noteAction("Résultat", "L'alerte est supprimée.");
    noteCommands(data.commands);
    await reload(body);
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
  } finally {
    endAction();
  }
}

async function removeAll(body) {
  beginAction("Supprimer toutes les alertes");
  try {
    const response = await fetch("/api/alerts/clear", { method: "POST" });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      noteCommands(data.commands);
      noteAction("Résultat", "Enregistrement indisponible.");
      return;
    }
    noteAction("Résultat", "Toutes les alertes sont supprimées.");
    noteCommands(data.commands);
    await reload(body);
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
  } finally {
    endAction();
  }
}

function onChange(event) {
  const body = document.body;
  if (body.dataset.panel !== "alerts") {
    return;
  }
  if (event.target.id === "alert-from" || event.target.id === "alert-to") {
    renderList(body);
  }
}

function onClick(event) {
  const body = document.body;
  if (body.dataset.panel !== "alerts") {
    return;
  }
  const link = event.target.closest("#alert-list a");
  if (link) {
    event.preventDefault();
    markCurrent(body.querySelector("#alert-list"), link.dataset.id || "");
    showSelected(body);
  }
  if (event.target.closest("#alert-delete")) {
    removeCurrent(body);
  }
  if (event.target.closest("#alert-clear")) {
    removeAll(body);
  }
}

let watching = false;

export function watchAlerts() {
  if (watching) {
    return;
  }
  watching = true;
  document.addEventListener("change", onChange);
  document.addEventListener("click", onClick);
  document.addEventListener("liltress-locale", () => {
    if (document.body.dataset.panel === "alerts") {
      renderList(document.body);
    }
  });
}

export async function loadAlerts(body) {
  const response = await fetch("/api/alerts");
  if (!response.ok) {
    notify(body, "Lecture indisponible.");
    return;
  }
  const data = await response.json();
  const node = body.querySelector("#alert-data");
  if (node) {
    node.textContent = JSON.stringify(data.alerts || []);
  }
  spanDates(body);
  await renderList(body);
}

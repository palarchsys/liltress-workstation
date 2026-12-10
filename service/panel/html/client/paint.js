import { loadAlerts, watchAlerts } from "./alerts.js";
import { loadVpn, watchVpn } from "./vpn.js";
import { balanceColumns } from "./balance.js";
import { publicPath } from "./paths.js";
import { columnCard, fillList, targetCard } from "./cards.js";
import { esc, fileIcon, folderIcon, rootCard } from "./dom.js";
import { phrase } from "./locale.js";
import { notify } from "./notice.js";
import { watchRoots } from "./roots.js";
import { watchTargets } from "./targets.js";

function fillRoots(body, data) {
  const live = ["aide", "clamav", "clamonacc"].includes(body.dataset.panel);
  fillList(
    body.querySelector(".roots"),
    (data.roots || []).map((item) => rootCard(item, folderIcon(), live)).join(""),
  );
  fillGrouped(body, data, "dossier");
}

function fileCards(items, live) {
  return (items || []).map((item) => rootCard(item, fileIcon(), live)).join("");
}

function fillFiles(body, data) {
  const live = ["auditd", "fingerprint"].includes(body.dataset.panel);
  const baseList = body.querySelector(".file-grid.file-base");
  fillList(baseList, fileCards(data.files, live));
  const baseSection = baseList && baseList.closest("section");
  if (baseSection) {
    baseSection.hidden = (data.files || []).length === 0;
  }
  fillList(body.querySelector(".file-grid.file-user"), fileCards(data.included, live));
  fillGrouped(body, data, "fichier");
}

function cardWord(item, word) {
  return item.plain ? "" : word;
}

function folderCards(items, locked, word) {
  return items.map((item) => targetCard(item.title, item.paths, locked, cardWord(item, word)));
}

function paintFolders(list, items, locked, word, balance) {
  const cards = folderCards(items, locked, word);
  fillList(list, cards.join(""));
  if (balance) {
    balanceColumns(list, 3);
  }
  return cards.length;
}

function fillGrouped(body, data, word) {
  const baseList = body.querySelector(".excl-list.excl-base");
  const baseCount = paintFolders(baseList, data.base || [], true, word, true);
  const baseSection = baseList && baseList.closest("section");
  if (baseSection) {
    baseSection.hidden = baseCount === 0;
  }
  const activeList = body.querySelector(".excl-list.excl-scan") || body.querySelector(".excl-list:not(.excl-base):not(.excl-lift)");
  const scanned = activeList && activeList.classList.contains("excl-scan");
  paintFolders(activeList, data.activePaths || [], false, word, scanned);
  paintFolders(body.querySelector(".excl-list.excl-lift"), data.lifted || [], false, word, true);
}

function fillColumns(body, data) {
  const lists = body.querySelectorAll(".excl-list.excl-base");
  const base = (data.base || []).map((item) => columnCard(item, true));
  const active = (data.active || []).map((item) => columnCard(item, false));
  fillList(lists[0], base.join(""));
  balanceColumns(lists[0], 3);
  const baseSection = lists[0] && lists[0].closest("section");
  if (baseSection) {
    baseSection.hidden = base.length === 0;
  }
  fillList(lists[1], active.join(""));
}

function usbLine(item) {
  const name = `<span class="root-path">${esc(item.name)}</span>`;
  const value = `<span class="usb-value">${esc(item.value)}</span>`;
  return `<article class="root"><p class="root-line">${fileIcon()}${name}${value}</p></article>`;
}

function usbMarkup(data) {
  const rows = (data.summary || []).map(usbLine).join("");
  if (!rows) {
    const missing = data.missing || data.source || "";
    return `<article class="root"><p class="root-line">${fileIcon()}<span class="root-path">${esc(missing)}</span></p></article>`;
  }
  return `<p class="usb-source">${esc(data.source || "")}</p>${rows}`;
}

function responseRow(row) {
  return `<tr><td>${esc(row.id)}</td><td>${esc(row.category)}</td><td>${esc(row.action)}</td><td>${esc(row.when)}</td></tr>`;
}

function responseMarkup(rows) {
  const body = rows.map(responseRow).join("");
  const head = "<tr><th>Identifiant</th><th>Catégorie</th><th>Action</th><th>Moment</th></tr>";
  return `<h2 class="section-title">Réponse</h2><table class="response-table"><thead>${head}</thead><tbody>${body}</tbody></table>`;
}

function fillResponses(body, data) {
  const main = body.querySelector(".main");
  if (!main) {
    return;
  }
  const existing = main.querySelector(".response-block");
  const rows = data.responses || [];
  if (!rows.length) {
    if (existing) {
      existing.remove();
    }
    return;
  }
  const section = existing || body.ownerDocument.createElement("section");
  section.className = "section response-block";
  section.innerHTML = responseMarkup(rows);
  if (!existing) {
    main.appendChild(section);
  }
}

function fillUsb(body, data) {
  fillList(body.querySelector(".analyze-grid"), usbMarkup(data));
}

function serviceHref(href) {
  if (String(href).startsWith("/")) {
    return href;
  }
  return publicPath(href);
}

function mosaicCard(dir) {
  const chips = dir.services
    .map((service) => {
      const href = serviceHref(service.href);
      return `<li><a class="svc ${esc(service.kind)}" href="${esc(href)}">${esc(service.name)}</a></li>`;
    })
    .join("");
  return `<article class="dir"><h2 class="dir-name">${folderIcon()}<span>${esc(dir.path)}</span></h2><div class="frame"><ul class="services">${chips}</ul></div></article>`;
}

function fillMosaic(body, data) {
  const mosaic = body.querySelector(".mosaic");
  const dirs = data.dirs || [];
  // French source is the locale key. applyLocale translates a truly empty mosaic.
  if (!dirs.length) {
    const note = body.ownerDocument.createElement("p");
    note.className = "mosaic-empty";
    note.textContent = "Aucun dossier.";
    if (mosaic) {
      mosaic.replaceChildren(note);
    }
    return;
  }
  fillList(mosaic, dirs.map((dir) => mosaicCard(dir)).join(""));
}

const FILL = {
  roots: fillRoots,
  files: fillFiles,
  columns: fillColumns,
  usbguard: fillUsb,
  mosaic: fillMosaic,
};

async function loadPanel(body, pageUrl) {
  const panel = body.dataset.panel;
  if (panel === "alerts") {
    await loadAlerts(body);
    return;
  }
  if (panel === "vpn") {
    await loadVpn(body);
    return;
  }
  if (!panel) {
    return;
  }
  const response = await fetch(`/api/${panel}`);
  if (!response.ok) {
    notify(body, phrase("Lecture indisponible."));
    return;
  }
  showPanel(body, await response.json(), pageUrl);
}

function showPanel(body, data, pageUrl) {
  const fill = FILL[data.kind];
  if (fill) {
    fill(body, data, pageUrl);
  }
  fillResponses(body, data);
}

export async function paint(root, pageUrl) {
  const body = root.body || root;
  await loadPanel(body, pageUrl);
}

watchRoots(showPanel);
watchTargets(showPanel);
watchAlerts();
watchVpn();

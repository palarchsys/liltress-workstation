import { esc, folderIcon, trash } from "./dom.js";

function pathRows(paths, locked) {
  return paths.map((item) => `<li>${trash(locked)}<span>${esc(item)}</span></li>`).join("");
}

export function targetCard(title, paths, locked, word) {
  const label = word ? `Cibles du ${word} <span class="root-path">${esc(title)}</span>` : esc(title);
  const list = paths.length ? `<ul class="path-list">${pathRows(paths, locked)}</ul>` : "";
  return `<article class="excl-card"><div class="excl-head">${folderIcon()}<span class="excl-label">${label}</span></div>${list}</article>`;
}

let fieldCount = 0;

function columnInput(column) {
  fieldCount += 1;
  const id = `target-path-${fieldCount}`;
  const holder = esc(column.placeholder || "");
  const label = esc(column.title || "Chemin");
  const submit = esc(column.submit || "Exclure");
  return [
    `<form class="column-add" method="post">`,
    `<label class="visually-hidden" for="${id}">${label}</label>`,
    `<input id="${id}" class="field" name="path" type="text" required maxlength="4096" placeholder="${holder}" autocomplete="off" autocorrect="off" autocapitalize="none" spellcheck="false" enterkeyhint="done" />`,
    `<input type="hidden" name="op" value="add" />`,
    `<button class="btn primary" type="submit">${submit}</button>`,
    `</form>`,
  ].join("");
}

export function columnCard(column, locked) {
  const input = locked ? "" : columnInput(column);
  const list = column.paths.length ? `<ul class="path-list">${pathRows(column.paths, locked)}</ul>` : "";
  return `<article class="excl-card"><div class="excl-head">${folderIcon()}<span class="excl-label">${esc(column.title)}</span></div>${input}${list}</article>`;
}

export function fillList(node, cards) {
  if (node) {
    node.innerHTML = cards;
  }
}

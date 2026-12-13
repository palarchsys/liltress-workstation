const FOLDER =
  '<svg class="folder-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M10 4H4c-1.1 0-1.99.9-1.99 2L2 18c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"></path></svg>';

const FILE =
  '<svg class="file-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M6 2h8l6 6v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zm7 1.5V9h5.5L13 3.5z"></path></svg>';

const TRASH =
  '<svg class="trash-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M6 19c0 1.1.9 2 2 2h8c1.1 0 2-.9 2-2V7H6v12zM19 4h-3.5l-1-1h-5l-1 1H5v2h14V4z"></path></svg>';

export function esc(value) {
  return String(value).replace(/[&<>"]/g, (char) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[char]);
}

export function folderIcon() {
  return FOLDER;
}

export function fileIcon() {
  return FILE;
}

export function trash(locked) {
  if (locked) {
    return `<span class="trash is-locked" aria-disabled="true" aria-label="Cible de base">${TRASH}</span>`;
  }
  return `<button class="trash" type="button" aria-label="Retirer">${TRASH}</button>`;
}

function switchRole() {
  if (typeof HTMLInputElement !== "undefined" && "switch" in HTMLInputElement.prototype) {
    return "";
  }
  return ' role="switch"';
}

function liveSwitch(path, on, word) {
  const checked = on ? " checked" : "";
  return `<label class="switch-label"><input class="switch" type="checkbox" switch${switchRole()}${checked} aria-checked="${on}" aria-label="${path} ${word}"></label>`;
}

export function rootCard(item, icon, live, fixed) {
  const state = item.on ? " on" : "";
  const word = item.on ? "activé" : "désactivé";
  const path = esc(item.path);
  let control = "";
  if (!fixed) {
    control = live
      ? liveSwitch(path, item.on, word)
      : `<span class="switch${state}" role="switch" aria-checked="${item.on}" aria-label="${path} ${word}"></span>`;
  }
  const remove = item.user ? `<button class="trash" type="button" aria-label="Retirer ${path}">${TRASH}</button>` : "";
  return `<article class="root"><p class="root-line">${icon}<span class="root-path">${path}</span>${remove}${control}</p></article>`;
}

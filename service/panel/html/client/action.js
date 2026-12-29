import { applyLocale, phraseLine, writePhrase } from "./locale.js";

const SVG_NS = "http://www.w3.org/2000/svg";

let dialog = null;
let log = null;
let close = null;
let spin = null;
let busy = false;
let sources = [];

function svgNode(doc, name, attrs) {
  const node = doc.createElementNS(SVG_NS, name);
  for (const [key, value] of Object.entries(attrs)) {
    node.setAttribute(key, value);
  }
  return node;
}

function statusIcon(doc, className, shape) {
  const svg = svgNode(doc, "svg", { class: className, viewBox: "0 0 24 24", "aria-hidden": "true" });
  svg.append(shape);
  return svg;
}

function statusBox(doc) {
  const box = doc.createElement("div");
  box.className = "action-status";
  const meter = doc.createElement("progress");
  meter.className = "visually-hidden";
  meter.setAttribute("aria-label", "Chargement");
  const ring = svgNode(doc, "circle", {
    cx: "12",
    cy: "12",
    r: "8.5",
    fill: "none",
    stroke: "currentColor",
    "stroke-width": "2.25",
    "stroke-linecap": "round",
    "stroke-dasharray": "16 38",
  });
  // Lowest stroke of the check meets the ring's outer bottom, so the fade does not jump.
  const mark = svgNode(doc, "path", {
    d: "M6.2 16.3 10 20.1 17.8 11.7",
    fill: "none",
    stroke: "currentColor",
    "stroke-width": "2.25",
    "stroke-linecap": "round",
    "stroke-linejoin": "round",
  });
  box.append(meter, statusIcon(doc, "action-ring", ring), statusIcon(doc, "action-mark", mark));
  return box;
}

function showSpin(done) {
  if (!spin) {
    return;
  }
  spin.classList.toggle("is-done", done);
  const meter = spin.querySelector("progress");
  if (meter) {
    meter.hidden = done;
  }
}

function paintLog() {
  log.value = sources
    .map((row) => {
      const label = phraseLine(row.label);
      const text = phraseLine(row.text);
      if (row.label === "Journal") {
        return `${label} :\n${text.replace(/^\n+/, "\n")}`;
      }
      return `${label} : ${text}`;
    })
    .join("\n");
  log.scrollTop = log.scrollHeight;
  log.scrollLeft = 0;
}

function pushLine(label, text) {
  sources.push({ label, text: String(text) });
  paintLog();
}

function ensureDialog() {
  if (dialog) {
    return;
  }
  const doc = document;
  dialog = doc.createElement("dialog");
  dialog.className = "action-dialog";
  dialog.setAttribute("aria-labelledby", "action-title");
  const head = doc.createElement("div");
  head.className = "action-head";
  const title = doc.createElement("h1");
  title.id = "action-title";
  title.className = "action-title";
  writePhrase(title, "Action");
  spin = statusBox(doc);
  head.append(title, spin);
  const frame = doc.createElement("div");
  frame.className = "action-log-frame";
  log = doc.createElement("textarea");
  log.className = "action-log";
  log.readOnly = true;
  log.wrap = "off";
  log.spellcheck = false;
  log.setAttribute("aria-label", "Journal");
  frame.append(log);
  close = doc.createElement("button");
  close.type = "button";
  close.className = "btn action-close";
  writePhrase(close, "Fermer");
  close.disabled = true;
  close.addEventListener("click", () => dialog.close());
  dialog.addEventListener("cancel", (event) => {
    if (busy) {
      event.preventDefault();
    }
  });
  dialog.append(head, frame, close);
  doc.body.append(dialog);
  applyLocale(dialog);
  doc.body.addEventListener("liltress-locale", () => {
    applyLocale(dialog);
    paintLog();
  });
}

export function beginAction(title) {
  ensureDialog();
  sources = [];
  log.value = "";
  close.disabled = true;
  showSpin(false);
  busy = true;
  pushLine("Action", title);
  if (!dialog.open) {
    dialog.showModal();
  }
}

export function noteAction(label, text) {
  if (!log || !text) {
    return;
  }
  pushLine(label, text);
}

// Chunks arrive before the command exits. They extend the open journal row.
export function appendAction(text) {
  if (!log || !text) {
    return;
  }
  const last = sources.at(-1);
  if (last && last.label === "Journal") {
    last.text += text;
    paintLog();
    return;
  }
  pushLine("Journal", text);
}

export function noteCommands(lines) {
  if (!Array.isArray(lines)) {
    return;
  }
  for (const command of lines) {
    if (command) {
      noteAction("Commande", String(command));
    }
  }
}

export function endAction() {
  busy = false;
  showSpin(true);
  if (close) {
    close.disabled = false;
    close.focus();
  }
}

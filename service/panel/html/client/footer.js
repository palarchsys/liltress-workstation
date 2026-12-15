import { phrase } from "./locale.js";

function part(doc, label, value) {
  const node = doc.createElement("span");
  node.className = "foot-part";
  const name = doc.createElement("span");
  name.className = "foot-label";
  name.textContent = phrase(label);
  const shown = doc.createElement("span");
  shown.className = "foot-value";
  shown.textContent = value || phrase("Indisponible.");
  node.append(name, shown);
  return node;
}

function rule(doc) {
  const node = doc.createElement("span");
  node.className = "foot-rule";
  node.setAttribute("aria-hidden", "true");
  return node;
}

function paint(bar, data) {
  const doc = bar.ownerDocument;
  const nodes = [
    part(doc, "Adresse publique", data.publicIp),
    rule(doc),
    part(doc, "Géolocalisation", data.place),
    rule(doc),
    part(doc, "Adresse tailnet", data.tailscale),
  ];
  if (data.vpnIp) {
    nodes.push(rule(doc), part(doc, "Adresse VPN", data.vpnIp));
  }
  bar.replaceChildren(...nodes);
}

function hostOf(body) {
  return body.querySelector(".shell") || (body.classList.contains("gate") ? body : null);
}

const EMPTY = { publicIp: "", place: "", tailscale: "", vpnIp: "" };
let freshToken = 0;

function showBar(bar, data) {
  const next = data || EMPTY;
  bar.dataset.raw = JSON.stringify(next);
  bar.dataset.loading = "0";
  paint(bar, next);
}

function loadBar(bar, fresh) {
  const token = ++freshToken;
  bar.dataset.loading = "1";
  const path = fresh ? "/api/footer?fresh=1" : "/api/footer";
  fetch(path, { cache: "no-store" })
    .then((response) => (response.ok ? response.json() : null))
    .then((data) => {
      if (token === freshToken) {
        showBar(bar, data);
      }
    })
    .catch(() => {
      if (token === freshToken) {
        showBar(bar, EMPTY);
      }
    });
}

export function refreshFooter() {
  const host = hostOf(document.body);
  const bar = host && host.querySelector(":scope > .panel-foot");
  if (bar) {
    loadBar(bar, true);
  }
}

function loginGate(body) {
  return Boolean(body.querySelector('form[action="/login"], form[action="/login/reset"]'));
}

export function mountFooter(root) {
  const body = root.body || root;
  if (loginGate(body)) {
    return;
  }
  const host = hostOf(body);
  if (!host) {
    return;
  }
  let bar = host.querySelector(":scope > .panel-foot");
  if (!bar) {
    bar = body.ownerDocument.createElement("footer");
    bar.className = "panel-foot";
    host.append(bar);
  }
  if (bar.dataset.locale !== "1") {
    bar.dataset.locale = "1";
    body.addEventListener("liltress-locale", () => {
      if (bar.dataset.raw) {
        paint(bar, JSON.parse(bar.dataset.raw));
      }
    });
  }
  if (bar.dataset.raw) {
    paint(bar, JSON.parse(bar.dataset.raw));
    return;
  }
  if (bar.dataset.loading === "1") {
    return;
  }
  loadBar(bar, false);
}

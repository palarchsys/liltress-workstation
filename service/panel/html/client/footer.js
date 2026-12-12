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
  bar.replaceChildren(
    part(doc, "Adresse publique", data.publicIp),
    rule(doc),
    part(doc, "Géolocalisation", data.place),
    rule(doc),
    part(doc, "Adresse tailnet", data.tailscale),
  );
}

function hostOf(body) {
  return body.querySelector(".shell") || (body.classList.contains("gate") ? body : null);
}

export function mountFooter(root) {
  const body = root.body || root;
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
  const show = (data) => {
    bar.dataset.raw = JSON.stringify(data);
    paint(bar, data);
  };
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
  bar.dataset.loading = "1";
  fetch("/api/footer")
    .then((response) => (response.ok ? response.json() : null))
    .then((data) => show(data || { publicIp: "", place: "", tailscale: "" }))
    .catch(() => show({ publicIp: "", place: "", tailscale: "" }));
}

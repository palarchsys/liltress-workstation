import { phrase } from "./locale.js";
import { notify } from "./notice.js";
import { productOf } from "./paths.js";

const PANELS = new Set(["aide", "clamav", "clamonacc"]);
const FILE_PANELS = new Set(["auditd", "fingerprint"]);

function productName() {
  return productOf(location.pathname);
}

function setBusy(zone, busy) {
  if (!zone) {
    return;
  }
  for (const input of zone.querySelectorAll("input.switch")) {
    input.disabled = busy;
  }
}

function focusSwitch(body, path) {
  for (const card of body.querySelectorAll(".roots .root, .file-grid .root")) {
    if (card.querySelector(".root-path")?.textContent !== path) {
      continue;
    }
    card.querySelector("input.switch")?.focus();
    return;
  }
}

async function reload(body, apply) {
  const response = await fetch(`/api/${productName()}/${body.dataset.panel}`);
  if (!response.ok) {
    return;
  }
  apply(body, await response.json());
}

async function toggleRoot(body, input, apply) {
  const wanted = input.checked;
  const path = input.closest(".root")?.querySelector(".root-path")?.textContent || "";
  input.setAttribute("aria-checked", String(wanted));
  setBusy(input.closest(".roots"), true);
  try {
    const response = await fetch(`/api/${productName()}/${body.dataset.panel}/root`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ path, on: wanted }),
    });
    if (!response.ok) {
      notify(body, phrase("Enregistrement indisponible."));
      await reload(body, apply);
      return;
    }
    const data = await response.json();
    apply(body, data);
    const saved = (data.roots || []).find((item) => item.path === path);
    if (!saved || saved.on !== wanted) {
      notify(body, phrase("L'état de base est conservé."));
    }
    focusSwitch(body, path);
  } catch {
    notify(body, phrase("Enregistrement indisponible."));
    input.checked = !wanted;
    input.setAttribute("aria-checked", String(!wanted));
  } finally {
    setBusy(body.querySelector(".roots"), false);
  }
}

function fileStillOn(data, path) {
  return [...(data.files || []), ...(data.included || [])].some((item) => item.path === path && item.on);
}

async function toggleFile(body, input, apply) {
  const wanted = input.checked;
  const path = input.closest(".root")?.querySelector(".root-path")?.textContent || "";
  const zone = input.closest(".file-grid");
  input.setAttribute("aria-checked", String(wanted));
  setBusy(zone, true);
  try {
    const response = await fetch(`/api/${productName()}/${body.dataset.panel}/target`, {
      method: "POST",
      headers: { "content-type": "application/json", accept: "application/json" },
      body: JSON.stringify({ op: wanted ? "add" : "del", path }),
    });
    if (!response.ok) {
      notify(body, phrase("Enregistrement indisponible."));
      await reload(body, apply);
      return;
    }
    const data = await response.json();
    apply(body, data);
    if (!wanted && (data.result === "base" || fileStillOn(data, path))) {
      notify(body, phrase("L'état de base est conservé."));
    }
    focusSwitch(body, path);
  } catch {
    notify(body, phrase("Enregistrement indisponible."));
    input.checked = !wanted;
    input.setAttribute("aria-checked", String(!wanted));
  } finally {
    setBusy(zone, false);
  }
}

function onChange(body, apply, event) {
  const input = event.target;
  if (!(input instanceof HTMLInputElement) || !input.classList.contains("switch")) {
    return;
  }
  toggleRoot(body, input, apply);
}

let watching = false;

// Navigation copies markup and drops listeners that were attached to it.
export function watchRoots(apply) {
  if (watching) {
    return;
  }
  watching = true;
  document.addEventListener("change", (event) => {
    const input = event.target;
    const body = document.body;
    if (!(input instanceof HTMLInputElement) || !input.classList.contains("switch")) {
      return;
    }
    const zone = input.closest(".roots, .file-grid");
    if (zone && zone.classList.contains("file-grid") && FILE_PANELS.has(body.dataset.panel)) {
      toggleFile(body, input, apply);
      return;
    }
    if (!input.closest(".roots") || !PANELS.has(body.dataset.panel)) {
      return;
    }
    onChange(body, apply, event);
  });
}

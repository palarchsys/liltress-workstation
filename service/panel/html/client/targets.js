import { phrase } from "./locale.js";
import { clearNotice, notify } from "./notice.js";
import { productOf } from "./paths.js";

const PANELS = new Set(["aide", "clamav", "clamonacc", "auditd", "fingerprint", "rkhunter", "chkrootkit"]);
const NOTICES = {
  base: "L'état de base est conservé.",
  same: "Cette cible est déjà enregistrée.",
  root: "Ce chemin n'est pas dans un dossier racine actif.",
  lift: "Ce chemin n'est pas une exclusion de base.",
};

let watching = false;

function productName() {
  return productOf(location.pathname);
}

function targetForm(node) {
  return node instanceof HTMLFormElement && (node.classList.contains("excl-add") || node.classList.contains("column-add"));
}

function markInvalid(input, message) {
  input.setCustomValidity(message);
  input.setAttribute("aria-invalid", "true");
  input.reportValidity();
}

function markValid(input) {
  input.setCustomValidity("");
  input.removeAttribute("aria-invalid");
}

function rowPath(button) {
  const li = button.closest("li");
  if (li) {
    return li.querySelector("span")?.textContent.trim() || "";
  }
  return button.closest(".root-line")?.querySelector(".root-path")?.textContent.trim() || "";
}

function release(control) {
  if (control && control.isConnected) {
    control.disabled = false;
  }
}

async function send(body, apply, op, path, control, input, action) {
  if (control) {
    control.disabled = true;
  }
  const payload = { op, path };
  if (action) {
    payload.action = action;
  }
  try {
    const response = await fetch(`/api/${productName()}/${body.dataset.panel}/target`, {
      method: "POST",
      headers: { "content-type": "application/json", accept: "application/json" },
      body: JSON.stringify(payload),
    });
    if (!response.ok) {
      notify(body, phrase("Enregistrement indisponible."));
      return;
    }
    const data = await response.json();
    if (input && data.result === "ok") {
      input.value = "";
    }
    apply(body, data);
    if (data.result === "ok") {
      clearNotice(body);
      if (input?.isConnected) {
        input.focus();
      }
      return;
    }
    if (NOTICES[data.result]) {
      notify(body, phrase(NOTICES[data.result]));
    }
  } catch {
    notify(body, phrase("Enregistrement indisponible."));
  } finally {
    release(control);
  }
}

function onSubmit(apply, event) {
  const form = event.target;
  const body = document.body;
  if (!targetForm(form) || !PANELS.has(body.dataset.panel)) {
    return;
  }
  event.preventDefault();
  const input = form.querySelector('input[name="path"]');
  const path = input ? input.value.trim() : "";
  if (!input || !path) {
    if (input) {
      markInvalid(input, "Indiquez un chemin.");
    }
    return;
  }
  markValid(input);
  const button = form.querySelector('button[type="submit"]');
  send(body, apply, "add", path, button, input, form.dataset.action || "");
}

function onTrash(apply, event) {
  const button = event.target.closest("button.trash");
  const body = document.body;
  if (!button || button.disabled || !PANELS.has(body.dataset.panel)) {
    return;
  }
  const path = rowPath(button);
  if (!path) {
    return;
  }
  const action = button.closest("[data-action]")?.dataset.action || "";
  send(body, apply, "del", path, button, null, action);
}

function onInput(event) {
  const input = event.target;
  if (input instanceof HTMLInputElement && input.name === "path") {
    markValid(input);
  }
}

// Navigation copies markup and drops listeners that were attached to it.
export function watchTargets(apply) {
  if (watching) {
    return;
  }
  watching = true;
  document.addEventListener("submit", (event) => onSubmit(apply, event));
  document.addEventListener("click", (event) => onTrash(apply, event));
  document.addEventListener("input", onInput);
}

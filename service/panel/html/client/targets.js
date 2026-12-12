import { beginAction, endAction, noteAction, noteCommands } from "./action.js";
import { phrase, sourceOf } from "./locale.js";
import { clearNotice } from "./notice.js";
const PANELS = new Set(["aide", "clamav", "clamonacc", "auditd", "fingerprint", "rkhunter", "chkrootkit"]);
const NOTICES = {
  base: "L'état de base est conservé.",
  same: "Cette cible est déjà enregistrée.",
  root: "Ce chemin n'est pas dans un dossier racine actif.",
  lift: "Ce chemin n'est pas une exclusion de base.",
};

let watching = false;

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
    const response = await fetch(`/api/${body.dataset.panel}/target`, {
      method: "POST",
      headers: { "content-type": "application/json", accept: "application/json" },
      body: JSON.stringify(payload),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      noteCommands(data.commands);
      noteAction("Résultat", data.message || "Enregistrement indisponible.");
      return;
    }
    if (input && data.result === "ok") {
      input.value = "";
    }
    apply(body, data);
    if (data.result === "ok") {
      clearNotice(body);
      noteAction("Résultat", op === "add" ? "La cible est enregistrée." : "La cible est retirée.");
      noteCommands(data.commands);
      return;
    }
    noteAction("Résultat", NOTICES[data.result] || "Enregistrement indisponible.");
    noteCommands(data.commands);
  } catch {
    noteAction("Résultat", "Enregistrement indisponible.");
  } finally {
    release(control);
    endAction();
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
      markInvalid(input, phrase("Indiquez un chemin."));
    }
    return;
  }
  markValid(input);
  const button = form.querySelector('button[type="submit"]');
  beginAction((button && sourceOf(button)) || "Action");
  noteAction("Chemin", path);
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
  beginAction("Supprimer");
  noteAction("Chemin", path);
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

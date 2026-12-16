import { appendAction, noteAction, noteCommands } from "./action.js";

function commandMessage(data, response, okText) {
  if (data.message) {
    return data.message;
  }
  if (data.text) {
    return data.text;
  }
  if (response.ok) {
    return okText;
  }
  return "Enregistrement indisponible.";
}

function applyCommandEvent(row, state) {
  if (!row.trim()) {
    return;
  }
  let data;
  try {
    data = JSON.parse(row);
  } catch {
    return;
  }
  if (Array.isArray(data.commands)) {
    noteCommands(data.commands);
  }
  if (data.chunk) {
    appendAction(data.chunk);
  }
  if (data.line) {
    noteAction("Journal", data.line);
  }
  if (data.done) {
    state.ok = data.ok === true;
    state.timeout = data.timeout === true;
    state.body = data.body || null;
  }
}

export async function readCommandStream(response) {
  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let pending = "";
  const state = { ok: false, timeout: false, body: null };
  while (true) {
    const chunk = await reader.read();
    if (chunk.done) {
      break;
    }
    pending += decoder.decode(chunk.value, { stream: true });
    let cut = pending.indexOf("\n");
    while (cut >= 0) {
      applyCommandEvent(pending.slice(0, cut), state);
      pending = pending.slice(cut + 1);
      cut = pending.indexOf("\n");
    }
  }
  if (pending.trim()) {
    applyCommandEvent(pending, state);
  }
  return state;
}

export async function finishCommand(response, okText) {
  const type = response.headers.get("content-type") || "";
  if (!type.includes("ndjson")) {
    const data = await response.json().catch(() => ({}));
    noteCommands(data.commands);
    const message = commandMessage(data, response, okText);
    if (message) {
      noteAction("Résultat", message);
    }
    return { ok: response.ok, timeout: false, body: data };
  }
  if (!response.body) {
    noteAction("Résultat", "Enregistrement indisponible.");
    return { ok: false, timeout: false, body: null };
  }
  const state = await readCommandStream(response);
  if (state.timeout) {
    noteAction("Résultat", "Le délai de trois minutes est dépassé.");
    return state;
  }
  if (!state.ok) {
    noteAction("Résultat", "Enregistrement indisponible.");
    return state;
  }
  if (okText) {
    noteAction("Résultat", okText);
  }
  return state;
}

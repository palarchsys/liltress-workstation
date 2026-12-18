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
    state.finished = true;
    state.ok = data.ok === true;
    state.timeout = data.timeout === true;
    state.body = data.body || null;
  }
}

export async function readCommandStream(response) {
  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let pending = "";
  const state = { ok: false, timeout: false, body: null, finished: false };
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

function noteStreamEnd(state, okText, hold) {
  if (state.timeout) {
    noteAction("Résultat", "Le délai de trois minutes est dépassé.");
    return state;
  }
  if (state.ok) {
    if (okText) {
      noteAction("Résultat", okText);
    }
    return state;
  }
  // A cut stream is not a failure yet. The caller reads the job afterwards.
  if (hold && !state.finished) {
    return state;
  }
  noteAction("Résultat", "Enregistrement indisponible.");
  return state;
}

export async function finishCommand(response, okText, hold) {
  const type = response.headers.get("content-type") || "";
  if (!type.includes("ndjson")) {
    const data = await response.json().catch(() => ({}));
    noteCommands(data.commands);
    const message = commandMessage(data, response, okText);
    if (message) {
      noteAction("Résultat", message);
    }
    return { ok: response.ok, timeout: false, finished: true, body: data };
  }
  if (!response.body) {
    return noteStreamEnd({ ok: false, timeout: false, finished: false, body: null }, okText, hold);
  }
  const state = await readCommandStream(response);
  return noteStreamEnd(state, okText, hold);
}

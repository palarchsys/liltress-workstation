import { dropTargetCatalog, folderKey, runStreamed, showPath, takeCommands, targetRows } from "./common.js";
import { readService } from "./index.js";

const ACTIONS = {
  aide: "exclude",
  clamav: "exclude",
  clamonacc: "exclude",
  chkrootkit: "exclude",
  auditd: "include",
  fingerprint: "include",
  rkhunter: "include",
};
const ROOT_TOOLS = new Set(["aide", "clamav", "clamonacc"]);
const REASON = "panneau";

function pathOk(value) {
  if (!value || value.length > 4096 || value.includes("\0") || value.includes("\n")) {
    return false;
  }
  return !value.split("/").includes("..");
}

function cleanPath(tool, value) {
  const text = typeof value === "string" ? value.trim() : "";
  if (!pathOk(text)) {
    return "";
  }
  if (tool === "chkrootkit" || text.startsWith("/") || text.startsWith("__") || text.startsWith("^")) {
    return text;
  }
  return `/${text}`;
}

function shown(product, value) {
  return folderKey(showPath(product, value));
}

function matches(product, row, path, action) {
  return row.action === action && shown(product, row.path) === folderKey(path);
}

async function command(product, args, onChunk) {
  if (product !== (process.env.PANEL_PRODUCT || "")) {
    return false;
  }
  const result = await runStreamed("target", args, onChunk);
  dropTargetCatalog();
  return Boolean(result && result.ok && result.stdout !== "");
}

async function removeRows(product, rows, onChunk) {
  for (const row of rows) {
    if (!/^[a-z][a-z0-9]*-(?:exclude|include)-[0-9]{2,}$/.test(row.id)) {
      return false;
    }
    if (!(await command(product, ["del", row.id], onChunk))) {
      return false;
    }
  }
  return true;
}

function covers(root, path) {
  return path === root.path || path.startsWith(`${root.path}/`);
}

function underActiveRoot(body, path) {
  const shownPath = folderKey(path);
  return (body.roots || []).some((root) => root.on && covers(root, shownPath));
}

function withResult(body, result) {
  if (!body) {
    return null;
  }
  return { ...body, result, commands: takeCommands() };
}

function listed(rows, product, path, action) {
  return rows.some((row) => matches(product, row, path, action));
}

// "-" asks the command to infer the column from the path.
function addTarget(product, tool, path, action, onChunk) {
  const args = ["add", "--path", path, "--tool", tool, "--action", action, "--spec", "-", "--reason", REASON];
  return command(product, args, onChunk);
}

async function deleteTarget(product, tool, path, action, onChunk) {
  const rows = targetRows(product, tool);
  const found = rows.entries.filter((row) => matches(product, row, path, action));
  const body = readService(product, tool);
  if (!found.length) {
    return listed(rows.base, product, path, action) ? withResult(body, "base") : null;
  }
  if (!(await removeRows(product, found, onChunk))) {
    return null;
  }
  return withResult(readService(product, tool), "ok");
}

function chosenAction(tool, requested) {
  const fallback = ACTIONS[tool];
  if (!fallback) {
    return "";
  }
  if (!requested || requested === fallback) {
    return fallback;
  }
  if (requested === "include" && ROOT_TOOLS.has(tool)) {
    return "include";
  }
  return "";
}

function pathRefusal(product, tool, before, rows, path, action) {
  if (action === "include" && ROOT_TOOLS.has(tool)) {
    return listed(rows.base, product, path, "exclude") ? "" : "lift";
  }
  if (ROOT_TOOLS.has(tool) && !underActiveRoot(before, path)) {
    return "root";
  }
  return "";
}

function addedResult(product, tool, path, action, had) {
  const after = readService(product, tool);
  const rowsAfter = targetRows(product, tool);
  if (listed(rowsAfter.entries, product, path, action)) {
    return withResult(after, had ? "same" : "ok");
  }
  if (listed(rowsAfter.base, product, path, action)) {
    return withResult(after, "base");
  }
  return withResult(after, "same");
}

async function addPath(product, tool, path, action, onChunk) {
  const rows = targetRows(product, tool);
  const had = listed(rows.entries, product, path, action);
  const before = readService(product, tool);
  if (!before) {
    return null;
  }
  const refusal = pathRefusal(product, tool, before, rows, path, action);
  if (refusal) {
    return withResult(before, refusal);
  }
  if (!(await addTarget(product, tool, path, action, onChunk))) {
    return null;
  }
  return addedResult(product, tool, path, action, had);
}

export async function setTarget(product, tool, op, path, requested, onChunk) {
  takeCommands();
  const action = chosenAction(tool, requested);
  const shownPath = cleanPath(tool, path);
  if (!action || (op !== "add" && op !== "del") || !shownPath) {
    return null;
  }
  if (op === "del") {
    return deleteTarget(product, tool, shownPath, action, onChunk);
  }
  return addPath(product, tool, shownPath, action, onChunk);
}

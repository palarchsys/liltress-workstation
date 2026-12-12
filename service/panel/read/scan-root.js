import { dropTargetCatalog, folderKey, runMaintainTarget, showPath, takeCommands, targetRows } from "./common.js";
import { readService } from "./index.js";

const TOOLS = new Set(["aide", "clamav", "clamonacc"]);
const REASON = "panneau";

function pathOk(value) {
  if (value.length < 2 || value.length > 4096 || !value.startsWith("/")) {
    return false;
  }
  if (value.includes("\0") || value.includes("\n")) {
    return false;
  }
  return !value.split("/").includes("..");
}

function exactRow(product, row, root) {
  return folderKey(showPath(product, row.path)) === root;
}

function userExact(rows, product, root, action) {
  return rows.entries.filter((row) => row.action === action && exactRow(product, row, root));
}

function baseExact(rows, product, root, action) {
  return (rows.base || []).filter((row) => row.action === action && exactRow(product, row, root));
}

// Adding the opposite action is ignored while the user row for that folder remains.
function command(product, args) {
  if (product !== (process.env.PANEL_PRODUCT || "")) {
    return false;
  }
  const text = runMaintainTarget(args);
  dropTargetCatalog();
  return text !== "";
}

function removeRows(product, rows) {
  for (const row of rows) {
    if (!/^[a-z][a-z0-9]*-(?:exclude|include)-[0-9]{2,}$/.test(row.id)) {
      return false;
    }
    if (!command(product, ["del", row.id])) {
      return false;
    }
  }
  return true;
}

function addRoot(product, tool, root, action) {
  const args = ["add", "--path", root, "--tool", tool, "--action", action, "--spec", "-", "--reason", REASON];
  return command(product, args);
}

function snapshot(product, tool, root) {
  dropTargetCatalog();
  const body = readService(product, tool);
  const item = (body?.roots || []).find((row) => row.path === root);
  if (!item) {
    return null;
  }
  return { body, on: Boolean(item.on), rows: targetRows(product, tool) };
}

function enableRoot(product, tool, root, rows) {
  if (!removeRows(product, userExact(rows, product, root, "exclude"))) {
    return null;
  }
  const after = snapshot(product, tool, root);
  if (!after) {
    return null;
  }
  if (after.on || userExact(after.rows, product, root, "include").length) {
    return after.body;
  }
  if (baseExact(after.rows, product, root, "exclude").length) {
    return after.body;
  }
  if (!addRoot(product, tool, root, "include")) {
    return null;
  }
  const saved = snapshot(product, tool, root);
  return saved ? saved.body : null;
}

function disableRoot(product, tool, root, rows) {
  if (!removeRows(product, userExact(rows, product, root, "include"))) {
    return null;
  }
  const after = snapshot(product, tool, root);
  if (!after) {
    return null;
  }
  if (!after.on || userExact(after.rows, product, root, "exclude").length) {
    return after.body;
  }
  if (!addRoot(product, tool, root, "exclude")) {
    return null;
  }
  const saved = snapshot(product, tool, root);
  return saved ? saved.body : null;
}

function finish(body) {
  if (!body) {
    return null;
  }
  return { ...body, commands: takeCommands() };
}

export function setScanRoot(product, tool, root, enabled) {
  takeCommands();
  const shown = folderKey(typeof root === "string" ? root.trim() : "");
  if (!TOOLS.has(tool) || !pathOk(shown) || typeof enabled !== "boolean") {
    return null;
  }
  const current = snapshot(product, tool, shown);
  if (!current) {
    return null;
  }
  if (current.on === enabled) {
    return finish(current.body);
  }
  if (enabled) {
    return finish(enableRoot(product, tool, shown, current.rows));
  }
  return finish(disableRoot(product, tool, shown, current.rows));
}

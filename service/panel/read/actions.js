import path from "path";
import { productRoot, readJson } from "./common.js";

function allowed(row, category, action, when) {
  return category.has(row.category) && action.has(row.action) && when.has(row.when);
}

function presentRow(row) {
  const shown = {
    id: String(row.id ?? ""),
    category: row.category,
    action: row.action,
    when: row.when,
  };
  if (row.command) {
    shown.command = String(row.command);
  }
  return shown;
}

function knownRows(rows, values) {
  if (!Array.isArray(rows)) {
    return [];
  }
  const category = new Set(values.category || []);
  const action = new Set(values.action || []);
  const when = new Set(values.when || []);
  return rows.filter((row) => allowed(row, category, action, when)).map(presentRow);
}

export function readResponses(product, service) {
  const root = path.join(productRoot(product), "config/security_action");
  const values = readJson(path.join(root, "values.json"));
  const payload = readJson(path.join(root, `${service}.json`));
  return knownRows(payload[service], values);
}

export function readActions(product) {
  const text = readJson(path.join(productRoot(product), "config/security_action/values.json"));
  return text;
}

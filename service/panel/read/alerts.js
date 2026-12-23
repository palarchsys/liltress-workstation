import { runMaintainAlert, runMaintainAlertFile } from "./common.js";

const IDENT = /^(?:[a-z0-9]+(?:-[a-z0-9]+)*)-[0-9]{8}-[0-9]{6}$/;

export function alertId(value) {
  return IDENT.test(value || "") ? value : "";
}

function alertRows(text) {
  const alerts = [];
  for (const line of String(text || "").split("\n")) {
    if (!line) {
      continue;
    }
    const [id, time, kind, ...title] = line.split("\t");
    alerts.push({ id, time, kind, title: title.join(" ") });
  }
  return alerts;
}

function owned(product) {
  return product === (process.env.PANEL_PRODUCT || "");
}

export function alertList(product) {
  if (!owned(product)) {
    return null;
  }
  const text = runMaintainAlert(["list"]);
  if (text === null) {
    return null;
  }
  return alertRows(text);
}

export function alertMail(product, id) {
  if (!owned(product)) {
    return null;
  }
  return runMaintainAlert(["show", id]);
}

export function alertArchive(product, id) {
  if (!owned(product)) {
    return null;
  }
  return runMaintainAlertFile(["archive", id]);
}

export function alertDelete(product, id) {
  if (!owned(product)) {
    return null;
  }
  return runMaintainAlert(["del", id]);
}

export function alertClear(product) {
  if (!owned(product)) {
    return null;
  }
  return runMaintainAlert(["clear"]);
}

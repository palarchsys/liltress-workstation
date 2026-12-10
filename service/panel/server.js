import express from "express";
import fs from "fs";
import http from "http";
import path from "path";
import { fileURLToPath } from "url";
import { fileNames, publicPath, rewriteLinks } from "./html/client/paths.js";
import { readService } from "./read/index.js";
import { targetListReady } from "./read/common.js";
import { setScanRoot } from "./read/scan-root.js";
import { setTarget } from "./read/target-edit.js";
import { alertArchive, alertClear, alertDelete, alertId, alertList, alertMail } from "./read/alerts.js";
import { parseVpnStatus, pickVpnDirectory, stageVpnBundle, vpnAct, vpnDirs, vpnImport, vpnList, vpnName, vpnRemove, vpnStatus } from "./read/vpn.js";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const HTML = path.join(HERE, "html");
const ERRORS = path.join(HTML, "errors");
const PORT = 8765;
const URI_LIMIT = 8192;
const LOOPBACK = "127.0.0.1";
const PRODUCT = process.env.PANEL_PRODUCT || "";
const PRODUCTS = new Set(["workstation", "server"]);
const TARGET_PAGES = new Set([
  "aide",
  "clamav",
  "clamonacc",
  "auditd",
  "fingerprint",
  "rkhunter",
  "chkrootkit",
  "mosaic",
]);

function findPage(product, leaf) {
  for (const name of fileNames(leaf)) {
    const file = path.join(HTML, product, name);
    if (fs.existsSync(file) && fs.statSync(file).isFile()) {
      return file;
    }
  }
  return "";
}

function requestParts(urlPath) {
  try {
    const raw = decodeURIComponent(urlPath.split("?")[0]);
    if (raw.includes("\0")) {
      return null;
    }
    return raw.split("/").filter(Boolean);
  } catch {
    return null;
  }
}

function installedPage(leaf) {
  if (!PRODUCT) {
    return null;
  }
  const file = findPage(PRODUCT, leaf);
  if (!file) {
    return null;
  }
  return { file, product: PRODUCT };
}

function routeRequest(urlPath) {
  const parts = requestParts(urlPath);
  if (!parts) {
    return null;
  }
  if (parts.length === 0) {
    return installedPage("mosaic");
  }
  if (PRODUCTS.has(parts[0]) && parts.length <= 2) {
    return { redirect: publicPath(parts[1] || "mosaic") };
  }
  if (parts.length !== 1) {
    return null;
  }
  if (parts[0].endsWith(".html") || parts[0].startsWith("service-")) {
    return { redirect: publicPath(parts[0]) };
  }
  return installedPage(parts[0]);
}

function withScript(html) {
  const bare = html.replace(/\s*<script src="\/panel\.js"><\/script>/g, "");
  if (bare.includes('src="/panel.js"')) {
    return bare;
  }
  return bare.replace("</body>", '<script type="module" src="/panel.js"></script></body>');
}

function sendPage(req, res, next) {
  const found = routeRequest(req.path);
  if (!found) {
    next();
    return;
  }
  if (found.redirect) {
    res.redirect(302, found.redirect);
    return;
  }
  const body = rewriteLinks(withScript(fs.readFileSync(found.file, "utf8")));
  res.type("html").send(body);
}

function sendError(res, code) {
  const page = path.join(ERRORS, `${code}.html`);
  const fallback = path.join(ERRORS, "500.html");
  const file = fs.existsSync(page) ? page : fallback;
  if (!fs.existsSync(file)) {
    res.status(code).type("text/plain").send(String(code));
    return;
  }
  res.status(code).type("html").send(withScript(fs.readFileSync(file, "utf8")));
}

function tailnetAddress() {
  const value = process.env.PANEL_TAILNET_IP || "";
  if (/^100\.\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(value)) {
    return value;
  }
  return "";
}

function listenOn(app, host) {
  http.createServer(app).listen(PORT, host, () => {
    console.log(`http://${host}:${PORT}/${PRODUCT || "workstation"}`);
  });
}

const app = express();

app.use((req, res, next) => {
  if (req.originalUrl.length > URI_LIMIT) {
    sendError(res, 414);
    return;
  }
  next();
});

function acceptJson(req, res, next) {
  express.json({ limit: "1kb" })(req, res, (err) => {
    if (err) {
      sendError(res, 400);
      return;
    }
    next();
  });
}

function rootPayload(body) {
  if (!body || Array.isArray(body)) {
    return null;
  }
  if (typeof body.path !== "string" || typeof body.on !== "boolean") {
    return null;
  }
  return body;
}

function acceptTarget(req, res, next) {
  const type = String(req.headers["content-type"] || "");
  const parser = type.includes("application/json")
    ? express.json({ limit: "8kb" })
    : express.urlencoded({ extended: false, limit: "8kb" });
  parser(req, res, (err) => {
    if (err) {
      sendError(res, 400);
      return;
    }
    next();
  });
}

function targetPayload(body) {
  if (!body || Array.isArray(body)) {
    return null;
  }
  if ((body.op !== "add" && body.op !== "del") || typeof body.path !== "string") {
    return null;
  }
  if (body.action !== undefined && body.action !== "include" && body.action !== "exclude") {
    return null;
  }
  return body;
}

function saveTarget(req, res) {
  if (!PRODUCT) {
    sendError(res, 404);
    return;
  }
  const payload = targetPayload(req.body);
  if (!payload) {
    sendError(res, 400);
    return;
  }
  const saved = setTarget(PRODUCT, req.params.service, payload.op, payload.path, payload.action);
  if (!saved) {
    sendError(res, 400);
    return;
  }
  res.json(saved);
}

function saveRoot(req, res) {
  if (!PRODUCT) {
    sendError(res, 404);
    return;
  }
  const payload = rootPayload(req.body);
  if (!payload) {
    sendError(res, 400);
    return;
  }
  const saved = setScanRoot(PRODUCT, req.params.service, payload.path, payload.on);
  if (!saved) {
    sendError(res, 400);
    return;
  }
  res.json(saved);
}

function alertReady(req, res) {
  if (!PRODUCT) {
    sendError(res, 404);
    return "";
  }
  return PRODUCT;
}

function sendAlertList(req, res) {
  const product = alertReady(req, res);
  if (!product) {
    return;
  }
  const alerts = alertList(product);
  if (!alerts) {
    sendError(res, 400);
    return;
  }
  res.json({ alerts });
}

function sendAlertMail(req, res) {
  const product = alertReady(req, res);
  const id = alertId(req.params.id);
  if (!product || !id) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  const html = alertMail(product, id);
  if (html === null) {
    sendError(res, 404);
    return;
  }
  res.json({ html });
}

function sendAlertArchive(req, res) {
  const product = alertReady(req, res);
  const id = alertId(req.params.id);
  if (!product || !id) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  const file = alertArchive(product, id);
  if (!file) {
    sendError(res, 404);
    return;
  }
  res.setHeader("content-type", "application/zip");
  res.setHeader("content-disposition", `attachment; filename="${id}.zip"`);
  res.send(file);
}

function removeAlert(req, res) {
  const product = alertReady(req, res);
  const id = alertId(req.params.id);
  if (!product || !id) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  if (alertDelete(product, id) === null) {
    sendError(res, 404);
    return;
  }
  res.json({ ok: true });
}

function removeAlerts(req, res) {
  const product = alertReady(req, res);
  if (!product) {
    return;
  }
  if (alertClear(product) === null) {
    sendError(res, 400);
    return;
  }
  res.json({ ok: true });
}

function vpnReady(req, res) {
  if (PRODUCT !== "workstation") {
    sendError(res, 404);
    return "";
  }
  return PRODUCT;
}

function folderQuery(value) {
  if (typeof value !== "string" || !value.startsWith("/") || value.includes("..") || value.includes("\0")) {
    return "";
  }
  return value;
}

function sendVpnList(req, res) {
  const product = vpnReady(req, res);
  if (!product) {
    return;
  }
  const profiles = vpnList(product);
  if (!profiles) {
    sendError(res, 400);
    return;
  }
  const status = vpnStatus(product);
  res.json({ profiles, status, state: parseVpnStatus(status) });
}

function sendVpnDirs(req, res) {
  const product = vpnReady(req, res);
  const folder = folderQuery(req.query.path || "/");
  if (!product || !folder) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  const dirs = vpnDirs(product, folder);
  if (!dirs) {
    sendError(res, 404);
    return;
  }
  res.json({ path: folder, dirs });
}

function importPayload(body) {
  if (!body || Array.isArray(body)) {
    return null;
  }
  if (body.proto !== "openvpn" && body.proto !== "wireguard") {
    return null;
  }
  if (!vpnName(body.brand) || !vpnName(body.name)) {
    return null;
  }
  const hasFiles = Array.isArray(body.files) && body.files.length > 0;
  if (!hasFiles && !folderQuery(body.path)) {
    return null;
  }
  return body;
}

function saveVpn(req, res) {
  const product = vpnReady(req, res);
  const payload = importPayload(req.body);
  if (!product || !payload) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  const staged = Array.isArray(payload.files) ? stageVpnBundle(payload.name, payload.files) : payload.path;
  if (!staged) {
    sendError(res, 400);
    return;
  }
  const result = vpnImport(product, payload.proto, payload.brand, payload.name, staged);
  if (!result || !result.ok) {
    const message = String(result?.stderr || "").trim().split("\n")[0];
    res.status(400).json({ message: message || "Enregistrement indisponible." });
    return;
  }
  res.json({ ok: true });
}

function removeVpn(req, res) {
  const product = vpnReady(req, res);
  const name = vpnName(req.body?.name);
  if (!product || !name) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  const result = vpnRemove(product, name);
  if (!result || !result.ok) {
    sendError(res, 404);
    return;
  }
  res.json({ ok: true });
}

function vpnMessage(result) {
  const source = result.ok ? result.stdout : result.stderr || result.stdout;
  const line = String(source || "")
    .split("\n")
    .map((item) => item.trim())
    .find(Boolean);
  return line || "";
}

function actVpn(req, res) {
  const product = vpnReady(req, res);
  const op = typeof req.body?.op === "string" ? req.body.op : "";
  const name = vpnName(req.body?.name || "");
  if (!product) {
    return;
  }
  const rows = vpnList(product);
  const tested = Array.isArray(rows) && rows.some((row) => row.valid === true);
  if ((op === "mode-on" || op === "bypass") && !tested) {
    res.status(400).json({ message: "Aucun profil testé." });
    return;
  }
  const result = vpnAct(product, op, name);
  if (!result) {
    sendError(res, 400);
    return;
  }
  const text = vpnMessage(result);
  if (!result.ok) {
    res.status(400).json({ message: text || "Enregistrement indisponible." });
    return;
  }
  res.json({ ok: true, text });
}

function pickVpn(req, res) {
  const product = vpnReady(req, res);
  if (!product) {
    return;
  }
  const folder = pickVpnDirectory();
  if (!folder) {
    res.status(400).json({ message: "Le dossier est introuvable." });
    return;
  }
  res.json({ path: folder });
}

app.post("/api/vpn/pick", pickVpn);
app.get("/api/vpn/dirs", sendVpnDirs);
app.get("/api/vpn", sendVpnList);
function acceptVpnJson(req, res, next) {
  express.json({ limit: "12mb" })(req, res, (err) => {
    if (err) {
      sendError(res, 400);
      return;
    }
    next();
  });
}

app.post("/api/vpn/import", acceptVpnJson, saveVpn);
app.post("/api/vpn/delete", acceptJson, removeVpn);
app.post("/api/vpn/act", acceptJson, actVpn);
app.get("/api/alerts", sendAlertList);
app.get("/api/alerts/:id/archive", sendAlertArchive);
app.get("/api/alerts/:id", sendAlertMail);
app.post("/api/alerts/clear", removeAlerts);
app.post("/api/alerts/:id/delete", removeAlert);

app.get("/api/:service", (req, res) => {
  if (!PRODUCT) {
    sendError(res, 404);
    return;
  }
  const body = readService(PRODUCT, req.params.service);
  if (!body) {
    sendError(res, 404);
    return;
  }
  // A missed list is not an empty entries.json. The client shows the read failure.
  if (TARGET_PAGES.has(req.params.service) && !targetListReady()) {
    sendError(res, 503);
    return;
  }
  res.json(body);
});

app.post("/api/:service/root", acceptJson, saveRoot);
app.post("/api/:service/target", acceptTarget, saveTarget);

app.use((req, res, next) => {
  if (req.method === "GET" || req.method === "HEAD") {
    next();
    return;
  }
  sendError(res, 405);
});

app.get(/.*/, sendPage);
app.use(express.static(HTML, { index: false }));

app.use((req, res) => {
  sendError(res, 404);
});

listenOn(app, LOOPBACK);
const tailnet = tailnetAddress();
if (tailnet) {
  listenOn(app, tailnet);
}

import express from "express";
import fs from "fs";
import http from "http";
import os from "os";
import path from "path";
import { fileURLToPath } from "url";
import { fileNames, publicPath, rewriteLinks } from "./html/client/paths.js";
import { readService } from "./read/index.js";
import {
  cancelStreamed,
  cancelWhenBrowserLeaves,
  runStreamed,
  stopStreamed,
  takeCommands,
  targetListReady,
} from "./read/common.js";
import { setScanRoot } from "./read/scan-root.js";
import { setTarget } from "./read/target-edit.js";
import { alertArchive, alertId, alertList, alertMail } from "./read/alerts.js";
import { readFooter } from "./read/footer.js";
import { parseVpnStatus, streamVpnCall, vpnActArgs, vpnDirs, vpnList, vpnName, vpnPage } from "./read/vpn.js";
import { attachGate } from "./gate.js";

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
  res
    .status(code)
    .type("html")
    .send(withScript(fs.readFileSync(file, "utf8")));
}

function tailnetAddress() {
  const value = process.env.PANEL_TAILNET_IP || "";
  if (/^100\.\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(value)) {
    return value;
  }
  return "";
}

function listenOn(app, host) {
  const server = http.createServer(app);
  // A silent response must not drop the socket. Three minutes bounds the request itself.
  server.timeout = 0;
  server.headersTimeout = 180000;
  server.requestTimeout = 180000;
  server.listen(PORT, host, () => {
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

function refusePin(res) {
  res.status(401).json({ message: "Code PIN requis." });
}

attachGate(app, {
  script: path.join(HERE, "script", "pin.sh"),
  installDirectory: path.resolve(HERE, "..", ".."),
  useSudo: true,
  refuse: refusePin,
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
  followTask(req, res, (onChunk) =>
    setTarget(PRODUCT, req.params.service, payload.op, payload.path, payload.action, onChunk),
  );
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
  followTask(req, res, (onChunk) => setScanRoot(PRODUCT, req.params.service, payload.path, payload.on, onChunk));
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
  takeCommands();
  const product = alertReady(req, res);
  const id = alertId(req.params.id);
  if (!product || !id) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  followTask(req, res, async (onChunk) => {
    const result = await runStreamed("alert", ["del", id], onChunk);
    return result && result.ok ? { ok: true } : null;
  });
}

function removeAlerts(req, res) {
  takeCommands();
  const product = alertReady(req, res);
  if (!product) {
    return;
  }
  followTask(req, res, async (onChunk) => {
    const result = await runStreamed("alert", ["clear"], onChunk);
    return result && result.ok ? { ok: true } : null;
  });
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
  vpnPage(product)
    .then((page) => {
      if (!page) {
        sendError(res, 400);
        return;
      }
      // The list changes after import. A stored response would keep the previous page.
      res.set("Cache-Control", "no-store");
      res.json({
        profiles: page.profiles,
        status: page.status,
        state: parseVpnStatus(page.status),
        job: vpnJobView(),
      });
    })
    .catch(() => sendError(res, 400));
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
  vpnDirs(product, folder).then((dirs) => {
    if (!dirs) {
      sendError(res, 404);
      return;
    }
    res.json({ path: folder, dirs });
  });
}

const VPN_WAIT_MS = 180000;

let vpnJob = { id: 0, running: false, ok: false, op: "", name: "" };
let vpnHandle = null;

function vpnJobFrom(args) {
  const command = args[0] || "";
  if (command === "import") {
    return { op: "import", name: args[3] || "" };
  }
  if (command === "rm" || command === "switch" || command === "test" || command === "default") {
    return { op: command, name: args[1] || "" };
  }
  return { op: command, name: "" };
}

function beginVpnJob(args) {
  const picked = vpnJobFrom(args);
  vpnJob = { id: vpnJob.id + 1, running: true, ok: false, op: picked.op, name: picked.name };
  return vpnJob.id;
}

function endVpnJob(id, ok) {
  if (vpnJob.id !== id) {
    return;
  }
  vpnJob.running = false;
  vpnJob.ok = Boolean(ok);
}

function vpnJobView() {
  return { id: vpnJob.id, running: vpnJob.running, ok: vpnJob.ok, op: vpnJob.op, name: vpnJob.name };
}

function openVpnHead(res, id) {
  res.on("error", () => {});
  const headers = {
    "Content-Type": "application/x-ndjson; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Accel-Buffering": "no",
  };
  if (id) {
    headers["X-Vpn-Job"] = String(id);
  }
  res.writeHead(200, headers);
  res.write(`${JSON.stringify({ commands: takeCommands() })}\n`);
}

function writeVpnLine(res, line) {
  if (res.writableEnded || res.destroyed) {
    return;
  }
  try {
    res.write(`${JSON.stringify({ chunk: line })}\n`);
  } catch {
    // The browser has already gone.
  }
}

function endVpnStream(res, ok, timeout, body) {
  if (res.writableEnded || res.destroyed) {
    return;
  }
  const payload = { done: true, ok, timeout: Boolean(timeout) };
  if (body) {
    payload.body = body;
  }
  try {
    res.end(`${JSON.stringify(payload)}\n`);
  } catch {
    // The browser has already gone.
  }
}

function bindVpnBeat(res) {
  const beat = setInterval(() => {
    if (!res.writableEnded && !res.destroyed) {
      res.write("\n");
    }
  }, 10000);
  return () => clearInterval(beat);
}

function closeVpnStream(res, stopBeat, onDone, ok, timeout, body) {
  stopBeat();
  if (onDone) {
    onDone();
  }
  endVpnStream(res, ok, timeout, body);
}

function writeChunk(res, chunk) {
  const text = String(chunk.data || "").replace(/\u001b\[[0-9;]*m/g, "");
  if (text) {
    writeVpnLine(res, text);
  }
}

// No line for three minutes stops the command. A line starts the wait again.
function armVpnStall(job, res, stopBeat, onDone) {
  let timer = null;
  let ended = false;
  const claim = () => {
    if (ended) {
      return false;
    }
    ended = true;
    clearTimeout(timer);
    return true;
  };
  const fail = () => {
    if (!claim()) {
      return;
    }
    job.stop();
    closeVpnStream(res, stopBeat, null, false, true);
    job.done.then(() => {
      if (onDone) {
        onDone();
      }
    });
  };
  const mark = () => {
    clearTimeout(timer);
    if (!ended) {
      timer = setTimeout(fail, VPN_WAIT_MS);
    }
  };
  mark();
  return { mark, claim };
}

function settleVpnJob(id, job, stall, res, stopBeat, onDone, result) {
  const ok = Boolean(result && result.ok);
  // The response may already be closed. The job record still has to settle.
  endVpnJob(id, ok);
  if (vpnHandle === job) {
    vpnHandle = null;
  }
  if (!stall.claim()) {
    return;
  }
  closeVpnStream(res, stopBeat, onDone, ok, false);
}

function followVpn(req, res, product, args, onDone) {
  let stall = null;
  const job = streamVpnCall(product, args, (chunk) => {
    if (stall) {
      stall.mark();
    }
    writeChunk(res, chunk);
  });
  if (!job) {
    if (onDone) {
      onDone();
    }
    sendError(res, 400);
    return;
  }
  const id = beginVpnJob(args);
  vpnHandle = job;
  openVpnHead(res, id);
  const stopBeat = bindVpnBeat(res);
  stall = armVpnStall(job, res, stopBeat, onDone);
  job.done.then((result) => {
    settleVpnJob(id, job, stall, res, stopBeat, onDone, result);
  });
  job.start();
}

function followTask(req, res, run) {
  let stall = null;
  const onChunk = (chunk) => {
    if (stall) {
      stall.mark();
    }
    writeChunk(res, chunk);
  };
  const pending = Promise.resolve(run(onChunk)).catch(() => null);
  openVpnHead(res);
  const stopBeat = bindVpnBeat(res);
  const job = { stop: stopStreamed, cancel: cancelStreamed, done: pending.then(() => ({})) };
  stall = armVpnStall(job, res, stopBeat, null);
  cancelWhenBrowserLeaves(res, () => job.cancel());
  pending.then((body) => {
    if (!stall.claim()) {
      return;
    }
    closeVpnStream(res, stopBeat, null, Boolean(body), false, body);
  });
}

function saveVpn(req, res) {
  takeCommands();
  const product = vpnReady(req, res);
  const proto = req.query.proto;
  const brand = vpnName(String(req.query.brand || ""));
  const name = vpnName(String(req.query.name || ""));
  if (!product || (proto !== "openvpn" && proto !== "wireguard") || !brand || !name) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  if (!Buffer.isBuffer(req.body) || req.body.length < 4 || req.body.length > 1048576) {
    sendError(res, 400);
    return;
  }
  const file = path.join(os.tmpdir(), `liltress-vpn-${name}.zip`);
  fs.writeFileSync(file, req.body, { mode: 0o600 });
  followVpn(req, res, product, ["import", proto, brand, name, file], () => {
    fs.rmSync(file, { force: true });
  });
}

function removeVpn(req, res) {
  takeCommands();
  const product = vpnReady(req, res);
  const name = vpnName(req.body?.name);
  if (!product || !name) {
    if (product) {
      sendError(res, 400);
    }
    return;
  }
  followVpn(req, res, product, ["rm", name]);
}

function actVpn(req, res) {
  takeCommands();
  const product = vpnReady(req, res);
  const op = typeof req.body?.op === "string" ? req.body.op : "";
  const name = vpnName(req.body?.name || "");
  if (!product) {
    return;
  }
  vpnList(product).then((rows) => {
    const tested = Array.isArray(rows) && rows.some((row) => row.valid === true);
    if ((op === "mode-on" || op === "bypass") && !tested) {
      res.status(400).json({ message: "Aucun profil testé.", commands: takeCommands() });
      return;
    }
    const args = vpnActArgs(op, name);
    if (!args) {
      res.status(400).json({ message: "Enregistrement indisponible.", commands: takeCommands() });
      return;
    }
    followVpn(req, res, product, args);
  });
}

app.get("/api/vpn/dirs", sendVpnDirs);
app.get("/api/vpn", sendVpnList);
function acceptVpnZip(req, res, next) {
  express.raw({ type: () => true, limit: "2mb" })(req, res, (err) => {
    if (err) {
      sendError(res, 400);
      return;
    }
    next();
  });
}

function cancelVpnJob(req, res) {
  const id = Number(req.body?.id);
  if (vpnHandle && vpnJob.running && vpnJob.id === id) {
    vpnHandle.cancel();
  }
  res.status(200).json({ stopped: true, commands: [] });
}

app.post("/api/vpn/import", acceptVpnZip, saveVpn);
app.post("/api/vpn/delete", acceptJson, removeVpn);
app.post("/api/vpn/act", acceptJson, actVpn);
app.post("/api/vpn/cancel", acceptJson, cancelVpnJob);
async function sendFooter(req, res) {
  if (!PRODUCT) {
    sendError(res, 404);
    return;
  }
  res.set("Cache-Control", "no-store");
  res.json(await readFooter(req.query.fresh === "1"));
}

app.get("/api/footer", sendFooter);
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

import { spawn, spawnSync } from "child_process";
import path from "path";
import { fileURLToPath } from "url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const PANEL = path.resolve(HERE, "..");
const CATALOG = path.join(PANEL, "catalog");

const UBUNTU = [
  "/bin",
  "/boot",
  "/dev",
  "/etc",
  "/home",
  "/lib",
  "/lib64",
  "/media",
  "/mnt",
  "/opt",
  "/proc",
  "/root",
  "/run",
  "/sbin",
  "/snap",
  "/srv",
  "/sys",
  "/tmp",
  "/usr",
  "/var",
];

export function productRoot(product) {
  return path.join(CATALOG, product);
}

export function installedRoot(product) {
  return product === "server" ? "/opt/liltress-server" : "/opt/liltress-workstation";
}

export function showPath(product, value) {
  return String(value).replaceAll("__HF_BASE__", installedRoot(product));
}

function catalogRelative(file) {
  const resolved = path.resolve(String(file));
  const prefix = `${CATALOG}${path.sep}`;
  if (!resolved.startsWith(prefix)) {
    return "";
  }
  const parts = resolved.slice(prefix.length).split(path.sep);
  const product = parts[0];
  const expected = process.env.PANEL_PRODUCT || "";
  if (!expected || product !== expected) {
    return "";
  }
  const relative = parts.slice(1).join("/");
  if (!relative || relative.split("/").includes("..")) {
    return "";
  }
  return relative;
}

export function readText(file) {
  const relative = catalogRelative(file);
  if (!relative) {
    return "";
  }
  const script = path.join(PANEL, "script", "read-text.sh");
  const result = spawnSync("sudo", ["-n", script, relative], { encoding: "utf8" });
  if (result.status !== 0 || result.error) {
    return "";
  }
  return result.stdout;
}

let targetListed = false;
let traced = [];
const QUIET_VERBS = new Set(["list", "show", "archive", "status", "dirs"]);

function shellWord(word) {
  const text = String(word);
  if (/^[A-Za-z0-9_./:@+=,-]+$/.test(text)) {
    return text;
  }
  return `'${text.replaceAll("'", "'\\''")}'`;
}

// Reads stay out of the dialog. The user needs the write that changed the machine.
function rememberWrite(prefix, args) {
  if (!args.length || QUIET_VERBS.has(String(args[0]))) {
    return;
  }
  traced.push(["liltress", ...prefix, ...args].map(shellWord).join(" "));
}

export function takeCommands() {
  const lines = traced;
  traced = [];
  return lines;
}

// Installed product. The test zone calls demo_gestion/liltress with the same words.
// sudoers names these words without --quiet. A denied sudo is not an empty catalog.
export function runMaintainTarget(args) {
  rememberWrite(["maintain", "target"], args);
  const result = spawnSync("sudo", ["-n", "liltress", "maintain", "target", ...args], { encoding: "utf8" });
  targetListed = args[0] === "list" && result.status === 0 && !result.error;
  if (result.status !== 0 || result.error) {
    return "";
  }
  return result.stdout;
}

// True when list exits 0, including a genuinely empty entries.json.
export function targetListReady() {
  return targetListed;
}

function spawnAlert(args, binary) {
  rememberWrite(["maintain", "alert"], args);
  const result = spawnSync("sudo", ["-n", "liltress", "maintain", "alert", ...args], {
    encoding: binary ? "buffer" : "utf8",
  });
  if (result.status !== 0 || result.error) {
    return null;
  }
  return result.stdout;
}

export function runMaintainAlert(args) {
  return spawnAlert(args, false);
}

export function runMaintainAlertFile(args) {
  return spawnAlert(args, true);
}

function signalChild(child) {
  if (!child || !child.pid) {
    return;
  }
  try {
    child.kill("SIGTERM");
  } catch {
    // The process has already exited.
  }
}

function bindCommandChunks(child, onChunk, buckets) {
  const take = (type) => (chunk) => {
    const data = chunk.toString("utf8");
    buckets[type].push(data);
    onChunk({ type, data });
  };
  child.stdout.on("data", take("stdout"));
  child.stderr.on("data", take("stderr"));
}

function finishCommand(state, code, error) {
  if (state.settled) {
    return;
  }
  state.settled = true;
  state.resolve({
    ok: code === 0,
    code,
    timedOut: state.timedOut,
    error: error || null,
    stdout: state.buckets.stdout.join(""),
    stderr: state.buckets.stderr.join(""),
  });
}

// start() runs only after the response headers. Each data event is forwarded at once.
function openCommand(command, argv, onChunk) {
  let child = null;
  const state = {
    settled: false,
    timedOut: false,
    buckets: { stdout: [], stderr: [] },
    resolve: () => {},
  };
  const done = new Promise((resolve) => {
    state.resolve = resolve;
  });
  // The stall is the only path that marks the three-minute wait.
  function halt(stall) {
    if (stall) {
      state.timedOut = true;
    }
    if (!child) {
      finishCommand(state, -1, null);
      return;
    }
    signalChild(child);
  }
  return {
    done,
    start() {
      child = spawn(command, argv, { stdio: ["ignore", "pipe", "pipe"] });
      bindCommandChunks(child, onChunk, state.buckets);
      child.on("error", (error) => {
        onChunk({ type: "error", data: error.message });
        finishCommand(state, -1, error);
      });
      child.on("close", (code) => finishCommand(state, code ?? -1, null));
    },
    stop() {
      halt(true);
    },
    cancel() {
      halt(false);
    },
  };
}

function spawnLiltress(words, onChunk) {
  return openCommand("sudo", ["-n", "liltress", ...words], onChunk);
}

let activeJob = null;

function trackJob(job) {
  activeJob = job;
  job.done.then(() => {
    if (activeJob === job) {
      activeJob = null;
    }
  });
  return job;
}

export function stopStreamed() {
  if (activeJob) {
    activeJob.stop();
  }
}

export function cancelStreamed() {
  if (activeJob) {
    activeJob.cancel();
  }
}

// A response close while the socket is still open is not the browser leaving.
// The tunnel setup itself can emit that close after the link is already up.
export function cancelWhenBrowserLeaves(res, cancel) {
  res.on("close", () => {
    if (res.writableFinished || res.writableEnded) {
      return;
    }
    if (!res.socket || !res.socket.destroyed) {
      return;
    }
    cancel();
  });
}

export function spawnCommand(command, argv, onChunk) {
  return openCommand(command, argv, onChunk || (() => {}));
}

export function streamVpn(args, onChunk) {
  rememberWrite(["vpn"], args);
  return spawnLiltress(["vpn", ...args], onChunk);
}

export function streamMaintain(kind, args, onChunk) {
  rememberWrite(["maintain", kind], args);
  return spawnLiltress(["maintain", kind, ...args], onChunk);
}

export function runStreamed(kind, args, onChunk) {
  const job = streamMaintain(kind, args, onChunk || (() => {}));
  if (!job) {
    return Promise.resolve(null);
  }
  trackJob(job);
  job.start();
  return job.done;
}

// List and status start together. Each one still pays for its own sudo.
export function openVpn(args) {
  rememberWrite(["vpn"], args);
  const job = spawnLiltress(["vpn", ...args], () => {});
  if (!job) {
    return Promise.resolve(null);
  }
  job.start();
  return job.done.then((result) => {
    if (result.error) {
      return null;
    }
    return { ok: result.ok, stdout: result.stdout, stderr: result.stderr };
  });
}

function pushTargetRow(catalog, tool, row) {
  if (!Object.hasOwn(catalog, tool)) {
    catalog[tool] = [];
  }
  catalog[tool].push(row);
}

function parseTargetList(text) {
  const base = {};
  const entries = {};
  const forced = {};
  for (const line of String(text || "").split("\n")) {
    if (!line) {
      continue;
    }
    const parts = line.split("\t");
    if (parts.length < 8) {
      continue;
    }
    const [id, rowPath, tool, action, spec, reason, added, origin] = parts;
    const row = { id, path: rowPath, action, spec, reason, added };
    if (origin === "base") {
      pushTargetRow(base, tool, row);
    } else if (origin === "user") {
      pushTargetRow(entries, tool, row);
    } else if (origin === "forced") {
      pushTargetRow(forced, tool, row);
    }
  }
  return { base, entries, forced };
}

function readTargetText(product) {
  const expected = process.env.PANEL_PRODUCT || "";
  if (!expected || product !== expected) {
    targetListed = false;
    return "";
  }
  return runMaintainTarget(["list"]);
}

let loadedProduct = "";
let loadedCatalog = null;

// One list command serves every page until a write drops it.
function loadTargetCatalog(product) {
  if (loadedProduct === product && loadedCatalog) {
    // A stored catalog came from a list that exited 0.
    targetListed = true;
    return loadedCatalog;
  }
  const text = readTargetText(product);
  // A failed command is not remembered. The next page tries again.
  if (!targetListed) {
    return parseTargetList("");
  }
  loadedProduct = product;
  loadedCatalog = parseTargetList(text);
  return loadedCatalog;
}

export function dropTargetCatalog() {
  loadedProduct = "";
  loadedCatalog = null;
}

export function targetRows(product, tool) {
  const catalog = loadTargetCatalog(product);
  return {
    base: catalog.base[tool] || [],
    entries: catalog.entries[tool] || [],
    forced: catalog.forced[tool] || [],
  };
}

export function dataLines(text) {
  return text
    .split("\n")
    .map((line) => line.trim())
    .filter((line) => line && !line.startsWith("#"));
}

export function configFile(product, relative) {
  return path.join(productRoot(product), "config/service", relative);
}

export function topDir(value) {
  const name = String(value).split("/").filter(Boolean)[0];
  return name ? `/${name}` : value;
}

const RELATIVE_NAMES = new Set(["proc", "sys", "dev"]);

function simpleGlob(value) {
  return value.split("/").every((part) => part === "*" || !part.includes("*"));
}

// A star that is its own segment is a directory glob. Other metacharacters are motifs.
function isPattern(value) {
  if (/[\^$\\[]/.test(value)) {
    return true;
  }
  return value.includes("*") && !simpleGlob(value);
}

export function classifyTarget(value) {
  const text = String(value);
  if (isPattern(text)) {
    return "pattern";
  }
  if (text.startsWith("/")) {
    return "absolute";
  }
  if (RELATIVE_NAMES.has(text) || text.includes("/")) {
    return "relative";
  }
  return "token";
}

function folderPath(value) {
  return value.startsWith("/") ? value : `/${value}`;
}

function pushGroup(grouped, shown) {
  const title = topDir(shown);
  if (!grouped.has(title)) {
    grouped.set(title, []);
  }
  grouped.get(title).push(shown);
}

function cardsFrom(grouped, tokens, motifs) {
  const cards = [...grouped.entries()].map(([title, items]) => ({ title, paths: items }));
  if (tokens.length) {
    cards.push({ title: "jeton", paths: tokens, plain: true });
  }
  if (motifs.length) {
    cards.push({ title: "motif", paths: motifs, plain: true });
  }
  return cards;
}

export function groupPaths(paths) {
  const grouped = new Map();
  const motifs = [];
  const tokens = [];
  for (const value of paths) {
    const kind = classifyTarget(value);
    if (kind === "pattern") {
      motifs.push(value);
    } else if (kind === "token") {
      tokens.push(value);
    } else {
      pushGroup(grouped, folderPath(value));
    }
  }
  return cardsFrom(grouped, tokens, motifs);
}

function rootHit(value) {
  const kind = classifyTarget(value);
  if (kind === "pattern" || kind === "token") {
    return "";
  }
  const shown = value.startsWith("/") ? value : `/${value}`;
  return UBUNTU.find((root) => shown === root || shown.startsWith(`${root}/`)) || shown;
}

function noteRoot(on, extra, value) {
  const hit = rootHit(value);
  if (!hit) {
    return;
  }
  if (UBUNTU.includes(hit)) {
    on.add(hit);
    return;
  }
  if (!extra.includes(hit)) {
    extra.push(hit);
  }
}

export function markRoots(enabled) {
  const on = new Set();
  const extra = [];
  for (const value of enabled) {
    noteRoot(on, extra, value);
  }
  return [
    ...UBUNTU.map((root) => ({ path: root, on: on.has(root) })),
    ...extra.map((root) => ({ path: root, on: true })),
  ];
}

export function folderKey(value) {
  const text = String(value);
  if (text.length > 1 && text.endsWith("/")) {
    return text.slice(0, -1);
  }
  return text;
}

function sameFolder(left, right) {
  return folderKey(left) === folderKey(right);
}

// A user include cancels a base exclude of the same folder and is not itself a scan root.
export function liveIncludes(baseIncludes, userIncludes, baseExcludes) {
  const kept = userIncludes.filter((path) => !baseExcludes.some((item) => sameFolder(item, path)));
  return [...baseIncludes, ...kept];
}

export function liveExcludes(baseExcludes, userExcludes, userIncludes, forcedExcludes = []) {
  const kept = baseExcludes.filter((path) => !userIncludes.some((item) => sameFolder(item, path)));
  return [...kept, ...userExcludes, ...forcedExcludes];
}

export function liftedPaths(baseExcludes, userIncludes) {
  return userIncludes.filter((path) => baseExcludes.some((item) => sameFolder(item, path)));
}

export function keptBase(baseExcludes, userIncludes) {
  return baseExcludes.filter((path) => !userIncludes.some((item) => sameFolder(item, path)));
}

export function switchedRoots(includes, blocks) {
  const blocked = new Set(blocks.map((value) => folderKey(value)));
  return markRoots(includes).map((item) => {
    if (blocked.has(item.path)) {
      return { path: item.path, on: false };
    }
    return item;
  });
}

// A folder locked by forced.json is not offered as a scanned root.
export function openRoots(includes, blocks, hidden) {
  const locked = new Set((hidden || []).map((value) => folderKey(value)));
  return switchedRoots(includes, blocks).filter((item) => !locked.has(item.path));
}

function insideActiveRoot(root, path) {
  return String(path).startsWith(`${root}/`);
}

// A base block stays only when an active root contains an excluded folder.
export function visibleBase(groups, roots) {
  const active = new Set(roots.filter((item) => item.on).map((item) => item.path));
  return groups.filter((group) => active.has(group.title) && group.paths.some((path) => insideActiveRoot(group.title, path)));
}

const AUDIT_SPEC = {
  "/etc/apparmor.d": "any apparmor",
  "/etc/cron.d": "any cron-config",
  "/etc/crowdsec": "any crowdsec-config",
  "/etc/group": "any identity",
  "/etc/gshadow": "any identity",
  "/etc/libvirt": "virt libvirt-config",
  "/etc/localtime": "any time-change",
  "/etc/nginx": "any nginx-config",
  "/etc/passwd": "any identity",
  "/etc/shadow": "any identity",
  "/etc/ssh": "any ssh-config",
  "/etc/sudoers": "any sudoers",
  "/etc/sudoers.d": "any sudoers",
  "/etc/systemd/system": "any systemd-config",
  "/etc/ufw": "any ufw-config",
  "/etc/wireguard": "WIREGUARD wireguard-config",
  "/root": "any root-activity",
  __HF_BASE__: "any w-config",
  "__HF_BASE__/docker": "MATRIX docker-data",
};

export function readJson(file) {
  const text = readText(file).trim();
  if (!text) {
    return {};
  }
  try {
    const payload = JSON.parse(text);
    if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
      return {};
    }
    return payload;
  } catch {
    return {};
  }
}

function serviceRows(catalog, service) {
  const rows = catalog[service];
  return Array.isArray(rows) ? rows : [];
}

function hiddenName(value) {
  return value.split("/").some((part) => part.startsWith("."));
}

function auditSpec(value) {
  if (Object.hasOwn(AUDIT_SPEC, value)) {
    return AUDIT_SPEC[value];
  }
  const bare = value.replace(/\/+$/, "");
  const name = bare.split("/").filter(Boolean).pop() || "watch";
  return `any ${name.replace(/[^A-Za-z0-9_-]/g, "-")}`;
}

function inferSpec(tool, action, value) {
  if (tool === "rkhunter") {
    if (value.startsWith("/dev/")) {
      return "ALLOWDEVFILE";
    }
    if (hiddenName(value)) {
      return "ALLOWHIDDENFILE";
    }
    return "ALLOWHIDDENDIR";
  }
  if (tool === "chkrootkit") {
    if (/^[A-Za-z0-9][A-Za-z0-9_.+-]*$/.test(value)) {
      return "option -s";
    }
    return "patterns.ignore";
  }
  if (tool === "auditd" && action === "include") {
    return auditSpec(value);
  }
  return "";
}

function keptPaths(product, catalog, tool, action, spec) {
  return serviceRows(catalog, tool)
    .filter((row) => row.action === action)
    .filter((row) => spec === undefined || inferSpec(tool, action, String(row.path ?? "")) === spec)
    .map((row) => showPath(product, row.path));
}

export function targetPaths(product, tool, action, spec) {
  const catalog = loadTargetCatalog(product);
  return {
    base: keptPaths(product, catalog.base, tool, action, spec),
    active: keptPaths(product, catalog.entries, tool, action, spec),
    forced: keptPaths(product, catalog.forced, tool, action, spec),
  };
}

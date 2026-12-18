import { spawnSync } from "child_process";
import fs from "fs";
import os from "os";
import path from "path";
import { openVpn, streamVpn } from "./common.js";

const INCOMING = path.join(os.tmpdir(), "liltress-panel-vpn");

const NAME_PART = "[A-Za-z0-9_-]{1,32}";
const NAME = new RegExp(`^${NAME_PART}$`);

export function vpnName(value) {
  return NAME.test(value || "") ? value : "";
}

function vpnRows(text) {
  const profiles = [];
  for (const line of String(text || "").split("\n")) {
    const mark = line.indexOf("  /");
    if (mark < 0) {
      continue;
    }
    const head = line.slice(0, mark).trim().split(/\s+/);
    const folder = line.slice(mark + 2);
    if (!head[0] || !folder.startsWith("/")) {
      continue;
    }
    profiles.push({
      name: head[0],
      proto: head[1] || "",
      valid: head[2] === "true",
      brand: head[6] || "",
      path: folder,
    });
  }
  return profiles;
}

function owned(product) {
  return product === "workstation" && product === (process.env.PANEL_PRODUCT || "");
}

function vpnCall(product, args) {
  if (!owned(product)) {
    return Promise.resolve(null);
  }
  return openVpn(args);
}

export function vpnList(product) {
  if (!owned(product)) {
    return Promise.resolve(null);
  }
  return openVpn(["list"]).then((result) => {
    if (!result || !result.ok) {
      return null;
    }
    return vpnRows(result.stdout);
  });
}

export function vpnPage(product) {
  if (!owned(product)) {
    return Promise.resolve(null);
  }
  return Promise.all([openVpn(["list"]), openVpn(["status"])]).then(([listed, status]) => {
    if (!listed || !listed.ok) {
      return null;
    }
    const text = status && status.ok ? status.stdout : "";
    return { profiles: vpnRows(listed.stdout), status: String(text || "").trim() };
  });
}

function cleanVpnLine(line) {
  const text = line.replace(/\u001b\[[0-9;]*m/g, "").trim();
  const tagged = text.match(/^\[(?:INFO|SUCCESS|WARNING|DEBUG)\]\s*(.*)$/);
  if (tagged) {
    return tagged[1].trim();
  }
  if (text.length < 8 || /^[╭╰│┌└├┤─\s]+$/.test(text)) {
    return "";
  }
  return text;
}

export function vpnSentence(result) {
  if (!result) {
    return "";
  }
  let last = "";
  const blob = `${result.stdout || ""}\n${result.stderr || ""}`;
  for (const line of blob.split("\n")) {
    const text = cleanVpnLine(line);
    if (!text || /n'a pas pu se terminer/i.test(text)) {
      continue;
    }
    last = text;
  }
  return last;
}

export function vpnDirs(product, folder) {
  if (!owned(product)) {
    return Promise.resolve(null);
  }
  return openVpn(folder ? ["dirs", folder] : ["dirs"]).then((result) => {
    if (!result || !result.ok) {
      return null;
    }
    return String(result.stdout || "")
      .split("\n")
      .map((line) => line.trim())
      .filter((line) => line.startsWith("/"));
  });
}

export function vpnImport(product, proto, brand, name, folder) {
  return vpnCall(product, ["import", proto, brand, name, folder]);
}

export function stageVpnBundle(name, files) {
  const base = path.join(INCOMING, name);
  fs.rmSync(base, { recursive: true, force: true });
  fs.mkdirSync(base, { recursive: true });
  let top = "";
  for (const file of files) {
    const rel = String(file.path || "").replaceAll("\\", "/");
    const parts = rel.split("/").filter(Boolean);
    if (!parts.length || parts.includes("..")) {
      return "";
    }
    if (!top) {
      top = parts[0];
    }
    const target = path.join(base, ...parts);
    if (!target.startsWith(base + path.sep)) {
      return "";
    }
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.writeFileSync(target, Buffer.from(String(file.data || ""), "base64"));
  }
  return top ? path.join(base, top) : "";
}

export function vpnRemove(product, name) {
  return vpnCall(product, ["rm", name]);
}

const VPN_PLAIN = {
  "mode-on": ["mode", "on"],
  "mode-off": ["mode", "off"],
  "default-off": ["default", "off"],
  bypass: ["bypass", "reload"],
  status: ["status"],
};

const VPN_NAMED = {
  switch: "switch",
  test: "test",
  default: "default",
  endpoint: "refresh-endpoint",
};

export function vpnStatus(product) {
  return vpnCall(product, ["status"]).then((result) => {
    if (!result) {
      return "";
    }
    return String(result.stdout || "").trim();
  });
}

const VPN_MODE = /^(?:Mode|Modus|Modo)\s+(on|off)\b/i;
const VPN_START = new RegExp(
  `^(?:Profil de démarrage|Startup profile|Startprofil|Perfil de arranque)\\s+(${NAME_PART})(?![A-Za-z0-9_-])`,
  "i",
);
const VPN_NO_START = /^(?:Aucun profil de démarrage|No startup profile|Kein Startprofil|Ningún perfil de arranque)\b/i;
const VPN_ACTIVE = new RegExp(`^(?:Profile|Profil|Perfil)\\s+(${NAME_PART})(?![A-Za-z0-9_-])`, "i");
const VPN_NO_ACTIVE = /^(?:Aucun profil actif|No active profile|Kein aktives Profil|Ningún perfil activo)\b/i;
const VPN_KILL_OFF = /désarmé|disarmed|\baus\b|desarmado/i;
const VPN_KILL_ON = /armé|armed|scharf|armado/i;

export function parseVpnStatus(text) {
  const state = { mode: "off", killswitch: false, active: "", startup: "" };
  for (const raw of String(text || "").split("\n")) {
    const line = raw.trim();
    const mode = line.match(VPN_MODE);
    if (mode) {
      state.mode = mode[1].toLowerCase();
      continue;
    }
    if (/killswitch/i.test(line)) {
      state.killswitch = VPN_KILL_ON.test(line) && !VPN_KILL_OFF.test(line);
      continue;
    }
    if (VPN_NO_START.test(line)) {
      state.startup = "";
      continue;
    }
    const startup = line.match(VPN_START);
    if (startup) {
      state.startup = startup[1];
      continue;
    }
    if (VPN_NO_ACTIVE.test(line)) {
      state.active = "";
      continue;
    }
    const active = line.match(VPN_ACTIVE);
    if (active) {
      state.active = active[1];
    }
  }
  return state;
}

export function streamVpnCall(product, args, onChunk) {
  if (!owned(product) || !Array.isArray(args)) {
    return null;
  }
  return streamVpn(args, onChunk);
}

export function vpnActArgs(op, name) {
  if (Object.hasOwn(VPN_PLAIN, op)) {
    return VPN_PLAIN[op];
  }
  const command = VPN_NAMED[op];
  if (!command || !vpnName(name)) {
    return null;
  }
  return [command, name];
}

export function vpnAct(product, op, name) {
  const args = vpnActArgs(op, name);
  if (!args) {
    return null;
  }
  return vpnCall(product, args);
}

export function pickVpnDirectory() {
  const result = spawnSync("zenity", ["--file-selection", "--directory", "--title=Dossier"], {
    encoding: "utf8",
  });
  if (result.status !== 0 || result.error) {
    return "";
  }
  const folder = String(result.stdout || "").trim();
  if (!folder.startsWith("/") || folder.includes("..") || folder.includes("\0")) {
    return "";
  }
  return folder;
}

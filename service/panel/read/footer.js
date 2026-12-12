import { spawnSync } from "child_process";
import https from "https";

const WAIT_MS = 4000;
const CACHE_MS = 10 * 60 * 1000;
const IPV4 = /^(?:\d{1,3}\.){3}\d{1,3}$/;

let cachedPlace = null;
let cachedAt = 0;

function readUrl(url) {
  return new Promise((resolve, reject) => {
    const request = https.get(url, { family: 4, timeout: WAIT_MS }, (response) => {
      const chunks = [];
      response.on("data", (chunk) => chunks.push(chunk));
      response.on("end", () => resolve(Buffer.concat(chunks).toString("utf8")));
    });
    request.on("timeout", () => {
      request.destroy();
      reject(new Error("timeout"));
    });
    request.on("error", reject);
  });
}

function tailnetAddress() {
  const result = spawnSync("ip", ["-4", "-o", "addr", "show", "dev", "tailscale0"], { encoding: "utf8" });
  const match = String(result.stdout || "").match(/inet ([0-9.]+)/);
  return match && IPV4.test(match[1]) ? match[1] : "";
}

async function publicIpv4() {
  const raw = (await readUrl("https://api4.ipify.org")).trim();
  return IPV4.test(raw) ? raw : "";
}

async function placeOf(ip) {
  const body = JSON.parse(await readUrl(`https://ipwho.is/${ip}`));
  if (!body || body.success === false) {
    return "";
  }
  return [body.city, body.country].filter(Boolean).join(", ");
}

async function publicPlace() {
  const now = Date.now();
  if (cachedPlace && now - cachedAt < CACHE_MS) {
    return cachedPlace;
  }
  const empty = { publicIp: "", place: "" };
  try {
    const publicIp = await publicIpv4();
    if (!publicIp) {
      return cachedPlace || empty;
    }
    const place = await placeOf(publicIp);
    cachedPlace = { publicIp, place };
    cachedAt = now;
    return cachedPlace;
  } catch {
    return cachedPlace || empty;
  }
}

export async function readFooter() {
  const place = await publicPlace();
  return {
    publicIp: place.publicIp,
    place: place.place,
    tailscale: tailnetAddress(),
  };
}

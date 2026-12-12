import { spawnSync } from "child_process";
import https from "https";

const WAIT_MS = 4000;
const CACHE_MS = 10 * 60 * 1000;
const IPV4 = /^(?:\d{1,3}\.){3}\d{1,3}$/;

let cachedPlace = null;
let cachedAt = 0;

function readUrl(url, localAddress) {
  const options = { family: 4, timeout: WAIT_MS };
  if (localAddress) {
    options.localAddress = localAddress;
  }
  return new Promise((resolve, reject) => {
    const request = https.get(url, options, (response) => {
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

function ifaceIpv4(name) {
  const result = spawnSync("ip", ["-4", "-o", "addr", "show", "dev", name], { encoding: "utf8" });
  const match = String(result.stdout || "").match(/inet ([0-9.]+)/);
  return match && IPV4.test(match[1]) ? match[1] : "";
}

function tailnetAddress() {
  return ifaceIpv4("tailscale0");
}

async function publicIpv4(localAddress) {
  const raw = (await readUrl("https://api4.ipify.org", localAddress)).trim();
  return IPV4.test(raw) ? raw : "";
}

async function vpnExit() {
  const local = ifaceIpv4("tun-liltress");
  if (!local) {
    return "";
  }
  try {
    return await publicIpv4(local);
  } catch {
    return "";
  }
}

async function placeOf(ip) {
  const body = JSON.parse(await readUrl(`https://ipwho.is/${ip}`));
  if (!body || body.success === false) {
    return "";
  }
  return [body.city, body.country].filter(Boolean).join(", ");
}

async function publicPlace(fresh) {
  const now = Date.now();
  const empty = { publicIp: "", place: "" };
  if (!fresh && cachedPlace && now - cachedAt < CACHE_MS) {
    return cachedPlace;
  }
  try {
    const publicIp = await publicIpv4();
    if (!publicIp) {
      return fresh ? empty : cachedPlace || empty;
    }
    const place = await placeOf(publicIp);
    cachedPlace = { publicIp, place };
    cachedAt = now;
    return cachedPlace;
  } catch {
    return fresh ? empty : cachedPlace || empty;
  }
}

export async function readFooter(fresh = false) {
  const [place, vpnIp] = await Promise.all([publicPlace(fresh), vpnExit()]);
  return {
    publicIp: place.publicIp,
    place: place.place,
    tailscale: tailnetAddress(),
    vpnIp,
  };
}

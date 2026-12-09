import { classifyTarget, topDir } from "./common.js";
import { readAide } from "./aide.js";
import { readAuditd } from "./auditd.js";
import { readChkrootkit } from "./chkrootkit.js";
import { readClamav } from "./clamav.js";
import { readClamonacc } from "./clamonacc.js";
import { readFingerprint } from "./fingerprint.js";
import { readRkhunter } from "./rkhunter.js";

const ORDER = [
  ["AIDE", "service-aide.html", "aide"],
  ["ClamAV", "service-clamav.html", "clamav"],
  ["Clamonacc", "service-clamonacc.html", "clamonacc"],
  ["Auditd", "service-auditd.html", "auditd"],
  ["Empreinte", "service-fingerprint.html", "fingerprint"],
  ["Rkhunter", "service-rkhunter.html", "rkhunter"],
  ["Chkrootkit", "service-chkrootkit.html", "chkrootkit"],
];

function columnPaths(columns) {
  const paths = [];
  for (const column of columns || []) {
    paths.push(...column.paths);
  }
  return paths;
}

function coverPaths(record) {
  if (record.coverage === "include") {
    return columnPaths(record.base).concat(columnPaths(record.active));
  }
  const paths = [];
  for (const root of record.roots || []) {
    if (root.on) {
      paths.push(root.path);
    }
  }
  for (const file of record.files || []) {
    paths.push(file.path);
  }
  return paths;
}

function addClean(found, value) {
  const kind = classifyTarget(value);
  if (kind !== "absolute" && kind !== "relative") {
    return;
  }
  const absolute = value.startsWith("/") ? value : `/${value}`;
  found.add(topDir(absolute));
}

function dirsOf(record) {
  const found = new Set();
  coverPaths(record).forEach((value) => addClean(found, value));
  return found;
}

export function readMosaic(product) {
  const readers = [
    readAide(product),
    readClamav(product),
    readClamonacc(product),
    readAuditd(product),
    readFingerprint(product),
    readRkhunter(product),
    readChkrootkit(product),
  ];
  const covered = readers.map(dirsOf);
  const names = new Set();
  covered.forEach((set) => set.forEach((dir) => names.add(dir)));
  const dirs = [...names].sort().map((dir) => ({
    path: dir,
    services: ORDER.filter((_, index) => covered[index].has(dir)).map(([name, href, kind]) => ({
      name,
      href,
      kind,
    })),
  }));
  return { kind: "mosaic", dirs: dirs.filter((dir) => dir.services.length) };
}

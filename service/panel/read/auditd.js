import { targetPaths } from "./common.js";

export function readAuditd(product) {
  const included = targetPaths(product, "auditd", "include");
  return {
    kind: "files",
    files: included.base.map((file) => ({ path: file, on: true })),
    included: included.active.map((file) => ({ path: file, on: true, user: true })),
    base: [],
    activePaths: [],
    placeholder: "fichier à suivre",
  };
}

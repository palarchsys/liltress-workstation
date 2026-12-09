import { targetPaths } from "./common.js";

export function readFingerprint(product) {
  const targets = targetPaths(product, "fingerprint", "include");
  return {
    kind: "files",
    files: targets.base.map((file) => ({ path: file, on: true })),
    included: targets.active.map((file) => ({ path: file, on: true, user: true })),
    base: [],
    activePaths: [],
    placeholder: "fichier à suivre",
  };
}

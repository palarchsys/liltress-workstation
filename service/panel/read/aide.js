import { classifyTarget, groupPaths, keptBase, liftedPaths, liveExcludes, liveIncludes, openRoots, targetPaths, visibleBase } from "./common.js";

function wholeRoot(value) {
  const bare = value.replace(/\/+$/, "");
  if (/^\/[^/]+$/.test(bare)) {
    return bare;
  }
  return "";
}

function firstDir(value) {
  const name = value.split("/").filter(Boolean)[0];
  return name ? `/${name}` : "";
}

function blockedRoots(base) {
  const blocked = new Set();
  for (const value of base) {
    const root = wholeRoot(value);
    if (root) {
      blocked.add(root);
    }
  }
  return blocked;
}

function withoutBlocked(enabled, base) {
  const blocked = blockedRoots(base);
  return enabled.filter((item) => !blocked.has(firstDir(item)));
}

function uncovered(base) {
  const blocked = blockedRoots(base);
  return base.filter((item) => wholeRoot(item) || !blocked.has(firstDir(item)));
}

function pathOnly(paths) {
  return paths.filter((item) => classifyTarget(item) !== "pattern");
}

function shownFolder(value) {
  if (value.length > 1 && value.endsWith("/")) {
    return value.slice(0, -1);
  }
  return value;
}

export function readAide(product) {
  const included = targetPaths(product, "aide", "include");
  const excluded = targetPaths(product, "aide", "exclude");
  const blocked = [...excluded.base, ...(excluded.forced || [])];
  const includes = liveIncludes(included.base, included.active, blocked);
  const blocks = liveExcludes(excluded.base, excluded.active, included.active, excluded.forced || []);
  const roots = openRoots(withoutBlocked(includes, blocks), blocks, excluded.forced || []);
  const shown = (lines) => pathOnly(lines).map(shownFolder);
  return {
    kind: "roots",
    roots,
    base: visibleBase(groupPaths(shown(uncovered(keptBase(excluded.base, included.active)))), roots),
    activePaths: visibleBase(groupPaths(shown(excluded.active)), roots),
    lifted: groupPaths(shown(liftedPaths(excluded.base, included.active))),
    placeholder: "chemin a exclure",
  };
}

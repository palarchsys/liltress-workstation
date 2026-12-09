import { classifyTarget, groupPaths, keptBase, liftedPaths, liveExcludes, liveIncludes, openRoots, targetPaths, visibleBase } from "./common.js";

function pruneShown(line) {
  const kind = classifyTarget(line);
  if (kind === "token" || kind === "pattern") {
    return "";
  }
  return kind === "relative" ? `/${line}` : line;
}

export function readClamav(product) {
  const included = targetPaths(product, "clamav", "include");
  const targets = targetPaths(product, "clamav", "exclude");
  const blocked = [...targets.base, ...(targets.forced || [])];
  const includes = liveIncludes(included.base, included.active, blocked);
  const blocks = liveExcludes(targets.base, targets.active, included.active, targets.forced || []);
  const roots = openRoots(includes, blocks, targets.forced || []);
  const shown = (lines) => lines.map((line) => pruneShown(line)).filter(Boolean);
  return {
    kind: "roots",
    roots,
    base: visibleBase(groupPaths(shown(keptBase(targets.base, included.active))), roots),
    activePaths: visibleBase(groupPaths(shown(targets.active)), roots),
    lifted: groupPaths(shown(liftedPaths(targets.base, included.active))),
    placeholder: "chemin a exclure",
  };
}

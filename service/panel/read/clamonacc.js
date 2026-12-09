import { groupPaths, keptBase, liftedPaths, liveExcludes, liveIncludes, openRoots, targetPaths, visibleBase } from "./common.js";

export function readClamonacc(product) {
  const included = targetPaths(product, "clamonacc", "include");
  const targets = targetPaths(product, "clamonacc", "exclude");
  const blocked = [...targets.base, ...(targets.forced || [])];
  const includes = liveIncludes(included.base, included.active, blocked);
  const blocks = liveExcludes(targets.base, targets.active, included.active, targets.forced || []);
  const roots = openRoots(includes, blocks, targets.forced || []);
  return {
    kind: "roots",
    roots,
    base: visibleBase(groupPaths(keptBase(targets.base, included.active)), roots),
    activePaths: visibleBase(groupPaths(targets.active), roots),
    lifted: groupPaths(liftedPaths(targets.base, included.active)),
    placeholder: "chemin a exclure",
  };
}

import { targetPaths } from "./common.js";

const SPECS = [
  ["patterns.ignore", "motif"],
  ["option -s", "processus"],
];

export function readChkrootkit(product) {
  const paths = (spec, origin) => targetPaths(product, "chkrootkit", "exclude", spec)[origin];
  return {
    kind: "columns",
    base: SPECS.filter(([spec]) => paths(spec, "base").length).map(([spec]) => ({
      title: spec,
      paths: paths(spec, "base"),
    })),
    active: SPECS.map(([spec, placeholder]) => ({
      title: spec,
      placeholder,
      paths: paths(spec, "active"),
    })),
  };
}

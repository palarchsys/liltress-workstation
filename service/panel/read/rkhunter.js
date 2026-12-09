import { targetPaths } from "./common.js";

const KEYS = ["ALLOWDEVFILE", "ALLOWHIDDENFILE", "ALLOWHIDDENDIR"];
const PLACEHOLDERS = {
  ALLOWDEVFILE: "/dev/…",
  ALLOWHIDDENFILE: "fichier caché",
  ALLOWHIDDENDIR: "dossier caché/",
};

export function readRkhunter(product) {
  const paths = (key, origin) => targetPaths(product, "rkhunter", "include", key)[origin];
  return {
    kind: "columns",
    coverage: "include",
    base: KEYS.filter((key) => paths(key, "base").length).map((key) => ({
      title: key,
      paths: paths(key, "base"),
    })),
    active: KEYS.map((key) => ({
      title: key,
      placeholder: PLACEHOLDERS[key],
      paths: paths(key, "active"),
      submit: "Cibler",
    })),
  };
}

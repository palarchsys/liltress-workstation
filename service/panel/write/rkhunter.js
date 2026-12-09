import { commit } from "./refuse.js";

export function proposeRkhunter(text, key, pathLine, enabled) {
  const row = `${key}=${pathLine}`;
  const lines = text.split("\n").filter((line) => line.trim() !== row);
  if (enabled) {
    lines.push(row);
  }
  return `${lines.join("\n").replace(/\n?$/, "\n")}`;
}

export function commitRkhunter() {
  commit();
}

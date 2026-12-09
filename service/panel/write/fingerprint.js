import { commit } from "./refuse.js";

export function proposeFingerprint(text, pathLine, enabled) {
  const lines = text.split("\n").filter((line) => line.trim() !== pathLine);
  if (enabled) {
    lines.push(pathLine);
  }
  return `${lines.join("\n").replace(/\n?$/, "\n")}`;
}

export function commitFingerprint() {
  commit();
}

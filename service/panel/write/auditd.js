import { commit } from "./refuse.js";

export function proposeAuditd(text, pathLine, enabled) {
  const lines = text.split("\n").filter((line) => !line.split(/\s+/)[1] || line.split(/\s+/)[1] !== pathLine);
  if (enabled) {
    lines.push(`any ${pathLine} panel`);
  }
  return `${lines.join("\n").replace(/\n?$/, "\n")}`;
}

export function commitAuditd() {
  commit();
}

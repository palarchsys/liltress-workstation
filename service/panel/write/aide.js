import { commit } from "./refuse.js";

export function proposeAide(text, pathLine, enabled) {
  const lines = text.split("\n");
  const next = lines.filter((line) => !line.startsWith(`${pathLine} `) && line !== `!${pathLine}`);
  next.push(enabled ? `${pathLine}                            All` : `!${pathLine}`);
  return `${next.join("\n").replace(/\n?$/, "\n")}`;
}

export function commitAide() {
  commit();
}

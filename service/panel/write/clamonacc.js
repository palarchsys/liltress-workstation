import { commit } from "./refuse.js";

export function proposeClamonacc(text, pathLine, enabled) {
  const match = text.match(/^ONACCESS_FIXED_EXCLUDE="([^"]*)"/m);
  const current = match ? match[1].split(/\s+/).filter(Boolean) : [];
  const next = current.filter((item) => item !== pathLine);
  if (enabled) {
    next.push(pathLine);
  }
  if (!match) {
    return text;
  }
  return text.replace(match[0], `ONACCESS_FIXED_EXCLUDE="${next.join(" ")}"`);
}

export function commitClamonacc() {
  commit();
}

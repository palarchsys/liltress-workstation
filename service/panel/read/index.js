import { readActions } from "./actions.js";
import { readAide } from "./aide.js";
import { readAuditd } from "./auditd.js";
import { readChkrootkit } from "./chkrootkit.js";
import { readClamav } from "./clamav.js";
import { readClamonacc } from "./clamonacc.js";
import { readFingerprint } from "./fingerprint.js";
import { readMosaic } from "./mosaic.js";
import { readRkhunter } from "./rkhunter.js";

const READERS = {
  actions: readActions,
  aide: readAide,
  clamav: readClamav,
  clamonacc: readClamonacc,
  auditd: readAuditd,
  fingerprint: readFingerprint,
  rkhunter: readRkhunter,
  chkrootkit: readChkrootkit,
  mosaic: readMosaic,
};

export function readService(product, service) {
  const reader = READERS[service];
  if (!reader) {
    return null;
  }
  return reader(product);
}

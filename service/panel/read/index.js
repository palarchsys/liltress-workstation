import { readActions, readResponses } from "./actions.js";
import { readAide } from "./aide.js";
import { readAuditd } from "./auditd.js";
import { readChkrootkit } from "./chkrootkit.js";
import { readClamav } from "./clamav.js";
import { readClamonacc } from "./clamonacc.js";
import { readFingerprint } from "./fingerprint.js";
import { readMosaic } from "./mosaic.js";
import { readRkhunter } from "./rkhunter.js";
import { readUsbguard } from "./usbguard.js";

const READERS = {
  actions: readActions,
  aide: readAide,
  clamav: readClamav,
  clamonacc: readClamonacc,
  auditd: readAuditd,
  fingerprint: readFingerprint,
  rkhunter: readRkhunter,
  chkrootkit: readChkrootkit,
  usbguard: readUsbguard,
  mosaic: readMosaic,
};

const WITH_RESPONSES = new Set(["usbguard"]);

export function readService(product, service) {
  const reader = READERS[service];
  if (!reader) {
    return null;
  }
  const body = reader(product);
  if (!WITH_RESPONSES.has(service)) {
    return body;
  }
  return { ...body, responses: readResponses(product, service) };
}

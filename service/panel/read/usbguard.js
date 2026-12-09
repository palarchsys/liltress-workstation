import { configFile, dataLines, readText } from "./common.js";

function field(text, key) {
  const line = dataLines(text).find((item) => item.startsWith(`${key}=`));
  return line ? line.slice(key.length + 1) : "";
}

function summaryOf(daemon, hid) {
  const rows = [
    { name: "RuleFile", value: field(daemon, "RuleFile") },
    { name: "ImplicitPolicyTarget", value: field(daemon, "ImplicitPolicyTarget") },
  ];
  for (const line of dataLines(hid)) {
    rows.push({ name: "HID", value: line });
  }
  return rows.filter((row) => row.value);
}

export function readUsbguard(product) {
  const source = "config/service/usbguard";
  const daemon = readText(configFile(product, "usbguard/daemon.conf"));
  const hid = readText(configFile(product, "usbguard/hid.rules"));
  if (!daemon && !hid) {
    return { kind: "usbguard", source, summary: [], missing: source };
  }
  return { kind: "usbguard", source, summary: summaryOf(daemon, hid), missing: "" };
}

#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/render.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render chain and on-access alert blocks for a person.
# Note       : Detections stay grouped by service. Journals stay out of the alert.
# Note       : An empty command is skipped. Baseline rebuilds stay last.
# -----------------------------------------------------------------------------


LABELS = {
    "aide": "Aide",
    "auditd": "Auditd",
    "chkrootkit": "Chkrootkit",
    "clamav": "ClamAV",
    "clamonacc": "Clamonacc",
    "debsums": "Debsums",
    "egress": "Egress",
    "fingerprint": "Fingerprint",
    "rkhunter": "Rkhunter",
    "usbguard": "USBGuard",
}
REBUILD = ("sudo liltress maintain aide", "sudo liltress maintain rkhunter", "sudo liltress maintain fingerprint")


def label_of(service):
    name = (service or "").strip()
    if name in LABELS:
        return LABELS[name]
    if not name:
        return "Service"
    return name[:1].upper() + name[1:]


def detection_line(item):
    status = item.get("status") or "real"
    category = item.get("category") or "review"
    path = (item.get("path") or "").strip()
    text = f"- {status} {category}"
    if path and path != "-":
        text += f" {path}"
    return text


def group_lines(pairs):
    order = []
    grouped = {}
    for service, line in pairs:
        if not line:
            continue
        if service not in grouped:
            grouped[service] = []
            order.append(service)
        if line not in grouped[service]:
            grouped[service].append(line)
    blocks = []
    for service in order:
        blocks.append(f"{label_of(service)} :")
        blocks.extend(grouped[service])
    return "\n".join(blocks)


def render_detections(decisions):
    pairs = []
    for item in decisions:
        if not isinstance(item, dict):
            continue
        pairs.append((item.get("service") or "", detection_line(item)))
    return group_lines(pairs)


def render_done(items, commands):
    pairs = []
    for item, command in zip(items, commands):
        text = (command or "").strip()
        if not text:
            continue
        pairs.append((item.get("service") or "", f"- {text}"))
    return group_lines(pairs)


def order_commands(lines):
    first = []
    last = []
    seen = set()
    for line in lines:
        text = (line or "").strip()
        if not text or text in seen:
            continue
        seen.add(text)
        if text in REBUILD:
            last.append(text)
        else:
            first.append(text)
    return first + last


def render_proposed(lines):
    return "\n".join(order_commands(lines))


def read_access_field(text, key):
    prefix = key + "="
    for line in (text or "").splitlines():
        if line.startswith(prefix):
            return line.split("=", 1)[1].strip()
    return ""


def render_access(text):
    path = read_access_field(text, "file")
    if path == "inconnu":
        path = ""
    item = {"service": "clamonacc", "status": "real", "category": "infected", "path": path}
    return render_detections([item])


def render_access_done(text):
    if not read_access_field(text, "quarantine"):
        return ""
    return render_done([{"service": "clamonacc"}], ["quarantine"])

#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/decide.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Mark real alerts and choose the catalog action for each one.
# Note       : AIDE and rkhunter package drift asks for an immediate baseline refresh.
# Note       : A reinstall with no package offers the rebuild command the person can retype.
# Note       : A real rk id is review unless the scan moved a file into quarantine.
# Note       : The shared classifier reads the staged service logs.
# Note       : A known service is not read again after that classifier read its staged raw log.
# Note       : Catalog phrases in en, fr, de, and es decide a silent pass or a real alert.
# Note       : A USBGuard hash in the section becomes the finding path.
# Note       : A tool error chooses the review row. Heuristics.Limits.Exceeded is not infected.
# Note       : A successful debsums repair stays silent when no file is still changed.
# Note       : A chkrootkit title without a path, and a denied capture, stay silent.
# Note       : A pathless BPFDoor WARNING stays silent. A BPFDoor line that names a path stays a finding.
# Note       : A chkrootkit line that names a path stays a finding.
# Note       : A USBGuard IPC path under /dev/shm/qb- is not an rkhunter finding. The audit marker stays a finding.
# Note       : Every in-window rkhunter journal is classified. A kept /dev path stays a real finding.
# Note       : A USBGuard quiet line stays silent. A mute clamd stays a review error.
# Note       : An unchanged residual quarantine inventory stays silent. A first presence stays a finding.
# Note       : A log term is read by a regular expression, not by a bare substring.
# Note       : The staging directory stays under the scan run directory.
# -----------------------------------------------------------------------------


import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render as alert_render

KNOWN = {"aide", "debsums", "auditd", "chkrootkit", "rkhunter", "clamav"}
REFRESH = {"aide", "rkhunter"}
AUDIT_CHANGED = {
    "identity",
    "sudoers",
    "ssh-config",
    "ufw-config",
    "w-config",
    "crowdsec-config",
    "nginx-config",
    "wireguard-config",
}
LOCALES = ("en", "fr", "de", "es")
FALLBACK_TOKENS = (
    "FOUND",
    "INFECTED",
    "Warning",
    "PROMISC",
    "preload",
    "changed",
    "différ",
    "REPLACED",
    "Vulnerable but disabled",
    "infected but disabled",
    "debsums rc=1",
    "debsums rc=3",
    "debsums rc=255",
    "ausearch rc=",
)
CATALOGS = {}


def load_json(path):
    target = Path(path)
    if not target.is_file():
        return {}
    return json.loads(target.read_text(encoding="utf-8"))


def split_report(text):
    sections = []
    name = ""
    body = []
    for line in text.splitlines():
        if line.startswith("== "):
            if name:
                sections.append((name, "\n".join(body)))
            name = line[3:].strip()
            body = []
            continue
        body.append(line)
    if name:
        sections.append((name, "\n".join(body)))
    return sections


def check_short_token(token):
    return re.fullmatch(r"[A-Za-z0-9_]+", token) is not None


def check_token(body, token):
    if token == "différ":
        return re.search(r"différ", body) is not None
    if check_short_token(token):
        return re.search(rf"(?<![A-Za-z0-9_]){re.escape(token)}(?![A-Za-z0-9_])", body) is not None
    return re.search(re.escape(token), body) is not None


def has_token(body, tokens):
    return any(check_token(body, token) for token in tokens)


def check_quarantine_text(text):
    return re.search(r"moved in quarantine|déplacé en quarantaine", text) is not None


def check_audit_changed(class_id):
    if not class_id.startswith("audit."):
        return False
    return class_id.split(".", 1)[1] in AUDIT_CHANGED


def check_limit_found(body):
    return re.search(r"Heuristics\.Limits\.Exceeded", body) is not None and re.search(r"\bFOUND\b", body) is not None


def check_virus_found(body):
    for raw in body.splitlines():
        line = raw.strip()
        if line.endswith("FOUND") and "Heuristics.Limits.Exceeded" not in line:
            return True
        if re.search(r"\bINFECTED\b", line) and re.search(r"(?i)\bnot infected\b", line) is None:
            return True
    return False


def category_of(body, service=""):
    if service in {"rkhunter", "chkrootkit"}:
        if check_quarantine_text(body):
            return "infected"
        return "review"
    if check_virus_found(body):
        return "infected"
    if check_limit_found(body):
        return "review"
    if re.search(r"(?i)(?<!un)changed|différ", body):
        return "changed"
    if re.search(r"(?i)\b(?:blocked|suspect)\b|refus", body):
        return "blocked"
    return "review"


def check_review_class(class_id):
    return class_id in {"crash", "error"} or class_id.endswith(".limit")


def read_finding_category(class_id, quarantine=False):
    if class_id.startswith(("rk.", "chk.")):
        if quarantine:
            return "infected"
        return "review"
    if re.search(r"(?:^|[.])(?:found|infect)", class_id):
        return "infected"
    if class_id.startswith("aide.") or class_id.startswith("debsums."):
        return "changed"
    if check_audit_changed(class_id):
        return "changed"
    return "review"


def category_of_class(class_id, quarantine=False):
    if check_review_class(class_id):
        return "review"
    return read_finding_category(class_id, quarantine)


def first_path(body):
    for token in body.split():
        if token.startswith("/"):
            return token.strip(",:;")
    return ""


def first_usbguard_hash(body):
    match = re.search(r"""hash\s*=?\s*["']([^"']+)["']""", body)
    if match:
        return match.group(1)
    return ""


def get_section_path(service, body):
    if service == "usbguard":
        hashed = first_usbguard_hash(body)
        if hashed:
            return hashed
    return first_path(body)


def service_name(title):
    if title.startswith("service "):
        name = title.split(None, 1)[1].removeprefix("scan-").removeprefix("chain-")
        if name.startswith("rkhunter"):
            return "rkhunter"
        return name
    return ""


def service_rows(action_dir, service):
    payload = load_json(Path(action_dir) / f"{service}.json")
    rows = payload.get(service, [])
    if isinstance(rows, list):
        return rows
    return []


def rows_for_category(rows, category):
    return [row for row in rows if row.get("category") == category]


def baseline_row(row):
    return row.get("action") == "refresh-db" and row.get("when") == "immediate"


def product_base(chain_dir):
    parts = Path(chain_dir).resolve().parts
    if len(parts) < 4 or parts[-2] != "chain" or parts[-3] != "cron":
        return None
    return Path(*parts[:-3])


def raw_service(title):
    if title.startswith("service "):
        return title.split(None, 1)[1]
    return ""


def keep_service(raw, names):
    if not raw or raw.startswith("chain-"):
        return False
    if raw.startswith("scan-") and raw.removeprefix("scan-") in names:
        return False
    return True


def line_crash(line):
    parts = line.split()
    if len(parts) == 2 and parts[1].isdigit() and int(parts[1]) >= 128:
        return True
    if len(parts) == 2 and parts[0] == "exit" and parts[1].isdigit():
        return int(parts[1]) >= 128
    return False


def list_quiet_keys():
    return (
        "watchdog.help-no-change",
        "watchdog.chkrootkit-silencieux-ok",
        "watchdog.no-flow-outbound-unexpected",
        "watchdog.no-flow-suspicious-outbound",
        "watchdog.no-outbound-flow-refused",
        "watchdog.initial-rep-re-written",
        "watchdog.initial-mark-written",
        "watchdog.initial-fingerprint-written",
        "watchdog.integrity-unchanged",
        "watchdog.list-of-integrity-absent",
        "watchdog.journalctl-absent",
        "watchdog.block-rejected",
        "watchdog.help-absent-skip",
        "watchdog.chkrootkit-absent-skip",
        "watchdog.rkhunter-absent-skip",
        "watchdog.debsums-absent-skip",
        "watchdog.clamscan-absent-skip",
        "watchdog.clamscan-nothing-to-examine",
        "watchdog.no-execution-temporary",
        "watchdog.ausearch-absent",
        "hardening.usbguard.quiet",
        "watchdog.quarantine-unchanged",
    )


def list_egress_keys():
    return (
        "watchdog.flow-outbound-suspicious-blocked",
        "watchdog.flow-outbound-refus-s-by-the-policy-of-output",
        "watchdog.blocked-during-s",
    )


def list_known_keys():
    return (
        "watchdog.help-changes-detected-code-detail",
        "watchdog.clamscan-infection-s-see",
        "watchdog.rkhunter-warnings-see",
        "watchdog.chkrootkit-a-produced-a-output-see",
        "watchdog.execution-since-a-directory-temporary",
        "log.events-of-audit-abnormal-ausearch",
        "watchdog.help-error-rc-detail",
        "watchdog.rkhunter-error-rc",
        "watchdog.clamscan-error-rc",
        "watchdog.debsums-error-rc",
        "watchdog.ausearch-error-rc",
        "watchdog.the-check-crashed-signal-it-did-not-finish",
        "watchdog.the-check-stopped-code-it-did-not-finish",
    )


def list_fallback_quiet_en():
    return (
        "AIDE: no change",
        "chkrootkit silent (OK)",
        "no flow outbound unexpected",
        "no flow suspicious outbound",
        "no outbound flow refused",
        "initial marker written",
        "initial mark written",
        "initial fingerprint written",
        "integrity unchanged",
        "integrity list absent",
        "journalctl absent",
        "block rejected",
        "aide absent — skip",
        "chkrootkit absent — skip",
        "rkhunter absent — skip",
        "debsums absent — skip",
        "clamscan absent — skip",
        "No file to examine.",
        "no temporary execution",
        "ausearch absent",
        "rkhunter OK",
        "debsums OK",
        "clamscan OK",
        "no USB device refused",
        "quarantine inventory unchanged",
    )


def list_fallback_quiet_fr():
    return (
        "AIDE: aucun changement",
        "chkrootkit silencieux (OK)",
        "aucun flux sortant inattendu",
        "aucun flux sortant suspect",
        "aucun flux sortant refusé",
        "repère initial écrit",
        "empreinte initiale écrite",
        "intégrité inchangée",
        "liste d'intégrité absente",
        "blocage refusé",
        "Aucun fichier à examiner.",
        "aucune exécution temporaire",
        "ausearch absent",
        "rkhunter OK",
        "debsums OK",
        "clamscan OK",
        "aucun appareil USB refusé",
        "inventaire de quarantaine inchangé",
    )


def list_fallback_quiet_de():
    return (
        "AIDE: keine Änderung",
        "chkrootkit still (OK)",
        "kein Fluss ausgehend unerwartet",
        "kein Fluss ausgehend verdächtig",
        "kein ausgehender Fluss abgelehnt",
        "Anfangsmarke geschrieben",
        "Fingerabdruck initiale geschrieben",
        "Integrität unverändert",
        "Integritätsliste fehlt",
        "journalctl fehlt",
        "Sperre abgelehnt",
        "aide fehlt — skip",
        "chkrootkit fehlt — skip",
        "rkhunter fehlt — skip",
        "debsums fehlt — skip",
        "clamscan fehlt — skip",
        "Keine Datei zu prüfen.",
        "keine temporäre Ausführung",
        "ausearch fehlt",
        "rkhunter OK",
        "debsums OK",
        "clamscan OK",
        "kein USB-Gerät abgelehnt",
        "Quarantänebestand unverändert",
    )


def list_fallback_quiet_es():
    return (
        "AIDE: ningún cambio",
        "chkrootkit en silencio (OK)",
        "ningún flujo saliente inesperado",
        "ningún flujo saliente sospechoso",
        "ningún flujo saliente rechazado",
        "marca inicial escrita",
        "huella inicial escrita",
        "integridad sin cambios",
        "lista de integridad ausente",
        "journalctl ausente",
        "bloqueo rechazado",
        "aide ausente — skip",
        "chkrootkit ausente — skip",
        "rkhunter ausente — skip",
        "debsums ausente — skip",
        "clamscan ausente — skip",
        "Ningún archivo que examinar.",
        "ninguna ejecución temporal",
        "ausearch ausente",
        "rkhunter OK",
        "debsums OK",
        "clamscan OK",
        "ningún aparato USB rechazado",
        "inventario de cuarentena sin cambios",
    )


def list_fallback_quiet():
    return list_fallback_quiet_en() + list_fallback_quiet_fr() + list_fallback_quiet_de() + list_fallback_quiet_es()


def list_fallback_egress():
    return (
        "flow outbound suspicious blocked",
        "flow outbound refusés by the policy of output",
        "flux sortant suspect bloqué",
        "flux sortants refusés par la politique de sortie",
        "Fluss ausgehend verdächtig blockiert",
        "Fluss ausgehend refusés durch die Policy von Ausgabe",
        "flujo saliente sospechoso bloqueado",
        "flujo salientes refusés por la política de salida",
        "blocked ",
        "bloqué ",
        "blockiert ",
        "bloqueado ",
    )


def list_fallback_known():
    return (
        "AIDE: changes detected (code ",
        "clamscan: infection(s) (see ",
        "rkhunter warnings (see ",
        "chkrootkit a produced a output (see ",
        "execution since a directory temporary",
        "AIDE: changements détectés (code ",
        "clamscan : infection(s) (voir ",
        "rkhunter warnings (voir ",
        "chkrootkit a produit une sortie (voir ",
        "exécution depuis un répertoire temporaire",
        "AIDE: Änderungen erkannt (Code ",
        "clamscan: Infektion(s) (sehen ",
        "rkhunter warnings (sehen ",
        "chkrootkit a erzeugt eine Ausgabe (sehen ",
        "Ausführung seit ein Verzeichnis temporär",
        "AIDE: cambios detectados (código ",
        "clamscan: infección(s) (ver ",
        "rkhunter warnings (ver ",
        "chkrootkit a producido una salida (ver ",
        "ejecución desde un directorio temporal",
        "Events of audit abnormal (ausearch).",
        "Événements d'audit anormaux (ausearch).",
        "Ereignisse von Audit unnormal (ausearch).",
        "Eventos de auditoría anómalos (ausearch).",
    )


def list_fallback_error():
    return (
        "AIDE: erreur rc=",
        "AIDE: error rc=",
        "AIDE: Fehler rc=",
        "rkhunter erreur rc=",
        "rkhunter error rc=",
        "rkhunter Fehler rc=",
        "clamscan erreur rc=",
        "clamscan error rc=",
        "clamscan Fehler rc=",
        "debsums erreur rc=",
        "debsums error rc=",
        "debsums Fehler rc=",
        "ausearch erreur rc=",
        "ausearch error rc=",
        "ausearch Fehler rc=",
        "no reply from clamd",
        "REPLACED",
        "Vulnerable but disabled",
        "infected but disabled",
        "Heuristics.Limits.Exceeded",
        "a planté",
        "crashed",
        "abgestürzt",
        "se bloqueó",
        "s'est arrêté",
        "stopped (code",
        "wurde angehalten",
        "se detuvo",
    )


def locate_locale_folder():
    here = Path(__file__).resolve().parent
    other = Path(__file__).parent
    for base in (here, other):
        for candidate in (base.parent.parent / "locale", base.parent.parent / "share" / "locale"):
            if candidate.is_dir():
                return candidate
    return None


def read_catalog(path):
    data = {}
    if not path.is_file():
        return data
    key = ""
    lines = []
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if raw.startswith("[") and raw.endswith("]"):
            if key:
                data[key] = "\n".join(lines).strip()
            key = raw[1:-1]
            lines = []
            continue
        if key:
            lines.append(raw)
    if key:
        data[key] = "\n".join(lines).strip()
    return data


def load_catalogs():
    folder = locate_locale_folder()
    if CATALOGS or folder is None:
        return CATALOGS
    for lang in LOCALES:
        CATALOGS[(lang, "watchdog.txt")] = read_catalog(folder / lang / "watchdog.txt")
        CATALOGS[(lang, "hardening.txt")] = read_catalog(folder / lang / "hardening.txt")
        CATALOGS[(lang, "log.txt")] = read_catalog(folder / lang / "log.txt")
    return CATALOGS


def get_catalog_name(key):
    if key.startswith("hardening."):
        return "hardening.txt"
    if key.startswith("log."):
        return "log.txt"
    return "watchdog.txt"


def get_catalog_phrase(lang, key):
    return load_catalogs().get((lang, get_catalog_name(key)), {}).get(key, "")


def get_phrase_prefix(text):
    if "{" not in text:
        return text
    return text.split("{", 1)[0]


def collect_phrases(keys):
    found = []
    for lang in LOCALES:
        for key in keys:
            text = get_phrase_prefix(get_catalog_phrase(lang, key))
            if text and text not in found:
                found.append(text)
    return tuple(found)


def get_fallback_phrases(kind):
    if kind == "quiet":
        return list_fallback_quiet()
    if kind == "egress":
        return list_fallback_egress()
    if kind == "fingerprint":
        return (
            "integrity: fingerprint changed",
            "intégrité : empreinte modifiée",
            "Integrität: Fingerabdruck geändert",
            "integridad: huella modificada",
        )
    if kind == "usbguard":
        return (
            "USB device blocked",
            "Appareil USB bloqué",
            "USB-Gerät blockiert",
            "Aparato USB bloqueado",
        )
    if kind == "known":
        return list_fallback_known() + list_fallback_error()
    return ()


def list_loaded_phrases(keys, kind):
    found = collect_phrases(keys)
    if found:
        return found
    return get_fallback_phrases(kind)


def list_hard_quiet():
    return ("rkhunter OK", "debsums OK", "clamscan OK")


def list_quiet_phrases():
    found = list(list_loaded_phrases(list_quiet_keys(), "quiet"))
    for text in list_hard_quiet():
        if text not in found:
            found.append(text)
    return tuple(found)


def list_alert_phrases(service):
    if service == "egress":
        return list_loaded_phrases(list_egress_keys(), "egress")
    if service == "fingerprint":
        return list_loaded_phrases(("watchdog.integrity-fingerprint-changed",), "fingerprint")
    if service == "usbguard":
        return list_loaded_phrases(("hardening.usbguard.title",), "usbguard")
    if service in KNOWN:
        return list_loaded_phrases(list_known_keys(), "known")
    return ()


def line_quiet(line):
    text = line.strip()
    if not text or line_crash(line):
        return not text
    if text.startswith("exit ") and text[5:].isdigit() and int(text[5:]) < 128:
        return True
    return has_token(text, list_quiet_phrases())


# The five padded binaries, a title without a path, and a denied capture stay quiet.
def check_chkrootkit_quiet(line):
    text = line.strip()
    low = text.lower()
    if re.search(r"(?i)\bnot promisc\b|\bno packet sniffer sockets\b", low):
        return True
    if re.search(r"^Checking `(basename|date|dirname|echo|env)'\.\.\. +INFECTED$", text):
        return True
    # Official quiet lines stay quiet even when the sentence names a directory.
    if re.search(r"(?i)\bnot infected\b|\bnot tested\b|\bnot found\b", low):
        return True
    if re.search(r"(?:^|[\s:])/", text):
        return False
    return re.search(r"WARNING:?$", text) is not None or text.startswith("WARNING:")


def check_chkrootkit_path(line):
    return re.search(r"(?:^|[\s:])/", line.strip()) is not None


def check_chkrootkit_alert(line):
    if check_chkrootkit_quiet(line):
        return False
    if re.search(r"(?i)\bBPFDoor\b", line):
        return True
    if check_chkrootkit_path(line):
        return True
    if has_token(line, list_alert_phrases("chkrootkit")):
        return True
    return has_token(line, FALLBACK_TOKENS)


def list_quarantine_unchanged():
    return (
        "quarantine inventory unchanged",
        "inventaire de quarantaine inchangé",
        "Quarantänebestand unverändert",
        "inventario de cuarentena sin cambios",
    )


def check_quarantine_residual(body):
    return any(phrase in body for phrase in list_quarantine_unchanged())


def check_clamav_line(line):
    text = line.strip()
    if re.search(r"(?i)no reply from clamd", text):
        return True
    return re.match(r"^/var/lib/clamav/quarantine/\S+$", text) is not None


def check_line_alert(service, line):
    if line_crash(line):
        return True
    if line_quiet(line):
        return False
    if service == "chkrootkit":
        return check_chkrootkit_alert(line)
    if service == "clamav" and check_clamav_line(line):
        return True
    if has_token(line, list_alert_phrases(service)):
        return True
    if service in KNOWN:
        return has_token(line, FALLBACK_TOKENS)
    return False


def read_rkhunter_paths(line):
    found = []
    for path in re.findall(r"/dev/\S+", line):
        found.append(path.rstrip(":"))
    return found


def check_usbguard_ipc(path):
    return re.fullmatch(r"/dev/shm/qb-[^/]+/qb-[^/]*-usbguard-[^/]+", path) is not None


def check_rkhunter_kept_dev(line):
    for path in read_rkhunter_paths(line):
        if path == "/dev" or path in {"/dev/shm/sem.haveged_sem", "/dev/log"}:
            continue
        if check_usbguard_ipc(path):
            continue
        if path.startswith("/dev/"):
            return True
    return False


def check_rkhunter_skip_line(line):
    paths = [path for path in read_rkhunter_paths(line) if path != "/dev"]
    if not paths:
        return False
    return all(check_usbguard_ipc(path) for path in paths)


def check_rkhunter_header(line):
    return re.search(r"(?i)suspicious file types found in /dev", line) is not None


def check_rkhunter_body(body):
    kept_dev = False
    other = False
    for line in body.splitlines():
        if check_rkhunter_kept_dev(line):
            kept_dev = True
        if check_rkhunter_skip_line(line) or check_rkhunter_header(line):
            continue
        if check_line_alert("rkhunter", line):
            other = True
    return other or kept_dev


def body_hit(service, body):
    residual = service == "clamav" and check_quarantine_residual(body)
    if service == "rkhunter":
        return check_rkhunter_body(body)
    for line in body.splitlines():
        if residual and re.match(r"^/var/lib/clamav/quarantine/\S+$", line.strip()):
            continue
        if check_line_alert(service, line):
            return True
    return False


def check_alert_phrase(service, body):
    for line in body.splitlines():
        if line_quiet(line):
            continue
        if has_token(line, list_alert_phrases(service)):
            return True
    return False


def check_changed_finding(service, body):
    if service == "debsums":
        return has_token(body, ("changed file", "missing file"))
    if service == "aide":
        return has_token(body, ("changed:", "added:", "removed:", "différ"))
    return False


def check_body_review(body):
    keys = (
        "watchdog.help-error-rc-detail",
        "watchdog.rkhunter-error-rc",
        "watchdog.clamscan-error-rc",
        "watchdog.debsums-error-rc",
        "watchdog.ausearch-error-rc",
        "watchdog.the-check-crashed-signal-it-did-not-finish",
        "watchdog.the-check-stopped-code-it-did-not-finish",
    )
    phrases = list_loaded_phrases(keys, "known")
    for line in body.splitlines():
        if line_crash(line) or has_token(line, phrases):
            return True
        if has_token(line, ("REPLACED", "Vulnerable but disabled", "infected but disabled")):
            return True
        if has_token(line, ("debsums rc=1", "debsums rc=3", "debsums rc=255", "ausearch rc=")):
            return True
        if check_limit_found(line) and not check_virus_found(body):
            return True
    return False


def get_scan_category(service, body):
    if check_body_review(body) and not check_changed_finding(service, body):
        return "review"
    if service == "fingerprint":
        return "changed"
    if service in {"egress", "usbguard"} and check_alert_phrase(service, body):
        return "blocked"
    return category_of(body, service)


def kept_sections(sections):
    names = set()
    pairs = []
    for title, body in sections:
        if title == "journal":
            continue
        raw = raw_service(title)
        if raw:
            names.add(raw)
        pairs.append((title, body, raw))
    kept = []
    for title, body, raw in pairs:
        if keep_service(raw, names):
            kept.append((title, body))
    return kept


def item_from_row(row, service, path, package=""):
    target = "" if row.get("action") == "refresh-db" else path
    item = {
        "id": row.get("id", f"{service}-review-01"),
        "service": service,
        "action": row.get("action", "review"),
        "when": row.get("when", "propose"),
        "target": target,
        "package": "" if row.get("action") == "refresh-db" else package,
    }
    # The catalog owns the mailed command, including the drift rebuild a person can retype.
    command = (row.get("command") or "").strip()
    if command:
        item["command"] = command
    return item


def review_command(rows):
    for row in rows:
        if row.get("action") == "review" and row.get("when") == "propose":
            return (row.get("command") or "").strip()
    return ""


def fallback_review(service, rows):
    return {
        "id": f"{service}-review-01",
        "action": "review",
        "when": "propose",
        "command": review_command(rows),
    }


def rebuild_row(rows):
    for row in rows:
        if baseline_row(row) and (row.get("command") or "").strip():
            return row
    return None


def empty_reinstall(item):
    if item.get("action") != "reinstall":
        return False
    if item.get("when") != "propose":
        return False
    return not item.get("package")


def read_plain_command(rows):
    for row in rows:
        command = (row.get("command") or "").strip()
        if row.get("when") == "propose" and command and "{" not in command:
            return command
    return ""


def read_fallback_command(rows, service):
    plain = read_plain_command(rows)
    if plain:
        return plain
    if service not in REFRESH:
        return ""
    row = rebuild_row(rows)
    if not row:
        return ""
    return (row.get("command") or "").strip()


def add_fallback_command(actions, action_dir):
    # A propose line that cannot fill still needs one command with no token.
    for item in actions:
        if item.get("when") != "propose":
            continue
        command = read_fallback_command(service_rows(action_dir, item.get("service") or ""), item.get("service") or "")
        if command:
            item["fallback"] = command
    return actions


def add_rebuild_propose(actions, action_dir):
    # A mailed reinstall needs a package. The drift command stays the fallback, once per service.
    present = {item.get("service") for item in actions if item.get("action") == "refresh-db"}
    extra = []
    for item in actions:
        service = item.get("service") or ""
        if service in present or service not in REFRESH:
            continue
        if not empty_reinstall(item):
            continue
        row = rebuild_row(service_rows(action_dir, service))
        if not row:
            continue
        present.add(service)
        chosen = item_from_row(row, service, "")
        chosen["when"] = "propose"
        extra.append(chosen)
    actions.extend(extra)
    return actions


def actions_for_status(rows, service, category, status, path, package=""):
    if status == "false":
        chosen = [row for row in rows if baseline_row(row)]
    else:
        matched = rows_for_category(rows, category)
        chosen = [row for row in matched if not baseline_row(row)]
    if not chosen and status != "false":
        chosen = [fallback_review(service, rows)]
    return [item_from_row(row, service, path, package) for row in chosen]


def crash_actions(rows, service):
    chosen = [
        row
        for row in rows
        if row.get("category") == "review" and row.get("action") == "review" and row.get("when") == "propose"
    ]
    if chosen:
        return [item_from_row(chosen[0], service, "")]
    return [item_from_row(fallback_review(service, rows), service, "")]


def action_for_row(row, action_dir, seen_refresh):
    service = row["service"]
    path = "" if row["path"] == "-" else row["path"]
    status = "false" if row["explained"] == "1" else "real"
    rows = service_rows(action_dir, service)
    if check_review_class(row["class_id"]):
        return crash_actions(rows, service)
    if status == "false" and (service not in REFRESH or service in seen_refresh):
        return []
    if status == "false":
        seen_refresh.add(service)
    quarantined = row.get("quarantine") == "1"
    package = row.get("package", "")
    return actions_for_status(rows, service, category_of_class(row["class_id"], quarantined), status, path, package)


def items_from_rows(rows, action_dir):
    decisions = []
    actions = []
    seen_refresh = set()
    for row in rows:
        path = "" if row["path"] == "-" else row["path"]
        status = "false" if row["explained"] == "1" else "real"
        decisions.append(
            {
                "service": row["service"],
                "status": status,
                "category": category_of_class(row["class_id"], row.get("quarantine") == "1"),
                "path": path,
                "detail": row["class_id"],
            }
        )
        actions.extend(action_for_row(row, action_dir, seen_refresh))
    return decisions, actions


def decide_sections(sections, action_dir):
    decisions = []
    actions = []
    for title, body in sections:
        service = service_name(title)
        if not service or not body_hit(service, body):
            continue
        category = get_scan_category(service, body)
        path = get_section_path(service, body)
        decisions.append(
            {
                "service": service,
                "status": "real",
                "category": category,
                "path": path,
                "detail": body.strip()[:400],
            }
        )
        actions.extend(actions_for_status(service_rows(action_dir, service), service, category, "real", path))
        if service == "debsums" and category == "changed" and check_body_review(body):
            decisions.append(
                {
                    "service": service,
                    "status": "real",
                    "category": "review",
                    "path": path,
                    "detail": body.strip()[:400],
                }
            )
            actions.extend(actions_for_status(service_rows(action_dir, service), service, "review", "real", path))
    return decisions, actions


def write_pair(chain_dir, decisions, actions):
    folder = Path(chain_dir)
    (folder / "decisions.json").write_text(json.dumps({"items": decisions}, indent=2) + "\n", encoding="utf-8")
    (folder / "actions.json").write_text(json.dumps({"items": actions}, indent=2) + "\n", encoding="utf-8")
    text = alert_render.render_detections(decisions)
    if text:
        text += "\n"
    (folder / "mail-alerts.txt").write_text(text, encoding="utf-8")


def add_rkhunter_window(raw, chosen):
    # Extra window journals stay beside the newest raw/rkhunter.log.
    for path in sorted(raw.glob("rkhunter-*.log")):
        chosen[path.name] = path
    return chosen


def take_raw(raw):
    chosen = {}
    for path in sorted(raw.glob("*.log")):
        if path.stem.startswith("crash-"):
            chosen[path.name] = path
            continue
        service = path.stem.removeprefix("scan-")
        if path.stem.startswith("chain-") or service not in KNOWN:
            continue
        if path.stem != service and (raw / f"{service}.log").is_file():
            continue
        chosen[service] = path
    return add_rkhunter_window(raw, chosen)


def copy_stage(chosen, folder):
    for name, path in chosen.items():
        if name.endswith(".log"):
            target = folder / name
        else:
            target = folder / f"{name}.log"
        target.write_text(path.read_text(encoding="utf-8", errors="replace"), encoding="utf-8")


def read_stamp(chain_dir):
    base = product_base(chain_dir)
    if base is None:
        return "0"
    text = str(base)
    if text.startswith("/opt/liltress-workstation"):
        path = Path("/var/lib/liltress-workstation/watchdog/watchdog-chain.stamp")
    elif text.startswith("/opt/liltress"):
        path = Path("/var/lib/liltress-server/watchdog/watchdog-chain.stamp")
    else:
        path = base / "cron" / "watchdog-chain.stamp"
    if not path.is_file():
        return "0"
    raw = path.read_text(encoding="utf-8", errors="replace").strip()
    if raw.isdigit():
        return raw
    return "0"


def engine_command(phase, folder, since, state):
    here = Path(__file__).resolve().parent
    root = here.parent.parent
    return [
        "python3",
        str(here.parent / "alert" / "decide.py"),
        phase,
        str(folder),
        since,
        "",
        str(root / "core/watchdog/alert-advice.txt"),
        "/var/log/apt/history.log",
        "/var/log/dpkg.log",
        str(state),
    ]


def alert_exclude_file(chain_dir):
    base = Path(chain_dir).resolve().parent.parent.parent
    path = base / "config/service/alert/alert-exclude.list"
    if path.is_file():
        return str(path)
    return ""


def run_engine(phase, folder, since, state, excludes):
    env = os.environ.copy()
    if excludes:
        env["WATCHDOG_EXCLUDES"] = excludes
    done = subprocess.run(
        engine_command(phase, folder, since, state),
        capture_output=True,
        text=True,
        check=False,
        env=env,
    )
    return done.returncode == 0


def parse_rows(state):
    path = Path(state) / "rows.tsv"
    if not path.is_file():
        return []
    found = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split("\t")
        if len(parts) < 8:
            continue
        package = ""
        if parts[2] == "package" and parts[3] not in {"", "-"}:
            package = parts[3]
        found.append(
            {
                "explained": parts[0],
                "path": parts[5],
                "service": parts[6],
                "class_id": parts[7],
                "package": package,
            }
        )
    return found


def add_rows(found, seen, rows):
    for row in rows:
        key = (row["service"], row["path"], row["class_id"], row["explained"])
        if key in seen:
            continue
        seen.add(key)
        found.append(row)


def set_quarantine_rows(rows, folder):
    moved = set()
    for path in sorted(folder.glob("*.log")):
        if path.stem.startswith("crash-"):
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        if check_quarantine_text(text):
            moved.add(path.stem.removeprefix("scan-"))
    for row in rows:
        if row["service"] in moved and row["service"] in {"rkhunter", "chkrootkit"}:
            row["quarantine"] = "1"


def read_run_directory(base):
    roots = [base, os.environ.get("BASE"), os.environ.get("CONFIG_BASE_DIRECTORY")]
    roots.append(os.environ.get("INSTALL_DIRECTORY"))
    for root in roots:
        if not root:
            continue
        path = Path(root) / "config/service/clamav/scan.conf"
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("run-directory="):
                return line.split("=", 1)[1].strip()
    return "/run/liltress-workstation"


def prepare_directory(path):
    try:
        path.mkdir(parents=True, exist_ok=True)
    except OSError:
        return False
    return path.is_dir() and os.access(path, os.W_OK)


def chain_temp_base(chain_dir):
    for name in ("BASE", "CONFIG_BASE_DIRECTORY", "INSTALL_DIRECTORY"):
        value = os.environ.get(name)
        if value:
            return Path(value)
    path = Path(chain_dir).resolve()
    if len(path.parts) >= 3 and path.parent.name == "chain" and path.parent.parent.name in {"log", "cron"}:
        return path.parent.parent.parent
    return None


def chain_temp_parent(chain_dir):
    base = chain_temp_base(chain_dir)
    run_directory = Path(read_run_directory(base))
    if prepare_directory(run_directory):
        return run_directory
    if base is not None and prepare_directory(base / "cron"):
        return base / "cron"
    return Path(chain_dir)


def check_rkhunter_window_path(path):
    if path in {"", "-", "/dev", "/dev/log", "/dev/shm/sem.haveged_sem"}:
        return False
    if check_usbguard_ipc(path):
        return False
    return path.startswith("/dev/")


def check_rkhunter_window_finding(rows):
    for row in rows:
        if row.get("service") != "rkhunter" or row.get("explained") == "1":
            continue
        if check_rkhunter_window_path(row.get("path") or ""):
            return True
    return False


def drop_rkhunter_window_false(rows):
    # A later IPC-only journal must not turn an earlier kept /dev path into drift.
    if not check_rkhunter_window_finding(rows):
        return rows
    kept = []
    for row in rows:
        if row.get("service") == "rkhunter" and row.get("explained") == "1":
            continue
        kept.append(row)
    return kept


def collect_rows(chain_dir):
    raw = Path(chain_dir) / "raw"
    found = []
    seen = set()
    ran = False
    staged = set()
    if not raw.is_dir():
        return found, ran, staged
    since = read_stamp(chain_dir)
    excludes = alert_exclude_file(chain_dir)
    with tempfile.TemporaryDirectory(dir=str(chain_temp_parent(chain_dir))) as tmp:
        folder = Path(tmp)
        chosen = take_raw(raw)
        staged = set(chosen)
        copy_stage(chosen, folder)
        state = folder / "state"
        state.mkdir()
        for phase in ("integrity", "malware"):
            if not run_engine(phase, folder, since, state, excludes):
                continue
            ran = True
            add_rows(found, seen, parse_rows(state))
        set_quarantine_rows(found, folder)
    return drop_rkhunter_window_false(found), ran, staged


def read_staged_service(name):
    stem = name.removesuffix(".log")
    if stem.startswith("crash-"):
        return stem
    stem = stem.removeprefix("scan-")
    if stem.startswith("rkhunter"):
        return "rkhunter"
    return stem


def check_staged_known(service, staged):
    return any(read_staged_service(name) == service for name in staged)


# A known tool stays with the engine only when that engine read its staged raw log.
def check_engine_classified(service, engine_ran, staged):
    if not engine_ran:
        return False
    if service.startswith("crash-"):
        return True
    if service not in KNOWN:
        return False
    return check_staged_known(service, staged)


def open_sections(sections, engine_ran, staged):
    chosen = []
    for title, body in sections:
        service = service_name(title)
        if check_engine_classified(service, engine_ran, staged):
            continue
        chosen.append((title, body))
    return chosen


def run_chain_decide():
    chain_dir = sys.argv[1]
    action_dir = sys.argv[2]
    report = Path(chain_dir, "report.log").read_text(encoding="utf-8", errors="replace")
    sections = kept_sections(split_report(report))
    rows, engine_ran, staged = collect_rows(chain_dir)
    decisions, actions = items_from_rows(rows, action_dir)
    extra_decisions, extra_actions = decide_sections(open_sections(sections, engine_ran, staged), action_dir)
    actions = add_rebuild_propose(actions + extra_actions, action_dir)
    actions = add_fallback_command(actions, action_dir)
    write_pair(chain_dir, decisions + extra_decisions, actions)


if __name__ == "__main__":
    run_chain_decide()

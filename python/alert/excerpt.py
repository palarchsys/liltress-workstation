#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/excerpt.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Build a short watchdog excerpt from one log.
# Note       : Secrets are masked before line selection.
# Note       : An on-access excerpt keeps ClamAV, quarantine, process, and isolate lines.
# Note       : An auditd excerpt keeps watched PATH names even after a long identity prefix.
# -----------------------------------------------------------------------------


import importlib.util
import os
import re
import sys
from pathlib import Path


def load_text_redact():
    path = Path(__file__).resolve().parents[1] / "mail" / "redact.py"
    spec = importlib.util.spec_from_file_location("text_redact", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


EXCERPT_MORE = os.environ.get(
    "TEXT_EXCERPT_MORE",
    "... {1} ligne(s) supplémentaire(s) non recopiées",
)
EXCERPT_ATTR = os.environ.get(
    "TEXT_EXCERPT_ATTR",
    "... {1} ligne(s) d'attribut supplémentaire(s) non recopiées",
)
REDACTED = os.environ.get("TEXT_REDACTED", "[masqué]")
REDACTED_KEY = os.environ.get("TEXT_REDACTED_KEY", "[clé privée masquée]")

# Headings are matched on the trimmed line.
SUMMARY = re.compile(
    r"^(summary:|total number|added entries|removed entries|changed entries|"
    r"added, removed and changed entries|added and removed entries|"
    r"added and changed entries|removed and changed entries|"
    r"detailed information about changes|"
    r"aide found|start timestamp|end timestamp)\b",
    re.I,
)
# A type letter and the path stay. So does a plain added, removed, or changed line.
ENTRY = re.compile(r"^(?:[fdlcbpsDP!?][+.\-:=> <?A-Za-z]*:\s+\S|(?:added|removed|changed):\s+\S)")
# AIDE repeats the path on its own header, such as Link or Directory.
FILE_HEAD = re.compile(
    r"^(?:file|directory|fifo|link|block device|character device|"
    r"socket|door|port|unknown file type):\s+\S",
    re.I,
)
DIFF_ATTR = re.compile(
    r"^entry \S+ in databases has different attributes\b",
    re.I,
)
# Lines under this header describe aide.db, so the excerpt stops.
DATABASE = re.compile(
    r"^the attributes of the \(uncompressed\) database\b",
    re.I,
)
ATTR = re.compile(r"^\s+\S.*:")
CLAM_FOOTER = (
    r"Known viruses:|Infected files:|Engine version:|Scanned directories:|"
    r"Scanned files:|Data scanned:|Data read:|Time:|Start Date:|End Date:"
)
CLAM_REFUSED = r"Access denied|Can't access|Can't open file|Permission denied|No such file"


def fill_count(template, count):
    # Only {1} becomes the count. Any other brace number stays.

    def replace_found(found):
        if found.group(1) == "1":
            return str(count)
        return found.group(0)

    return re.sub(r"\{(\d+)\}", replace_found, template)


def clip_lines(lines):
    # The excerpt keeps the first 120 lines and names how many were left out.
    if len(lines) <= 120:
        return lines
    hidden = len(lines) - 120
    return lines[:120] + [fill_count(EXCERPT_MORE, hidden)]


def read_log(path):
    if path and Path(path).is_file():
        return Path(path).read_text(errors="replace")
    return ""


def redact(text):
    return load_text_redact().redact_excerpt(text, REDACTED, REDACTED_KEY)


def nonempty_lines(text):
    return [line.rstrip() for line in text.splitlines() if line.strip()]


def leading_clock(stripped):
    # Both scanners skip a line that opens with an ISO timestamp.
    return re.match(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T", stripped)


def aide_keep(raw, stripped):
    if SUMMARY.match(stripped):
        return True
    if ENTRY.match(raw) or FILE_HEAD.match(raw):
        return True
    return DIFF_ATTR.match(raw) is not None


def aide_row(line):
    raw = line.rstrip()
    stripped = raw.strip()
    if not stripped:
        return None
    if DATABASE.match(stripped):
        return ("database", raw)
    if aide_keep(raw, stripped):
        return ("keep", raw)
    if ATTR.match(raw):
        return ("attr", raw)
    return None


def aide_rows(text):
    rows = []
    for line in text.splitlines():
        row = aide_row(line)
        if row is None:
            continue
        if row[0] == "database":
            break
        rows.append(row)
    return rows


def limit_attrs(rows):
    # Forty attribute lines stay. The rest become one count.
    kept = []
    room = 40
    hidden = 0
    for kind, raw in rows:
        if kind == "keep":
            kept.append(raw)
        elif room > 0:
            kept.append(raw)
            room -= 1
        else:
            hidden += 1
    if hidden:
        kept.append(fill_count(EXCERPT_ATTR, hidden))
    return kept


def format_aide(text):
    return limit_attrs(aide_rows(text))


def rkhunter_drop(line, stripped):
    # A version banner is dropped, even when it also names a rootkit.
    if not stripped:
        return True
    if re.search(r"Rootkit Hunter version", line, re.I):
        return True
    return leading_clock(stripped) is not None


def rkhunter_hit(line):
    return re.search(r"warning|infected|rootkit|suspect|quarantaine", line, re.I)


def rkhunter_follow(line, stripped):
    # A hit keeps the indented lines and paths that follow it.
    return line[:1] in (" ", "\t") or stripped.startswith("/")


def format_rkhunter(text):
    # A blank line ends that group.
    picked = []
    keep = False
    for raw in text.splitlines():
        line = raw.rstrip()
        stripped = line.strip()
        if rkhunter_drop(line, stripped):
            keep = False
            continue
        if rkhunter_hit(line):
            keep = True
            picked.append(line)
            continue
        if keep and rkhunter_follow(line, stripped):
            picked.append(line)
            continue
        keep = False
    return clip_lines(picked)


def clam_noise(line, stripped):
    # The scanner footer, refused files, and unrelated journal lines are noise.
    if leading_clock(stripped):
        return True
    if re.search(CLAM_FOOTER, line):
        return True
    if re.search(r"w-vpn-drop|\bUFW\b|nm-dispatcher|gnome-shell|\bresources\b", line, re.I):
        return True
    return re.search(CLAM_REFUSED, line, re.I) is not None


def clam_hit(line, stripped):
    # A FOUND line is a hit.
    if "planté signal" in line or "contrôle arrêté" in line:
        return True
    if stripped.endswith(" FOUND") or re.search(
        r"Signature|Fichier|Emplacement|Quarantaine|Actions|processus|isolation|"
        r"holder pid=|^virus=|^file=|^quarantine=",
        line,
    ):
        return True
    if re.search(r"Can't unlink|Failed to restat", line) and re.search(r"No such file", line):
        return False
    return re.search(r"ERROR:|LibClamAV", line) is not None


def format_clam(text):
    # Noise is decided first, so a footer that also says FOUND is dropped.
    picked = []
    for raw in text.splitlines():
        line = raw.rstrip()
        stripped = line.strip()
        if not stripped or clam_noise(line, stripped):
            continue
        if clam_hit(line, stripped):
            picked.append(line)
    return clip_lines(picked)


def load_audit_excerpt():
    # These patterns stay off the module body so the excerpt caps stay readable.
    global AUDIT_CAP, AUDIT_KEYS, AUDIT_SERIAL, AUDIT_PATH, AUDIT_SYSCALL
    global AUDIT_USER, AUDIT_LOGIN, AUDIT_AUTH, AUDIT_FAILED, AUDIT_NAME, AUDIT_RECORD
    AUDIT_CAP = 120
    AUDIT_KEYS = (
        "ssh-config",
        "identity",
        "sudoers",
        "ufw-config",
        "w-config",
        "exec-tmp",
        "crowdsec-config",
        "nginx-config",
        "wireguard-config",
    )
    AUDIT_SERIAL = re.compile(r"msg=audit\([^)]*:(\d+)\)")
    AUDIT_PATH = re.compile(r"(?:^|\s)type=PATH(?:\s|$)")
    AUDIT_SYSCALL = re.compile(r"(?:^|\s)type=SYSCALL(?:\s|$)")
    AUDIT_USER = re.compile(r"(?:^|\s)type=USER_")
    AUDIT_LOGIN = re.compile(r"(?:^|\s)type=USER_LOGIN(?:\s|$)")
    AUDIT_AUTH = re.compile(r"(?:^|\s)type=USER_AUTH(?:\s|$)")
    AUDIT_FAILED = re.compile(r"(?:^|\s)res=failed(?:\s|$)")
    AUDIT_NAME = re.compile(r'(?:^|\s)name="([^"]+)"|(?:^|\s)name=(/\S+)')
    AUDIT_RECORD = re.compile(r"(?:^|\s)type=")


def read_audit_serial(line):
    match = AUDIT_SERIAL.search(line)
    if match:
        return match.group(1)
    return ""


def read_audit_path_name(line):
    if AUDIT_PATH.search(line) is None:
        return ""
    match = AUDIT_NAME.search(line)
    if not match:
        return ""
    name = match.group(1) or match.group(2) or ""
    if name.startswith("/"):
        return name
    return ""


def check_audit_named_key(line, key):
    pattern = r'(?:^|\s)key="?' + re.escape(key) + r'"?(?:\s|$)'
    return re.search(pattern, line) is not None


def check_audit_key(line):
    for key in AUDIT_KEYS:
        if check_audit_named_key(line, key):
            return True
    return False


def check_audit_rare_key(line):
    # Identity floods must not crowd out the other watched keys.
    for key in AUDIT_KEYS:
        if key == "identity":
            continue
        if check_audit_named_key(line, key):
            return True
    return False


def check_audit_watch_line(line):
    # A watched key stays on the SYSCALL or USER_* record of that event.
    if not check_audit_key(line):
        return False
    if AUDIT_SYSCALL.search(line):
        return True
    return AUDIT_USER.search(line) is not None


def check_audit_failed(line):
    if AUDIT_FAILED.search(line) is None:
        return False
    if AUDIT_LOGIN.search(line):
        return True
    return AUDIT_AUTH.search(line) is not None


def check_audit_record(line):
    return AUDIT_RECORD.search(line) is not None


def collect_audit_serials(lines):
    serials = set()
    for line in lines:
        if not read_audit_path_name(line):
            continue
        serial = read_audit_serial(line)
        if serial:
            serials.add(serial)
    return serials


def check_audit_serial_watch(line, serials):
    serial = read_audit_serial(line)
    if not serial or serial not in serials:
        return False
    return check_audit_watch_line(line)


def read_audit_rank(line, serials):
    # Absolute PATH names stay even when the cap later drops other lines.
    if read_audit_path_name(line):
        return 0
    if check_audit_failed(line):
        return 1
    if check_audit_watch_line(line) and check_audit_rare_key(line):
        return 1
    if check_audit_serial_watch(line, serials) or check_audit_watch_line(line):
        return 2
    return 3


def collect_audit_ranks(lines):
    serials = collect_audit_serials(lines)
    return [read_audit_rank(line, serials) for line in lines]


def add_audit_room(keep, ranks, rank, room):
    for index, value in enumerate(ranks):
        if index in keep:
            continue
        if value != rank:
            continue
        if room <= 0:
            break
        keep.add(index)
        room -= 1
    return room


def collect_audit_keep(lines):
    ranks = collect_audit_ranks(lines)
    keep = {index for index, rank in enumerate(ranks) if rank == 0}
    room = AUDIT_CAP - len(keep)
    if room < 0:
        room = 0
    room = add_audit_room(keep, ranks, 1, room)
    room = add_audit_room(keep, ranks, 2, room)
    add_audit_room(keep, ranks, 3, room)
    return keep


def shorten_audit_lines(lines):
    keep = collect_audit_keep(lines)
    picked = []
    for index, line in enumerate(lines):
        if index in keep:
            picked.append(line)
    hidden = len(lines) - len(picked)
    if hidden:
        picked.append(fill_count(EXCERPT_MORE, hidden))
    return picked


def format_audit(text):
    load_audit_excerpt()
    lines = nonempty_lines(text)
    if not any(check_audit_record(line) for line in lines):
        return clip_lines(lines)
    return shorten_audit_lines(lines)


def format_named(name, text):
    # The file name is a substring. aide comes first, then rkhunter, then clam.
    # An empty aide selection falls back to the generic line cap.
    low = name.lower()
    if "aide" in low:
        picked = format_aide(text)
        if picked:
            return picked
        return clip_lines(nonempty_lines(text))
    if "rkhunter" in low:
        return format_rkhunter(text)
    if "clam" in low or ("virus=" in text and "quarantine=" in text):
        return format_clam(text)
    if "auditd" in low:
        return format_audit(text)
    return clip_lines(nonempty_lines(text))


def write_excerpt(path):
    raw = read_log(path)
    name = Path(path).name if path else ""
    body = format_named(name, redact(raw))
    if body:
        sys.stdout.write("\n".join(body))


if __name__ == "__main__":
    write_excerpt(sys.argv[1])

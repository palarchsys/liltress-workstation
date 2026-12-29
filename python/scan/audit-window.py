#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/audit-window.py
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Keep the audit lines that still deserve an integrity alert.
# Note       : A PATH record of a kept event stays, so the alert can name the file.
# Note       : Product cron paths, a rule load, and moving logs stay out.
# -----------------------------------------------------------------------------


import re
import sys
from pathlib import Path


WATCH_KEYS = (
    "identity",
    "sudoers",
    "ssh-config",
    "ufw-config",
    "w-config",
    "crowdsec-config",
    "nginx-config",
    "wireguard-config",
)
SERIAL = re.compile(r"msg=audit\([^)]*:(\d+)\)")
TYPE_CHANGE = re.compile(r"(?:^|\s)type=CONFIG_CHANGE(?:\s|$)")
OP_ADD = re.compile(r"(?:^|\s)op=add_rule(?:\s|$)")
KEY_EXEC = re.compile(r'(?:^|\s)key="?exec-tmp"?(?:\s|$)')
TYPE_PATH = re.compile(r"(?:^|\s)type=PATH(?:\s|$)")
TYPE_ANOM = re.compile(r"(?:^|\s)type=ANOM_")
TYPE_LOGIN = re.compile(r"(?:^|\s)type=USER_LOGIN(?:\s|$)")
TYPE_AUTH = re.compile(r"(?:^|\s)type=USER_AUTH(?:\s|$)")
RES_FAILED = re.compile(r"(?:^|\s)res=failed(?:\s|$)")
SUCCESS_NO = re.compile(r"(?:^|\s)success=no(?:\s|$)")
IDLE_EXIT = re.compile(r"(?:^|\s)exit=(?:EEXIST|ENOENT)(?:\(|\s|$)")
CACHE_PATH = re.compile(r"(?:^|\s)name=\S*(?:/__pycache__(?:/|\s|$)|\.pyc(?:\.[^\s/]+)?(?:\s|$))")


def read_audit_serial(line):
    match = SERIAL.search(line)
    if match:
        return match.group(1)
    return ""


def check_audit_token(pattern, line):
    return pattern.search(line) is not None


def check_audit_own(line, base):
    root = base + "/service/cron/watchdogs"
    cron = base + "/cron/bin"
    if "cwd=" + root in line:
        return True
    if "cwd=" + cron in line:
        return True
    return "exe=" + root + "/" in line


def check_audit_rule(line):
    if not check_audit_token(TYPE_CHANGE, line):
        return False
    return check_audit_token(OP_ADD, line)


def check_audit_change(line):
    return check_audit_token(TYPE_CHANGE, line)


def check_audit_exec(line):
    return check_audit_token(KEY_EXEC, line)


def check_audit_failed(line, kind):
    if not check_audit_token(kind, line):
        return False
    return check_audit_token(RES_FAILED, line)


def check_audit_anom(line):
    if check_audit_token(TYPE_ANOM, line):
        return True
    if check_audit_failed(line, TYPE_LOGIN):
        return True
    return check_audit_failed(line, TYPE_AUTH)


def check_snap_zone(line):
    return bool(
        re.search(
            r"/(snap|var/snap|var/lib/snapd|root/snap)(/|$|\s)|/home/[^/\s]+/snap(/|$|\s)|/etc/systemd/(system|user)/(?:[^/\s]+\.wants/)?snap[.-]",
            line,
        )
    )


def check_audit_moving(line, base):
    marks = (
        base + "/log/",
        base + "/cron/",
        base + "/vpn/",
        "/var/log/",
        "/run/log/",
        "/run/systemd/journal/",
        "/etc/systemd/system/timers.target.wants/",
        "/etc/NetworkManager/",
        "/etc/resolv.conf",
    )
    if check_snap_zone(line):
        return True
    return any(mark in line for mark in marks)


def read_audit_key(line):
    for key in WATCH_KEYS:
        pattern = re.compile(r'(?:^|\s)key="?' + re.escape(key) + r'"?(?:\s|$)')
        if pattern.search(line):
            return key
    return ""


def check_audit_watch(line, base):
    if check_audit_moving(line, base):
        return False
    return read_audit_key(line) != ""


# A failed call that changed nothing is not a write.
def check_audit_idle(line):
    if check_audit_exec(line):
        return False
    if not check_audit_token(SUCCESS_NO, line):
        return False
    return check_audit_token(IDLE_EXIT, line)


def check_audit_keep(line, base):
    if check_audit_own(line, base):
        return False
    if check_audit_rule(line):
        return False
    if check_audit_idle(line):
        return False
    if check_audit_change(line):
        return True
    if check_audit_exec(line):
        return True
    if check_audit_anom(line):
        return True
    return check_audit_watch(line, base)


def check_audit_path(line):
    return check_audit_token(TYPE_PATH, line)


def collect_audit_serials(lines, base):
    serials = set()
    for line in lines:
        if not check_audit_keep(line, base):
            continue
        serial = read_audit_serial(line)
        if serial:
            serials.add(serial)
    return serials


def check_audit_path_kept(line, serials):
    if not check_audit_path(line):
        return False
    serial = read_audit_serial(line)
    if not serial:
        return False
    return serial in serials


def collect_audit_cache_serials(lines):
    serials = set()
    for line in lines:
        if not CACHE_PATH.search(line):
            continue
        serial = read_audit_serial(line)
        if serial:
            serials.add(serial)
    return serials


def collect_audit_kept(lines, base):
    serials = collect_audit_serials(lines, base)
    cache = collect_audit_cache_serials(lines)
    kept = []
    seen = set()
    for line in lines:
        serial = read_audit_serial(line)
        if serial and serial in cache:
            continue
        if not check_audit_keep(line, base):
            if not check_audit_path_kept(line, serials):
                continue
        if line in seen:
            continue
        seen.add(line)
        kept.append(line)
    return kept


def read_audit_lines(path):
    text = Path(path).read_text(errors="replace")
    return [line for line in text.splitlines() if line]


def write_audit_kept(path, lines):
    body = "\n".join(lines)
    if body:
        body += "\n"
    Path(path).write_text(body)


def run_audit_window(argv):
    if len(argv) != 4:
        return 2
    base, source, dest = argv[1], argv[2], argv[3]
    write_audit_kept(dest, collect_audit_kept(read_audit_lines(source), base))
    return 0


if __name__ == "__main__":
    sys.exit(run_audit_window(sys.argv))

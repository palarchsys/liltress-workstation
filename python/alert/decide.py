#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/decide.py
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Classify one watchdog phase and store its decision files.
# Note       : A package lookup asks dpkg. A missing package stays unexplained.
# Note       : A tool error becomes a review row. Heuristics.Limits.Exceeded is not an infection.
# Note       : A successful debsums repair is not a finding.
# Note       : A log term is read by a regular expression, not by a bare substring.
# Note       : An audit finding names the file from the PATH record of the same event.
# Note       : An indented rkhunter path under /dev is a finding distinct from the /dev header.
# Note       : A USBGuard IPC path under /dev/shm/qb- is not an rkhunter finding. The audit marker stays a finding.
# Note       : A chkrootkit line that names a path stays a finding. A pathless WARNING title stays silent.
# Note       : A pathless BPFDoor WARNING stays silent. A BPFDoor line that names a path stays a finding.
# Note       : An inode-only AIDE change is explained when its package changed in the same window.
# Note       : A content change stays a finding. A reinstall in apt history counts as a package change.
# Note       : A quarantine inventory path is clamav.found. A mute clamd is an error.
# Note       : An unchanged residual quarantine inventory is not a new finding.
# Note       : A vanished path after quarantine is not a failed detection.
# Note       : A path already looked up in this pass does not ask dpkg again.
# Note       : A path under the product root is not a Debian package.
# -----------------------------------------------------------------------------


import datetime
import json
import os
import re
import subprocess
import sys
from pathlib import Path

PHASE_TOOLS = {
    "malware": {"clamav", "chkrootkit", "rkhunter"},
    "integrity": {"debsums", "auditd", "aide", "chkrootkit", "rkhunter"},
    "evergreen": {"clamav", "crowdsec", "fail2ban"},
}
LATE = {"aide.removed", "aide.package", "aide.conffile", "aide.unknown", "chk.unknown", "rk.unknown"}
UNKNOWN = {"aide": "aide.unknown", "chkrootkit": "chk.unknown", "rkhunter": "rk.unknown"}
TIMER_LINKS = {
    "/etc/systemd/system/timers.target.wants/w-boot-chain.timer",
    "/etc/systemd/system/timers.target.wants/w-periodic-scan.timer",
    "/etc/systemd/system/timers.target.wants/w-reboot-notice.timer",
    "/etc/systemd/system/timers.target.wants/s-boot-chain.timer",
    "/etc/systemd/system/timers.target.wants/s-periodic-scan.timer",
    "/etc/systemd/system/timers.target.wants/s-reboot-notice.timer",
}
# A timer this product adds is treated as expected.
added_timers = set()
AIDE_ENTRY = re.compile(r"^(?:[fdlcbpsDP!?][+.\-:=> <?A-Za-z]*:\s+\S|(?:added|removed|changed):\s+\S)")
AIDE_PATH = re.compile(
    r"^(?:[fdlcbpsDP!?][+.\-:=> <?A-Za-z]*|(?:added|removed|changed)|"
    r"(?:File|Directory|FIFO|Link|Block device|Character device|Socket|Door|Port|"
    r"Unknown file type)):\s+(\S.*)$",
    re.I,
)
PATH_TOKEN = re.compile(r"(?<![A-Za-z0-9])(/(?:[\w.+@=-]|\\x[0-9A-Fa-f]{2})+(?:/(?:[\w.+@=-]|\\x[0-9A-Fa-f]{2})+)*)")
IP_TOKEN = re.compile(r"\b(?:\d{1,3}\.){3}\d{1,3}\b")
PKG_LINE = re.compile(r"\(from ([A-Za-z0-9][A-Za-z0-9.+-]*(?::[A-Za-z0-9]+)?) package\)")
DEBSUM_PATH = re.compile(r"(?:changed|missing) file (\S+)")
INTERESTING = ("infected", "warning", "rootkit", "suspect", "promisc", "promiscuous", "preload")
CHK_QUIET = re.compile(r"(?i)\bnot infected\b|\bnot tested\b|\bnot found\b")
CHK_DENIED = re.compile(r"(?i)\bnot promisc\b|\bno packet sniffer sockets\b")
CHK_DISABLED = re.compile(r"(?i)\binfected but disabled\b|\bvulnerable but disabled\b")
CHK_SNIFFER = re.compile(r"(?i)(?<!\bno )packet sniffer")
CHK_WARNING = re.compile(r"(?i)\b(?:warning|rootkit|suspect|promisc|promiscuous|preload)\b")
AUDIT_EXEC = re.compile(r"key=\"?exec-tmp\"?|\btype=EXECVE\b")
AUDIT_EVENT = re.compile(r"\btype=ANOM_|\b(?:type=)?USER_(?:LOGIN|AUTH)\b")
BAN_FAIL2BAN = re.compile(r"(?i)(?:^|[^A-Za-z])Ban\b")
BAN_CROWDSEC = re.compile(r"(?i)\b(?:ban|decision|scenario|alert)\b")
DEBSUMS_REPLACED = re.compile(r"\bREPLACED\b")


def load_lines(path):
    if path is None or not path.is_file():
        return []
    found = []
    for raw in path.read_text(errors="replace").splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            found.append(line)
    return found


def catalog_noise(raw):
    if not raw.strip() or raw.startswith("#"):
        return True
    if raw.endswith("<<") or raw.endswith(">>"):
        return True
    return False


def arm_skip(raw, current):
    if raw.endswith("<<"):
        current["_skip"] = True
    if raw.endswith(">>") and current is not None:
        current["_skip"] = False


def skip_catalog_line(raw, current):
    if not catalog_noise(raw):
        return False
    arm_skip(raw, current)
    return True


def take_catalog_line(raw, current, records):
    if raw.startswith("[") and raw.endswith("]"):
        current = {"id": raw[1:-1], "hold": "0", "tool": "", "match": r"$^"}
        records.append(current)
        return current
    if current is None or "=" not in raw:
        return current
    key, value = raw.split("=", 1)
    current[key.strip()] = value.strip()
    return current


def compile_catalog(records):
    for rec in records:
        rec["regex"] = re.compile(rec.get("match") or r"$^")


def load_catalog(path):
    records = []
    current = None
    if not path.is_file():
        return records
    for raw in path.read_text(errors="replace").splitlines():
        if skip_catalog_line(raw, current):
            continue
        if current is not None and current.get("_skip"):
            continue
        current = take_catalog_line(raw, current, records)
    compile_catalog(records)
    return records


def tool_of(name):
    low = name.lower()
    if low.startswith("crash-"):
        low = low[len("crash-") :]
    for token in ("chkrootkit", "rkhunter", "debsums", "auditd", "clamav", "crowdsec", "fail2ban", "aide"):
        if token in low:
            return token
    return ""


def expand_exclude(line, source):
    if source.name != "alert-exclude.list" or len(source.parents) < 4:
        return line
    base = str(source.parents[3])
    return line.replace("__HF_BASE__", base).replace("__BASE__", base)


def excludes_of(spec):
    paths, ips, scenarios = [], [], []
    for chunk in (spec or "").split(":"):
        if not chunk:
            continue
        source = Path(chunk)
        for line in load_lines(source):
            line = expand_exclude(line, source)
            if line.startswith("ip:"):
                ips.append(line[3:].strip())
            elif line.startswith("scenario:"):
                scenarios.append(line[9:].strip().lower())
            else:
                paths.append(line)
    return paths, ips, scenarios


def check_snap_zone(path):
    if re.search(r"^/(snap|var/snap|var/lib/snapd|root/snap)(/|$)", path):
        return True
    if re.search(r"^/home/[^/]+/snap(/|$)", path):
        return True
    return bool(re.search(r"^/etc/systemd/(system|user)/(?:[^/]+\.wants/)?snap[.-]", path))


def excluded_path(path, prefixes):
    if check_snap_zone(path):
        return True
    for prefix in prefixes:
        if path == prefix.rstrip("/") or path.startswith(prefix):
            return True
    return False


def read_root_name(name):
    return (os.environ.get(name) or "").rstrip("/")


def list_product_roots():
    roots = []
    for item in (
        "/opt/liltress-workstation",
        "/opt/liltress-server",
        read_root_name("BASE"),
        read_root_name("CONFIG_BASE_DIRECTORY"),
        read_root_name("INSTALL_DIRECTORY"),
        read_root_name("PRODUCT_ROOT"),
    ):
        if item and item not in roots:
            roots.append(item)
    return roots


def check_product_path(path):
    for root in list_product_roots():
        if path == root or path.startswith(root + "/"):
            return True
    return False


def read_package_token(path):
    try:
        out = subprocess.check_output(["dpkg", "-S", path], text=True, stderr=subprocess.DEVNULL)
    except (subprocess.CalledProcessError, OSError, FileNotFoundError):  # fmt: skip
        return ""
    token = out.split(":", 1)[0].split(",")[0].strip()
    if re.match(r"^[A-Za-z0-9][A-Za-z0-9.+-]*(?::[A-Za-z0-9]+)?$", token):
        return token
    return ""


def package_of(path):
    # A later lookup of the same path reuses the first result of this pass.
    if not path or path == "-":
        return ""
    cache = package_of.__dict__.setdefault("seen", {})
    if path in cache:
        return cache[path]
    # Product files are outside the Debian package database.
    found = "" if check_product_path(path) else read_package_token(path)
    cache[path] = found
    return found


def history_text(path):
    if not path.is_file():
        return ""
    return path.read_text(errors="replace")


def stamp_of(text):
    match = re.match(r"(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2}:\d{2})", text.strip())
    if not match:
        return 0
    try:
        moment = datetime.datetime.strptime(match.group(1) + " " + match.group(2), "%Y-%m-%d %H:%M:%S")
    except ValueError:
        return 0
    return int(moment.timestamp())


def package_pattern(package):
    short = package.split(":", 1)[0]
    if not short:
        return None
    return re.compile(rf"(?<![A-Za-z0-9+.-]){re.escape(short)}(?::[A-Za-z0-9]+)?(?![A-Za-z0-9+.-])")


def apt_changed(name, apt_text, not_before):
    block_time = 0
    for raw in apt_text.splitlines():
        if raw.startswith("Start-Date:"):
            block_time = stamp_of(raw.split(":", 1)[1])
            continue
        if block_time and block_time >= not_before and name.search(raw):
            if raw.startswith(("Install:", "Upgrade:", "Remove:", "Reinstall:")):
                return True
    return False


def token_in(raw, needles):
    for token in needles:
        if token in raw:
            return True
    return False


def dpkg_changed(name, dpkg_text, not_before):
    for raw in dpkg_text.splitlines():
        moment = stamp_of(raw)
        if moment < not_before:
            continue
        if name.search(raw) and token_in(raw, (" install ", " upgrade ", " remove ")):
            return True
    return False


def package_changed(package, apt_text, dpkg_text, not_before):
    if not package:
        return False
    name = package_pattern(package)
    if name is None:
        return False
    if apt_changed(name, apt_text, not_before):
        return True
    return dpkg_changed(name, dpkg_text, not_before)


def snap_explains(path):
    if "/snap/" not in path and "snap-" not in os.path.basename(path):
        return False
    try:
        out = subprocess.check_output(["snap", "changes"], text=True, stderr=subprocess.DEVNULL)
    except (subprocess.CalledProcessError, OSError, FileNotFoundError):  # fmt: skip
        return False
    base = os.path.basename(path).replace("\\x2d", "-")
    token = re.sub(r"^snap-|-\d+\.mount$", "", base)
    return bool(token) and token in out


def specific_hit(tool, text, records):
    for rec in records:
        if rec.get("tool") == tool and rec["id"] not in LATE and rec["regex"].search(text):
            return rec
    return None


def unknown_hit(tool, records):
    chosen_id = UNKNOWN.get(tool, "")
    for rec in records:
        if rec["id"] == chosen_id:
            return rec
    return None


def classify_text(tool, text, records):
    chosen = specific_hit(tool, text, records)
    if chosen is None:
        chosen = unknown_hit(tool, records)
    if chosen is None:
        return "", "1"
    return chosen["id"], chosen.get("hold", "0")


def read_aide_attrs(line):
    match = re.match(r"^[fdlcbpsDP!?]\s+(.+?)\s+:\s+", line.strip())
    if match:
        return match.group(1)
    return ""


def check_aide_inode_only(line):
    # Compact AIDE marks an unchanged attribute with a dot. Only i may remain.
    attrs = read_aide_attrs(line)
    if not attrs:
        return False
    letters = re.findall(r"[A-Za-z]", attrs)
    return bool(letters) and set(letters) == {"i"}


def read_aide_hold(line, hold):
    # An inode-only line can be explained by a package change in the same window.
    if check_aide_inode_only(line):
        return "0"
    return hold


def aide_added(line):
    stripped = line.strip()
    low = stripped.lower()
    if low.startswith("added:"):
        return True
    if low.startswith(("removed:", "changed:")):
        return False
    head = stripped.split(":", 1)[0].strip()
    if len(head) < 2 or head[0] not in "fdlcbpsDP!?":
        return False
    return set(head[1:]) == {"+"}


def aide_path(line):
    match = AIDE_PATH.match(line.strip())
    if match:
        return match.group(1).strip()
    return ""


def check_aide_line(line):
    if not line or line[:1] in (" ", "\t"):
        return False
    return AIDE_ENTRY.match(line) is not None


def add_aide_timer(path, line):
    if path in TIMER_LINKS and aide_added(line):
        added_timers.add(path)


def aide_row(line, records):
    path = aide_path(line)
    add_aide_timer(path, line)
    class_id, hold = classify_text("aide", line, records)
    return (path, class_id, read_aide_hold(line, hold), "aide")


def aide_rows(text, records):
    rows = []
    for raw in text.splitlines():
        line = raw.rstrip()
        if not check_aide_line(line):
            continue
        rows.append(aide_row(line, records))
    return rows


def paths_in(line):
    paths = []
    for path in PATH_TOKEN.findall(line):
        if not path.startswith("/proc/") and path not in paths:
            paths.append(path)
    return paths


def path_rows(tool, text, records, want):
    rows = []
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line or not want(line):
            continue
        class_id, hold = classify_text(tool, line, records)
        paths = paths_in(line) or ["-"]
        for path in paths:
            rows.append((path, class_id, hold, tool))
    return rows


def line_rkhunter_indent(raw):
    return re.search(r"^[ \t]+(/dev/\S+)", raw) is not None


def check_usbguard_ipc(path):
    return re.fullmatch(r"/dev/shm/qb-[^/]+/qb-[^/]*-usbguard-[^/]+", path) is not None


def keep_rkhunter_path(path, seen):
    if check_usbguard_ipc(path):
        return False
    if path in {"/dev/shm/sem.haveged_sem", "/dev/log"} or path in seen or path == "/dev":
        return False
    return path.startswith("/dev/")


def keep_rkhunter_row(row):
    path = row[0]
    if path in {"/dev/shm/sem.haveged_sem", "/dev/log"}:
        return False
    return not check_usbguard_ipc(path)


def drop_rkhunter_ipc(rows):
    # The /dev header stays only when a remaining /dev file is still a finding.
    kept = [row for row in rows if keep_rkhunter_row(row)]
    if any(row[0].startswith("/dev/") for row in kept):
        return kept
    return [row for row in kept if row[0] != "/dev"]


def rkhunter_rows(text, records):
    rows = path_rows("rkhunter", text, records, line_interesting)
    seen = {row[0] for row in rows}
    for raw in text.splitlines():
        if not line_rkhunter_indent(raw):
            continue
        for path in paths_in(raw):
            if not keep_rkhunter_path(path, seen):
                continue
            class_id, hold = classify_text("rkhunter", raw, records)
            rows.append((path, class_id, hold, "rkhunter"))
            seen.add(path)
    return drop_rkhunter_ipc(rows)


def line_clam_limit(line):
    return line.endswith("FOUND") and "Heuristics.Limits.Exceeded" in line


def line_quarantine_file(line):
    if re.search(r"(?:^|/)\.clamav-quarantine-lock\.", line):
        return False
    return re.match(r"^/var/lib/clamav/quarantine/\S+$", line) is not None


def list_quarantine_unchanged():
    return (
        "quarantine inventory unchanged",
        "inventaire de quarantaine inchangé",
        "Quarantänebestand unverändert",
        "inventario de cuarentena sin cambios",
    )


def check_quarantine_residual(text):
    return any(phrase in text for phrase in list_quarantine_unchanged())


def collect_quarantine_rows(text):
    rows = []
    if check_quarantine_residual(text):
        return rows
    for raw in text.splitlines():
        line = raw.strip()
        if line_quarantine_file(line):
            rows.append((line, "clamav.found", "1", "clamav"))
    return rows


def clam_rows(text):
    rows = []
    virus = False
    limits = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line.endswith("FOUND"):
            continue
        path = line.split(":", 1)[0].strip()
        if not path.startswith("/"):
            continue
        if line_clam_limit(line):
            limits.append((path, "clamav.limit", "1", "clamav"))
            continue
        virus = True
        rows.append((path, "clamav.found", "1", "clamav"))
    if virus:
        return rows
    quarantine = collect_quarantine_rows(text)
    if quarantine:
        return quarantine
    return limits


def debsums_package(named):
    if named:
        return named.group(1)
    return ""


def debsums_replaced_row(line, named, found):
    path = found.group(1) if found else "-"
    return (path, "error", "1", "debsums", debsums_package(named))


def debsums_rows(text):
    rows = []
    for raw in text.splitlines():
        line = raw.strip()
        named = PKG_LINE.search(line)
        found = DEBSUM_PATH.search(line)
        if DEBSUMS_REPLACED.search(line):
            rows.append(debsums_replaced_row(line, named, found))
            continue
        if found:
            rows.append((found.group(1), "debsums.file", "0", "debsums", debsums_package(named)))
    return rows


def audit_paths(line):
    paths = []
    for path in PATH_TOKEN.findall(line):
        if path.startswith("/tmp") or path.startswith("/var/tmp") or path.startswith("/dev/shm"):
            paths.append(path)
    if not paths:
        return ["-"]
    return paths


def read_audit_serial(line):
    match = re.search(r"msg=audit\([^)]*:(\d+)\)", line)
    if match:
        return match.group(1)
    return ""


def read_audit_path_name(line):
    if re.search(r"(?:^|\s)type=PATH(?:\s|$)", line) is None:
        return ""
    match = re.search(r'(?:^|\s)name="([^"]+)"|(?:^|\s)name=(/\S+)', line)
    if not match:
        return ""
    name = match.group(1) or match.group(2) or ""
    if name.startswith("/"):
        return name
    return ""


def collect_audit_groups(text):
    groups = []
    index = {}
    for raw in text.splitlines():
        line = raw.strip()
        if not line:
            continue
        serial = read_audit_serial(line)
        if not serial:
            groups.append([line])
            continue
        if serial not in index:
            index[serial] = []
            groups.append(index[serial])
        index[serial].append(line)
    return groups


def list_audit_names(lines):
    names = []
    for line in lines:
        name = read_audit_path_name(line)
        if name and name not in names:
            names.append(name)
    return names


def audit_named_rows(lines, class_id, fallback):
    names = list_audit_names(lines) or fallback
    return [(name, class_id, "1", "auditd") for name in names]


def check_audit_config(line):
    return re.search(r"(?:^|\s)type=CONFIG_CHANGE(?:\s|$)", line) is not None


def check_audit_rule(line):
    if not check_audit_config(line):
        return False
    return re.search(r"(?:^|\s)op=add_rule(?:\s|$)", line) is not None


def check_audit_exec(line):
    return AUDIT_EXEC.search(line) is not None


def check_audit_event(line):
    if re.search(r"\btype=ANOM_", line):
        return True
    if re.search(r"\bres=failed\b", line) is None:
        return False
    return AUDIT_EVENT.search(line) is not None


def read_changed_audit_key(line):
    for key in (
        "identity",
        "sudoers",
        "ssh-config",
        "ufw-config",
        "w-config",
        "crowdsec-config",
        "nginx-config",
        "wireguard-config",
    ):
        if re.search(rf'(?:^|\s)key="?{re.escape(key)}"?(?:\s|$)', line):
            return key
    return ""


def list_audit_exec_paths(lines):
    found = []
    for line in lines:
        for path in audit_paths(line):
            if path != "-" and path not in found:
                found.append(path)
    return found or ["-"]


def read_audit_group_row(lines):
    for line in lines:
        if check_audit_rule(line):
            return []
        if check_audit_config(line):
            return audit_named_rows(lines, "audit.rule", ["-"])
        key = read_changed_audit_key(line)
        if key:
            return audit_named_rows(lines, "audit." + key, ["-"])
        if check_audit_exec(line):
            return audit_named_rows(lines, "audit.exec", list_audit_exec_paths(lines))
        if check_audit_event(line):
            return audit_named_rows(lines, "audit.event", ["-"])
    return []


def audit_rows(text):
    rows = []
    seen = set()
    for lines in collect_audit_groups(text):
        for row in read_audit_group_row(lines):
            if row in seen:
                continue
            seen.add(row)
            rows.append(row)
    return rows


def ban_line_ok(tool, low):
    if tool == "fail2ban" and BAN_FAIL2BAN.search(low) is None:
        return False
    if tool == "crowdsec" and BAN_CROWDSEC.search(low) is None:
        return False
    return True


def ban_scenario(low):
    match = re.search(r"scenario[:= ]+(\S+)", low)
    if not match:
        return ""
    return match.group(1).strip("',\"")


def ban_name(scenario, found_ips):
    if scenario:
        return scenario
    if found_ips:
        return found_ips[0]
    return "-"


def ban_path(found_ips):
    if found_ips:
        return found_ips[0]
    return "-"


def ban_row(tool, raw):
    line = raw.strip()
    low = line.lower()
    if not ban_line_ok(tool, low):
        return None
    found_ips = IP_TOKEN.findall(line)
    scenario = ban_scenario(low)
    if not found_ips and not scenario:
        return None
    label = scenario or "ban"
    return (ban_path(found_ips), label, "0", tool, ban_name(scenario, found_ips))


def ban_rows(tool, text, ips, scenarios):
    rows = []
    for raw in text.splitlines():
        row = ban_row(tool, raw)
        if row:
            rows.append(row)
    return rows


def crash_rows(tool, text):
    rows = []
    for raw in text.splitlines():
        if raw.strip():
            rows.append(("-", "crash", "1", tool))
            break
    return rows


def load_actions(path):
    if path is None or not path.is_file():
        return {}
    return json.loads(path.read_text(encoding="utf-8"))


def case_steps(case, explained):
    key = "explained" if explained == "1" else "real"
    return [str(step) for step in case.get(key, [])]


def steps_of(item, tool, class_id, explained):
    if not isinstance(item, dict) or item.get("name") != tool:
        return None
    for case in item.get("cases", []):
        if case.get("id") != class_id:
            continue
        return case_steps(case, explained)
    return None


def actions_for(tool, class_id, explained):
    if not isinstance(action_table, dict):
        return []
    for item in action_table.get("watchdogs", []):
        steps = steps_of(item, tool, class_id, explained)
        if steps is not None:
            return steps
    return []


def check_chkrootkit_title(line):
    stripped = line.strip()
    if "/" in stripped:
        return False
    if stripped.endswith("WARNING"):
        return True
    return stripped.startswith("WARNING:")


def check_chkrootkit_quiet(line):
    low = line.lower()
    # A denied capture is not a sniffer or promiscuous finding.
    if CHK_DENIED.search(low):
        return True
    if check_chkrootkit_title(line):
        return True
    if CHK_QUIET.search(low) is None:
        return False
    # A warning that also says not found is still a finding.
    if re.search(r"(?i)\bnot found\b", low) and CHK_WARNING.search(low):
        return False
    return True


def check_chkrootkit_disabled(line):
    return CHK_DISABLED.search(line) is not None


def check_chkrootkit_path(line):
    return re.search(r"(?:^|[\s:])/", line.strip()) is not None


def line_interesting(line):
    if check_chkrootkit_quiet(line):
        return False
    if check_chkrootkit_disabled(line):
        return True
    low = line.lower()
    # A capture line names the sniffer even when no other token is present.
    if CHK_SNIFFER.search(low):
        return True
    # A named path is the finding, including a path with no warning token.
    if check_chkrootkit_path(line):
        return True
    # The tool name chkrootkit contains the token rootkit. A whole word avoids that hit.
    return any(re.search(rf"\b{re.escape(token)}\b", low) for token in INTERESTING)


def list_error_marks():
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
        "a planté",
        "crashed",
        "abgestürzt",
        "se bloqueó",
        "s'est arrêté",
        "stopped (code",
        "wurde angehalten",
        "se detuvo",
        "planté signal",
    )


def line_clam_gone(line):
    if re.search(r"Can't unlink|Failed to restat", line) is None:
        return False
    return re.search(r"No such file", line) is not None


def check_clam_gone_only(text):
    kept = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line_clam_gone(line):
            continue
        kept.append(line)
    return bool(kept) and not any(re.search(r"(?i)no reply from clamd| FOUND$", line) for line in kept)


def check_error_mark(text):
    if check_clam_gone_only(text) and re.search(r"/var/lib/clamav/quarantine/", text):
        return False
    return any(re.search(re.escape(mark), text) for mark in list_error_marks())


def check_debsums_error(text):
    for raw in text.splitlines():
        line = raw.strip()
        if line in {"debsums rc=1", "debsums rc=3", "debsums rc=255"}:
            return True
        if DEBSUMS_REPLACED.search(line):
            return True
    return False


def error_rows(tool, text):
    if check_error_mark(text):
        return [("-", "error", "1", tool, "")]
    if tool == "debsums" and check_debsums_error(text):
        return [("-", "error", "1", tool, "")]
    return []


def with_blank(rows):
    return [(*row, "") for row in rows]


def tool_rows(tool, text):
    if tool == "aide":
        return with_blank(aide_rows(text, records))
    if tool == "clamav":
        return with_blank(clam_rows(text))
    if tool == "debsums":
        return debsums_rows(text)
    return more_rows(tool, text)


def more_rows(tool, text):
    if tool == "auditd":
        return with_blank(audit_rows(text))
    if tool in {"crowdsec", "fail2ban"}:
        return ban_rows(tool, text, ips, scenarios)
    if tool == "rkhunter":
        return with_blank(rkhunter_rows(text, records))
    if tool == "chkrootkit":
        return with_blank(path_rows(tool, text, records, line_interesting))
    return []


def check_debsums_changed(rows):
    return any(row[1] == "debsums.file" for row in rows)


def rows_of(log, text):
    tool = tool_of(log.name)
    if log.name.startswith("crash-"):
        return with_blank(crash_rows(tool, text))
    rows = tool_rows(tool, text)
    extra = error_rows(tool, text)
    if extra and not rows:
        return extra
    if extra and check_debsums_changed(rows):
        return rows + extra
    return rows


def keep_log(log):
    if tool_of(log.name) in wanted:
        return True
    return log.name.startswith("crash-")


def selected_logs():
    if log_directory and log_directory.is_file():
        return [log_directory]
    if not log_directory or not log_directory.is_dir():
        return []
    return sorted(path for path in log_directory.iterdir() if path.is_file())


def collect_found():
    found = []
    for log in selected_logs():
        if not keep_log(log):
            continue
        found.extend(rows_of(log, log.read_text(errors="replace")))
    return found


def ban_explained(path, class_id, tool, extra):
    if tool not in {"crowdsec", "fail2ban"}:
        return False
    if path != "-" and path in ips:
        return True
    if extra and extra.lower() in scenarios:
        return True
    return class_id.lower() in scenarios


def early_explained(path, banned):
    if path in added_timers:
        return "1"
    if path in repair or banned or (path != "-" and excluded_path(path, prefixes)):
        return "1"
    return ""


def package_explained(path, extra):
    package = extra or package_of("" if path == "-" else path)
    changed = package_changed(package, apt_text, dpkg_text, since)
    if changed or (path != "-" and snap_explains(path)):
        return "1"
    return "0"


def explained_flag(path, class_id, hold, tool, extra):
    early = early_explained(path, ban_explained(path, class_id, tool, extra))
    if early:
        return early
    if hold == "1" or tool not in {"aide", "chkrootkit", "rkhunter"}:
        return "0"
    return package_explained(path, extra)


def row_name(path, tool, extra):
    if extra:
        return extra
    if path == "-":
        return tool
    return package_of(path) or tool


def ban_kind(tool, extra, path):
    if tool == "fail2ban":
        kind = "jail"
    else:
        kind = "scenario"
    return kind, extra or path


def package_label(path, extra, name):
    found = extra or package_of(path)
    return "package", found or name


def shape_kind(path, tool, extra, name):
    if tool in {"fail2ban", "crowdsec"}:
        return ban_kind(tool, extra, path)
    if extra or (path != "-" and package_of(path)):
        return package_label(path, extra, name)
    return "file", name


def join_row(explained, hold, kind, name, path, tool, class_id):
    fields = [explained, hold, kind, name or "-", "-", path or "-", tool, class_id or "-"]
    return "\t".join(fields)


def one_row(item):
    path, class_id, hold, tool, extra = item
    explained = explained_flag(path, class_id, hold, tool, extra)
    kind, name = shape_kind(path, tool, extra, row_name(path, tool, extra))
    return explained, join_row(explained, hold, kind, name, path, tool, class_id)


def status_of(rows_out, real):
    if rows_out and real:
        return "real"
    if rows_out:
        return "false"
    return "clean"


def known_actions(rows_out):
    known = []
    for row in rows_out:
        parts = row.split("\t")
        if len(parts) < 8:
            continue
        actions = actions_for(parts[6], parts[7], parts[0])
        if actions:
            known.append(parts[6] + "\t" + parts[7] + "\t" + ",".join(actions))
    return known


def write_rows(path, rows):
    path.write_text(("\n".join(rows) + "\n") if rows else "")


def emit(found):
    rows_out = []
    real = False
    for item in found:
        explained, row = one_row(item)
        if explained == "0":
            real = True
        rows_out.append(row)
    status = status_of(rows_out, real)
    write_rows(state_directory / "rows.tsv", rows_out)
    (state_directory / "status").write_text(status + "\n")
    write_rows(state_directory / "actions.tsv", known_actions(rows_out))
    sys.stdout.write(status)


def prepare():
    global log_directory, since, repair, records, prefixes, ips, scenarios
    global apt_text, dpkg_text, wanted, state_directory, action_table
    log_directory = Path(sys.argv[2]) if sys.argv[2] else None
    since = int(sys.argv[3] or "0")
    repair_file = Path(sys.argv[4]) if sys.argv[4] else None
    action_path = Path(sys.argv[9]) if len(sys.argv) > 9 and sys.argv[9] else None
    state_directory = Path(sys.argv[8])
    action_table = load_actions(action_path)
    records = load_catalog(Path(sys.argv[5]))
    prefixes, ips, scenarios = excludes_of(os.environ.get("WATCHDOG_EXCLUDES", ""))
    repair = set(load_lines(repair_file))
    apt_text = history_text(Path(sys.argv[6]))
    dpkg_text = history_text(Path(sys.argv[7]))
    wanted = PHASE_TOOLS.get(sys.argv[1], set())


def run_alert_decide():
    prepare()
    emit(collect_found())


if __name__ == "__main__":
    run_alert_decide()

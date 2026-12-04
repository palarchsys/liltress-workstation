#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/exclusions.py
# Updated at : 2026-12-04
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render the forced and user target lists into tool fragments.
# -----------------------------------------------------------------------------


import datetime
import json
import re
import sys
from pathlib import Path

TOOLS = (
    "clamav",
    "clamonacc",
    "aide",
    "auditd",
    "fingerprint",
    "rkhunter",
    "chkrootkit",
    "alert",
)
PAIRS = {
    "clamav": {"exclude", "include"},
    "clamonacc": {"exclude", "include"},
    "aide": {"exclude", "include"},
    "auditd": {"include"},
    "fingerprint": {"include"},
    "rkhunter": {"include"},
    "chkrootkit": {"exclude"},
    "alert": {"exclude"},
}
RK_SPEC = {"ALLOWDEVFILE", "ALLOWHIDDENFILE", "ALLOWHIDDENDIR"}
CHK_SPEC = {"patterns.ignore", "option -s"}
AUDIT_PROFILE = {"any", "virt", "MATRIX", "WIREGUARD", "LIVEKIT"}

BEGIN = "# BEGIN Liltress exclusions"
END = "# END Liltress exclusions"


def fail(code):
    print(code, file=sys.stderr)
    raise SystemExit(1)


def check_date(text, allow_empty):
    if text == "" and allow_empty:
        return
    try:
        datetime.date.fromisoformat(text)
    except ValueError:
        fail("date")


def path_ok(path):
    if not path or "\n" in path or "\x00" in path:
        return False
    parts = [part for part in path.split("/") if part]
    return all(part != ".." for part in parts)


def absolute_ok(path):
    if path.startswith("/") or path.startswith("__HF_BASE__") or path.startswith("__HOME__"):
        return path_ok(path)
    return False


def check_pattern(path):
    if path and "\n" not in path and "\x00" not in path:
        return
    fail("path")


def check_process(path):
    if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.+-]*", path):
        return
    fail("path")


def path_mark(path):
    return any(mark in path for mark in "^$\\[()|")


def check_target(entry):
    if entry["spec"] == "patterns.ignore":
        check_pattern(entry["path"])
        return
    if entry["spec"] == "option -s":
        check_process(entry["path"])
        return
    # AIDE rules are expressions. ClamAV stores a filesystem path.
    if entry["tool"] == "clamav" and path_mark(entry["path"]):
        fail("path")
    if absolute_ok(entry["path"]):
        return
    fail("path")


def check_id(entry):
    ident = entry["id"]
    if re.fullmatch(r"[a-z][a-z0-9]*-(?:exclude|include)-[0-9]{2,}", ident) is None:
        fail("id")
    service, action, _number = ident.rsplit("-", 2)
    if service != entry["tool"] or action != entry["action"]:
        fail("id")


def check_tool(tool):
    if tool not in TOOLS:
        fail("tools")


def check_action(entry):
    allowed = PAIRS.get(entry["tool"])
    if allowed is None or entry["action"] not in allowed:
        fail("action")


def check_audit_spec(spec):
    parts = spec.split()
    if len(parts) != 2:
        fail("spec")
    if parts[0] not in AUDIT_PROFILE:
        fail("spec")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*", parts[1]):
        fail("spec")


def check_spec(entry):
    spec = entry["spec"]
    tool = entry["tool"]
    if tool == "rkhunter":
        if spec not in RK_SPEC:
            fail("spec")
        return
    if tool == "chkrootkit":
        if spec not in CHK_SPEC:
            fail("spec")
        return
    if tool == "auditd" and entry["action"] == "include":
        check_audit_spec(spec)
        return
    if spec != "":
        fail("spec")


def check_reason(reason):
    if not isinstance(reason, str) or "\n" in reason:
        fail("reason")


def check_entry(entry):
    check_id(entry)
    check_tool(entry["tool"])
    check_action(entry)
    check_spec(entry)
    check_target(entry)
    check_reason(entry["reason"])
    check_date(entry["added"], False)
    check_date(entry["expires"], True)


def hidden_name(path):
    return any(part.startswith(".") for part in path.split("/") if part)


def audit_spec(path):
    known = {
        "/etc/apparmor.d": "any apparmor",
        "/etc/cron.d": "any cron-config",
        "/etc/crowdsec": "any crowdsec-config",
        "/etc/group": "any identity",
        "/etc/gshadow": "any identity",
        "/etc/libvirt": "virt libvirt-config",
        "/etc/localtime": "any time-change",
        "/etc/nginx": "any nginx-config",
        "/etc/passwd": "any identity",
        "/etc/shadow": "any identity",
        "/etc/ssh": "any ssh-config",
        "/etc/sudoers": "any sudoers",
        "/etc/sudoers.d": "any sudoers",
        "/etc/systemd/system": "any systemd-config",
        "/etc/ufw": "any ufw-config",
        "/etc/wireguard": "WIREGUARD wireguard-config",
        "/root": "any root-activity",
        "__HF_BASE__": "any w-config",
        "__HF_BASE__/docker": "MATRIX docker-data",
    }
    if path in known:
        return known[path]
    name = path.rstrip("/").rsplit("/", 1)[-1] or "watch"
    name = re.sub(r"[^A-Za-z0-9_-]", "-", name)
    return f"any {name}"


def infer_spec(tool, action, path):
    if tool == "rkhunter":
        if path.startswith("/dev/"):
            return "ALLOWDEVFILE"
        if hidden_name(path):
            return "ALLOWHIDDENFILE"
        return "ALLOWHIDDENDIR"
    if tool == "chkrootkit":
        if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.+-]*", path):
            return "option -s"
        return "patterns.ignore"
    if tool == "auditd" and action == "include":
        return audit_spec(path)
    return ""


def group_entries(entries):
    grouped = {tool: [] for tool in TOOLS}
    for entry in entries:
        grouped[entry["tool"]].append(entry)
    return grouped


def ordered_entries(entries):
    grouped = group_entries(entries)
    rows = []
    for tool in TOOLS:
        rows.extend(grouped[tool])
    return rows


def public_entry(entry):
    return {
        "id": entry["id"],
        "path": entry["path"],
        "action": entry["action"],
        "added": entry["added"],
    }


def write_entries(path, entries):
    grouped = group_entries(entries)
    payload = {}
    for tool in TOOLS:
        rows = grouped[tool]
        if not rows:
            continue
        payload[tool] = [public_entry(row) for row in rows]
    text = json.dumps(payload, indent=2, ensure_ascii=False) + "\n"
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")
    target.chmod(0o644)


def service_of(ident):
    if ident.count("-") < 2:
        fail("id")
    return ident.rsplit("-", 2)[0]


def text_field(raw, key):
    value = raw.get(key, "")
    if not isinstance(value, str):
        fail("field")
    return value


def complete_entry(raw, section):
    if not isinstance(raw, dict):
        fail("field")
    ident = text_field(raw, "id")
    path = text_field(raw, "path")
    action = text_field(raw, "action")
    entry = {
        "id": ident,
        "path": path,
        "tool": section,
        "action": action,
        "spec": infer_spec(section, action, path),
        "reason": "",
        "added": text_field(raw, "added"),
        "expires": "",
    }
    if service_of(ident) != section:
        fail("tools")
    check_entry(entry)
    return entry


def section_rows(payload, tool):
    rows = payload.get(tool)
    if rows is None:
        return []
    if not isinstance(rows, list):
        fail("yaml")
    return [complete_entry(raw, tool) for raw in rows]


def read_entries(path):
    target = Path(path)
    if not target.is_file():
        fail("yaml")
    try:
        payload = json.loads(target.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        fail("yaml")
    if not isinstance(payload, dict):
        fail("yaml")
    if any(name not in TOOLS for name in payload):
        fail("tools")
    found = []
    for tool in TOOLS:
        found.extend(section_rows(payload, tool))
    return found


def active_entry(entry, today):
    if entry["expires"] == "":
        return True
    return entry["expires"] >= today


def taken_numbers(entries, tool, action):
    prefix = f"{tool}-{action}-"
    numbers = []
    for entry in entries:
        ident = entry["id"]
        if not ident.startswith(prefix):
            continue
        tail = ident[len(prefix) :]
        if tail.isdigit():
            numbers.append(int(tail))
    return numbers


def next_id(path, entries, tool, action):
    numbers = taken_numbers(entries, tool, action)
    forced = Path(path).with_name("forced.json")
    if forced.is_file() and forced.resolve() != Path(path).resolve():
        numbers.extend(taken_numbers(read_entries(forced), tool, action))
    highest = max(numbers, default=0)
    width = max(2, len(str(highest + 1)))
    return f"{tool}-{action}-{highest + 1:0{width}d}"


def blank_spec(spec):
    if spec == "-":
        return ""
    return spec


def add_entry(path, file_path, tool, action, spec, reason, today):
    entries = read_entries(path)
    implied = infer_spec(tool, action, file_path)
    if blank_spec(spec) not in ("", implied):
        fail("spec")
    entry = {
        "id": next_id(path, entries, tool, action),
        "path": file_path,
        "tool": tool,
        "action": action,
        "spec": implied,
        "reason": "",
        "added": today,
        "expires": "",
    }
    check_entry(entry)
    entries.append(entry)
    write_entries(path, entries)
    print(entry["id"])


def id_known(path, entry_id):
    if not path:
        return False
    return any(entry["id"] == entry_id for entry in read_entries(path))


def remove_entry(path, entry_id, forced):
    if id_known(forced, entry_id):
        fail("forced")
    entries = read_entries(path)
    kept = [entry for entry in entries if entry["id"] != entry_id]
    if len(kept) == len(entries):
        fail("id")
    write_entries(path, kept)


def show_row(entry, origin):
    expires = entry["expires"] or "-"
    spec = entry["spec"] or "-"
    print(
        f"{entry['id']}\t{entry['path']}\t{entry['tool']}\t{entry['action']}\t"
        f"{spec}\t{entry['reason']}\t{entry['added']}\t{expires}\t{origin}"
    )


def list_file(path, tool, origin):
    if not path:
        return
    for entry in read_entries(path):
        if tool and tool != entry["tool"]:
            continue
        show_row(entry, origin)


def list_entries(path, tool, forced):
    if tool and tool not in TOOLS:
        fail("tools")
    list_file(forced, tool, "forced")
    list_file(path, tool, "user")


def review_entries(path, today, days):
    limit = datetime.date.fromisoformat(today) - datetime.timedelta(days=int(days))
    for entry in read_entries(path):
        marks = review_marks(entry, today, limit)
        if marks:
            print(f"{','.join(marks)}\t", end="")
            show_row(entry, "user")


def review_marks(entry, today, limit):
    marks = []
    added = datetime.date.fromisoformat(entry["added"])
    if added <= limit:
        marks.append("old")
    if entry["expires"] and entry["expires"] < today:
        marks.append("expired")
    return marks


def write_lines(path, lines):
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    body = "\n".join(lines)
    if body:
        body += "\n"
    target.write_text(body, encoding="utf-8")
    target.chmod(0o644)


def select_rows(rows, tool, action):
    found = []
    for entry in rows:
        if entry["tool"] == tool and entry["action"] == action:
            found.append(entry)
    return found


def paths_of(rows, tool, action, spec):
    found = []
    for entry in select_rows(rows, tool, action):
        if entry["spec"] == spec:
            found.append(entry["path"])
    return found


# Forced rows stay ahead of entries.json. A repeated key keeps the forced row.
def merge_entries(forced, user, today):
    seen = set()
    rows = []
    for entry in list(forced) + list(user):
        if not active_entry(entry, today):
            continue
        key = (entry["tool"], entry["action"], entry["spec"], entry["path"])
        if key in seen:
            continue
        seen.add(key)
        rows.append(entry)
    return rows


def write_named(root, name, lines):
    # Each fragment stays beside the service it configures.
    folder = {
        "clamav-prune.paths": "config/service/clamav",
        "clamav-roots.paths": "config/service/clamav",
        "clamonacc-skip.paths": "config/service/clamav",
        "clamonacc-mounts.list": "config/service/clamav",
        "aide.rules": "config/service/aide",
        "aide-roots.list": "config/service/aide",
        "auditd-watches.list": "config/service/auditd",
        "auditd-exclude.list": "config/service/auditd",
        "fingerprint.list": "config/service/integrity",
        "rkhunter-allow.conf": "config/service/rkhunter",
        "chkrootkit.ignore": "config/service/chkrootkit",
        "chkrootkit-skip.list": "config/service/chkrootkit",
        "alert-exclude.list": "config/service/alert",
    }[name]
    write_lines(Path(root) / folder / name, lines)


def audit_watch(entry):
    profile, key = entry["spec"].split()
    return f"{profile} {entry['path']} {key}"


def rkhunter_line(entry):
    return f"{entry['spec']}={entry['path']}"


def alert_line(path):
    if path.endswith("/") or Path(path).is_dir():
        return path if path.endswith("/") else f"{path}/"
    return path


def render_scan(root, rows):
    write_named(root, "clamav-prune.paths", paths_of(rows, "clamav", "exclude", ""))
    write_named(root, "clamav-roots.paths", paths_of(rows, "clamav", "include", ""))
    write_named(root, "clamonacc-skip.paths", paths_of(rows, "clamonacc", "exclude", ""))
    write_named(root, "clamonacc-mounts.list", paths_of(rows, "clamonacc", "include", ""))


def render_integrity(root, rows):
    write_named(root, "aide.rules", [f"!{item}" for item in paths_of(rows, "aide", "exclude", "")])
    write_named(root, "aide-roots.list", paths_of(rows, "aide", "include", ""))
    watches = [audit_watch(entry) for entry in select_rows(rows, "auditd", "include")]
    write_named(root, "auditd-watches.list", watches)
    write_named(root, "auditd-exclude.list", paths_of(rows, "auditd", "exclude", ""))
    write_named(root, "fingerprint.list", paths_of(rows, "fingerprint", "include", ""))


def render_analyzers(root, rows):
    allows = [rkhunter_line(entry) for entry in select_rows(rows, "rkhunter", "include")]
    write_named(root, "rkhunter-allow.conf", allows)
    write_named(root, "chkrootkit.ignore", paths_of(rows, "chkrootkit", "exclude", "patterns.ignore"))
    write_named(root, "chkrootkit-skip.list", paths_of(rows, "chkrootkit", "exclude", "option -s"))
    write_named(root, "alert-exclude.list", [alert_line(item) for item in paths_of(rows, "alert", "exclude", "")])


def render_fragments(forced_path, entries_path, root, today):
    rows = merge_entries(read_entries(forced_path), read_entries(entries_path), today)
    render_scan(root, rows)
    render_integrity(root, rows)
    render_analyzers(root, rows)


def rule_lines(path):
    if not Path(path).is_file():
        return []
    lines = []
    for raw in Path(path).read_text(encoding="utf-8").splitlines():
        if raw.strip() and not raw.startswith("#"):
            lines.append(raw)
    return lines


def strip_block(text):
    pattern = re.compile(rf"{re.escape(BEGIN)}\n.*?{re.escape(END)}\n?", re.DOTALL)
    return pattern.sub("", text)


def splice_fragment(target, fragment):
    path = Path(target)
    if not path.is_file():
        return
    original = path.read_text(encoding="utf-8")
    stripped = strip_block(original)
    rules = rule_lines(fragment)
    if not rules:
        if stripped != original:
            path.write_text(stripped, encoding="utf-8")
        return
    body = stripped if stripped.endswith("\n") or stripped == "" else stripped + "\n"
    body += BEGIN + "\n" + "\n".join(rules) + "\n" + END + "\n"
    if body != original:
        path.write_text(body, encoding="utf-8")


def extra_arg(argv, index):
    if len(argv) > index:
        return argv[index]
    return ""


def dispatch_edit(argv):
    command = argv[1]
    if command == "add":
        add_entry(argv[2], argv[3], argv[4], argv[5], argv[6], argv[7], argv[8])
        return True
    if command == "remove":
        remove_entry(argv[2], argv[3], extra_arg(argv, 4))
        return True
    return False


def dispatch_show(argv):
    command = argv[1]
    if command == "list":
        list_entries(argv[2], extra_arg(argv, 3), extra_arg(argv, 4))
        return True
    if command == "review":
        review_entries(argv[2], argv[3], argv[4])
        return True
    if command == "render":
        render_fragments(argv[2], argv[3], argv[4], argv[5])
        return True
    if command == "splice":
        splice_fragment(argv[2], argv[3])
        return True
    return False


def dispatch(argv):
    if dispatch_edit(argv):
        return
    if dispatch_show(argv):
        return
    fail("command")


if __name__ == "__main__":
    dispatch(sys.argv)

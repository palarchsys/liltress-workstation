#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/targets.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render the base and user target lists into tool fragments.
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
    "debsums",
    "alert",
)
PAIRS = {
    "clamav": {"exclude", "include"},
    "clamonacc": {"exclude", "include"},
    "aide": {"exclude", "include"},
    "auditd": {"include", "exclude"},
    "fingerprint": {"include"},
    "rkhunter": {"include"},
    "chkrootkit": {"exclude"},
    "debsums": {"exclude"},
    "alert": {"exclude"},
}
RK_SPEC = {"ALLOWDEVFILE", "ALLOWHIDDENFILE", "ALLOWHIDDENDIR", "SCRIPTWHITELIST"}
CHK_SPEC = {"patterns.ignore", "option -s"}
AUDIT_PROFILE = {"any", "virt", "MATRIX", "WIREGUARD", "LIVEKIT"}

OLD_BEGIN = "# BEGIN Liltress exclusions"
OLD_END = "# END Liltress exclusions"
BEGIN = "# BEGIN Liltress targets"
END = "# END Liltress targets"


def fail(code):
    print(code, file=sys.stderr)
    raise SystemExit(1)


def check_date(text):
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
    if entry["tool"] == "debsums" or entry["spec"] == "patterns.ignore":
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
    check_date(entry["added"])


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
        "__HF_BASE__/config": "any w-config",
        "__HF_BASE__/docker": "MATRIX docker-data",
    }
    if path in known:
        return known[path]
    name = path.rstrip("/").rsplit("/", 1)[-1] or "watch"
    name = re.sub(r"[^A-Za-z0-9_-]", "-", name)
    return f"any {name}"


def infer_rkhunter_spec(path):
    if path == "/usr/bin/lwp-request":
        return "SCRIPTWHITELIST"
    if path.startswith("/dev/"):
        return "ALLOWDEVFILE"
    if hidden_name(path):
        return "ALLOWHIDDENFILE"
    return "ALLOWHIDDENDIR"


def infer_spec(tool, action, path):
    if tool == "rkhunter":
        return infer_rkhunter_spec(path)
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


def extend_numbers(numbers, path, name, tool, action):
    sibling = Path(path).with_name(name)
    if sibling.is_file() and sibling.resolve() != Path(path).resolve():
        numbers.extend(taken_numbers(read_entries(sibling), tool, action))


def next_id(path, entries, tool, action):
    numbers = taken_numbers(entries, tool, action)
    extend_numbers(numbers, path, "base.json", tool, action)
    extend_numbers(numbers, path, "forced.json", tool, action)
    highest = max(numbers, default=0)
    width = max(2, len(str(highest + 1)))
    return f"{tool}-{action}-{highest + 1:0{width}d}"


def blank_spec(spec):
    if spec == "-":
        return ""
    return spec


def sibling_rows(path, name):
    sibling = Path(path).with_name(name)
    if not sibling.is_file() or sibling.resolve() == Path(path).resolve():
        return []
    return read_entries(sibling)


def row_for_path(rows, tool, file_path):
    for entry in rows:
        if entry["tool"] == tool and same_folder(entry["path"], file_path):
            return entry
    return None


def base_action(rows, tool, action, file_path):
    for entry in rows:
        if entry["tool"] != tool or entry["action"] != action:
            continue
        if same_folder(entry["path"], file_path):
            return True
    return False


def settle_locked(found, locked):
    if not locked:
        return "", ""
    if found:
        return "removed", found["id"]
    return "same", ""


def settle_add(entries, base, forced, tool, action, file_path):
    found = row_for_path(entries, tool, file_path)
    kind, ident = settle_locked(found, row_for_path(forced, tool, file_path))
    if kind:
        return kind, ident
    if found and found["action"] == "include" and action == "exclude":
        if base_action(base, tool, "exclude", file_path):
            return "removed", found["id"]
    if found or base_action(base, tool, action, file_path):
        return "same", ""
    return "add", ""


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
    }
    check_entry(entry)
    kind, ident = settle_add(
        entries,
        sibling_rows(path, "base.json"),
        sibling_rows(path, "forced.json"),
        tool,
        action,
        file_path,
    )
    if kind == "removed":
        write_entries(path, [row for row in entries if row["id"] != ident])
        print(f"removed\t{ident}")
        return
    if kind == "same":
        print("same")
        return
    entries.append(entry)
    write_entries(path, entries)
    print(entry["id"])


def id_known(path, entry_id):
    if not path or not Path(path).is_file():
        return False
    return any(entry["id"] == entry_id for entry in read_entries(path))


def locked_name(entry_id, base):
    if id_known(base, entry_id):
        return "base"
    forced = ""
    if base:
        forced = str(Path(base).with_name("forced.json"))
    if id_known(forced, entry_id):
        return "forced"
    return ""


def remove_entry(path, entry_id, base):
    locked = locked_name(entry_id, base)
    if locked:
        fail(locked)
    entries = read_entries(path)
    kept = [entry for entry in entries if entry["id"] != entry_id]
    if len(kept) == len(entries):
        fail("id")
    write_entries(path, kept)


def show_row(entry, origin):
    spec = entry["spec"] or "-"
    print(
        f"{entry['id']}\t{entry['path']}\t{entry['tool']}\t{entry['action']}\t"
        f"{spec}\t{entry['reason']}\t{entry['added']}\t{origin}"
    )


def list_file(path, tool, origin):
    if not path:
        return
    for entry in read_entries(path):
        if tool and tool != entry["tool"]:
            continue
        show_row(entry, origin)


def optional_file(path, name):
    if not path:
        return ""
    sibling = Path(path).with_name(name)
    if sibling.is_file():
        return str(sibling)
    return ""


def list_entries(path, tool, base):
    if tool and tool not in TOOLS:
        fail("tools")
    list_file(base, tool, "base")
    list_file(path, tool, "user")
    list_file(optional_file(base, "forced.json"), tool, "forced")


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


def entry_key(entry):
    return (entry["tool"], entry["action"], entry["spec"], folder_key(entry["path"]))


# The base is loaded first. An entries row replaces the same folder.
def merge_entries(base, user):
    rows = {}
    order = []
    for entry in list(base) + list(user):
        key = entry_key(entry)
        if key not in rows:
            order.append(key)
        rows[key] = entry
    return [rows[key] for key in order]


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
        "prelude.rules": "config/service/auditd",
        "enable.rules": "config/service/auditd",
        "fingerprint.list": "config/service/integrity",
        "rkhunter-allow.conf": "config/service/rkhunter",
        "chkrootkit.ignore": "config/service/chkrootkit",
        "chkrootkit-skip.list": "config/service/chkrootkit",
        "debsums-extra.list": "config/service/debsums",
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
    # 00 loads before the watches. 99 loads last, and -e 1 locks the rules.
    write_named(root, "prelude.rules", ["-D", "-b 8192", "-f 1"])
    write_named(root, "enable.rules", ["-e 1"])
    write_named(root, "fingerprint.list", paths_of(rows, "fingerprint", "include", ""))


def render_analyzers(root, rows):
    allows = [rkhunter_line(entry) for entry in select_rows(rows, "rkhunter", "include")]
    write_named(root, "rkhunter-allow.conf", allows)
    write_named(root, "chkrootkit.ignore", paths_of(rows, "chkrootkit", "exclude", "patterns.ignore"))
    write_named(root, "chkrootkit-skip.list", paths_of(rows, "chkrootkit", "exclude", "option -s"))
    write_named(root, "debsums-extra.list", paths_of(rows, "debsums", "exclude", ""))
    write_named(root, "alert-exclude.list", [alert_line(item) for item in paths_of(rows, "alert", "exclude", "")])


def folder_key(path):
    if path != "/" and path.endswith("/"):
        return path[:-1]
    return path


def same_folder(left, right):
    return folder_key(left) == folder_key(right)


# A user row replaces every base row of the same tool and folder.
def kept_rows(rows, other):
    kept = []
    for entry in rows:
        drop = False
        for row in other:
            if row["tool"] == entry["tool"] and same_folder(row["path"], entry["path"]):
                drop = True
                break
        if drop:
            continue
        kept.append(entry)
    return kept


def apply_forced(rows, forced):
    kept = []
    for entry in rows:
        if row_for_path(forced, entry["tool"], entry["path"]):
            continue
        kept.append(entry)
    return kept + list(forced)


def render_fragments(base_path, entries_path, root):
    base = read_entries(base_path)
    user = read_entries(entries_path)
    merged = merge_entries(kept_rows(base, user), user)
    rows = apply_forced(merged, sibling_rows(base_path, "forced.json"))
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


def strip_marked_block(text, start, stop):
    pattern = re.compile(rf"{re.escape(start)}\n.*?{re.escape(stop)}\n?", re.DOTALL)
    return pattern.sub("", text)


def strip_block(text):
    text = strip_marked_block(text, BEGIN, END)
    return strip_marked_block(text, OLD_BEGIN, OLD_END)


def splice_fragment(target, fragment, base=""):
    path = Path(target)
    if not path.is_file():
        return
    original = path.read_text(encoding="utf-8")
    stripped = strip_block(original)
    # AIDE rejects a bang that is not followed by an absolute path.
    rules = [line.replace("__HF_BASE__", base) if base else line for line in rule_lines(fragment)]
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
    if command == "render":
        render_fragments(argv[2], argv[3], argv[4])
        return True
    if command == "splice":
        splice_fragment(argv[2], argv[3], extra_arg(argv, 4))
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

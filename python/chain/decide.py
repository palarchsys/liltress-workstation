#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/decide.py
# Updated at : 2026-12-21
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Mark real alerts and choose the catalog action for each one.
# Note       : AIDE and rkhunter package drift asks for an immediate baseline refresh.
# Note       : A reinstall with no package offers the rebuild command the person can retype.
# Note       : A real rk id is review unless the scan moved a file into quarantine.
# Note       : The shared classifier reads the staged service logs.
# -----------------------------------------------------------------------------


import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

INTERESTING = ("FOUND", "INFECTED", "Warning", "chang", "différ", "refus", "blocked", "block", "suspect", "anormal")
QUIET = ("silencieux", "NO differences", "clamscan OK")
KNOWN = {"aide", "debsums", "auditd", "chkrootkit", "rkhunter", "clamav"}
REFRESH = {"aide", "rkhunter"}
AUDIT_CHANGED = {"identity", "sudoers", "ssh-config", "ufw-config", "w-config"}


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


def has_token(body, tokens):
    return any(token in body for token in tokens)


def check_quarantine_text(text):
    return "moved in quarantine" in text or "déplacé en quarantaine" in text


def check_audit_changed(class_id):
    if not class_id.startswith("audit."):
        return False
    return class_id.split(".", 1)[1] in AUDIT_CHANGED


def category_of(body, service=""):
    if service in {"rkhunter", "chkrootkit"}:
        if check_quarantine_text(body):
            return "infected"
        return "review"
    if has_token(body, ("FOUND", "INFECTED", "found", "infected")):
        return "infected"
    if has_token(body, ("chang", "différ")):
        return "changed"
    if "Warning" in body:
        return "warning"
    if has_token(body, ("refus", "blocked", "block", "suspect")):
        return "blocked"
    return "review"


def category_of_class(class_id, quarantine=False):
    if class_id.startswith(("rk.", "chk.")):
        if quarantine:
            return "infected"
        return "review"
    if "found" in class_id or "infect" in class_id:
        return "infected"
    if class_id.startswith("aide.") or class_id.startswith("debsums."):
        return "changed"
    if check_audit_changed(class_id):
        return "changed"
    return "review"


def first_path(body):
    for token in body.split():
        if token.startswith("/"):
            return token.strip(",:;")
    return ""


def service_name(title):
    if title.startswith("service "):
        return title.split(None, 1)[1].removeprefix("scan-").removeprefix("chain-")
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


def line_quiet(line):
    text = line.strip()
    if not text or line_crash(line):
        return not text
    if text.startswith("exit ") and text[5:].isdigit() and int(text[5:]) < 128:
        return True
    return any(part in text for part in QUIET)


def interesting(body):
    for line in body.splitlines():
        if line_crash(line):
            return True
        if line_quiet(line):
            continue
        if any(token in line for token in INTERESTING):
            return True
    return False


def fingerprint_real(body):
    for line in body.splitlines():
        text = line.strip()
        if not text or text.startswith("exit "):
            continue
        low = text.lower()
        if "unchanged" in low or "inchang" in low or "initial" in low:
            continue
        return True
    return False


def body_hit(service, body):
    if service == "fingerprint":
        return fingerprint_real(body)
    return interesting(body)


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
    if row["class_id"] == "crash":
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
        category = "changed" if service == "fingerprint" else category_of(body, service)
        path = first_path(body)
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
    return decisions, actions


def alert_lines(decisions):
    lines = []
    for item in decisions:
        lines.append(f"{item['service']} {item['status']} {item['category']} {item['path']}".rstrip())
    return lines


def write_pair(chain_dir, decisions, actions):
    folder = Path(chain_dir)
    (folder / "decisions.json").write_text(json.dumps({"items": decisions}, indent=2) + "\n", encoding="utf-8")
    (folder / "actions.json").write_text(json.dumps({"items": actions}, indent=2) + "\n", encoding="utf-8")
    text = "\n".join(alert_lines(decisions))
    if text:
        text += "\n"
    (folder / "mail-alerts.txt").write_text(text, encoding="utf-8")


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
    return chosen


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


def collect_rows(chain_dir):
    raw = Path(chain_dir) / "raw"
    found = []
    seen = set()
    ran = False
    if not raw.is_dir():
        return found, ran
    since = read_stamp(chain_dir)
    excludes = alert_exclude_file(chain_dir)
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        copy_stage(take_raw(raw), folder)
        state = folder / "state"
        state.mkdir()
        for phase in ("integrity", "malware"):
            if not run_engine(phase, folder, since, state, excludes):
                continue
            ran = True
            add_rows(found, seen, parse_rows(state))
        set_quarantine_rows(found, folder)
    return found, ran


def open_sections(sections, engine_ran):
    chosen = []
    for title, body in sections:
        service = service_name(title)
        if engine_ran and (service in KNOWN or service.startswith("crash-")):
            continue
        chosen.append((title, body))
    return chosen


def run_chain_decide():
    chain_dir = sys.argv[1]
    action_dir = sys.argv[2]
    report = Path(chain_dir, "report.log").read_text(encoding="utf-8", errors="replace")
    sections = kept_sections(split_report(report))
    rows, engine_ran = collect_rows(chain_dir)
    decisions, actions = items_from_rows(rows, action_dir)
    extra_decisions, extra_actions = decide_sections(open_sections(sections, engine_ran), action_dir)
    actions = add_rebuild_propose(actions + extra_actions, action_dir)
    write_pair(chain_dir, decisions + extra_decisions, actions)


if __name__ == "__main__":
    run_chain_decide()

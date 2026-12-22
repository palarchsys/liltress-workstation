#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/hold.py
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Drop chain findings already covered by an open chain alert.
# Note       : The current pass folder is ignored. A folder without mail.html is ignored.
# Note       : decisions.json stays as the pass trace.
# -----------------------------------------------------------------------------


import json
import sys
from pathlib import Path

import act


def load_json(path):
    target = Path(path)
    if not target.is_file():
        return {}
    try:
        return json.loads(target.read_text(encoding="utf-8"))
    except OSError, json.JSONDecodeError:
        return {}


def read_text(path):
    target = Path(path)
    if not target.is_file():
        return ""
    return target.read_text(encoding="utf-8", errors="replace")


def identity_of(item):
    return (
        str(item.get("service") or ""),
        str(item.get("status") or ""),
        str(item.get("category") or ""),
        str(item.get("path") or ""),
    )


def parse_alert_line(line):
    parts = line.split(None, 3)
    if len(parts) < 3:
        return None
    path = parts[3] if len(parts) > 3 else ""
    return {
        "service": parts[0],
        "status": parts[1],
        "category": parts[2],
        "path": path,
    }


def list_alert_decisions(path):
    found = []
    for line in read_text(path).splitlines():
        item = parse_alert_line(line.strip())
        if item:
            found.append(item)
    return found


def list_folder_decisions(folder):
    decisions = Path(folder) / "decisions.json"
    if decisions.is_file():
        items = load_json(decisions).get("items") or []
        return [item for item in items if isinstance(item, dict)]
    return list_alert_decisions(Path(folder) / "mail-alerts.txt")


def collect_open_identities(chain_dir):
    current = Path(chain_dir).resolve()
    parent = current.parent
    found = set()
    if not parent.is_dir():
        return found
    for folder in parent.iterdir():
        if not folder.is_dir() or folder.resolve() == current:
            continue
        if not (folder / "mail.html").is_file():
            continue
        for item in list_folder_decisions(folder):
            found.add(identity_of(item))
    return found


def list_kept_decisions(items, opened):
    return [item for item in items if identity_of(item) not in opened]


def get_action_target(item):
    target = item.get("target") or ""
    if target == "-":
        return ""
    return target


def check_same_finding(decision, service, target):
    if (decision.get("service") or "") != service:
        return False
    path = decision.get("path") or ""
    return target == path or not target


def check_action_kept(item, kept):
    service = item.get("service") or ""
    target = get_action_target(item)
    for decision in kept:
        if check_same_finding(decision, service, target):
            return True
    return False


def alert_lines(decisions):
    lines = []
    for item in decisions:
        service = item.get("service", "")
        status = item.get("status", "")
        category = item.get("category", "")
        path = item.get("path", "")
        lines.append(f"{service} {status} {category} {path}".rstrip())
    return lines


def line_from_done(item, previous):
    ident = item.get("id") or ""
    target = item.get("target") or ""
    for line in previous:
        if line.startswith(ident + " ") and (not target or target in line):
            return line
    return f"{ident} immediate {item.get('action', '')} recorded {target}".rstrip()


def write_held_mail(chain_dir, kept, kept_actions):
    folder = Path(chain_dir)
    previous = read_text(folder / "mail-done.txt").splitlines()
    done_items = act.split_items(kept_actions)[0]
    done = [line_from_done(item, previous) for item in done_items]
    proposed = act.proposed_lines(kept_actions, chain_dir)
    act.write_text(folder / "mail-alerts.txt", alert_lines(kept))
    act.write_text(folder / "mail-done.txt", done)
    act.write_proposed(folder / "mail-proposed.txt", proposed)
    act.write_text(folder / "actions.log", done + proposed)


def write_held_actions(chain_dir, kept_actions):
    path = Path(chain_dir) / "actions.json"
    path.write_text(json.dumps({"items": kept_actions}, indent=2) + "\n", encoding="utf-8")


def run_chain_hold():
    chain_dir = sys.argv[1]
    opened = collect_open_identities(chain_dir)
    kept = list_kept_decisions(list_folder_decisions(chain_dir), opened)
    actions = load_json(Path(chain_dir) / "actions.json").get("items") or []
    kept_actions = []
    if kept:
        kept_actions = [item for item in actions if isinstance(item, dict) and check_action_kept(item, kept)]
    write_held_actions(chain_dir, kept_actions)
    write_held_mail(chain_dir, kept, kept_actions)


if __name__ == "__main__":
    run_chain_hold()

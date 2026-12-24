#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/hold.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Drop chain findings already covered by an open chain alert.
# Note       : The current pass folder is ignored. A folder without mail.html is ignored.
# Note       : A folder without decisions.json is ignored.
# Note       : Open findings come from decisions.json, which stays as the pass trace.
# -----------------------------------------------------------------------------


import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import act
import render as alert_render


def load_json(path):
    target = Path(path)
    if not target.is_file():
        return {}
    try:
        return json.loads(target.read_text(encoding="utf-8"))
    except OSError, json.JSONDecodeError:
        return {}


def identity_of(item):
    return (
        str(item.get("service") or ""),
        str(item.get("status") or ""),
        str(item.get("category") or ""),
        str(item.get("path") or ""),
    )


def list_folder_decisions(folder):
    items = load_json(Path(folder) / "decisions.json").get("items") or []
    return [item for item in items if isinstance(item, dict)]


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
        if not (folder / "decisions.json").is_file():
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


def write_held_mail(chain_dir, kept, kept_actions):
    folder = Path(chain_dir)
    done_items = act.split_items(kept_actions)[0]
    done = [act.line_for(item, act.product_base(chain_dir)) for item in done_items]
    proposed = act.proposed_lines(kept_actions, chain_dir)
    text = alert_render.render_detections(kept)
    folder.joinpath("mail-alerts.txt").write_text((text + "\n") if text else "", encoding="utf-8")
    act.write_text(
        folder / "mail-done.txt",
        alert_render.render_done(done_items, act.done_commands(done_items, chain_dir)).splitlines(),
    )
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

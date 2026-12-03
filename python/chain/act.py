#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/act.py
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run an immediate baseline refresh and record every chain action.
# Note       : Quarantine and the egress hold already ran inside the service scan.
# -----------------------------------------------------------------------------


import json
import subprocess
import sys
from pathlib import Path


def load_items(chain_dir):
    path = Path(chain_dir) / "actions.json"
    if not path.is_file():
        return []
    payload = json.loads(path.read_text(encoding="utf-8"))
    return payload.get("items", [])


def product_base(chain_dir):
    parts = Path(chain_dir).resolve().parts
    if len(parts) < 4 or parts[-2] != "chain" or parts[-3] != "cron":
        return None
    return Path(*parts[:-3])


def refresh_result(base, service):
    if base is None:
        return "recorded"
    script = base / "service" / service / "refresh-db.sh"
    if not script.is_file():
        return "absent"
    done = subprocess.run(["bash", str(script)], capture_output=True, text=True, check=False)
    text = (done.stdout or done.stderr or "").strip()
    last = "done"
    if text:
        last = text.splitlines()[-1]
    return f"exit {done.returncode} {last}"[:180]


def line_for(item, base):
    action = item.get("action", "")
    when = item.get("when", "")
    target = item.get("target", "")
    ident = item.get("id", "")
    if when != "immediate":
        return f"{ident} propose {action} {target}".rstrip()
    if action == "refresh-db":
        result = refresh_result(base, item.get("service", ""))
        return f"{ident} immediate refresh-db {result}".rstrip()
    return f"{ident} immediate {action} recorded {target}".rstrip()


def split_lines(lines):
    done = []
    proposed = []
    for line in lines:
        if " propose " in line:
            proposed.append(line)
            continue
        if line.strip():
            done.append(line)
    return done, proposed


def write_text(path, lines):
    text = "\n".join(lines)
    if text:
        text += "\n"
    path.write_text(text, encoding="utf-8")


def write_actions(chain_dir):
    base = product_base(chain_dir)
    lines = [line_for(item, base) for item in load_items(chain_dir)]
    folder = Path(chain_dir)
    write_text(folder / "actions.log", lines)
    done, proposed = split_lines(lines)
    write_text(folder / "mail-done.txt", done)
    write_text(folder / "mail-proposed.txt", proposed)


def run_chain_act():
    write_actions(sys.argv[1])


if __name__ == "__main__":
    run_chain_act()

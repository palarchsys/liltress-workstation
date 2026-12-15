#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/remedy.py
# Updated at : 2026-12-14
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Print the immediate actions stored for one security service.
# Note       : A missing service file prints nothing and exits 0.
# -----------------------------------------------------------------------------


import json
import sys
from pathlib import Path


def actions_of(catalog, tool, class_id, branch):
    # class_id and branch stay so the shell call keeps its four fields.
    del class_id, branch
    path = Path(catalog) / f"{tool}.json"
    if not path.is_file():
        return []
    data = json.loads(path.read_text(encoding="utf-8"))
    rows = data.get(tool, [])
    if not isinstance(rows, list):
        return []
    found = []
    for row in rows:
        if isinstance(row, dict) and row.get("when") == "immediate" and row.get("action"):
            found.append(str(row["action"]))
    return found


if __name__ == "__main__":
    for action in actions_of(*sys.argv[1:]):
        print(action)

#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/report.py
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Join one chain's raw service logs and the system journal.
# Note       : The stamp is the previous chain epoch. An empty stamp skips the journal.
# -----------------------------------------------------------------------------


import subprocess
import sys
from pathlib import Path


def raw_sections(chain_dir):
    lines = []
    folder = Path(chain_dir) / "raw"
    if not folder.is_dir():
        return lines
    for path in sorted(folder.glob("*.log")):
        lines.append(f"== service {path.stem}")
        lines.append(path.read_text(encoding="utf-8", errors="replace").rstrip())
        lines.append("")
    return lines


def journal_lines(stamp):
    if not stamp:
        return ["unavailable"]
    command = ["journalctl", "--since", f"@{stamp}", "-n", "200", "--no-pager"]
    try:
        done = subprocess.run(command, capture_output=True, text=True, check=False)
    except OSError:
        return ["unavailable"]
    if done.returncode != 0:
        return ["unavailable"]
    text = done.stdout.strip()
    return text.splitlines() if text else ["empty"]


def write_report(chain_dir, stamp):
    lines = raw_sections(chain_dir)
    lines.append("== journal")
    lines.extend(journal_lines(stamp))
    lines.append("")
    target = Path(chain_dir) / "report.log"
    target.write_text("\n".join(lines), encoding="utf-8")


def run_chain_report():
    write_report(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")


if __name__ == "__main__":
    run_chain_report()

#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/report.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Join one chain's raw service logs and the system journal.
# Note       : The stamp is the previous chain epoch. The journal stays inside the last hour.
# Note       : An on-access report keeps the journal in journal.log, not in the alert body.
# -----------------------------------------------------------------------------


import subprocess
import sys
import time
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


def journal_since(stamp):
    hour = int(time.time()) - 3600
    if stamp and str(stamp).isdigit():
        return max(int(stamp), hour)
    return hour


def journal_lines(stamp):
    command = ["journalctl", "--since", f"@{journal_since(stamp)}", "-n", "200", "--no-pager"]
    try:
        done = subprocess.run(command, capture_output=True, text=True, check=False)
    except FileNotFoundError:
        return ["journalctl missing"]
    except OSError:
        return ["journalctl error"]
    if done.returncode != 0:
        reason = " ".join((done.stderr or "").split())
        if reason:
            return [reason[:80]]
        return [f"journalctl exit {done.returncode}"]
    text = done.stdout.strip()
    return text.splitlines() if text else ["empty"]


def check_access_report(chain_dir):
    return (Path(chain_dir) / "raw" / "clamav-access.log").is_file()


def write_journal_file(chain_dir, lines):
    target = Path(chain_dir) / "journal.log"
    target.write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_report(chain_dir, stamp):
    lines = raw_sections(chain_dir)
    journal = journal_lines(stamp)
    if check_access_report(chain_dir):
        write_journal_file(chain_dir, journal)
    else:
        lines.append("== journal")
        lines.extend(journal)
    lines.append("")
    target = Path(chain_dir) / "report.log"
    target.write_text("\n".join(lines), encoding="utf-8")


def run_chain_report():
    write_report(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")


if __name__ == "__main__":
    run_chain_report()

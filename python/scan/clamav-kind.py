#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/clamav-kind.py
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Classify a ClamAV log as infected, limit, error, or ok.
# Note       : The word is written with no trailing newline.
# Note       : Heuristics.Limits.Exceeded FOUND is a size limit, not an infection.
# Note       : A mute clamd is an error. Can't access stays noise.
# -----------------------------------------------------------------------------


import re
import sys
from pathlib import Path

ACCESS_RE = re.compile(
    r"Access denied|Can't access|Can't open file|Permission denied|No such file",
    re.I,
)
SUMMARY_RE = re.compile(
    r"Known viruses:|Infected files:|Engine version:|Scanned directories:|"
    r"Scanned files:|Data scanned:|Data read:|^Time:|Start Date:|End Date:"
)


def read_log(argument):
    if not argument:
        return ""
    path = Path(argument)
    if not path.is_file():
        return ""
    return path.read_text(errors="replace")


def line_is_noise(line):
    # The footer, a refused file, and the clock line are the scanner talking, not a fault.
    if not line:
        return True
    if SUMMARY_RE.search(line) or ACCESS_RE.search(line):
        return True
    if line.startswith("-----------"):
        return True
    if re.match(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T", line):
        return True
    return False


def line_found(line):
    return line.endswith(" FOUND")


def line_limit(line):
    return line_found(line) and "Heuristics.Limits.Exceeded" in line


def line_virus(line):
    return line_found(line) and not line_limit(line)


def collect_kind_flags(text):
    virus = False
    limit = False
    real = False
    for raw in text.splitlines():
        line = raw.strip()
        if line_virus(line):
            virus = True
            continue
        if line_limit(line):
            limit = True
            continue
        if line_is_noise(line):
            continue
        if re.search(r"(?i)no reply from clamd|ERROR:|LibClamAV", line):
            real = True
    return virus, limit, real


def kind_of(text):
    virus, limit, real = collect_kind_flags(text)
    if virus:
        return "infected"
    if real:
        return "error"
    if limit:
        return "limit"
    return "ok"


if __name__ == "__main__":
    argument = sys.argv[1] if len(sys.argv) > 1 else ""
    sys.stdout.write(kind_of(read_log(argument)))

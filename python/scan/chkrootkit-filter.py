#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/chkrootkit-filter.py
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Keep the chkrootkit lines that still deserve a mail, or store one accepted detection.
# Note       : A warning title with nothing under it is dropped.
# Note       : Official quiet lines stay out, including not infected, not tested, and not found.
# -----------------------------------------------------------------------------


import re
import sys
from pathlib import Path


# These four titles stay only when at least one line follows them.
HEADERS = {
    "WARNING: The following suspicious files and directories were found:",
    "WARNING: Possible Linux BPFDoor Malware installed:",
    "WARNING: output from chkwtmp:",
    "WARNING: Output from ifpromisc:",
}


def compile_ignore(path, skip_invalid):
    # The server filter lets a broken expression stop the run.
    # The workstation filter skips that expression and keeps going.
    compiled = []
    if not path.is_file():
        return compiled
    for raw in path.read_text(errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if skip_invalid:
            try:
                compiled.append(re.compile(line))
            except re.error:
                continue
        else:
            compiled.append(re.compile(line))
    return compiled


def pattern_hits(line, patterns):
    return any(pattern.search(line) for pattern in patterns)


def check_chkrootkit_quiet(line):
    low = line.lower()
    if "infected but disabled" in low or "vulnerable but disabled" in low:
        return False
    if "not infected" in low or "not tested" in low or "not found" in low:
        return True
    return False


def check_chkrootkit_finding(line):
    if check_chkrootkit_quiet(line):
        return False
    low = line.lower()
    if "infected but disabled" in low or "vulnerable but disabled" in low:
        return True
    if re.search(r"\binfected\b", low):
        return True
    tokens = ("warning", "rootkit", "suspect", "promisc", "promiscuous", "preload")
    return any(re.search(rf"\b{re.escape(token)}\b", low) for token in tokens)


def keep_chkrootkit_line(line, patterns):
    if not line.strip() or pattern_hits(line, patterns):
        return False
    if line in HEADERS:
        return True
    return check_chkrootkit_finding(line)


def section_body(kept, start):
    # The body stops at the next title, or at a line that starts with "Checking ".
    body = []
    cursor = start + 1
    while cursor < len(kept) and kept[cursor] not in HEADERS and not kept[cursor].startswith("Checking "):
        body.append(kept[cursor])
        cursor += 1
    return body, cursor


def drop_empty_sections(kept):
    # A title with nothing under it is left out. The next line is checked on its own.
    chosen = []
    cursor = 0
    while cursor < len(kept):
        line = kept[cursor]
        if line in HEADERS:
            body, cursor = section_body(kept, cursor)
            if body:
                chosen.append(line)
                chosen.extend(body)
            continue
        chosen.append(line)
        cursor += 1
    return chosen


def write_kept(path, lines):
    path.write_text(("\n".join(lines) + "\n") if lines else "")


def filter_server(raw_path, log_path, ignore_path):
    # Patterns are read first, so a broken one leaves the output log untouched.
    patterns = compile_ignore(Path(ignore_path), False)
    raw = Path(raw_path)
    text = raw.read_text(errors="replace") if raw.is_file() else ""
    kept = [line for line in text.splitlines() if keep_chkrootkit_line(line, patterns)]
    write_kept(Path(log_path), drop_empty_sections(kept))


def filter_workstation(log_path, ignore_paths):
    patterns = []
    for ignore_path in ignore_paths:
        patterns.extend(compile_ignore(Path(ignore_path), True))
    text = Path(log_path).read_text(errors="replace")
    kept = [line for line in text.splitlines() if keep_chkrootkit_line(line, patterns)]
    write_kept(Path(log_path), drop_empty_sections(kept))


def get_journal_roots(base):
    return (
        (base / "log" / "watch").resolve(),
        (base / "cron" / "security_logs").resolve(),
    )


def check_journal_path(log_path, base):
    for root in get_journal_roots(base):
        try:
            log_path.relative_to(root)
        except ValueError:
            continue
        return True
    return False


def check_dated_journal(log_path, prefix):
    name = log_path.name
    if log_path.suffix != ".log":
        return False
    if name.startswith(prefix):
        return True
    token = prefix[:-1] if prefix.endswith("-") else prefix
    return name.endswith(f"-{token}.log")


def report_path(log_path, base, wrong_directory, wrong_name, prefix):
    if not check_journal_path(log_path, base):
        sys.stderr.write(wrong_directory)
        sys.exit(1)
    if not check_dated_journal(log_path, prefix):
        sys.stderr.write(wrong_name)
        sys.exit(1)


def named_patterns(path):
    # A broken expression is reported and left out of the known list.
    found = []
    if not path.is_file():
        return found
    for raw in path.read_text(errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        try:
            found.append((line, re.compile(line)))
        except re.error:
            sys.stderr.write(f"Expression ignorée, elle est invalide : {line}\n")
    return found


def noise_line(line):
    # Titles, the clock, and the tool's own banner are not detections.
    if not line or line.startswith("#") or line in HEADERS:
        return True
    if re.match(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T", line):
        return True
    return line.startswith("chkrootkit a produit une sortie")


def known_hit(line, known):
    return any(compiled.search(line) for _text, compiled in known)


def patterns_to_add(lines, known):
    # Each new detection becomes one full-line expression, stored once.
    known_text = {text for text, _compiled in known}
    added = []
    for raw in lines:
        line = raw.strip()
        if noise_line(line) or known_hit(line, known):
            continue
        pattern = "^" + re.escape(line) + "$"
        if pattern in known_text or pattern in added:
            continue
        added.append(pattern)
    return added


def emit_accepted(added):
    if not added:
        print("Aucune nouvelle détection à enregistrer.", file=sys.stderr)
        return
    print(f"{len(added)} détection(s) enregistrée(s).", file=sys.stderr)
    for pattern in added:
        print(pattern)


def accept_from_mail(base_text, log_text):
    # Refuse a journal that is not the dated security log before reading ignore files.
    base = Path(base_text).resolve()
    log_path = Path(log_text).resolve()
    report_path(
        log_path,
        base,
        "Ce journal n'est pas un relevé chkrootkit du poste.\n",
        "Le fichier attendu se nomme DATE-chkrootkit.log.\n",
        "chkrootkit-",
    )
    known = named_patterns(base / "config" / "service" / "chkrootkit" / "chkrootkit.ignore")
    added = patterns_to_add(log_path.read_text(errors="replace").splitlines(), known)
    emit_accepted(added)


def run_filter():
    mode = sys.argv[1]
    rest = sys.argv[2:]
    if mode == "server":
        filter_server(rest[0], rest[1], rest[2])
        return
    if mode == "ignore":
        accept_from_mail(rest[0], rest[1])
        return
    if mode == "workstation":
        filter_workstation(rest[0], rest[1:])
        return
    sys.exit("mode python refusé")


if __name__ == "__main__":
    run_filter()

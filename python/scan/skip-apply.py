#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/skip-apply.py
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Rewrite on-access includes and excludes in one ClamAV configuration.
# Note       : An empty path is ignored. A repeated path stays once, in first-seen order.
# Note       : An exclude inside a watched directory is replaced by the other children.
# -----------------------------------------------------------------------------


import os
import re
import sys
from pathlib import Path

BEGIN = "# BEGIN Liltress Workstation scan-skip"
END = "# END Liltress Workstation scan-skip"
OLD_BEGIN = "# BEGIN High-Fortress User scan-skip"
OLD_END = "# END High-Fortress User scan-skip"


def unique_paths(fixed, extras):
    seen = []
    for path in list(fixed) + list(extras):
        if path and path not in seen:
            seen.append(path)
    return seen


def trim_blank(lines):
    while lines and lines[-1] == "":
        lines.pop()
    return lines


def drop_old(text):
    # The previous block and a loose OnAccessExcludePath line are removed.
    out = []
    skipping = False
    for line in text.splitlines():
        stripped = line.strip()
        if stripped in (BEGIN, OLD_BEGIN):
            skipping = True
            continue
        if skipping:
            if stripped in (END, OLD_END):
                skipping = False
            continue
        if line.startswith("OnAccessExcludePath "):
            continue
        out.append(line)
    return trim_blank(out)


def exclude_regex(path):
    # A star is one directory name, not a literal mark.
    parts = []
    for piece in re.split(r"(\*)", path):
        if piece == "*":
            parts.append("[^/]*")
            continue
        parts.append(re.escape(piece))
    return "^" + "".join(parts) + "$"


def read_path_parts(path):
    return [part for part in path.split("/") if part]


def render_segment_token(token):
    parts = []
    for piece in re.split(r"(\*)", token):
        if piece == "*":
            parts.append("[^/]*")
            continue
        parts.append(re.escape(piece))
    return "".join(parts)


def check_segment_match(part, token):
    return re.fullmatch(render_segment_token(token), part) is not None


def check_exclude_inside(path, pattern):
    left = read_path_parts(path)
    right = read_path_parts(pattern)
    if len(right) < len(left):
        return False
    for index, part in enumerate(left):
        if not check_segment_match(part, right[index]):
            return False
    return True


def check_exclude_same(path, patterns):
    for pattern in patterns:
        if len(read_path_parts(pattern)) != len(read_path_parts(path)):
            continue
        if check_exclude_inside(path, pattern):
            return True
    return False


def check_exclude_covered(path, patterns):
    for pattern in patterns:
        if check_exclude_inside(path, pattern):
            return True
    return False


def check_include_root(path):
    return path.startswith("/") and path != "/"


def check_include_directory(path):
    if os.path.islink(path):
        return False
    return os.path.isdir(path)


def list_include_children(path):
    # A symlink would leave the watched tree.
    found = []
    try:
        with os.scandir(path) as scanned:
            for entry in scanned:
                if entry.is_symlink() or not entry.is_dir(follow_symlinks=False):
                    continue
                found.append(entry.path)
    except OSError:
        return []
    found.sort()
    return found


def collect_include_path(path, patterns):
    # A nested exclude makes clamonacc quit, so the parent is not watched whole.
    if not check_include_root(path):
        return []
    if not check_exclude_covered(path, patterns):
        return [path]
    if check_exclude_same(path, patterns):
        return []
    if not check_include_directory(path):
        return [path]
    found = []
    for child in list_include_children(path):
        found.extend(collect_include_path(child, patterns))
    return found


def read_include_file(path):
    target = Path(path)
    if not target.is_file():
        return []
    found = []
    for raw in target.read_text(encoding="utf-8").splitlines():
        text = raw.strip()
        if text and not text.startswith("#"):
            found.append(text)
    return found


def render_catalog_includes(lines, includes, patterns):
    # Catalog includes replace every watched path. A nested exclude is split there.
    seen = []
    out = []
    for line in lines:
        if line.startswith("OnAccessIncludePath "):
            continue
        out.append(line)
    for path in includes:
        for include in collect_include_path(path, patterns):
            if include in seen:
                continue
            seen.append(include)
            out.append("OnAccessIncludePath " + include)
    return out


def skip_block(paths):
    block = [BEGIN]
    for path in paths:
        block.append("OnAccessExcludePath " + exclude_regex(path))
    block.append(END)
    return block


def apply_scan_skip():
    conf = Path(sys.argv[1])
    dest = Path(sys.argv[2])
    includes = read_include_file(sys.argv[3])
    count = int(sys.argv[4])
    fixed = sys.argv[5 : 5 + count]
    extras = sys.argv[5 + count :]
    paths = unique_paths(fixed, extras)
    text = conf.read_text(errors="replace")
    out = drop_old(text)
    out = render_catalog_includes(out, includes, paths)
    out.append("")
    out.extend(skip_block(paths))
    new = "\n".join(out) + "\n"
    old = text if text.endswith("\n") else text + "\n"
    dest.write_text(new)
    print("changed" if new != old else "same")


if __name__ == "__main__":
    apply_scan_skip()

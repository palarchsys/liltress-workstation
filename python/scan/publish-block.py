#!/usr/bin/env python3
# =============================================================================
# File       : python/scan/publish-block.py
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Replace one marked block in a service file from a rendered list.
# Note       : A missing destination is left untouched. Loose copies of the same kind are dropped.
# -----------------------------------------------------------------------------


import sys
from pathlib import Path


def read_source(path):
    found = []
    for raw in Path(path).read_text(encoding="utf-8").splitlines():
        text = raw.strip()
        if text and not text.startswith("#"):
            found.append(text)
    return found


def expand_base(path, base):
    if base:
        return path.replace("__HF_BASE__", base)
    return path


def shape_line(mode, path, base):
    rendered = expand_base(path, base)
    if mode == "aide":
        return rendered + " All"
    return "-a never,exit -F dir=" + rendered


def loose_line(mode, line):
    if mode == "aide" and line.startswith("/") and line.endswith(" All"):
        return True
    return mode == "never" and line.startswith("-a never,exit -F dir=")


def drop_loose(text, mode):
    kept = []
    for line in text.splitlines():
        if loose_line(mode, line):
            continue
        kept.append(line)
    return "\n".join(kept)


def replace_block(text, begin, end, body):
    # The previous block is removed before the new one is appended.
    start = text.find(begin)
    if start >= 0:
        stop = text.find(end, start)
        if stop >= 0:
            text = text[:start] + text[stop + len(end) :]
    if text and not text.endswith("\n"):
        text += "\n"
    lines = [begin]
    lines.extend(body)
    lines.append(end)
    return text + "\n".join(lines) + "\n"


def publish_block():
    dest = Path(sys.argv[1])
    begin = sys.argv[2]
    end = sys.argv[3]
    source = Path(sys.argv[4])
    mode = sys.argv[5]
    base = sys.argv[6] if len(sys.argv) > 6 else ""
    if not dest.is_file() or not source.is_file():
        return
    body = [shape_line(mode, path, base) for path in read_source(source)]
    text = drop_loose(dest.read_text(encoding="utf-8"), mode)
    dest.write_text(replace_block(text, begin, end, body), encoding="utf-8")


if __name__ == "__main__":
    publish_block()

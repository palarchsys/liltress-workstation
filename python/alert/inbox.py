#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/inbox.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : List, show, pack, and remove stored chain and on-access alerts.
# Note       : A chain alert is a dated directory that already holds mail.html.
# Note       : An on-access alert is a dated directory under log/access.
# Note       : The shown alert leaves the journal in the archive.
# Note       : A chain list title is the HTML title when mail.html is present.
# Note       : A Clamonacc list title is Clamonacc : host - date.
# -----------------------------------------------------------------------------


import os
import re
import sys
import time
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "chain"))
import render as alert_render


IDENT = re.compile(r"^(chain|clamonacc)-([0-9]{8}-[0-9]{6})$")
STAMP = re.compile(r"^[0-9]{8}-[0-9]{6}$")


def fail(code):
    print(code, file=sys.stderr)
    raise SystemExit(1)


def chain_root(base):
    return Path(base) / "log" / "chain"


def get_access_root(base):
    return Path(base) / "log" / "access"


def within(root, path):
    if path.is_symlink():
        return False
    folder = path.resolve()
    base = root.resolve()
    return folder == base or folder.is_relative_to(base)


def clock_of(stamp):
    day = f"{stamp[0:4]}-{stamp[4:6]}-{stamp[6:8]}"
    hour = f"{stamp[9:11]}:{stamp[11:13]}:{stamp[13:15]}"
    return f"{day} {hour}"


def host_of():
    return os.environ.get("HOSTNAME") or os.uname().nodename.split(".")[0]


def plain_title(text):
    return re.sub(r"\s+", " ", text or "").strip()


def html_title(path):
    if not path.is_file() or path.is_symlink():
        return ""
    text = path.read_text(encoding="utf-8", errors="replace")
    match = re.search(r"<title>(.*?)</title>", text, re.IGNORECASE | re.DOTALL)
    if not match:
        return ""
    return plain_title(match.group(1))


def read_text(path):
    if not path.is_file() or path.is_symlink():
        return ""
    return path.read_text(encoding="utf-8", errors="replace").strip()


def access_title(folder):
    stored = html_title(folder / "mail.html")
    if stored:
        return stored
    return f"Clamonacc : {host_of()} - {clock_of(folder.name)}"


# A leading false line must not hide a later real finding in the list title.
def alert_label(folder):
    text = read_text(folder / "mail-alerts.txt")
    if not text:
        return ""
    lines = text.splitlines()
    for line in lines:
        parts = line.split()
        if len(parts) > 1 and parts[1] == "real":
            return plain_title(line)
    return plain_title(lines[0])


def chain_row(path):
    name = path.name
    if not STAMP.fullmatch(name) or not (path / "mail.html").is_file():
        return None
    title = html_title(path / "mail.html") or alert_label(path) or "Alerte chaîne"
    return (f"chain-{name}", clock_of(name), "chain", plain_title(title))


def access_row(path):
    name = path.name
    if not STAMP.fullmatch(name):
        return None
    return (f"clamonacc-{name}", clock_of(name), "clamonacc", access_title(path))


def collect_alert_rows(root, reader):
    rows = []
    if not root.is_dir():
        return rows
    for path in root.iterdir():
        if not path.is_dir() or not within(root, path):
            continue
        row = reader(path)
        if row:
            rows.append(row)
    return rows


def collect(base):
    rows = collect_alert_rows(chain_root(base), chain_row)
    rows.extend(collect_alert_rows(get_access_root(base), access_row))
    rows.sort(key=lambda item: item[1], reverse=True)
    return rows


def print_rows(rows):
    for row in rows:
        print("\t".join(row))


def locate(base, ident):
    match = IDENT.fullmatch(ident or "")
    if not match:
        return None
    kind, stamp = match.group(1), match.group(2)
    root = chain_root(base) if kind == "chain" else get_access_root(base)
    path = root / stamp
    if not path.is_dir() or not within(root, path):
        return None
    return path


def drop_block(text, key):
    marker = f"<!--BLOCK {key}-->"
    end = f"<!--END {key}-->"
    start = text.find(marker)
    stop = text.find(end)
    if start < 0 or stop <= start:
        return text
    return text[:start] + text[stop + len(end) :]


def html_text(value):
    return (value or "").replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def fill_template(template, fields):
    text = Path(template).read_text(encoding="utf-8")
    for key, value in fields.items():
        text = text.replace("${" + key + "}", html_text(value))
        if not str(value or "").strip():
            text = drop_block(text, key)
    return text


def access_fields(folder, ident):
    stamp = ident.split("-", 1)[1]
    project = os.environ.get("PROJECT_NAME", "").strip() or "Liltress"
    host = host_of()
    clock = clock_of(stamp)
    raw = read_text(folder / "raw" / "clamav-access.log")
    return {
        "TITLE": f"Clamonacc : {host} - {clock}",
        "MAIL_SUBTITLE": f"{project} • {host} • {clock}",
        "MAIL_FOOTER": project,
        "MAIL_LANG": os.environ.get("LANGUAGE", "fr"),
        "ALERTS": alert_render.render_access(raw),
        "DONE": alert_render.render_access_done(raw),
        "PROPOSED": "",
    }


def show_mail(base, ident, template):
    found = locate(base, ident)
    if found is None:
        fail("absent")
    mail = found / "mail.html"
    if mail.is_file() and not mail.is_symlink():
        text = mail.read_text(encoding="utf-8", errors="replace")
        sys.stdout.write(drop_block(text, "REPORT"))
        return
    if not template or not Path(template).is_file():
        fail("template")
    sys.stdout.write(fill_template(template, access_fields(found, ident)))


def check_recent(path):
    try:
        age = path.stat().st_mtime
    except OSError:
        return False
    return age >= (time.time() - 3600)


def pack_zip(folder, name):
    archive = folder / name
    if archive.is_file() and not archive.is_symlink():
        return archive
    with zipfile.ZipFile(archive, "w") as handle:
        for path in sorted(folder.rglob("*")):
            if path.is_symlink() or not path.is_file() or path.name == name:
                continue
            if not check_recent(path):
                continue
            handle.write(path, path.relative_to(folder).as_posix())
    return archive


def emit_archive(base, ident):
    found = locate(base, ident)
    if found is None:
        fail("absent")
    if ident.startswith("chain-"):
        archive = found / "chain.zip"
        if archive.is_symlink() or not archive.is_file():
            fail("absent")
    else:
        archive = pack_zip(found, "onaccess.zip")
    sys.stdout.buffer.write(archive.read_bytes())


def remove_tree(folder):
    for path in sorted(folder.rglob("*"), reverse=True):
        if path.is_symlink() or path.is_file():
            path.unlink()
        elif path.is_dir():
            path.rmdir()
    folder.rmdir()


def remove_note(base, ident):
    if not ident.startswith("clamonacc-"):
        return
    alerts = Path(base) / "log" / "alert"
    note = alerts / f"{ident.split('-', 1)[1]}-clamav-onaccess.txt"
    if note.is_symlink() or not note.is_file():
        return
    if note.resolve().is_relative_to(alerts.resolve()):
        note.unlink()


def delete_one(base, ident):
    found = locate(base, ident)
    if found is None:
        fail("absent")
    remove_tree(found)
    remove_note(base, ident)


def clear_all(base):
    for row in collect(base):
        delete_one(base, row[0])


def run_named(command, base, template, ident):
    if command == "show":
        show_mail(base, ident, template)
        return
    if command == "archive":
        emit_archive(base, ident)
        return
    if command == "del":
        delete_one(base, ident)
        return
    fail("usage")


def main(argv):
    if len(argv) < 3:
        fail("usage")
    command, base = argv[1], argv[2]
    template = argv[3] if len(argv) > 3 else ""
    ident = argv[4] if len(argv) > 4 else ""
    if command == "list":
        print_rows(collect(base))
        return
    if command == "clear":
        clear_all(base)
        return
    run_named(command, base, template, ident)


if __name__ == "__main__":
    main(sys.argv)

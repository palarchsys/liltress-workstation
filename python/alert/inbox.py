#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/inbox.py
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : List, show, pack, and remove stored chain, on-access, and timer alerts.
# Note       : A chain alert is a dated directory that already holds mail.html.
# Note       : An on-access alert is a dated directory under log/access.
# Note       : A timer alert is a regular file log/alert/YYYYMMDD-HHMMSS-<service>.txt.
# Note       : The clamav-onaccess note stays with the matching on-access row.
# Note       : The shown alert leaves the journal in the archive.
# Note       : A chain list title is the first real mail-alerts line, or the first line when none is real.
# -----------------------------------------------------------------------------


import io
import os
import re
import sys
import zipfile
from pathlib import Path


IDENT = re.compile(r"^(chain|clamonacc)-([0-9]{8}-[0-9]{6})$")
TIMER = re.compile(r"^([a-z0-9]+(?:-[a-z0-9]+)*)-([0-9]{8}-[0-9]{6})$")
NOTE = re.compile(r"^([0-9]{8}-[0-9]{6})-([a-z0-9]+(?:-[a-z0-9]+)*)\.txt$")
STAMP = re.compile(r"^[0-9]{8}-[0-9]{6}$")


def fail(code):
    print(code, file=sys.stderr)
    raise SystemExit(1)


def chain_root(base):
    return Path(base) / "log" / "chain"


def get_access_root(base):
    return Path(base) / "log" / "access"


def get_note_root(base):
    return Path(base) / "log" / "alert"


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


def read_note(path):
    if path.is_symlink() or not path.is_file():
        return ""
    return path.read_text(encoding="utf-8", errors="replace")


def access_title(folder):
    raw = read_text(folder / "raw" / "clamav-access.log")
    for line in raw.splitlines():
        if not line.startswith("virus="):
            continue
        name = line.split("=", 1)[1].strip()
        if name and name != "inconnu":
            return f"ClamAV accès {name}"
    return "ClamAV accès"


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


def get_note_title(path):
    for line in read_note(path).splitlines():
        title = plain_title(line)
        if title:
            return title
    return ""


def chain_row(path):
    name = path.name
    if not STAMP.fullmatch(name) or not (path / "mail.html").is_file():
        return None
    title = alert_label(path) or html_title(path / "mail.html") or "Alerte chaîne"
    return (f"chain-{name}", clock_of(name), "chain", plain_title(title))


def access_row(path):
    name = path.name
    if not STAMP.fullmatch(name):
        return None
    return (f"clamonacc-{name}", clock_of(name), "clamonacc", access_title(path))


def get_note_row(path):
    match = NOTE.fullmatch(path.name)
    if not match:
        return None
    stamp, service = match.group(1), match.group(2)
    if service == "clamav-onaccess":
        return None
    return (f"{service}-{stamp}", clock_of(stamp), service, get_note_title(path))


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


def collect_note_rows(root):
    rows = []
    if not root.is_dir():
        return rows
    for path in root.iterdir():
        if path.is_symlink() or not path.is_file() or not within(root, path):
            continue
        row = get_note_row(path)
        if row:
            rows.append(row)
    return rows


def collect(base):
    rows = collect_alert_rows(chain_root(base), chain_row)
    rows.extend(collect_alert_rows(get_access_root(base), access_row))
    rows.extend(collect_note_rows(get_note_root(base)))
    rows.sort(key=lambda item: item[1], reverse=True)
    return rows


def print_rows(rows):
    for row in rows:
        print("\t".join(row))


def locate_note(base, ident):
    match = TIMER.fullmatch(ident or "")
    if not match:
        return None
    service, stamp = match.group(1), match.group(2)
    if service == "clamav-onaccess":
        return None
    root = get_note_root(base)
    path = root / f"{stamp}-{service}.txt"
    if path.is_symlink() or not path.is_file() or not within(root, path):
        return None
    return path


def locate(base, ident):
    match = IDENT.fullmatch(ident or "")
    if not match:
        return locate_note(base, ident)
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
    clock = clock_of(stamp)
    return {
        "TITLE": access_title(folder),
        "MAIL_SUBTITLE": f"{project} • {clock}",
        "MAIL_FOOTER": project,
        "MAIL_LANG": os.environ.get("LANGUAGE", "fr"),
        "ALERTS": read_text(folder / "raw" / "clamav-access.log"),
        "DONE": "",
        "PROPOSED": "",
    }


def get_note_fields(path, ident):
    match = TIMER.fullmatch(ident)
    stamp = match.group(2) if match else ""
    project = os.environ.get("PROJECT_NAME", "").strip() or "Liltress"
    clock = clock_of(stamp) if stamp else ""
    return {
        "TITLE": get_note_title(path) or ident,
        "MAIL_SUBTITLE": f"{project} • {clock}",
        "MAIL_FOOTER": project,
        "MAIL_LANG": os.environ.get("LANGUAGE", "fr"),
        "ALERTS": read_note(path),
        "DONE": "",
        "PROPOSED": "",
    }


def render_note_html(path, ident):
    title = html_text(get_note_title(path) or ident)
    body = html_text(read_note(path))
    return (
        "<!doctype html>\n<html><head><meta charset=\"UTF-8\">"
        f"<title>{title}</title></head><body><pre>{body}</pre></body></html>\n"
    )


def show_note(path, ident, template):
    if template and Path(template).is_file():
        sys.stdout.write(fill_template(template, get_note_fields(path, ident)))
        return
    if template:
        fail("template")
    sys.stdout.write(render_note_html(path, ident))


def show_mail(base, ident, template):
    found = locate(base, ident)
    if found is None:
        fail("absent")
    if found.is_file():
        show_note(found, ident, template)
        return
    mail = found / "mail.html"
    if mail.is_file() and not mail.is_symlink():
        text = mail.read_text(encoding="utf-8", errors="replace")
        sys.stdout.write(drop_block(text, "REPORT"))
        return
    if not template or not Path(template).is_file():
        fail("template")
    sys.stdout.write(fill_template(template, access_fields(found, ident)))


def pack_zip(folder, name):
    archive = folder / name
    if archive.is_file() and not archive.is_symlink():
        return archive
    with zipfile.ZipFile(archive, "w") as handle:
        for path in sorted(folder.rglob("*")):
            if path.is_symlink() or not path.is_file() or path.name == name:
                continue
            handle.write(path, path.relative_to(folder).as_posix())
    return archive


def emit_note_archive(path):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as handle:
        handle.write(path, path.name)
    sys.stdout.buffer.write(buffer.getvalue())


def emit_archive(base, ident):
    found = locate(base, ident)
    if found is None:
        fail("absent")
    if found.is_file():
        emit_note_archive(found)
        return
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
    if found.is_file():
        found.unlink()
        return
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

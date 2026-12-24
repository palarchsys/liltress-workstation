#!/usr/bin/env python3
# =============================================================================
# File       : python/alert/access.py
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Write one on-access alert and its last-hour archive.
# Note       : The alert lists the infected path. The journal stays in the archive.
# Note       : Mail always attaches onaccess.zip. An oversized message is not sent.
# -----------------------------------------------------------------------------


import html
import os
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "chain"))
import render as alert_render


def read_text(path):
    if not path.is_file() or path.is_symlink():
        return ""
    return path.read_text(encoding="utf-8", errors="replace")


def clock_of(stamp):
    day = f"{stamp[0:4]}-{stamp[4:6]}-{stamp[6:8]}"
    hour = f"{stamp[9:11]}:{stamp[11:13]}:{stamp[13:15]}"
    return f"{day} {hour}"


def drop_block(template, key, value):
    if str(value or "").strip():
        return template.replace("${" + key + "}", html.escape(value, quote=False))
    start = template.find("<!--BLOCK " + key + "-->")
    end = template.find("<!--END " + key + "-->")
    if start >= 0 and end > start:
        return template[:start] + template[end + len("<!--END " + key + "-->") :]
    return template


def access_fields(folder):
    stamp = folder.name
    host = os.environ.get("HOSTNAME") or os.uname().nodename.split(".")[0]
    clock = clock_of(stamp)
    raw = read_text(folder / "raw" / "clamav-access.log")
    project = os.environ.get("PROJECT_NAME") or "Liltress"
    return {
        "TITLE": f"Clamonacc : {host} - {clock}",
        "MAIL_SUBTITLE": f"{project} • {host} • {clock}",
        "MAIL_FOOTER": project,
        "MAIL_LANG": os.environ.get("LANGUAGE", "fr"),
        "ALERTS": alert_render.render_access(raw),
        "DONE": alert_render.render_access_done(raw),
        "PROPOSED": "",
    }


def write_html(folder, template):
    fields = access_fields(folder)
    text = Path(template).read_text(encoding="utf-8")
    for key, value in fields.items():
        text = drop_block(text, key, value)
    folder.joinpath("mail.html").write_text(text, encoding="utf-8")
    folder.joinpath("mail-alerts.txt").write_text(fields["ALERTS"] + "\n", encoding="utf-8")


def write_zip(folder):
    archive = folder / "onaccess.zip"
    cutoff = time.time() - 3600
    with zipfile.ZipFile(archive, "w") as handle:
        for path in sorted(folder.rglob("*")):
            if path.is_symlink() or not path.is_file() or path.name == "onaccess.zip":
                continue
            if path.stat().st_mtime < cutoff:
                continue
            handle.write(path, path.relative_to(folder).as_posix())
    return archive


def check_mail_ready():
    if os.environ.get("MAIL_ALERTS", "0") != "1":
        return False
    if not os.environ.get("WATCHDOG_MAIL"):
        return False
    return shutil.which("mail") is not None


def get_mail_limit():
    try:
        done = subprocess.run(
            ["postconf", "-h", "message_size_limit"],
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError:
        return 10240000
    limit = (done.stdout or "").strip()
    if limit.isdigit():
        return int(limit)
    return 10240000


def get_encoded_attach_size(raw):
    encoded = (raw + 2) // 3 * 4
    if encoded == 0:
        return 0
    lines = (encoded + 75) // 76
    return encoded + lines * 2


def check_mail_fit(folder):
    limit = get_mail_limit()
    if limit == 0:
        return True
    html_path = folder / "mail.html"
    archive = folder / "onaccess.zip"
    if not html_path.is_file() or not archive.is_file():
        return False
    html_size = html_path.stat().st_size
    encoded = get_encoded_attach_size(archive.stat().st_size)
    return html_size + encoded + 8192 <= limit


def send_access_mail(folder):
    if not check_mail_ready():
        return 0
    if not check_mail_fit(folder):
        return 1
    title = access_fields(folder)["TITLE"]
    project = os.environ.get("PROJECT_NAME") or "Liltress"
    host = os.environ.get("HOSTNAME") or os.uname().nodename.split(".")[0]
    command = [
        "mail",
        "-s",
        f"{project} - {host} - {title}",
        "-a",
        "Content-Type: text/html; charset=UTF-8",
        "-A",
        str(folder / "onaccess.zip"),
        os.environ["WATCHDOG_MAIL"],
    ]
    with open(folder / "mail.html", encoding="utf-8") as handle:
        subprocess.run(command, stdin=handle, check=False)
    return 0


def run_access_alert():
    folder = Path(sys.argv[1])
    template = sys.argv[2]
    write_html(folder, template)
    write_zip(folder)
    raise SystemExit(send_access_mail(folder))


if __name__ == "__main__":
    run_access_alert()

#!/usr/bin/env python3
# =============================================================================
# File       : python/chain/act.py
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run an immediate baseline refresh and record every chain action.
# Note       : Quarantine and the egress hold already ran inside the service scan.
# Note       : A propose command is filled from the finding before it is mailed.
# Note       : An immediate drift refresh still mails the rebuild command a person can retype.
# Note       : An exclude command is not mailed for a sensitive identity, SSH, UFW, product root, or product config path.
# -----------------------------------------------------------------------------


import json
import os
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render as alert_render

# A name inside braces is one argument. Other braces stay in the command.
TOKEN = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")
# These files stay findings. Mailing an exclude would hide a later change.
IDENTITY_FILES = frozenset(
    {
        "/etc/passwd",
        "/etc/shadow",
        "/etc/group",
        "/etc/gshadow",
        "/etc/sudoers",
        "/usr/bin/sudo",
        "/usr/bin/passwd",
        "/usr/sbin/sshd",
    }
)
IDENTITY_DIRS = ("/etc/sudoers.d", "/etc/ssh", "/etc/ufw")
PRODUCT_ROOTS = (
    "/opt/liltress-workstation",
    "/opt/liltress-server",
)
PRODUCT_CONFIG_DIRS = (
    "/opt/liltress-workstation/config",
    "/opt/liltress-server/config",
)


def load_items(chain_dir):
    path = Path(chain_dir) / "actions.json"
    if not path.is_file():
        return []
    payload = json.loads(path.read_text(encoding="utf-8"))
    return payload.get("items", [])


def product_base(chain_dir):
    parts = Path(chain_dir).resolve().parts
    if len(parts) < 4 or parts[-2] != "chain" or parts[-3] != "cron":
        return None
    return Path(*parts[:-3])


def refresh_result(base, service):
    if base is None:
        return "recorded"
    script = base / "service" / service / "refresh-db.sh"
    if not script.is_file():
        return "absent"
    done = subprocess.run(["bash", str(script)], capture_output=True, text=True, check=False)
    text = (done.stdout or done.stderr or "").strip()
    last = "done"
    if text:
        last = text.splitlines()[-1]
    return f"exit {done.returncode} {last}"[:180]


def line_for(item, base):
    action = item.get("action", "")
    target = item.get("target", "")
    ident = item.get("id", "")
    if action == "refresh-db":
        result = refresh_result(base, item.get("service", ""))
        return f"{ident} immediate refresh-db {result}".rstrip()
    return f"{ident} immediate {action} recorded {target}".rstrip()


def split_items(items):
    done = []
    proposed = []
    for item in items:
        if item.get("when") == "propose":
            proposed.append(item)
            continue
        done.append(item)
    return done, proposed


def quote_arg(value):
    # A space in a path must stay one shell argument.
    return "'" + str(value).replace("'", "'\\''") + "'"


def log_file(chain_dir, service):
    folder = Path(chain_dir) / "raw"
    direct = folder / f"{service}.log"
    if direct.is_file():
        return str(direct.resolve())
    scanned = folder / f"scan-{service}.log"
    if scanned.is_file():
        return str(scanned.resolve())
    return ""


def token_values(item, chain_dir):
    path = item.get("target") or ""
    if path == "-":
        path = ""
    return {
        "package": item.get("package") or "",
        "path": path,
        "log": log_file(chain_dir, item.get("service") or ""),
    }


def fill_token(name, values):
    if name not in values or not values[name]:
        return ""
    return quote_arg(values[name])


def fill_command(command, values):
    text = (command or "").strip()
    if not text:
        return ""
    missing = False

    def replace(match):
        nonlocal missing
        filled = fill_token(match.group(1), values)
        if not filled:
            missing = True
            return match.group(0)
        return filled

    filled = TOKEN.sub(replace, text)
    if missing:
        return ""
    return filled


def read_finding_path(item):
    path = item.get("target") or ""
    if path == "-":
        return ""
    # A trailing slash names the same directory.
    return path.rstrip("/") or path


def read_root_name(name):
    return (os.environ.get(name) or "").rstrip("/")


def check_under_directory(path, directory):
    # A sibling such as /etc/ssh-backup is not under /etc/ssh.
    if not directory:
        return False
    return path == directory or path.startswith(directory + "/")


def list_config_directories():
    directories = list(PRODUCT_CONFIG_DIRS)
    for name in ("BASE", "CONFIG_BASE_DIRECTORY", "INSTALL_DIRECTORY"):
        root = read_root_name(name)
        if not root:
            continue
        config = root + "/config"
        if config not in directories:
            directories.append(config)
    return directories


def list_product_roots():
    roots = list(PRODUCT_ROOTS)
    for name in ("BASE", "CONFIG_BASE_DIRECTORY", "INSTALL_DIRECTORY"):
        root = read_root_name(name)
        if root and root not in roots:
            roots.append(root)
    return roots


def check_listed_directory(path, directories):
    for directory in directories:
        if check_under_directory(path, directory):
            return True
    return False


def check_identity_path(path):
    path = (path or "").rstrip("/")
    if not path or path in IDENTITY_FILES:
        return path in IDENTITY_FILES
    if check_listed_directory(path, IDENTITY_DIRS):
        return True
    if check_listed_directory(path, list_config_directories()):
        return True
    return check_listed_directory(path, list_product_roots())


def check_exclude_command(command):
    return "--action exclude" in (command or "")


def check_identity_exclude(item, command):
    if not check_exclude_command(command):
        return False
    return check_identity_path(read_finding_path(item))


def read_plain_fallback(item):
    fallback = (item.get("fallback") or "").strip()
    if not fallback or "{" in fallback:
        return ""
    return fallback


def check_rebuild_fallback(item, items):
    # A real rkhunter path stays a finding. The rebuild would accept it.
    if item.get("service") != "rkhunter":
        return True
    for other in items:
        if other.get("service") == "rkhunter" and (other.get("target") or "") not in {"", "-"}:
            return False
    return True


def read_propose_command(item, chain_dir, items=None):
    raw = item.get("command") or ""
    # The finding stays in the mail. Only the exclude command is dropped.
    if check_identity_exclude(item, raw):
        filled = ""
    else:
        filled = fill_command(raw, token_values(item, chain_dir))
    if filled:
        return filled
    if items is not None and not check_rebuild_fallback(item, items):
        return ""
    return read_plain_fallback(item)


def proposed_lines(items, chain_dir):
    # The same review command can come from several findings. One paste is enough.
    lines = []
    seen = set()
    for item in items:
        if item.get("when") == "propose":
            command = read_propose_command(item, chain_dir, items)
        elif item.get("action") == "refresh-db":
            # Immediate drift already ran. Mail the catalog command the person can retype.
            command = (item.get("command") or "").strip()
        else:
            continue
        if not command or command in seen:
            continue
        seen.add(command)
        lines.append(command)
    return alert_render.order_commands(lines)


def done_commands(items, chain_dir):
    commands = []
    for item in items:
        raw = (item.get("command") or "").strip()
        filled = fill_command(raw, token_values(item, chain_dir)) if raw else ""
        commands.append(filled or raw)
    return commands


def write_text(path, lines):
    text = "\n".join(lines)
    if text:
        text += "\n"
    path.write_text(text, encoding="utf-8")


def write_proposed(path, lines):
    text = alert_render.render_proposed(lines)
    if text:
        text += "\n"
    path.write_text(text, encoding="utf-8")


def write_actions(chain_dir):
    base = product_base(chain_dir)
    items = load_items(chain_dir)
    done_items = split_items(items)[0]
    done = [line_for(item, base) for item in done_items]
    proposed = proposed_lines(items, chain_dir)
    folder = Path(chain_dir)
    write_text(folder / "actions.log", done + proposed)
    write_text(
        folder / "mail-done.txt",
        alert_render.render_done(done_items, done_commands(done_items, chain_dir)).splitlines(),
    )
    write_proposed(folder / "mail-proposed.txt", proposed)


def run_chain_act():
    write_actions(sys.argv[1])


if __name__ == "__main__":
    run_chain_act()

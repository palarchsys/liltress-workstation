#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/chain-finish.sh
# Updated at : 2026-12-17
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Mail one chain report when an action was done or proposed.
# Note       : A missing address or a missing mail program leaves the HTML on disk.
# Note       : The address is loaded here because this file runs in a new shell.
# -----------------------------------------------------------------------------


chain_has_items() {
    local file="$1"
    [[ -f "${file}" ]] || return 1
    python3 - "${file}" <<'PY'
import json
import sys

payload = json.load(open(sys.argv[1], encoding="utf-8"))
raise SystemExit(0 if payload.get("items") else 1)
PY
}

write_chain_zip() {
    local directory="$1"
    python3 - "${directory}" <<'PY'
import sys
import zipfile
from pathlib import Path

folder = Path(sys.argv[1])
archive = folder / "chain.zip"
with zipfile.ZipFile(archive, "w") as handle:
    for path in sorted(folder.rglob("*")):
        if not path.is_file() or path.name == "chain.zip":
            continue
        handle.write(path, path.relative_to(folder).as_posix())
PY
}

fill_chain_mail() {
    local directory="$1" template="$2"
    TITLE="Alerte chaîne"
    MAIL_SUBTITLE="$(hostname -s 2>/dev/null || hostname) $(date '+%Y-%m-%d %H:%M:%S')"
    export TITLE MAIL_SUBTITLE
    python3 - "${template}" "${directory}" <<'PY'
import os
import sys
from pathlib import Path

template = Path(sys.argv[1]).read_text(encoding="utf-8")
folder = Path(sys.argv[2])
fields = {
    "TITLE": os.environ.get("TITLE", ""),
    "MAIL_SUBTITLE": os.environ.get("MAIL_SUBTITLE", ""),
    "ALERTS": folder.joinpath("mail-alerts.txt").read_text(encoding="utf-8") if folder.joinpath("mail-alerts.txt").is_file() else "",
    "DONE": folder.joinpath("mail-done.txt").read_text(encoding="utf-8") if folder.joinpath("mail-done.txt").is_file() else "",
    "PROPOSED": folder.joinpath("mail-proposed.txt").read_text(encoding="utf-8") if folder.joinpath("mail-proposed.txt").is_file() else "",
    "REPORT": folder.joinpath("report.log").read_text(encoding="utf-8") if folder.joinpath("report.log").is_file() else "",
}
for key, value in fields.items():
    template = template.replace("${" + key + "}", value.strip())
    if value.strip():
        continue
    start = template.find("<!--BLOCK " + key + "-->")
    end = template.find("<!--END " + key + "-->")
    if start >= 0 and end > start:
        template = template[:start] + template[end + len("<!--END " + key + "-->") :]
folder.joinpath("mail.html").write_text(template, encoding="utf-8")
PY
}

load_chain_address() {
    local base="${BASE:-}"
    if [[ -n "${WATCHDOG_MAIL:-}" ]]; then
        export WATCHDOG_MAIL
        return 0
    fi
    if [[ -z "${base}" || ! -r "${base}/config/secrets.conf" ]]; then
        return 0
    fi
    # shellcheck disable=SC1091
    source "${base}/config/secrets.conf"
    if [[ -n "${WATCHDOG_MAIL:-}" ]]; then
        export WATCHDOG_MAIL
    fi
}

send_chain_mail() {
    local directory="$1" help=""
    local -a mail_type=()
    load_chain_address
    [[ -n "${WATCHDOG_MAIL:-}" ]] || return 0
    command -v mail >/dev/null 2>&1 || return 0
    help="$(mail --help 2>&1 || true)"
    if printf '%s\n' "${help}" | grep -q -- '--content-type'; then
        mail_type+=(--content-type="text/html; charset=UTF-8")
    else
        mail_type+=(-a "Content-Type: text/html; charset=UTF-8")
    fi
    if ! mail -s "Liltress - ${HOSTNAME} - Alerte chaîne" \
        "${mail_type[@]}" \
        -A "${directory}/chain.zip" \
        "${WATCHDOG_MAIL}" <"${directory}/mail.html"; then
        printf '%s\n' "Le courrier de la chaîne n'a pas été envoyé." >&2
    fi
}

run_chain_finish() {
    local directory="$1" template="$2"
    chain_has_items "${directory}/actions.json" || return 0
    fill_chain_mail "${directory}" "${template}"
    write_chain_zip "${directory}"
    send_chain_mail "${directory}"
}

set -euo pipefail
run_chain_finish "$1" "$2"

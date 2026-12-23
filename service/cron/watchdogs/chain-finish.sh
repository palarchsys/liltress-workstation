#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/chain-finish.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Mail one chain report when an action was done or proposed.
# Note       : A missing address or a missing mail program leaves the HTML on disk.
# Note       : The address is loaded here because this file runs in a new shell.
# Note       : The journal stays in chain.zip. The mail lists alerts and actions.
# Note       : An oversized archive stays on disk. The HTML mail then names chain.zip.
# Note       : A required send that fails returns a non-zero status.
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

load_chain_project() {
    local base="${BASE:-}"
    if [[ -z "${PROJECT_NAME:-}" && -n "${base}" && -f "${base}/config/global.conf" ]]; then
        INSTALL_DIRECTORY="${base}"
        # shellcheck disable=SC1091
        source "${base}/config/global.conf"
    fi
    if [[ -n "${PROJECT_NAME:-}" ]]; then
        export PROJECT_NAME
    fi
}

write_chain_html() {
    python3 - "$1" "$2" <<'PY'
import html
import os
import sys
from pathlib import Path

template = Path(sys.argv[1]).read_text(encoding="utf-8")
folder = Path(sys.argv[2])

def read_field(name):
    path = folder.joinpath(name)
    if not path.is_file():
        return ""
    return path.read_text(encoding="utf-8")

fields = {
    "TITLE": os.environ.get("TITLE", ""),
    "MAIL_SUBTITLE": os.environ.get("MAIL_SUBTITLE", ""),
    "MAIL_FOOTER": os.environ.get("MAIL_FOOTER", ""),
    "MAIL_LANG": os.environ.get("MAIL_LANG", "fr"),
    "ALERTS": read_field("mail-alerts.txt"),
    "DONE": read_field("mail-done.txt"),
    "PROPOSED": read_field("mail-proposed.txt"),
}
for key, value in fields.items():
    text = value.strip()
    if not text:
        start = template.find("<!--BLOCK " + key + "-->")
        end = template.find("<!--END " + key + "-->")
        if start >= 0 and end > start:
            template = template[:start] + template[end + len("<!--END " + key + "-->") :]
        continue
    template = template.replace("${" + key + "}", html.escape(text, quote=False))
folder.joinpath("mail.html").write_text(template, encoding="utf-8")
PY
}

fill_chain_mail() {
    local directory="$1" template="$2" mail_host="" mail_date=""
    load_chain_project
    mail_host="$(hostname -s 2>/dev/null || hostname)"
    mail_date="$(date '+%Y-%m-%d %H:%M:%S')"
    TITLE="Alerte chaîne"
    HOSTNAME="${mail_host}"
    DATE="${mail_date}"
    if [[ -n "${PROJECT_NAME:-}" ]]; then
        MAIL_SUBTITLE="${PROJECT_NAME} • ${mail_host} • ${mail_date}"
        MAIL_FOOTER="${PROJECT_NAME}"
    else
        MAIL_SUBTITLE="${mail_host} • ${mail_date}"
        MAIL_FOOTER="Liltress"
    fi
    MAIL_LANG="${LANGUAGE:-fr}"
    export TITLE HOSTNAME DATE MAIL_SUBTITLE MAIL_FOOTER MAIL_LANG
    write_chain_html "${template}" "${directory}"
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

load_chain_mail_flag() {
    local base="${BASE:-}"
    if [[ -n "${MAIL_ALERTS:-}" ]]; then
        return 0
    fi
    if [[ -n "${base}" && -f "${base}/config/global.conf" ]]; then
        INSTALL_DIRECTORY="${base}"
        # shellcheck disable=SC1091
        source "${base}/config/global.conf"
    fi
}

get_file_size() {
    local path="$1" size=""
    size="$(wc -c <"${path}")"
    size="${size//[[:space:]]/}"
    printf '%s\n' "${size}"
}

get_encoded_attach_size() {
    local raw="$1" encoded=0 lines=0
    encoded=$(((raw + 2) / 3 * 4))
    if [[ "${encoded}" -eq 0 ]]; then
        printf '0\n'
        return 0
    fi
    # MIME base64 uses 76-character lines and CRLF.
    lines=$(((encoded + 75) / 76))
    printf '%s\n' $((encoded + lines * 2))
}

get_mail_limit() {
    local limit=""
    if command -v postconf >/dev/null 2>&1; then
        limit="$(postconf -h message_size_limit 2>/dev/null || true)"
        limit="${limit//[[:space:]]/}"
    fi
    if [[ "${limit}" =~ ^[0-9]+$ ]]; then
        printf '%s\n' "${limit}"
        return 0
    fi
    printf '%s\n' "10240000"
}

get_chain_mail_fit() {
    local directory="$1"
    local limit="" html="" zip="" encoded=""
    local overhead=8192
    limit="$(get_mail_limit)"
    html="$(get_file_size "${directory}/mail.html")"
    if [[ "${limit}" -eq 0 ]]; then
        printf '%s\n' "both"
        return 0
    fi
    if ((html + overhead > limit)); then
        printf '%s\n' "none"
        return 0
    fi
    if [[ ! -f "${directory}/chain.zip" ]]; then
        printf '%s\n' "html"
        return 0
    fi
    zip="$(get_file_size "${directory}/chain.zip")"
    encoded="$(get_encoded_attach_size "${zip}")"
    if ((html + encoded + overhead > limit)); then
        printf '%s\n' "html"
        return 0
    fi
    printf '%s\n' "both"
}

write_chain_zip_note() {
    local html="$1"
    printf '%s\n' "<p>Le journal reste dans chain.zip du dossier de chaîne.</p>" >>"${html}"
}

check_chain_mail_tools() {
    [[ -n "${WATCHDOG_MAIL:-}" ]] || return 1
    command -v mail >/dev/null 2>&1 || return 1
    return 0
}

fail_chain_mail() {
    printf '%s\n' "Le courrier de la chaîne n'a pas été envoyé." >&2
    return 1
}

prepare_chain_mail_fit() {
    local directory="$1" fit=""
    fit="$(get_chain_mail_fit "${directory}")"
    if [[ "${fit}" == "html" ]]; then
        write_chain_zip_note "${directory}/mail.html"
        fit="$(get_chain_mail_fit "${directory}")"
        if [[ "${fit}" == "both" ]]; then
            fit="html"
        fi
    fi
    printf '%s\n' "${fit}"
}

send_chain_mail() {
    local directory="$1" help="" fit=""
    local -a mail_type=()
    local -a mail_attach=()
    load_chain_address
    load_chain_mail_flag
    check_chain_mail_tools || return 0
    fit="$(prepare_chain_mail_fit "${directory}")"
    [[ "${fit}" != "none" ]] || fail_chain_mail
    help="$(mail --help 2>&1 || true)"
    if printf '%s\n' "${help}" | grep -q -- '--content-type'; then
        mail_type+=(--content-type="text/html; charset=UTF-8")
    else
        mail_type+=(-a "Content-Type: text/html; charset=UTF-8")
    fi
    if [[ "${fit}" == "both" ]]; then
        mail_attach+=(-A "${directory}/chain.zip")
    fi
    if ! mail -s "${PROJECT_NAME:-Liltress} - ${HOSTNAME} - ${TITLE:-Alerte chaîne}" \
        "${mail_type[@]}" \
        "${mail_attach[@]}" \
        "${WATCHDOG_MAIL}" <"${directory}/mail.html"; then
        fail_chain_mail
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

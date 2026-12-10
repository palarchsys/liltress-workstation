#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/scan-skip.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Maintain paths kept out of the on-access scanner.
# Note       : The command accepts three actions.
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../core/boot/python.sh"

load_scan_skip_text() {
    local _text_directory _text_hops
    _text_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    _text_hops=0
    while [[ "${_text_hops}" -lt 8 && "${_text_directory}" != "/" ]]; do
        if [[ -f "${_text_directory}/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/text-load.sh"
            break
        fi
        if [[ -f "${_text_directory}/share/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/share/core/text/text-load.sh"
            break
        fi
        if [[ -f "${_text_directory}/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/core/text/text-load.sh"
            break
        fi
        _text_directory="$(dirname -- "${_text_directory}")"
        _text_hops=$((_text_hops + 1))
    done
}

init_scan_skip() {
    load_scan_skip_text
    if ! declare -F load_installed_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    load_installed_text
    if [[ -z "${BASE:-}" ]]; then
        BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
    fi
    # shellcheck disable=SC1091
    source "${BASE}/service/cron/watchdogs/scan-skip-lib.sh"
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
}

show_usage() {
    printf "$(get_text log.usage-sudo-bash-bin-scan-skip-sh-list "${BASE}")" >&2
    printf "$(get_text log.sudo-bash-bin-scan-skip-sh-add-chemin "${BASE}")" >&2
    printf "$(get_text log.sudo-bash-bin-scan-skip-sh-del-chemin "${BASE}")" >&2
}

show_scan_skip_list() {
    python3 "$(locate_python_directory)/scan/targets.py" list \
        "${BASE}/config/security_target/entries.json" clamonacc \
        "${BASE}/config/security_target/base.json" \
        | awk -F '\t' '$4 == "exclude" { print $2 }'
}

record_scan_skip_found() {
    local path
    found=0
    if [[ ${#SCAN_SKIP_VALID[@]} -gt 0 ]]; then
        for path in "${SCAN_SKIP_VALID[@]}"; do
            [[ "${path}" == "${norm}" ]] && found=1
        done
    fi
}

write_scan_skip_change() {
    local entries ident
    entries="${BASE}/config/security_target/entries.json"
    if [[ "${action}" == "add" ]]; then
        python3 "$(locate_python_directory)/scan/targets.py" add "${entries}" "${norm}" clamonacc exclude - scan-skip "$(date +%F)"
        printf "$(get_text log.path-added "${norm}")"
    else
        ident="$(python3 "$(locate_python_directory)/scan/targets.py" list "${entries}" clamonacc "${BASE}/config/security_target/base.json" | awk -F '\t' -v path="${norm}" '$2 == path && $3 == "clamonacc" && $4 == "exclude" && $8 == "user" { print $1; exit }')"
        if [[ -z "${ident}" ]]; then
            printf '%s\n' "$(get_text log.path-absent-of-the-list "${norm}")" >&2
            exit 1
        fi
        python3 "$(locate_python_directory)/scan/targets.py" remove "${entries}" "${ident}" "${BASE}/config/security_target/base.json"
        printf "$(get_text log.path-removed "${norm}")"
    fi
    python3 "$(locate_python_directory)/scan/targets.py" render \
        "${BASE}/config/security_target/base.json" "${entries}" "${BASE}"
    bash "${BASE}/service/cron/watchdogs/apply-scan-skip.sh"
    exit 0
}

set -euo pipefail

init_scan_skip
action="${1:-}"
case "${action}" in
    list | add | del) ;;
    *)
        show_usage
        exit 1
        ;;
esac
if [[ ! -f "${SCAN_SKIP_FILE}" ]]; then
    printf "$(get_text log.file-absent "${SCAN_SKIP_FILE}")" >&2
    exit 1
fi
if [[ "${action}" == "list" ]]; then
    show_scan_skip_list
    exit 0
fi
if [[ $# -ne 2 ]]; then
    show_usage
    exit 1
fi
if ! norm="$(check_scan_skip_path "$2")"; then
    printf "$(get_text log.path-denied "$2")" >&2
    exit 1
fi
collect_scan_skip_path
record_scan_skip_found
write_scan_skip_change

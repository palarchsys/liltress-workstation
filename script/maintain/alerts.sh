#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/alerts.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : List, show, pack, and remove stored chain, on-access, and timer alerts.
# Note       : stdout is the protocol. list is tab-separated. show is HTML.
# Note       : archive writes the zip bytes. del and clear remove folders and timer files.
# -----------------------------------------------------------------------------


read_alert_python() {
    local directory
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    if [[ -d "${directory}/python" ]]; then
        printf '%s\n' "${directory}/python"
        return 0
    fi
    if [[ -d "${directory}/../share/python" ]]; then
        printf '%s\n' "${directory}/../share/python"
        return 0
    fi
    printf '%s\n' "dossier python introuvable" >&2
    return 1
}

read_alert_base() {
    local directory
    if [[ -n "${BASE:-}" ]]; then
        printf '%s\n' "${BASE}"
        return 0
    fi
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    printf '%s\n' "${directory}"
}

read_alert_template() {
    local directory
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    if [[ -f "${directory}/template/mail-chain.html" ]]; then
        printf '%s\n' "${directory}/template/mail-chain.html"
        return 0
    fi
    if [[ -f "${directory}/../share/template/mail-chain.html" ]]; then
        printf '%s\n' "${directory}/../share/template/mail-chain.html"
        return 0
    fi
    return 1
}

require_alert_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf '%s\n' "root" >&2
        exit 1
    fi
}

run_alert() {
    local base="" python="" template=""
    require_alert_root
    base="$(read_alert_base)"
    python="$(read_alert_python)" || exit 1
    template="$(read_alert_template)" || template=""
    python3 "${python}/alert/inbox.py" "$1" "${base}" "${template}" "${@:2}"
}

run_alert_command() {
    case "${1:-}" in
        list | show | archive | del | clear)
            run_alert "$@"
            ;;
        *)
            printf '%s\n' "usage" >&2
            exit 1
            ;;
    esac
}

set -euo pipefail
run_alert_command "$@"

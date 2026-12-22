#!/usr/bin/env bash
# =============================================================================
# File       : service/rkhunter/refresh-db.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Rebuild the rootkit hunter property database.
# Note       : The mirror digest is stored after the property baseline.
# -----------------------------------------------------------------------------


# The next mirror check must see the file left by this rebuild.
record_rkhunter_mirrors() {
    local root="" mirrors=""
    root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    mirrors="${root}/service/cron/watchdogs/record-mirrors.sh"
    if [[ -x "${mirrors}" ]]; then
        BASE="${root}" bash "${mirrors}" save
    fi
}

rkhunter_refresh_db_run_01_load() {
    set -euo pipefail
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
    unset _text_directory _text_hops
    if ! declare -F load_installed_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    load_installed_text
}

rkhunter_refresh_db_run_02_get() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
    if ! command -v rkhunter >/dev/null 2>&1; then
        printf "$(get_text log.rkhunter-is-absent-n)" >&2
        exit 1
    fi
    log_info "${INSTALL_WATCHER:-BASH}" "log.record-of-the-baseline-rkhunter"
    log_info "${INSTALL_WATCHER:-BASH}" "log.the-detail-stays-in-the-journal-not-in-the-termi"
    rk_log="${INSTALL_LOG_DIR:-/var/lib/rkhunter}/rkhunter-refresh.log"
    mkdir -p "$(dirname -- "${rk_log}")"
    set +e
    rkhunter --propupd --nocolors >"${rk_log}" 2>&1
    rc=$?
    set -e
    if [[ -n "${INSTALL_LOG_FILE:-}" && -f "${rk_log}" ]]; then
        cat "${rk_log}" >>"${INSTALL_LOG_FILE}"
    fi
    if [[ "${rc}" -ne 0 ]]; then
        printf "$(get_text log.rkhunter-propupd-a-returned-the-code "${rc}")" >&2
        exit 1
    fi
    log_success "${INSTALL_WATCHER:-BASH}" "log.baseline-rkhunter-saved"
    record_rkhunter_mirrors
}

rkhunter_refresh_db_run() {
    rkhunter_refresh_db_run_01_load "$@"
    rkhunter_refresh_db_run_02_get "$@"
}

rkhunter_refresh_db_run "$@"

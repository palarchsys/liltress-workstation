#!/usr/bin/env bash
# =============================================================================
# File       : service/aide/refresh-db.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Rebuild the integrity database under a lock so two refreshes cannot clash.
# -----------------------------------------------------------------------------


# The new database replaces the previous file when aide wrote one.
install_aide_refresh_file() {
    if [[ -f "${aide_directory}/aide.db.new.gz" ]]; then
        mv -f "${aide_directory}/aide.db.new.gz" "${aide_directory}/aide.db.gz"
        ln -sfn "${aide_directory}/aide.db.gz" "${aide_directory}/aide.db"
        return 0
    fi
    if [[ -f "${aide_directory}/aide.db.new" ]]; then
        mv -f "${aide_directory}/aide.db.new" "${aide_directory}/aide.db"
        return 0
    fi
    return 1
}

aide_refresh_db_run_01_load() {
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

aide_refresh_db_run_02_get() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
    if [[ ! -f /etc/aide/aide.conf ]]; then
        printf "$(get_text log.configuration-help-absent-etc-aide-aide-conf-n)" >&2
        exit 1
    fi
    log_info "${INSTALL_WATCHER:-BASH}" "log.the-calculation-of-the-fingerprints-can-take-sev"
    log_info "${INSTALL_WATCHER:-BASH}" "log.the-detail-stays-in-the-journal-not-in-the-termi"
    # Two refreshes share this directory. One starts by unlinking database_out
    # while the other aide still has that path open, then the report names a file
    # that is already gone. The lock covers the removal, the init and the install.
    # A waiter keeps the database the holder just installed.
    aide_directory="/var/lib/aide"
    lock_path="${aide_directory}/.refresh.lock"
    stamp_path="${aide_directory}/.refresh.stamp"
    waited=0
    wait_start=0
    if command -v flock >/dev/null 2>&1; then
        mkdir -p -- "${aide_directory}"
        exec 8>>"${lock_path}"
        wait_start="$(date +%s)"
        if ! flock -n 8; then
            waited=1
            flock 8
        fi
    fi
}

aide_refresh_db_run_03_wait() {
    if [[ "${waited}" -eq 1 && -f "${stamp_path}" ]]; then
        stamp_value="$(tr -d '[:space:]' <"${stamp_path}")"
        if [[ "${stamp_value}" =~ ^[0-9]+$ && "${stamp_value}" -ge "${wait_start}" ]]; then
            log_success "${INSTALL_WATCHER:-BASH}" "log.baseline-help-saved"
            exit 0
        fi
    fi
    rm -f "${aide_directory}/aide.db.new" "${aide_directory}/aide.db.new.gz"
    aide_log="${INSTALL_LOG_DIR:-${aide_directory}}/aide-refresh.log"
    mkdir -p "$(dirname -- "${aide_log}")"
    set +e
    aide --config=/etc/aide/aide.conf --init >"${aide_log}" 2>&1
    aide_rc=$?
    set -e
    if ! install_aide_refresh_file; then
        if [[ -n "${INSTALL_LOG_FILE:-}" && -f "${aide_log}" ]]; then
            cat "${aide_log}" >>"${INSTALL_LOG_FILE}"
        fi
        printf '%s\n' "$(get_text log.base-help-not-generated-help-db-new-not-found-de "${aide_rc}")" >&2
        exit 1
    fi
    printf '%s\n' "$(date +%s)" >"${stamp_path}"
}

aide_refresh_db_run_04_get() {
    chmod 600 "${stamp_path}" 2>/dev/null || true
    if [[ "${aide_rc}" -ne 0 ]]; then
        log_warn "${INSTALL_WATCHER:-BASH}" "log.help-init-a-returned-an-error-detail" "${aide_log}"
    fi
    if [[ -n "${INSTALL_LOG_FILE:-}" && -f "${aide_log}" ]]; then
        cat "${aide_log}" >>"${INSTALL_LOG_FILE}"
    fi
    log_success "${INSTALL_WATCHER:-BASH}" "log.baseline-help-saved"
}

aide_refresh_db_run() {
    aide_refresh_db_run_01_load "$@"
    aide_refresh_db_run_02_get "$@"
    aide_refresh_db_run_03_wait "$@"
    aide_refresh_db_run_04_get "$@"
}

aide_refresh_db_run "$@"

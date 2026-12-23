#!/usr/bin/env bash
# =============================================================================
# File       : core/run/lynis.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run one system audit and keep the written files under the product journal.
# -----------------------------------------------------------------------------


lynis_run_01_get() {
    set -euo pipefail
    # shellcheck disable=SC1091
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../log/log.sh"
    root="${1:-}"
    auditor="${2:-}"
    if [[ -z "${root}" || ! -d "${root}" ]]; then
        printf "$(get_text log.usage-lynis-sh-root-listener-n)" >&2
        exit 2
    fi
    if [[ -z "${auditor}" && -f "${root}/config/global.conf" ]]; then
        auditor="$(awk -F= '/^PROJECT_SLUG=/{gsub(/["\047]/, "", $2); gsub(/[[:space:]]/, "", $2); print $2; exit}' "${root}/config/global.conf")"
    fi
    auditor="${auditor:-liltress}"
    if [[ -f "${root}/config/global.conf" ]]; then
        read_language_file "${root}/config/global.conf"
    fi
    if [[ "${EUID}" -ne 0 ]]; then
        log_error "${INSTALL_WATCHER:-BASH}" "log.lynis-audit-system-requires-root-sudo-n"
    fi
    name="$(log_run_stamp)"
    out="${root}/log/lynis/${name}"
    mkdir -p "${out}"
    log_info "${INSTALL_WATCHER:-BASH}" "log.lynis-launch"
    lynis audit system --quick --no-colors --auditor "${auditor}" \
        --logfile "${out}/lynis.log" \
        --report-file "${out}/lynis-report.dat" >"${out}/lynis-audit.txt"
}

lynis_run_02_report() {
    local report="${out}/lynis-report.dat"
    if [[ ! -f "${report}" ]]; then
        cp -a /var/log/lynis.log "${out}/lynis.log" 2>/dev/null || true
        cp -a /var/log/lynis-report.dat "${report}" 2>/dev/null || true
    fi
    chmod 640 "${out}/lynis.log" "${report}" 2>/dev/null || true
    {
        echo "$(get_text log.hostname)"
        hostname
        uname -a
        echo "$(get_text log.score)"
        grep -E "hardening_index|lynis_tests_done" "${report}" || true
        echo "$(get_text log.warnings)"
        grep -E "^warning\[\]=" "${report}" || true
        echo "$(get_text log.suggestions)"
        grep -E "^suggestion\[\]=" "${report}" || true
    } >"${out}/summary.txt"
    log_success "${INSTALL_WATCHER:-BASH}" "log.lynis-report-written" "$(show_path "${out}")"
}

lynis_run() {
    lynis_run_01_get "$@"
    lynis_run_02_report "$@"
}

lynis_run "$@"

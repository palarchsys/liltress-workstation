#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/chain-scan-integrity.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run the integrity tools, then one mail when a case is real.
# Note       : One failure leaves the next tool free to run.
# Note       : A clean pass sends no mail.
# Note       : The state directory stays under the scan run directory.
# -----------------------------------------------------------------------------


run_integrity_tool() {
    local tool="$1"
    local status_file="$2"
    local bin="${HERE}/scan-${tool}.sh"
    local status=0
    if [[ ! -x "${bin}" ]]; then
        printf '%s\n' 0 >"${status_file}"
        return 0
    fi
    set +e
    if [[ "${tool}" == "auditd" ]] && command -v timeout >/dev/null 2>&1; then
        WATCHDOG_HOLD_MAIL=1 run_limited timeout --signal=TERM --kill-after=10 330 bash "${bin}"
    else
        WATCHDOG_HOLD_MAIL=1 run_limited bash "${bin}"
    fi
    status=$?
    set -e
    printf '%s\n' "${status}" >"${status_file}"
}

run_integrity_tools() {
    local state_directory="$1"
    local log_copy="$2"
    local tool="" status=""
    local tools=(auditd rkhunter chkrootkit debsums aide)
    for tool in "${tools[@]}"; do
        run_integrity_tool "${tool}" "${state_directory}/exit-${tool}"
        status="$(tr -d '[:space:]' <"${state_directory}/exit-${tool}")"
        if [[ "${status}" -ge 128 ]]; then
            printf '%s\n' "${tool} ${status}" >"${log_copy}/crash-${tool}.log"
        fi
    done
}

copy_chain_crashes() {
    local log_copy="$1" path=""
    [[ -n "${CHAIN_DIR:-}" && -d "${CHAIN_DIR}/raw" ]] || return 0
    for path in "${log_copy}/crash-"*.log; do
        [[ -f "${path}" ]] || continue
        cp -f -- "${path}" "${CHAIN_DIR}/raw/"
    done
}

finish_integrity_phase() {
    local state_directory="$1"
    local status="" zip_path=""
    # A held chain reports once, after every service.
    if [[ "${WATCHDOG_HOLD_MAIL:-0}" == "1" ]]; then
        return 0
    fi
    status="$(tr -d '[:space:]' <"${state_directory}/status" 2>/dev/null || true)"
    case "${status}" in
        clean | "")
            return 0
            ;;
        false)
            refresh_watchdog_rows "${state_directory}" || true
            ;;
        real)
            apply_watchdog_remedy integrity "${state_directory}"
            refresh_watchdog_rows "${state_directory}" || true
            render_watchdog_rows "${state_directory}"
            zip_path="$(write_watchdog_pack integrity "${state_directory}" "${state_directory}/logs")"
            send_watchdog_report integrity "${state_directory}" "${zip_path}"
            ;;
    esac
}

read_scan_run_directory() {
    local candidate="" line=""
    for candidate in \
        "${BASE:-}/config/service/clamav/scan.conf" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/clamav/scan.conf" \
        "${INSTALL_DIRECTORY:-}/config/service/clamav/scan.conf"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
            case "${line}" in
                run-directory=*)
                    printf '%s\n' "${line#run-directory=}"
                    return 0
                    ;;
            esac
        done <"${candidate}"
    done
    printf '%s\n' "/run/liltress-workstation"
}

# The scan run directory is preferred. The product cron directory is the fallback.
init_state_directory() {
    local run_directory=""
    run_directory="$(read_scan_run_directory)"
    if ! install -d -m 755 "${run_directory}" 2>/dev/null; then
        run_directory="${BASE}/cron"
        mkdir -p -- "${run_directory}"
    fi
    mktemp -d -p "${run_directory}"
}

run_integrity_chain() {
    local base="" since="" previous="" state_directory="" log_source="" log_copy="" phase_start=""
    base="$(get_product_base)"
    previous="$(get_watchdog_runtime_file "${base}" watchdog-chain.stamp)"
    if [[ -f "${previous}" ]]; then
        since="$(tr -d '[:space:]' <"${previous}")"
    else
        since="$(($(date +%s) - 86400))"
    fi
    state_directory="$(init_state_directory)"
    log_source="${base}/log/watch"
    log_copy="${state_directory}/logs"
    mkdir -p -- "${log_copy}" "${log_source}"
    phase_start="$(date +%s)"
    run_integrity_tools "${state_directory}" "${log_copy}"
    collect_watchdog_logs "${log_source}" "${log_copy}" "${phase_start}" integrity
    if [[ "${WATCHDOG_HOLD_MAIL:-0}" != "1" ]]; then
        check_watchdog_phase integrity "${log_copy}" "${since}" "${state_directory}/repair.txt" "${state_directory}" >/dev/null
    fi
    copy_chain_crashes "${log_copy}"
    finish_integrity_phase "${state_directory}"
    rm -rf -- "${state_directory}"
}

set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${HERE}/common.sh"
if [[ -f "${BASE}/cron/mail.conf" ]]; then
    set -a
    # shellcheck disable=SC1091
    source "${BASE}/cron/mail.conf"
    set +a
fi
run_integrity_chain
exit 0

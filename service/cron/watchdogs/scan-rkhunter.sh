#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-rkhunter.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run rkhunter --check and alert when warnings remain.
# Note       : The mirror update is a separate refresh.
# Note       : A second scan waits on the common rkhunter lock.
# Note       : USBGuard IPC paths alone stay silent. The audit marker still alerts.
# -----------------------------------------------------------------------------


read_spare_names() {
    local candidate="" line=""
    SPARE_NAMES=()
    for candidate in \
        "${BASE:-}/config/service/watchdog/spare.list" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/watchdog/spare.list" \
        "${INSTALL_DIRECTORY:-}/config/service/watchdog/spare.list"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
            [[ -z "${line}" || "${line}" == \#* ]] && continue
            SPARE_NAMES+=("${line}")
        done <"${candidate}"
        return 0
    done
    SPARE_NAMES=(systemd sshd unbound fail2ban)
}

ensure_rkhunter_allows() {
    local rk_local="/etc/rkhunter.conf.local"
    local allow=""
    touch "${rk_local}"
    for allow in '/dev/shm/sem.haveged_sem' '/dev/log'; do
        if ! grep -qxF "ALLOWDEVFILE=${allow}" "${rk_local}"; then
            printf 'ALLOWDEVFILE=%s\n' "${allow}" >>"${rk_local}"
        fi
    done
}

# The timer and the chain scan share this lock. The second scan waits.
lock_rkhunter_scan() {
    local lock_path=""
    if declare -F get_watchdog_runtime_file >/dev/null 2>&1; then
        lock_path="$(get_watchdog_runtime_file "${BASE}" rkhunter.lock)"
    else
        mkdir -p -- "${BASE}/cron"
        lock_path="${BASE}/cron/rkhunter.lock"
    fi
    exec 8>>"${lock_path}"
    flock 8
}

rkhunter_scan_run_01_get() {
    set -euo pipefail
    HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    # shellcheck disable=SC1091
    source "${HERE}/common.sh"
    LOG_FILE="${LOG_DIR}/${STAMP}-rkhunter.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-rkhunter.txt"
    if ! command -v rkhunter >/dev/null; then
        log_pass "$(get_text watchdog.rkhunter-absent-skip)"
        exit 0
    fi
    lock_rkhunter_scan
    ensure_rkhunter_allows
    read_spare_names
    set +e
    # A stuck read on a pty must not hold the rest of the pass.
    run_limited timeout --signal=TERM 900 rkhunter --check --skip-keypress --report-warnings-only --nocolors >>"${LOG_FILE}" 2>&1
    check_rc=$?
    set -e
    CONFIRMED_COUNT=0
    confirmed_tmp="$(mktemp)"
    record_quarantine_log rkhunter "${LOG_FILE}" "${SPARE_NAMES[@]}" >"${confirmed_tmp}" || true
    if [[ -s "${confirmed_tmp}" ]]; then
        cat "${confirmed_tmp}" >>"${LOG_FILE}"
    fi
    rm -f "${confirmed_tmp}"
}

# A warning line is a finding. Code 1 alone is not.
# The banner Rootkit Hunter is the tool name, not a finding.
check_rkhunter_finding() {
    grep -Eq '(^|[[:space:]])Warning:|(^|[^[:alnum:]])INFECTED([^[:alnum:]]|$)|Rootkit( Hunter)?$|Rootkit [^H]|moved in quarantine|déplacé en quarantaine' "${LOG_FILE}"
}

check_rkhunter_error() {
    [[ "${check_rc}" -ne 0 ]] || return 1
    [[ "${CONFIRMED_COUNT:-0}" -eq 0 ]] || return 1
    check_rkhunter_finding && return 1
    return 0
}

check_rkhunter_ipc_path() {
    local path="$1"
    [[ "${path}" == /dev/shm/qb-*/qb-*-usbguard-* ]]
}

# USBGuard IPC files are not remaining warning paths.
read_rkhunter_line_paths() {
    local line="$1"
    local path=""
    RKHUNTER_LINE_IPC=0
    RKHUNTER_LINE_KEPT=0
    while IFS= read -r path; do
        [[ -z "${path}" || "${path}" == "/dev" ]] && continue
        if check_rkhunter_ipc_path "${path}"; then
            RKHUNTER_LINE_IPC=1
        elif [[ "${path}" != "/dev/log" && "${path}" != "/dev/shm/sem.haveged_sem" ]]; then
            RKHUNTER_LINE_KEPT=1
        fi
    done < <(printf '%s\n' "${line}" | grep -oE '/dev/[^[:space:]:]+' || true)
}

check_rkhunter_other_warning() {
    local line="$1"
    [[ "${line}" =~ (^|[[:space:]])Warning: ]] || return 1
    [[ "${line}" =~ [Ss]uspicious\ file\ types\ found\ in\ /dev ]] && return 1
    [[ "${line}" =~ /dev/ ]] && return 1
    return 0
}

check_rkhunter_hard_finding() {
    local line="$1"
    grep -Eq '(^|[^[:alnum:]])INFECTED([^[:alnum:]]|$)|Rootkit [^H]|moved in quarantine|déplacé en quarantaine' <<<"${line}"
}

# After the log is written, IPC-only /dev warnings stay silent.
check_rkhunter_ipc_only() {
    local line="" ipc_count=0 kept_count=0
    [[ -f "${LOG_FILE}" ]] || return 1
    while IFS= read -r line || [[ -n "${line}" ]]; do
        check_rkhunter_hard_finding "${line}" && return 1
        read_rkhunter_line_paths "${line}"
        ipc_count=$((ipc_count + RKHUNTER_LINE_IPC))
        kept_count=$((kept_count + RKHUNTER_LINE_KEPT))
        check_rkhunter_other_warning "${line}" && kept_count=$((kept_count + 1))
    done <"${LOG_FILE}"
    [[ "${ipc_count}" -gt 0 && "${kept_count}" -eq 0 ]]
}

alert_rkhunter_warnings() {
    if [[ "${check_rc}" -eq 1 && "${CONFIRMED_COUNT:-0}" -eq 0 ]]; then
        set_rkhunter_note || true
        RKHUNTER_REFRESH=1 \
            log_alert "$(get_text watchdog.rkhunter-warnings-see "${LOG_FILE}")"
        return 0
    fi
    log_alert "$(get_text watchdog.rkhunter-warnings-see "${LOG_FILE}")"
}

rkhunter_scan_run_02_check() {
    if [[ "${check_rc}" -ge 128 ]]; then
        log_alert "$(get_crash_sentence "rkhunter" "${check_rc}")"
    elif check_rkhunter_error; then
        log_alert "$(get_text watchdog.rkhunter-error-rc "${check_rc}")"
    elif check_rkhunter_ipc_only && [[ "${CONFIRMED_COUNT:-0}" -eq 0 ]]; then
        log_pass "rkhunter OK"
    elif [[ "${check_rc}" -ne 0 || "${CONFIRMED_COUNT:-0}" -gt 0 ]]; then
        alert_rkhunter_warnings
    else
        log_pass "rkhunter OK"
    fi
    exit 0
}

rkhunter_scan_run() {
    rkhunter_scan_run_01_get "$@"
    rkhunter_scan_run_02_check "$@"
}

rkhunter_scan_run "$@"

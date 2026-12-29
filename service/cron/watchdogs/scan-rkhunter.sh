#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-rkhunter.sh
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run rkhunter --check and alert when warnings remain.
# Note       : The mirror update is a separate refresh.
# Note       : A second scan waits on the common rkhunter lock.
# Note       : USBGuard IPC paths alone stay silent. The audit marker still alerts.
# Note       : The kept journal drops USBGuard IPC paths before the alert decision.
# Note       : A journal line whose paths all sit in a log zone is dropped.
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
    if check_watchdog_immediate rkhunter quarantine; then
        record_quarantine_log rkhunter "${LOG_FILE}" "${SPARE_NAMES[@]}" >"${confirmed_tmp}" || true
    fi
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

# A line is dropped only when it names /dev paths and every one is USBGuard IPC.
check_rkhunter_ipc_line() {
    local line="$1"
    local path=""
    local seen=0
    while IFS= read -r path; do
        [[ -z "${path}" || "${path}" == "/dev" ]] && continue
        seen=1
        check_rkhunter_ipc_path "${path}" || return 1
    done < <(printf '%s\n' "${line}" | grep -oE '/dev/[^[:space:]:]+' || true)
    [[ "${seen}" -eq 1 ]]
}

check_rkhunter_dev_warning() {
    local line="$1"
    [[ "${line}" =~ [Ss]uspicious\ file\ types\ found\ in\ /dev ]]
}

# A remaining /dev path under the header is not USBGuard IPC.
check_rkhunter_dev_kept() {
    local line="$1"
    local path=""
    while IFS= read -r path; do
        [[ -z "${path}" || "${path}" == "/dev" ]] && continue
        check_rkhunter_ipc_path "${path}" && continue
        return 0
    done < <(printf '%s\n' "${line}" | grep -oE '/dev/[^[:space:]:]+' || true)
    return 1
}

# A log zone is a journal directory, not the rkhunter socket /dev/log.
check_rkhunter_log_path() {
    local path="$1"
    local base="${BASE:-}"
    case "${path}" in
        /var/log | /var/log/* | /run/log | /run/log/* | /run/systemd/journal | /run/systemd/journal/*) return 0 ;;
    esac
    [[ -n "${base}" ]] || return 1
    case "${path}" in
        "${base}/log" | "${base}/log"/* | "${base}/cron/security_logs" | "${base}/cron/security_logs"/* | "${base}/cron/cron_logs" | "${base}/cron/cron_logs"/*) return 0 ;;
    esac
    return 1
}

# A snap zone is a snap tree or a snap unit written by snapd.
check_rkhunter_snap_path() {
    local path="$1"
    case "${path}" in
        /snap | /snap/* | /var/snap | /var/snap/* | /var/lib/snapd | /var/lib/snapd/* | /root/snap | /root/snap/*) return 0 ;;
        /home/*/snap | /home/*/snap/*) return 0 ;;
        /etc/systemd/system/snap.* | /etc/systemd/system/snap-* | /etc/systemd/user/snap.* | /etc/systemd/user/snap-*) return 0 ;;
        /etc/systemd/system/*.wants/snap.* | /etc/systemd/system/*.wants/snap-* | /etc/systemd/user/*.wants/snap.* | /etc/systemd/user/*.wants/snap-*) return 0 ;;
    esac
    return 1
}

# The line leaves only when it names paths and every path is a log zone or a snap zone.
check_rkhunter_log_line() {
    local line="$1"
    local path=""
    local seen=0
    while IFS= read -r path; do
        [[ -z "${path}" ]] && continue
        seen=1
        check_rkhunter_log_path "${path}" || check_rkhunter_snap_path "${path}" || return 1
    done < <(printf '%s\n' "${line}" | grep -oE '/[^[:space:]]+' || true)
    [[ "${seen}" -eq 1 ]]
}

write_rkhunter_clean_line() {
    local line="$1"
    local dest="$2"
    if check_rkhunter_ipc_line "${line}" || check_rkhunter_log_line "${line}"; then
        RKHUNTER_IPC_STRIPPED=1
        return 0
    fi
    printf '%s\n' "${line}" >>"${dest}"
}

add_rkhunter_dev_line() {
    local line="$1"
    if check_rkhunter_ipc_line "${line}"; then
        RKHUNTER_IPC_STRIPPED=1
        return 0
    fi
    RKHUNTER_DEV_BODY+="${line}"$'\n'
    if check_rkhunter_dev_kept "${line}"; then
        RKHUNTER_DEV_KEPT=1
    fi
}

# The /dev header stays only when another path remains under it.
write_rkhunter_dev_block() {
    local dest="$1"
    if [[ -n "${RKHUNTER_DEV_HEADER}" && "${RKHUNTER_DEV_KEPT}" -eq 1 ]]; then
        printf '%s\n' "${RKHUNTER_DEV_HEADER}" >>"${dest}"
        if [[ -n "${RKHUNTER_DEV_BODY}" ]]; then
            printf '%s' "${RKHUNTER_DEV_BODY}" >>"${dest}"
        fi
    elif [[ -n "${RKHUNTER_DEV_HEADER}" ]]; then
        RKHUNTER_IPC_STRIPPED=1
    fi
    RKHUNTER_DEV_HEADER=""
    RKHUNTER_DEV_BODY=""
    RKHUNTER_DEV_KEPT=0
}

read_rkhunter_clean_log() {
    local dest="$1"
    local line=""
    local in_dev=0
    RKHUNTER_DEV_HEADER=""
    RKHUNTER_DEV_BODY=""
    RKHUNTER_DEV_KEPT=0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${in_dev}" -eq 1 ]]; then
            if [[ "${line}" == *"/dev/"* ]]; then
                add_rkhunter_dev_line "${line}"
                continue
            fi
            write_rkhunter_dev_block "${dest}"
            in_dev=0
        fi
        if check_rkhunter_dev_warning "${line}"; then
            RKHUNTER_DEV_HEADER="${line}"
            in_dev=1
            continue
        fi
        write_rkhunter_clean_line "${line}" "${dest}"
    done <"${LOG_FILE}"
    if [[ "${in_dev}" -eq 1 ]]; then
        write_rkhunter_dev_block "${dest}"
    fi
}

# Rewrite the kept journal after quarantine and before the alert decision.
strip_rkhunter_ipc_log() {
    local kept=""
    [[ -f "${LOG_FILE}" ]] || return 0
    kept="$(mktemp)"
    RKHUNTER_IPC_STRIPPED=0
    read_rkhunter_clean_log "${kept}"
    cat "${kept}" >"${LOG_FILE}"
    rm -f "${kept}"
}

# A cleaned journal with no remaining warning stays silent after IPC-only noise.
check_rkhunter_clean() {
    [[ "${CONFIRMED_COUNT:-0}" -eq 0 ]] || return 1
    check_rkhunter_finding && return 1
    [[ "${check_rc}" -eq 0 ]] && return 0
    [[ "${RKHUNTER_IPC_STRIPPED:-0}" -eq 1 ]]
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
    strip_rkhunter_ipc_log
    if [[ "${check_rc}" -ge 128 ]]; then
        log_alert "$(get_crash_sentence "rkhunter" "${check_rc}")"
    elif check_rkhunter_clean; then
        log_pass "rkhunter OK"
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

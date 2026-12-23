#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-chkrootkit.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Record confirmed rootkit rows on this host.
# Note       : NetworkManager, wpa_supplicant, and systemd-networkd stay excluded.
# Note       : A journal that holds only a pathless BPFDoor title stays silent.
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../../core/boot/python.sh"

read_host_mode() {
    local candidate="" line=""
    HOST_MODE="workstation"
    for candidate in \
        "${BASE:-}/config/service/watchdog/host.list" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/watchdog/host.list" \
        "${INSTALL_DIRECTORY:-}/config/service/watchdog/host.list"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        line="$(grep -v '^#' "${candidate}" | head -n 1 || true)"
        [[ -n "${line}" ]] && HOST_MODE="${line}"
        return 0
    done
}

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

read_chkrootkit_ignore() {
    local fragment="${BASE}/config/service/chkrootkit/chkrootkit.ignore"
    if [[ -f "${fragment}" ]]; then
        IGNORE="${fragment}"
    fi
}

read_chkrootkit_skip() {
    local file="${BASE}/config/service/chkrootkit/chkrootkit-skip.list"
    local line="" joined=""
    if [[ ! -f "${file}" ]]; then
        if [[ "${HOST_MODE:-}" != "server" ]]; then
            printf '%s\n' "NetworkManager|wpa_supplicant|systemd-networkd"
        fi
        return 0
    fi
    while IFS= read -r line || [[ -n "${line}" ]]; do
        case "${line}" in
            "" | \#*) continue ;;
        esac
        # A placeholder is not a process name.
        line="${line//__HF_BASE__/${BASE}}"
        if [[ -n "${joined}" ]]; then
            joined="${joined}|${line}"
        else
            joined="${line}"
        fi
    done <"${file}"
    printf '%s\n' "${joined}"
}

run_server_chkrootkit() {
    local skip="$1"
    local status=0
    RAW="${LOG_FILE}.raw"
    # The quiet pass stays wired. The full pass keeps infected but disabled visible.
    if [[ -n "${skip}" ]]; then
        sudo /usr/sbin/chkrootkit -x -q -s "${skip}" >/dev/null 2>&1 || true
        sudo /usr/sbin/chkrootkit -x -s "${skip}" 2>&1 | tee "${RAW}" >/dev/null
        status="${PIPESTATUS[0]}"
    else
        sudo /usr/sbin/chkrootkit -x -q >/dev/null 2>&1 || true
        sudo /usr/sbin/chkrootkit -x 2>&1 | tee "${RAW}" >/dev/null
        status="${PIPESTATUS[0]}"
    fi
    printf '%s\n' "${status}"
}

run_workstation_chkrootkit() {
    local skip="$1"
    if [[ -n "${skip}" ]]; then
        chkrootkit -s "${skip}" >"${LOG_FILE}" 2>&1
        return $?
    fi
    chkrootkit >"${LOG_FILE}" 2>&1
}

read_chkrootkit_fragment() {
    local file="${BASE}/config/service/chkrootkit/chkrootkit.ignore"
    local line
    [[ -f "${file}" ]] || return 0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        case "${line}" in
            "" | \#*) continue ;;
            *)
                printf '%s\n' "${file}"
                return 0
                ;;
        esac
    done <"${file}"
}

run_chkrootkit_filter() {
    if [[ -n "${1:-}" ]]; then
        python3 "$(locate_python_directory)/scan/chkrootkit-filter.py" workstation "${LOG_FILE}" "${IGNORE}" "$1"
        return 0
    fi
    python3 "$(locate_python_directory)/scan/chkrootkit-filter.py" workstation "${LOG_FILE}" "${IGNORE}"
}

# Quiet official lines leave the journal. A clean pass then stays empty.
apply_chkrootkit_ignore() {
    local fragment="$1"
    if [[ "${HOST_MODE}" != "server" ]]; then
        run_chkrootkit_filter "${fragment}"
    fi
}

# A pathless BPFDoor title is not a finding after the filter.
check_chkrootkit_silent() {
    local line=""
    if [[ ! -s "${LOG_FILE}" ]]; then
        return 0
    fi
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        [[ "${line}" == "WARNING: Possible Linux BPFDoor Malware installed:" ]] && continue
        return 1
    done <"${LOG_FILE}"
    return 0
}

chkrootkit_scan_run_01_locate() {
    set -euo pipefail
    # shellcheck disable=SC1091
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/common.sh"
    LOG_FILE="${LOG_DIR}/${STAMP}-chkrootkit.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-chkrootkit.txt"
    HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -f "${BASE}/core/host/fs.sh" ]]; then
        # shellcheck disable=SC1091
        source "${BASE}/core/host/fs.sh"
    elif [[ -f "${HERE}/../../../core/host/fs.sh" ]]; then
        # shellcheck disable=SC1091
        source "${HERE}/../../../core/host/fs.sh"
    fi
    IGNORE=""
    if declare -F locate_config_file >/dev/null 2>&1; then
        IGNORE="$(locate_config_file service/chkrootkit/patterns.ignore || true)"
    fi
    if [[ ! -f "${IGNORE}" && -f "${HERE}/../../../config/service/chkrootkit/patterns.ignore" ]]; then
        IGNORE="${HERE}/../../../config/service/chkrootkit/patterns.ignore"
    fi
    read_chkrootkit_ignore
}

chkrootkit_scan_run_02_get() {
    local skip
    if [[ ! -f "${IGNORE}" ]]; then
        IGNORE="${BASE}/config/service/chkrootkit/chkrootkit.ignore"
    fi
    if ! command -v chkrootkit >/dev/null; then
        log_pass "$(get_text watchdog.chkrootkit-absent-skip)"
        exit 0
    fi
    read_host_mode
    read_spare_names
    set +e
    skip="$(read_chkrootkit_skip)"
    if [[ "${HOST_MODE}" == "server" ]]; then
        rc="$(run_server_chkrootkit "${skip}")"
        python3 "$(locate_python_directory)/scan/chkrootkit-filter.py" server "${RAW}" "${LOG_FILE}" "${IGNORE}" || true
        rm -f "${RAW}"
    else
        run_workstation_chkrootkit "${skip}"
        rc=$?
    fi
    set -e
    crashed=0
}

chkrootkit_scan_run_03_get() {
    local fragment=""
    if [[ "${rc}" -ge 128 ]]; then
        log_alert "$(get_crash_sentence "chkrootkit" "${rc}")"
        crashed=1
    fi
    fragment="$(read_chkrootkit_fragment)"
    apply_chkrootkit_ignore "${fragment}"
    CONFIRMED_COUNT=0
    confirmed_tmp="$(mktemp)"
    if check_watchdog_immediate chkrootkit quarantine; then
        record_quarantine_log chkrootkit "${LOG_FILE}" "${SPARE_NAMES[@]}" >"${confirmed_tmp}" || true
    fi
    if [[ -s "${confirmed_tmp}" ]]; then
        cat "${confirmed_tmp}" >>"${LOG_FILE}"
    fi
    rm -f "${confirmed_tmp}"
}

chkrootkit_scan_run_04_get() {
    if ! check_chkrootkit_silent; then
        if [[ "${CONFIRMED_COUNT:-0}" -eq 0 ]]; then
            CHKROOTKIT_IGNORE=1 \
                log_alert "$(get_text watchdog.chkrootkit-a-produced-a-output-see "${LOG_FILE}")"
        else
            log_alert "$(get_text watchdog.chkrootkit-a-produced-a-output-see "${LOG_FILE}")"
        fi
    elif [[ "${crashed}" -eq 0 ]]; then
        log_pass "$(get_text watchdog.chkrootkit-silencieux-ok)"
    fi
    exit 0
}

chkrootkit_scan_run() {
    chkrootkit_scan_run_01_locate "$@"
    chkrootkit_scan_run_02_get "$@"
    chkrootkit_scan_run_03_get "$@"
    chkrootkit_scan_run_04_get "$@"
}

chkrootkit_scan_run "$@"

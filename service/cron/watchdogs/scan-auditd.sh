#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-auditd.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Alert on a temporary execution or an abnormal audit event.
# Note       : Events from the product cron tree are left out.
# Note       : A signal keeps the stamp so the next pass rereads the window.
# Note       : The stamp stays month/day/year. ausearch receives the date and the time apart.
# Note       : A PATH record of a kept event stays, so the alert can name the file.
# Note       : Each ausearch call is bounded. A timeout keeps the stamp.
# Note       : Temporary files stay until classification ends.
# -----------------------------------------------------------------------------


read_ausearch_bin() {
    if command -v ausearch >/dev/null 2>&1; then
        command -v ausearch
        return 0
    fi
    if [[ -x /usr/sbin/ausearch ]]; then
        printf '%s\n' "/usr/sbin/ausearch"
        return 0
    fi
    return 1
}

record_audit_stamp() {
    local moment=""
    moment="$(date '+%m/%d/%Y %T')"
    mkdir -p -- "$(dirname -- "${stamp}")"
    printf '%s\n' "${moment}" >"${stamp}"
    chmod 600 "${stamp}"
}

check_audit_line_own() {
    local line="$1"
    local root="${BASE}/service/cron/watchdogs"
    local cron="${BASE}/cron/bin"
    [[ "${line}" == *"cwd=${root}"* ]] && return 0
    [[ "${line}" == *"cwd=${cron}"* ]] && return 0
    [[ "${line}" == *"exe=${root}/"* ]] && return 0
    return 1
}

# A rule load names the watch key. It is not a watched write.
check_audit_line_rule() {
    grep -Eq '(^|[[:space:]])type=CONFIG_CHANGE([[:space:]]|$)' <<<"$1" || return 1
    grep -Eq '(^|[[:space:]])op=add_rule([[:space:]]|$)' <<<"$1" && return 0
    return 1
}

# A later CONFIG_CHANGE, including a removed rule, stays a finding.
check_audit_line_change() {
    grep -Eq '(^|[[:space:]])type=CONFIG_CHANGE([[:space:]]|$)' <<<"$1" && return 0
    return 1
}

check_audit_line_exec() {
    grep -Eq '(^|[[:space:]])key="?exec-tmp"?([[:space:]]|$)' <<<"$1" && return 0
    return 1
}

check_audit_line_anom() {
    local line="$1"
    [[ "${line}" == *type=ANOM_* ]] && return 0
    [[ "${line}" == *type=USER_LOGIN* && "${line}" == *res=failed* ]] && return 0
    [[ "${line}" == *type=USER_AUTH* && "${line}" == *res=failed* ]] && return 0
    return 1
}

# Logs, cron output, and VPN state move. They are not an integrity finding.
check_audit_line_moving() {
    local line="$1"
    [[ "${line}" == *"${BASE}/log/"* ]] && return 0
    [[ "${line}" == *"${BASE}/cron/"* ]] && return 0
    [[ "${line}" == *"${BASE}/vpn/"* ]] && return 0
    [[ "${line}" == *"/etc/systemd/system/timers.target.wants/"* ]] && return 0
    [[ "${line}" == *"/etc/NetworkManager/"* ]] && return 0
    [[ "${line}" == *"/etc/resolv.conf"* ]] && return 0
    return 1
}

check_audit_line_watch() {
    local line="$1"
    local key=""
    check_audit_line_moving "${line}" && return 1
    for key in identity sudoers ssh-config ufw-config w-config; do
        grep -Eq "(^|[[:space:]])key=\"?${key}\"?([[:space:]]|$)" <<<"${line}" && return 0
    done
    return 1
}

check_audit_line_keep() {
    local line="$1"
    check_audit_line_own "${line}" && return 1
    check_audit_line_rule "${line}" && return 1
    check_audit_line_change "${line}" && return 0
    check_audit_line_exec "${line}" && return 0
    check_audit_line_anom "${line}" && return 0
    check_audit_line_watch "${line}"
}

read_audit_serial() {
    local found=""
    found="$(grep -Eo 'msg=audit\([^)]*:[0-9]+\)' <<<"$1" || true)"
    found="${found##*:}"
    printf '%s\n' "${found%\)}"
}

check_audit_line_path() {
    grep -Eq '(^|[[:space:]])type=PATH([[:space:]]|$)' <<<"$1" && return 0
    return 1
}

# A vanished temporary file is an Auditd error. The stamp stays.
fail_audit_missing() {
    audit_temps_held=0
    printf '%s\n' "$(get_text watchdog.audit-temporary-absent)" >"${LOG_FILE}"
    log_alert "$(get_text watchdog.audit-temporary-absent)"
    exit 0
}

require_audit_file() {
    local path="$1"
    [[ -n "${path}" && -f "${path}" ]] && return 0
    fail_audit_missing
}

require_audit_temps() {
    require_audit_file "${found}"
    require_audit_file "${extra}"
    require_audit_file "${kept}"
    require_audit_file "${serials}"
}

# A subshell EXIT must not delete the files while classification still runs.
remove_audit_temps() {
    [[ "${audit_temps_held:-0}" == "1" ]] && return 0
    rm -f -- "${found:-}" "${extra:-}" "${kept:-}" "${serials:-}"
}

collect_audit_serials() {
    local line=""
    local serial=""
    require_audit_file "${found}"
    require_audit_file "${serials}"
    : >"${serials}"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        check_audit_line_keep "${line}" || continue
        serial="$(read_audit_serial "${line}")"
        if [[ -n "${serial}" ]]; then
            printf '%s\n' "${serial}" >>"${serials}"
        fi
    done <"${found}"
}

check_audit_serial_kept() {
    require_audit_file "${serials}"
    [[ -s "${serials}" ]] || return 1
    grep -Fxq -- "$1" "${serials}"
}

collect_audit_hits() {
    local line=""
    local serial=""
    require_audit_file "${found}"
    require_audit_file "${kept}"
    collect_audit_serials
    : >"${kept}"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        if check_audit_line_keep "${line}"; then
            printf '%s\n' "${line}" >>"${kept}"
            continue
        fi
        serial="$(read_audit_serial "${line}")"
        if [[ -n "${serial}" ]] && check_audit_line_path "${line}" && check_audit_serial_kept "${serial}"; then
            printf '%s\n' "${line}" >>"${kept}"
        fi
    done <"${found}"
}

check_audit_kept_exec() {
    grep -E '(^|[[:space:]])type=(SYSCALL|EXECVE)([[:space:]]|$)' "${kept}" \
        | grep -Eq '(^|[[:space:]])key="?exec-tmp"?([[:space:]]|$)'
}

invoke_ausearch() {
    local dest="$1"
    shift
    if ! command -v timeout >/dev/null 2>&1; then
        printf '%s\n' "timeout absent" >"${dest}"
        return 124
    fi
    if declare -F run_limited >/dev/null 2>&1; then
        run_limited timeout --signal=TERM --kill-after=10 120 "$@" >"${dest}" 2>&1
        return $?
    fi
    timeout --signal=TERM --kill-after=10 120 "$@" >"${dest}" 2>&1
}

# The stored stamp keeps a four-digit year. The call splits date and time.
read_audit_start() {
    local start="$1"
    AUDIT_DAY="${start%% *}"
    AUDIT_CLOCK="${start#* }"
}

# A refused four-digit date is retried with the two-digit year.
short_audit_day() {
    local day="$1"
    if [[ "${day}" =~ ^([0-9]{2}/[0-9]{2}/)[0-9]{2}([0-9]{2})$ ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
        return 0
    fi
    printf '%s\n' "${day}"
}

check_audit_date_reject() {
    [[ -f "$1" ]] || return 1
    grep -Eq 'Invalid start date|Error parsing start date|Invalid start time' "$1"
}

invoke_audit_search() {
    local dest="$1"
    local bin="$2"
    local start="$3"
    local status=0
    local short=""
    shift 3
    read_audit_start "${start}"
    invoke_ausearch "${dest}" "${bin}" "$@" -ts "${AUDIT_DAY}" "${AUDIT_CLOCK}" -i
    status=$?
    require_audit_file "${dest}"
    if [[ "${status}" -ne 0 ]] && check_audit_date_reject "${dest}"; then
        short="$(short_audit_day "${AUDIT_DAY}")"
        if [[ "${short}" != "${AUDIT_DAY}" ]]; then
            invoke_ausearch "${dest}" "${bin}" "$@" -ts "${short}" "${AUDIT_CLOCK}" -i
            status=$?
            require_audit_file "${dest}"
        fi
    fi
    return "${status}"
}

# Code 1 with no event line is empty only when the text is a no-match notice.
check_ausearch_blank() {
    local file="$1"
    local line=""
    [[ -f "${file}" ]] || return 1
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        [[ "${line}" == *"no match"* || "${line}" == *"<no matches>"* ]] && continue
        return 1
    done <"${file}"
    return 0
}

check_ausearch_error() {
    local status="$1"
    local file="$2"
    [[ "${status}" -eq 10 || "${status}" -eq 11 || "${status}" -eq 12 ]] && return 0
    [[ "${status}" -eq 1 ]] || return 1
    grep -q 'type=' "${file}" && return 1
    check_ausearch_blank "${file}" && return 1
    return 0
}

fail_audit_read() {
    local status="$1"
    local file="$2"
    require_audit_file "${file}"
    cat "${file}" >"${LOG_FILE}"
    printf 'ausearch rc=%s\n' "${status}" >>"${LOG_FILE}"
    log_alert "$(get_text watchdog.ausearch-error-rc "${status}")"
    audit_temps_held=0
    exit 0
}

# A timeout is an Auditd error. A missing file never reaches grep.
check_audit_search_end() {
    local status="$1"
    local file="$2"
    require_audit_file "${file}"
    if [[ "${status}" -eq 124 ]]; then
        fail_audit_read "${status}" "${file}"
    fi
    if [[ "${status}" -ge 128 ]]; then
        cat "${file}" >"${LOG_FILE}"
        log_alert "$(get_crash_sentence "audit" "${status}")"
        audit_temps_held=0
        exit 0
    fi
    if check_ausearch_error "${status}" "${file}"; then
        fail_audit_read "${status}" "${file}"
    fi
}

read_audit_window() {
    local bin="$1"
    local start="$2"
    local status=0
    set +e
    invoke_audit_search "${found}" "${bin}" "${start}" -k exec-tmp
    status=$?
    set -e
    check_audit_search_end "${status}" "${found}"
    set +e
    invoke_audit_search "${extra}" "${bin}" "${start}"
    status=$?
    set -e
    check_audit_search_end "${status}" "${extra}"
    require_audit_file "${found}"
    require_audit_file "${extra}"
    cat "${extra}" >>"${found}"
}

finish_audit_window() {
    require_audit_temps
    collect_audit_hits
    require_audit_file "${kept}"
    record_audit_stamp
    if check_audit_kept_exec; then
        cat "${kept}" >>"${LOG_FILE}"
        log_alert "$(get_text watchdog.execution-since-a-directory-temporary)"
        return 0
    fi
    if [[ -s "${kept}" ]]; then
        cat "${kept}" >>"${LOG_FILE}"
        log_alert "$(get_text log.events-of-audit-abnormal-ausearch)"
        return 0
    fi
    printf '%s\n' "$(get_text watchdog.no-execution-temporary)"
}

auditd_scan_run_01_get() {
    set -euo pipefail
    HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -r "${HERE}/watchdog.conf" ]]; then
        # shellcheck disable=SC1091
        source "${HERE}/watchdog.conf"
    fi
    if [[ -z "${BASE:-}" && -z "${CONFIG_BASE_DIRECTORY:-}" && -n "${CONFIG_BASE_DIRECTORY+x}" ]]; then
        exit 0
    fi
    # shellcheck disable=SC1091
    source "${HERE}/common.sh"
    if [[ -z "${BASE:-}" ]]; then
        BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
    fi
    STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
    LOG_DIR="${LOG_DIR:-${BASE}/log/watch}"
    ALERT_DIR="${ALERT_DIR:-${BASE}/log/alert}"
    mkdir -p -- "${LOG_DIR}" "${ALERT_DIR}"
    LOG_FILE="${LOG_DIR}/${STAMP}-auditd.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-auditd.txt"
    MODULE_NAME="Auditd"
    if declare -F get_watchdog_runtime_file >/dev/null 2>&1; then
        stamp="$(get_watchdog_runtime_file "${BASE}" behavior.stamp)"
    else
        stamp="${BASE}/cron/behavior.stamp"
    fi
    ausearch_bin="$(read_ausearch_bin || true)"
}

auditd_scan_run_02_get() {
    if [[ -z "${ausearch_bin}" ]]; then
        printf '%s\n' "$(get_text watchdog.ausearch-absent)"
        exit 0
    fi
    if [[ ! -s "${stamp}" ]] || ! grep -Eq '^[0-9]{2}/[0-9]{2}/[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2}$' "${stamp}"; then
        record_audit_stamp
        printf '%s\n' "$(get_text watchdog.initial-rep-re-written)"
        exit 0
    fi
    found="$(mktemp)"
    extra="$(mktemp)"
    kept="$(mktemp)"
    serials="$(mktemp)"
    audit_temps_held=1
    trap 'remove_audit_temps' EXIT
    start="$(head -n 1 "${stamp}")"
    read_audit_window "${ausearch_bin}" "${start}"
    finish_audit_window
    audit_temps_held=0
    exit 0
}

auditd_scan_run() {
    auditd_scan_run_01_get "$@"
    auditd_scan_run_02_get "$@"
}

auditd_scan_run "$@"

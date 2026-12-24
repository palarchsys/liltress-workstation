#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-auditd.sh
# Updated at : 2026-12-24
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Alert on a temporary execution or an abnormal audit event.
# Note       : Events from the product cron tree are left out.
# Note       : A signal keeps the stamp so the next pass rereads the window.
# Note       : The stamp stays month/day/year. ausearch receives the date and the time apart.
# Note       : A PATH record of a kept event stays, so the alert can name the file.
# Note       : Each ausearch call is bounded. A timeout keeps the stamp.
# Note       : ausearch reads the audit logs. Standard input stays closed.
# Note       : Classification runs in Python. A clean pass still writes the watch log.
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
}

# A subshell EXIT must not delete the files while classification still runs.
remove_audit_temps() {
    [[ "${audit_temps_held:-0}" == "1" ]] && return 0
    rm -f -- "${found:-}" "${extra:-}" "${kept:-}"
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
        run_limited timeout --signal=TERM --kill-after=10 120 "$@" >"${dest}" 2>&1 </dev/null
        return $?
    fi
    timeout --signal=TERM --kill-after=10 120 "$@" >"${dest}" 2>&1 </dev/null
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
    invoke_ausearch "${dest}" "${bin}" --input-logs "$@" -ts "${AUDIT_DAY}" "${AUDIT_CLOCK}" -i
    status=$?
    require_audit_file "${dest}"
    if [[ "${status}" -ne 0 ]] && check_audit_date_reject "${dest}"; then
        short="$(short_audit_day "${AUDIT_DAY}")"
        if [[ "${short}" != "${AUDIT_DAY}" ]]; then
            invoke_ausearch "${dest}" "${bin}" --input-logs "$@" -ts "${short}" "${AUDIT_CLOCK}" -i
            status=$?
            require_audit_file "${dest}"
        fi
    fi
    return "${status}"
}

# Code 1 is empty only when ausearch printed a no-match notice.
check_ausearch_blank() {
    local file="$1"
    local line=""
    local seen=0
    [[ -f "${file}" ]] || return 1
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        [[ "${line}" == *"no match"* || "${line}" == *"<no matches>"* ]] || return 1
        seen=1
    done <"${file}"
    [[ "${seen}" -eq 1 ]]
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

# A blank search stays out. Event lines join the window.
append_audit_search() {
    require_audit_file "${extra}"
    require_audit_file "${found}"
    if grep -q 'type=' "${extra}"; then
        cat "${extra}" >>"${found}"
    fi
}

collect_audit_keys() {
    local bin="$1"
    local start="$2"
    local key=""
    local status=0
    for key in exec-tmp identity sudoers ssh-config ufw-config w-config \
        crowdsec-config nginx-config wireguard-config; do
        set +e
        invoke_audit_search "${extra}" "${bin}" "${start}" -k "${key}"
        status=$?
        set -e
        check_audit_search_end "${status}" "${extra}"
        append_audit_search
    done
}

collect_audit_types() {
    local bin="$1"
    local start="$2"
    local status=0
    local types=""
    types="CONFIG_CHANGE,USER_LOGIN,USER_AUTH"
    types+=",ANOM_PROMISCUOUS,ANOM_ABEND,ANOM_LINK,ANOM_CREAT"
    types+=",ANOM_LOGIN_FAILURES,ANOM_LOGIN_TIME,ANOM_LOGIN_SESSIONS"
    types+=",ANOM_LOGIN_ACCT,ANOM_LOGIN_LOCATION,ANOM_MAX_DAC,ANOM_MAX_MAC"
    types+=",ANOM_AMTU_FAIL,ANOM_RBAC_FAIL,ANOM_RBAC_INTEGRITY_FAIL"
    types+=",ANOM_CRYPTO_FAIL,ANOM_ACCESS_FS,ANOM_EXEC,ANOM_MK_EXEC"
    types+=",ANOM_ADD_ACCT,ANOM_DEL_ACCT,ANOM_MOD_ACCT,ANOM_ROOT_TRANS"
    types+=",ANOM_LOGIN_SERVICE,ANOM_LOGIN_ROOT,ANOM_ORIGIN_FAILURES,ANOM_SESSION"
    set +e
    invoke_audit_search "${extra}" "${bin}" "${start}" -m "${types}"
    status=$?
    set -e
    check_audit_search_end "${status}" "${extra}"
    append_audit_search
}

read_audit_window() {
    local bin="$1"
    local start="$2"
    : >"${found}"
    collect_audit_keys "${bin}" "${start}"
    collect_audit_types "${bin}" "${start}"
}

check_audit_python_file() {
    [[ -n "$1" && -f "$1" ]]
}

# The installed tree keeps Python under the product root.
locate_audit_python() {
    local directory="${HERE}"
    local hops=0
    local candidate=""
    for candidate in \
        "${BASE:-}/python/scan/audit-window.py" \
        "${CONFIG_BASE_DIRECTORY:-}/python/scan/audit-window.py" \
        "${INSTALL_DIRECTORY:-}/python/scan/audit-window.py" \
        "${PRODUCT_ROOT:-}/python/scan/audit-window.py" \
        "${HERE}/../../../python/scan/audit-window.py"; do
        if check_audit_python_file "${candidate}"; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    while [[ "${hops}" -lt 16 && "${directory}" != "/" ]]; do
        candidate="${directory}/python/scan/audit-window.py"
        if check_audit_python_file "${candidate}"; then
            printf '%s\n' "${candidate}"
            return 0
        fi
        candidate="${directory}/share/python/scan/audit-window.py"
        if check_audit_python_file "${candidate}"; then
            printf '%s\n' "${candidate}"
            return 0
        fi
        directory="$(dirname -- "${directory}")"
        hops=$((hops + 1))
    done
    return 1
}

fail_audit_classify() {
    printf '%s\n' "$(get_text watchdog.audit-classify-absent)" >"${LOG_FILE}"
    log_alert "$(get_text watchdog.audit-classify-absent)"
    audit_temps_held=0
    exit 0
}

classify_audit_window() {
    local python_file=""
    local status=0
    require_audit_temps
    python_file="$(locate_audit_python || true)"
    if [[ -z "${python_file}" ]] || ! command -v python3 >/dev/null 2>&1; then
        fail_audit_classify
    fi
    set +e
    python3 "${python_file}" "${BASE}" "${found}" "${kept}"
    status=$?
    set -e
    if [[ "${status}" -ne 0 ]]; then
        fail_audit_classify
    fi
    require_audit_file "${kept}"
}

finish_audit_window() {
    require_audit_temps
    classify_audit_window
    require_audit_file "${kept}"
    if check_audit_kept_exec; then
        cat "${kept}" >>"${LOG_FILE}"
        log_alert "$(get_text watchdog.execution-since-a-directory-temporary)"
        record_audit_stamp
        return 0
    fi
    if [[ -s "${kept}" ]]; then
        cat "${kept}" >>"${LOG_FILE}"
        log_alert "$(get_text log.events-of-audit-abnormal-ausearch)"
        record_audit_stamp
        return 0
    fi
    printf '%s\n' "$(get_text watchdog.no-execution-temporary)" | tee -a "${LOG_FILE}"
    record_audit_stamp
}

# A pass timeout is an Auditd error. The stamp stays.
fail_audit_pass() {
    printf '%s\n' "timeout" >"${LOG_FILE}"
    printf 'ausearch rc=124\n' >>"${LOG_FILE}"
    log_alert "$(get_text watchdog.ausearch-error-rc 124)"
    audit_temps_held=0
    exit 0
}

bound_audit_pass() {
    local status=0
    local timer=""
    if [[ -x /usr/bin/timeout ]]; then
        timer="/usr/bin/timeout"
    elif command -v timeout >/dev/null 2>&1; then
        timer="$(command -v timeout)"
    else
        fail_audit_pass
    fi
    export BASE STAMP LOG_DIR ALERT_DIR LOG_FILE ALERT_FILE MODULE_NAME stamp
    set +e
    AUDITD_SCAN_INNER=1 "${timer}" --signal=TERM --kill-after=10 300 \
        bash "${HERE}/scan-auditd.sh" "$@"
    status=$?
    set -e
    if [[ "${status}" -eq 124 || "${status}" -eq 137 ]]; then
        fail_audit_pass
    fi
    exit "${status}"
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
    audit_temps_held=1
    trap 'remove_audit_temps; finish_command_frame' EXIT
    start="$(head -n 1 "${stamp}")"
    read_audit_window "${ausearch_bin}" "${start}"
    finish_audit_window
    audit_temps_held=0
    exit 0
}

auditd_scan_run() {
    auditd_scan_run_01_get "$@"
    if [[ "${AUDITD_SCAN_INNER:-}" != "1" ]]; then
        bound_audit_pass "$@"
    fi
    auditd_scan_run_02_get "$@"
}

auditd_scan_run "$@"

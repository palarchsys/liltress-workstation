#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-debsums.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Record package checksum changes on this host.
# Note       : A crashed tool still keeps the partial log.
# Note       : The tool code is written into the pass journal.
# Note       : After a repair, the journal keeps the fresh code only when it is still non-zero.
# Note       : A restored sum is announced only when that fresh code is zero.
# Note       : Code 2 with no remaining finding after the filter is recorded as a clean recheck.
# Note       : The first pass records that clean code before the journal keeps a return line.
# Note       : The refresh temporary file stays under the scan run directory.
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

get_debsums_temp() {
    local run_directory=""
    run_directory="$(read_scan_run_directory)"
    if ! install -d -m 755 "${run_directory}" 2>/dev/null; then
        run_directory="${BASE}/cron"
        mkdir -p -- "${run_directory}"
    fi
    mktemp -p "${run_directory}"
}

apply_debsums_filter() {
    local log="$1"
    if [[ "${HOST_MODE}" == "server" ]]; then
        python3 "$(locate_python_directory)/scan/debsums-filter.py" server "${log}" "${BASE}"
    else
        python3 "$(locate_python_directory)/scan/debsums-filter.py" workstation "${log}" "${IGNORE}" "${IGNORE_OLD}" "${BASE}"
    fi
}

write_debsums_code() {
    local code="$1"
    [[ "${code}" -ne 0 ]] || return 0
    printf 'debsums rc=%s\n' "${code}" >>"${LOG_FILE}"
}

clear_debsums_code() {
    local log="$1"
    local kept=""
    [[ -f "${log}" ]] || return 0
    kept="$(grep -Ev '^debsums rc=[0-9]+$' "${log}" || true)"
    printf '%s\n' "${kept}" >"${log}"
}

# Code 2 means a changed or missing file. After the filter, none left is a clean recheck.
set_debsums_fresh_code() {
    local code="$1"
    local extra="$2"
    if [[ "${code}" -eq 2 ]] && ! printf '%s\n' "${extra}" | grep -Eq '(changed|missing) file /'; then
        if ! printf '%s\n' "${extra}" | grep -Eq '(^|[^[:alnum:]])REPLACED([^[:alnum:]]|$)'; then
            printf '0'
            return 0
        fi
    fi
    printf '%s' "${code}"
}

refresh_debsums_log() {
    local fresh_log="" extra="" code=0
    clear_debsums_code "${LOG_FILE}"
    fresh_log="$(get_debsums_temp)"
    set +e
    debsums -s >"${fresh_log}" 2>&1
    code=$?
    set -e
    apply_debsums_filter "${fresh_log}"
    extra="$(cat "${fresh_log}" || true)"
    rm -f "${fresh_log}"
    if [[ -n "${extra}" ]]; then
        printf '%s\n' "${extra}" >>"${LOG_FILE}"
    fi
    code="$(set_debsums_fresh_code "${code}" "${extra}")"
    write_debsums_code "${code}"
    printf '%s' "${code}"
}

check_debsums_review() {
    local code="$1"
    [[ "${code}" -eq 1 || "${code}" -eq 3 || "${code}" -eq 255 ]] && return 0
    grep -Eq '(^|[^[:alnum:]])REPLACED([^[:alnum:]]|$)' "${LOG_FILE}"
}

check_debsums_reset() {
    local code="$1"
    grep -Eq '(^|[^[:alnum:]])REPLACED([^[:alnum:]]|$)' "${LOG_FILE}" && return 1
    [[ "${code}" -eq 1 || "${code}" -eq 255 ]] && return 1
    grep -Eq '(changed|missing) file /' "${LOG_FILE}"
}

check_debsums_restored() {
    local summary="$1"
    local code="$2"
    [[ -n "${summary}" && "${code}" -eq 0 ]]
}

# Repair runs only when the catalog names reinstall immediate.
check_debsums_repair() {
    local code="$1"
    check_debsums_reset "${code}" || return 1
    check_watchdog_immediate debsums reinstall
}

finish_debsums_scan() {
    local code="$1"
    local summary=""
    if check_debsums_repair "${code}"; then
        summary="$(reset_debsums_log "${LOG_FILE}")"
        code="$(refresh_debsums_log)"
    fi
    if check_debsums_review "${code}"; then
        log_alert "$(get_text watchdog.debsums-error-rc "${code}")"
        return 0
    fi
    if check_debsums_restored "${summary}" "${code}"; then
        log_alert "${summary}"
        return 0
    fi
    if [[ -s "${LOG_FILE}" ]] && grep -Eq '(changed|missing) file /' "${LOG_FILE}"; then
        # Code 2 is a changed or missing file, not a tool error.
        if [[ "${code}" -eq 2 ]]; then
            log_alert "$(grep -E '(changed|missing) file /' "${LOG_FILE}" | head -n 1)"
            return 0
        fi
        log_alert "$(get_text watchdog.debsums-error-rc "${code}")"
        return 0
    fi
    if [[ "${code}" -ne 0 ]]; then
        log_alert "$(get_text watchdog.debsums-error-rc "${code}")"
        return 0
    fi
    log_pass "debsums OK"
}

set -euo pipefail
# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/common.sh"
LOG_FILE="${LOG_DIR}/${STAMP}-debsums.log"
ALERT_FILE="${ALERT_DIR}/${STAMP}-debsums.txt"
IGNORE="${BASE}/config/service/debsums/debsums-extra.list"
IGNORE_OLD="${BASE}/config/service/debsums/extra.list"
if ! command -v debsums >/dev/null; then
    log_pass "$(get_text watchdog.debsums-absent-skip)"
    exit 0
fi
read_host_mode
set +e
debsums -s >"${LOG_FILE}" 2>&1
rc=$?
set -e
crashed=0
if [[ "${rc}" -ge 128 ]]; then
    log_alert "$(get_crash_sentence "debsums" "${rc}")"
    crashed=1
fi
apply_debsums_filter "${LOG_FILE}"
extra="$(cat "${LOG_FILE}" || true)"
rc="$(set_debsums_fresh_code "${rc}" "${extra}")"
write_debsums_code "${rc}"
if [[ "${crashed}" -eq 0 ]]; then
    finish_debsums_scan "${rc}"
fi
exit 0

#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/clamav-event.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Raise an alert when an on-access virus event arrives.
# Note       : The alert body keeps the detection, quarantine, process, and isolate lines.
# Note       : The full journal stays in the access archive.
# -----------------------------------------------------------------------------


read_logger_tag() {
    local tag="${BASE:-liltress}"
    tag="${tag##*/}"
    if [[ -z "${tag}" ]]; then
        tag="liltress"
    fi
    printf '%s\n' "${tag}"
}

# Access directories stay closed after the on-access mkdir.
set_access_directory_modes() {
    local directory=""
    for directory in "$@"; do
        [[ -d "${directory}" ]] || continue
        chmod 750 "${directory}"
        chown root:root "${directory}" 2>/dev/null || true
    done
}

clamav_event_watchdog_run_01_run() {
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
    file="${CLAM_VIRUSEVENT_FILENAME:-inconnu}"
    virus="${CLAM_VIRUSEVENT_VIRUSNAME:-inconnu}"
    base="$(basename -- "${file}")"
}

clamav_event_watchdog_run_02_locate() {
    local candidate=""
    for candidate in \
        "${PRODUCT_ROOT:-}/python" \
        "${BASE:-}/python" \
        "${INSTALL_DIRECTORY:-}/python" \
        "${INSTALL_DIRECTORY:-}/../share/python" \
        "${HERE}/../../../python" \
        "${HERE}/../../../../share/python"; do
        if [[ -n "${candidate}" && -f "${candidate}/chain/report.py" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

clamav_event_watchdog_run_02_report() {
    local python_dir="" template=""
    python_dir="$(clamav_event_watchdog_run_02_locate)" || return 0
    python3 "${python_dir}/chain/report.py" "${report_dir}" "" || return 0
    template="${HERE}/../../../template/mail-chain.html"
    [[ -f "${template}" ]] || template="${HERE}/../../../../share/template/mail-chain.html"
    [[ -f "${template}" ]] || return 0
    python3 "${python_dir}/alert/access.py" "${report_dir}" "${template}" || return 0
}

clamav_event_watchdog_run_02_lock() {
    [[ -n "${base}" && "${base}" != "/" ]] || base="inconnu"
    case "${base}" in
        .clamav-quarantine-lock.*) exit 0 ;;
    esac
    LOG_FILE="${LOG_DIR}/${STAMP}-clamav-onaccess.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-clamav-onaccess.txt"
    MODULE_NAME="Clamav"
    export LOG_FILE ALERT_FILE MODULE_NAME BASE
    export CLAMAV_EVENT_FILE="${file}"
    export CLAMAV_EVENT_VIRUS="${virus}"
    export CLAMAV_EVENT_KIND=onaccess
    export CLAMAV_EVENT_MAIL=1
    export CLAMAV_RESPONSE_STAMP="${STAMP}"
    response="${BASE}/service/cron/watchdogs/clamav-response.sh"
    if [[ ! -x "${response}" ]]; then
        response="${HERE}/clamav-response.sh"
    fi
    bash "${response}" || true
    if [[ -f "${LOG_DIR}/${STAMP}-clamav-response.path" ]]; then
        CLAMAV_QUARANTINE="$(cat "${LOG_DIR}/${STAMP}-clamav-response.path")"
        export CLAMAV_QUARANTINE
    fi
    report_dir="${BASE}/log/access/${STAMP}"
    mkdir -p -- "${report_dir}/raw"
    set_access_directory_modes "${BASE}/log/access" "${report_dir}"
    printf 'virus=%s\nfile=%s\nquarantine=%s\n' "${virus}" "${file}" "${CLAMAV_QUARANTINE:-}" \
        >"${report_dir}/raw/clamav-access.log"
    if [[ -f "${LOG_FILE}" ]]; then
        cat "${LOG_FILE}" >>"${report_dir}/raw/clamav-access.log"
    fi
    clamav_event_watchdog_run_02_report
    arm_crash_mail "ClamAV accès"
    logger -t "$(read_logger_tag)" -p auth.warning "ClamAV ${virus} origine=${file} quarantaine=${CLAMAV_QUARANTINE:-inconnue}"
    log_alert "$(get_text watchdog.clamav-in "${virus}" "${file}")"
}

clamav_event_watchdog_run() {
    clamav_event_watchdog_run_01_run "$@"
    clamav_event_watchdog_run_02_lock "$@"
}

clamav_event_watchdog_run "$@"

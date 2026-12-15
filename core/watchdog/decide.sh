#!/usr/bin/env bash
# =============================================================================
# File       : core/watchdog/decide.sh
# Updated at : 2026-12-14
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Classify one watchdog phase as clean, false positive, or real.
# Note       : A hold class stays real unless the path was repaired or is listed in alert-exclude.list.
# Note       : An added product timer link under timers.target.wants is explained.
# -----------------------------------------------------------------------------


# The fragment is rendered from config/security_target. The shared list is not read.
read_watchdog_exclude() {
    local candidate=""
    for candidate in \
        "${BASE:-}/config/service/alert/alert-exclude.list" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/alert/alert-exclude.list"; do
        if [[ -f "${candidate}" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
}

# Return 0 when a malware journal belongs to this phase.
pass_malware_log() {
    case "$1" in
        clamav-* | *-clamav.log | *-clamav-onaccess.log | *-clamav-response.log | *-clamav-response.path | chkrootkit-* | *-chkrootkit.log | rkhunter-* | *-rkhunter.log | *-rkhunter-refresh.log | crash-clamav* | crash-chkrootkit* | crash-rkhunter*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# Return 0 when an integrity journal belongs to this phase.
pass_integrity_log() {
    case "$1" in
        debsums-* | *-debsums.log | auditd-* | *-auditd.log | aide-* | *-aide.log | rkhunter-* | *-rkhunter.log | *-rkhunter-refresh.log | chkrootkit-* | *-chkrootkit.log | integrity-* | *-integrity.log | fingerprint-* | *-fingerprint.log | crash-debsums* | crash-auditd* | crash-aide* | crash-rkhunter* | crash-chkrootkit*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# Return 0 when an evergreen journal belongs to this phase.
pass_evergreen_log() {
    case "$1" in
        clamav-* | *-clamav.log | *-clamav-onaccess.log | *-clamav-response.log | crowdsec-* | *-crowdsec.log | fail2ban-* | *-fail2ban.log | ufw-* | *-ufw.log | crash-clamav* | crash-crowdsec* | crash-fail2ban*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# Return 0 when this journal belongs to the phase.
pass_watchdog_log() {
    local name="$1"
    local phase="$2"
    case "${name}" in
        alert-*.zip | watchdog-chain.lock | watchdog-chain.stamp) return 1 ;;
    esac
    case "${phase}" in
        malware) pass_malware_log "${name}" ;;
        integrity) pass_integrity_log "${name}" ;;
        evergreen) pass_evergreen_log "${name}" ;;
        *) return 0 ;;
    esac
}

# A journal outside this phase is left in place.
copy_watchdog_log() {
    local path="$1"
    local dest_directory="$2"
    local phase="$3"
    local name=""
    [[ -n "${path}" && -f "${path}" ]] || return 1
    name="$(basename -- "${path}")"
    pass_watchdog_log "${name}" "${phase}" || return 1
    cp -f -- "${path}" "${dest_directory}/${name}" 2>/dev/null || true
}

collect_watchdog_logs() {
    local source_directory="$1"
    local dest_directory="$2"
    local since="$3"
    local phase="${4:-}"
    local path=""
    mkdir -p "${dest_directory}"
    [[ -d "${source_directory}" ]] || return 0
    while IFS= read -r path; do
        copy_watchdog_log "${path}" "${dest_directory}" "${phase}" || continue
    done < <(find "${source_directory}" -maxdepth 1 -type f -newermt "@${since}" -print 2>/dev/null || true)
}

check_watchdog_phase() {
    local phase="$1"
    local log_directory="$2"
    local since="$3"
    local repair_file="$4"
    local state_directory="$5"
    local catalog here excludes="" apt_history dpkg_log
    here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    catalog="${here}/alert-advice.txt"
    apt_history="${6:-/var/log/apt/history.log}"
    dpkg_log="${7:-/var/log/dpkg.log}"
    mkdir -p "${state_directory}"
    excludes="$(read_watchdog_exclude | awk 'NR > 1 { printf ":" } { printf "%s", $0 }')"
    WATCHDOG_STATUS="$(
        WATCHDOG_EXCLUDES="${excludes}" \
            python3 "${here}/../../python/alert/decide.py" "${phase}" "${log_directory}" "${since}" "${repair_file}" "${catalog}" "${apt_history}" "${dpkg_log}" "${state_directory}"
    )" || WATCHDOG_STATUS="real"
    export WATCHDOG_STATUS
    printf '%s\n' "${WATCHDOG_STATUS}"
}

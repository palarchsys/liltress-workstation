#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-scanner.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read ClamAV and the distribution scan timers.
# Note       : Read-only. No scan is started.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# systemctl exits 1 for a missing unit. An empty answer is the same state.
strip_posture_state() {
    local state="$1"
    state="${state%%$'\n'*}"
    if [[ -z "${state}" ]]; then
        printf '%s' "not-found"
        return 0
    fi
    printf '%s' "${state}"
}

# The chain reads events from a daemon that is already running.
check_posture_clamav() {
    local state=""
    local status="fail"
    state="$(systemctl is-active clamav-daemon 2>/dev/null || true)"
    state="$(strip_posture_state "${state}")"
    if [[ "${state}" == "active" ]]; then
        status="pass"
    fi
    write_posture_case "clamav" "posture.why.clamav" "posture.how.clamav" "${state}" "${status}" "posture.fix.clamav"
}

# On-access on / covers the whole disk. A missing file cannot do that.
check_posture_onaccess() {
    local conf="/etc/clamav/clamd.conf"
    local result="absent"
    local status="pass"
    if [[ -f "${conf}" ]]; then
        result="OnAccessIncludePath / absent"
        if grep -qxF 'OnAccessIncludePath /' -- "${conf}"; then
            result="OnAccessIncludePath /"
            status="fail"
        fi
    fi
    write_posture_case "onaccess" "posture.why.onaccess" "posture.how.onaccess" "${result}" "${status}" "posture.fix.onaccess"
}

# masked, disabled, and not-found cannot start a second distribution scan.
check_posture_timer_state() {
    local state="$1"
    case "${state}" in
        masked | disabled | not-found) return 0 ;;
        *) return 1 ;;
    esac
}

# One enabled stock timer is enough to fail the case.
check_posture_distro_timers() {
    local aide_state=""
    local rootkit_state=""
    local result=""
    local status="pass"
    aide_state="$(systemctl is-enabled dailyaidecheck.timer 2>/dev/null || true)"
    aide_state="$(strip_posture_state "${aide_state}")"
    rootkit_state="$(systemctl is-enabled chkrootkit.timer 2>/dev/null || true)"
    rootkit_state="$(strip_posture_state "${rootkit_state}")"
    if ! check_posture_timer_state "${aide_state}" \
        || ! check_posture_timer_state "${rootkit_state}"; then
        status="fail"
    fi
    result="dailyaidecheck.timer=${aide_state} chkrootkit.timer=${rootkit_state}"
    write_posture_case "distro-timers" "posture.why.distro-timers" "posture.how.distro-timers" "${result}" "${status}" "posture.fix.distro-timers"
}

# Continuous watch is a second unit beside the daemon.
check_posture_clamonacc() {
    local result="inactive" status="fail"
    if systemctl is-active --quiet clamav-clamonacc.service 2>/dev/null \
        || systemctl is-active --quiet clamonacc.service 2>/dev/null; then
        result="active"
        status="pass"
    fi
    write_posture_case "clamonacc" "posture.why.clamonacc" "posture.how.clamonacc" "${result}" "${status}" "posture.fix.clamonacc"
}

# The workstation watches tmp, var-tmp and usr-local, never the root or all of home.
check_posture_onaccess_paths() {
    local conf="/etc/clamav/clamd.conf" result="absent" status="fail"
    if ! check_workstation; then
        write_posture_case "onaccess-paths" "posture.why.onaccess-paths" "posture.how.onaccess-paths" "server" "pass" "posture.fix.onaccess-paths"
        return 0
    fi
    if [[ -f "${conf}" ]] \
        && grep -qxF 'OnAccessIncludePath /tmp' "${conf}" \
        && grep -qxF 'OnAccessIncludePath /var/tmp' "${conf}" \
        && grep -qxF 'OnAccessIncludePath /usr/local' "${conf}" \
        && ! grep -qxF 'OnAccessIncludePath /' "${conf}" \
        && ! grep -qxF 'OnAccessIncludePath /home' "${conf}"; then
        result="tmp var-tmp usr-local"
        status="pass"
    fi
    write_posture_case "onaccess-paths" "posture.why.onaccess-paths" "posture.how.onaccess-paths" "${result}" "${status}" "posture.fix.onaccess-paths"
}

run_posture_scanner() {
    check_posture_clamav
    check_posture_clamonacc
    check_posture_onaccess
    check_posture_onaccess_paths
    check_posture_distro_timers
}

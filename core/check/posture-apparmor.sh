#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-apparmor.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read AppArmor and the user-namespace restriction.
# Note       : Read-only. unshare carries no payload.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# Only an explicit zero fails this read.
# A missing key is recorded as absent and still passes.
check_posture_userns_sysctl() {
    local status="pass"
    local result=""
    result="$(sysctl -n kernel.apparmor_restrict_unprivileged_userns 2>/dev/null)" \
        || result="absent"
    if [[ "${result}" == "0" ]]; then
        status="fail"
    fi
    write_posture_case "userns-sysctl" "posture.why.userns-sysctl" "posture.how.userns-sysctl" "${result}" "${status}" "posture.fix.userns-sysctl"
}

# Yama scope must be exactly 1. A missing key fails.
check_posture_ptrace() {
    local status="fail"
    local result=""
    result="$(sysctl -n kernel.yama.ptrace_scope 2>/dev/null)" \
        || result="absent"
    if [[ "${result}" == "1" ]]; then
        status="pass"
    fi
    write_posture_case "ptrace" "posture.why.ptrace" "posture.how.ptrace" "${result}" "${status}" "posture.fix.ptrace"
}

# Enabled is enough. Profile mode is not part of the decision.
check_posture_profiles() {
    local status="fail"
    local result="disabled"
    if ! command -v aa-status >/dev/null 2>&1; then
        result="absent"
    elif aa-status --enabled >/dev/null 2>&1; then
        status="pass"
        result="enabled"
    fi
    write_posture_case "profiles" "posture.why.profiles" "posture.how.profiles" "${result}" "${status}" "posture.fix.profiles"
}

# Presence of the extra profile package is the global enforce signal.
check_posture_aa_enforce() {
    local status="pass"
    local result="absent"
    if dpkg-query -W apparmor-profiles-extra >/dev/null 2>&1; then
        status="fail"
        result="installed"
    fi
    write_posture_case "aa-enforce" "posture.why.aa-enforce" "posture.how.aa-enforce" "${result}" "${status}" "posture.fix.aa-enforce"
}

# The first account at uid 1000 or above is the unprivileged subject.
read_posture_unshare_user() {
    local user_name=""
    [[ -r /etc/passwd ]] \
        || return 1
    user_name="$(awk -F: '$3 ~ /^[0-9]+$/ && $3 + 0 >= 1000 { print $1; exit }' /etc/passwd)"
    [[ -n "${user_name}" ]] \
        || return 1
    printf '%s' "${user_name}"
}

# Failure of this probe is a pass. true carries no payload.
# A missing account or runuser means the probe could not start.
check_posture_unshare() {
    local user_name=""
    local status="fail"
    local result="the probe could not start"
    user_name="$(read_posture_unshare_user)" \
        || user_name=""
    if [[ -n "${user_name}" ]] \
        && command -v runuser >/dev/null 2>&1; then
        if runuser -u "${user_name}" -- unshare --user --map-root-user true >/dev/null 2>&1; then
            result="allowed"
        else
            status="pass"
            result="denied"
        fi
    fi
    write_posture_case "unshare" "posture.why.unshare" "posture.how.unshare" "${result}" "${status}" "posture.fix.unshare"
}

# Disabling the clone flag is not how this product confines namespaces.
check_posture_userns_clone() {
    local result="" status="pass"
    result="$(sysctl -n kernel.unprivileged_userns_clone 2>/dev/null || true)"
    if [[ -z "${result}" ]]; then
        result="absent"
    elif [[ "${result}" == "0" ]]; then
        status="fail"
    fi
    write_posture_case "userns-clone" "posture.why.userns-clone" "posture.how.userns-clone" "${result}" "${status}" "posture.fix.userns-clone"
}

# Report order is the sysctl, the clone flag, ptrace, profiles, the package, then the probe.
run_posture_apparmor() {
    check_posture_userns_sysctl
    check_posture_userns_clone
    check_posture_ptrace
    check_posture_profiles
    check_posture_aa_enforce
    check_posture_unshare
}

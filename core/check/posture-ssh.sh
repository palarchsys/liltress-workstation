#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-ssh.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the installed sshd drop-ins and auth settings.
# Note       : Read-only.
# Note       : sshd is not restarted.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# The host reader prints one lowercase word. sshd -T is the fallback.
read_posture_sshd_setting() {
    local keyword="$1"
    if declare -F get_sshd_value >/dev/null 2>&1; then
        get_sshd_value "${keyword}" || true
        return 0
    fi
    sshd -T 2>/dev/null | awk -v key="${keyword}" 'tolower($1) == tolower(key) { print tolower($2); exit }' || true
}

# The prefix is 00 or 99. Only a regular file counts.
check_posture_dropin_prefix() {
    local prefix="$1"
    local path=""
    for path in /etc/ssh/sshd_config.d/"${prefix}"-*; do
        if [[ -f "${path}" ]]; then
            return 0
        fi
    done
    return 1
}

# The catalog keys are posture.why, posture.how, and posture.fix plus the case id.
write_posture_ssh_case() {
    local case_id="$1"
    local result_text="$2"
    local status="$3"
    write_posture_case "${case_id}" "posture.why.${case_id}" "posture.how.${case_id}" "${result_text}" "${status}" "posture.fix.${case_id}"
}

# A missing keyword is absent and does not pass.
check_posture_sshd_keyword() {
    local case_id="$1"
    local keyword="$2"
    local expected="$3"
    local value=""
    local status="fail"
    value="$(read_posture_sshd_setting "${keyword}")"
    if [[ -z "${value}" ]]; then
        value="absent"
    fi
    if [[ "${value}" == "${expected}" ]]; then
        status="pass"
    fi
    write_posture_ssh_case "${case_id}" "${value}" "${status}"
}

# One early file and one late file are the installed pair.
check_posture_dropins() {
    local early="absent"
    local late="absent"
    local status="fail"
    if check_posture_dropin_prefix "00"; then
        early="present"
    fi
    if check_posture_dropin_prefix "99"; then
        late="present"
    fi
    if [[ "${early}" == "present" && "${late}" == "present" ]]; then
        status="pass"
    fi
    write_posture_ssh_case "dropins" "00 ${early}, 99 ${late}" "${status}"
}

# Root login over SSH is refused.
check_posture_permit_root() {
    check_posture_sshd_keyword "permit-root" "permitrootlogin" "no"
}

# Both products keep password login on.
check_posture_password_auth() {
    check_posture_sshd_keyword "password-auth" "passwordauthentication" "yes"
}

# The server allows only password. The workstation also allows an unset method.
check_posture_auth_methods() {
    local value=""
    local shown=""
    local status="fail"
    value="$(read_posture_sshd_setting authenticationmethods)"
    if [[ -z "${value}" ]]; then
        shown="empty"
    else
        shown="${value}"
    fi
    if check_workstation; then
        if [[ "${shown}" == "empty" || "${shown}" == "password" ]]; then
            status="pass"
        fi
    elif [[ "${shown}" == "password" ]]; then
        status="pass"
    fi
    write_posture_ssh_case "auth-methods" "${shown}" "${status}"
}

# The workstation list stays empty. The account name is not written.
check_posture_allow_users() {
    local value=""
    local account=""
    local shown="other"
    local status="fail"
    value="$(read_posture_sshd_setting allowusers)"
    # shellcheck disable=SC2154
    account="${MAIN_USER:-}"
    account="${account,,}"
    if [[ -z "${value}" ]]; then
        shown="empty"
    elif [[ "${value}" == "${account}" ]]; then
        shown="match"
    fi
    if check_workstation; then
        if [[ "${shown}" == "empty" ]]; then
            status="pass"
        fi
    elif [[ "${shown}" == "empty" || "${shown}" == "match" ]]; then
        status="pass"
    fi
    write_posture_ssh_case "allow-users" "${shown}" "${status}"
}

# A config that sshd refuses is not in force.
check_posture_sshd_syntax() {
    local result="sshd -t failed" status="fail"
    if sshd -t >/dev/null 2>&1; then
        result="sshd -t"
        status="pass"
    fi
    write_posture_ssh_case "sshd-syntax" "${result}" "${status}"
}

# Tunnels and agent forwarding stay closed on both products.
check_posture_ssh_forward() {
    local tcp_fwd="" agent_fwd="" status="fail"
    tcp_fwd="$(read_posture_sshd_setting allowtcpforwarding)"
    agent_fwd="$(read_posture_sshd_setting allowagentforwarding)"
    if [[ "${tcp_fwd}" == "no" && "${agent_fwd}" == "no" ]]; then
        status="pass"
    fi
    write_posture_ssh_case "ssh-forward" "tcp=${tcp_fwd:-absent} agent=${agent_fwd:-absent}" "${status}"
}

# Drop-ins, syntax, forwarding, then the authentication settings.
run_posture_ssh() {
    check_posture_dropins
    check_posture_sshd_syntax
    check_posture_ssh_forward
    check_posture_permit_root
    check_posture_password_auth
    check_posture_auth_methods
    check_posture_allow_users
}

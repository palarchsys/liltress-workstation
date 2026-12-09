#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-account.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read account locks, sudoers breadth, and the secrets file mode.
# Note       : Read-only. Hashes and tokens are not printed.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


list_posture_passwd_rows() {
    awk -F: '{ printf "%s\t%s\t%s\n", $1, $3, $7 }' /etc/passwd 2>/dev/null || true
}

check_posture_human_uid() {
    local account_uid="$1"
    [[ "${account_uid}" =~ ^[0-9]+$ && "${account_uid}" -ge 1000 ]]
}

check_posture_login_shell() {
    local account_shell="$1"
    local shell_name="${account_shell##*/}"
    [[ "${shell_name}" != "nologin" && "${shell_name}" != "false" ]]
}

# The hash stays inside awk. Only present or absent comes back.
check_posture_shadow_field() {
    local account_name="$1"
    local shadow_state=""
    shadow_state="$(awk -F: -v account="${account_name}" '$1 == account { if ($2 != "" && $2 != "*" && $2 != "!" && $2 != "!!") print "present"; else print "absent"; exit }' /etc/shadow 2>/dev/null || true)"
    [[ "${shadow_state}" == "present" ]]
}

# The count is the login accounts. The word says whether every hash is usable.
check_posture_human_accounts() {
    local account_name=""
    local account_uid=""
    local account_shell=""
    local account_count=0
    local hash_word="present"
    local posture_status="pass"
    local passwd_rows=""
    passwd_rows="$(list_posture_passwd_rows)"
    while IFS=$'\t' read -r account_name account_uid account_shell; do
        check_posture_human_uid "${account_uid}" || continue
        check_posture_login_shell "${account_shell}" || continue
        account_count=$((account_count + 1))
        if ! check_posture_shadow_field "${account_name}"; then
            hash_word="absent"
            posture_status="fail"
        fi
    done <<<"${passwd_rows}"
    write_posture_case "human-accounts" "posture.why.human-accounts" "posture.how.human-accounts" "${account_count} ${hash_word}" "${posture_status}" "posture.fix.human-accounts"
}

# A matching sudoers line is not printed. It can name a secret path.
# A grep error counts as a match so an unread rule cannot pass.
get_posture_sudoers_word() {
    local grep_status=0
    grep -R -E 'NOPASSWD:[[:space:]]*ALL' /etc/sudoers /etc/sudoers.d >/dev/null 2>&1 || grep_status=$?
    if [[ "${grep_status}" -eq 1 ]]; then
        printf '%s\n' "none"
        return 0
    fi
    printf '%s\n' "match"
}

check_posture_sudoers() {
    local sudoers_word=""
    local posture_status="fail"
    sudoers_word="$(get_posture_sudoers_word)"
    if [[ "${sudoers_word}" == "none" ]]; then
        posture_status="pass"
    fi
    write_posture_case "sudoers" "posture.why.sudoers" "posture.how.sudoers" "${sudoers_word}" "${posture_status}" "posture.fix.sudoers"
}

# stat reports the mode. The secrets file is not opened.
get_posture_secrets_mode() {
    local secrets_path="${CONFIG_BASE_DIRECTORY:-${PRODUCT_ROOT}}/config/secrets.conf"
    local secrets_mode="absent"
    if [[ -f "${secrets_path}" ]]; then
        secrets_mode="$(stat -c '%a' -- "${secrets_path}" 2>/dev/null || true)"
        if [[ -z "${secrets_mode}" ]]; then
            secrets_mode="absent"
        fi
    fi
    printf '%s\n' "${secrets_mode}"
}

check_posture_secrets_mode() {
    local secrets_mode=""
    local posture_status="fail"
    secrets_mode="$(get_posture_secrets_mode)"
    if [[ "${secrets_mode}" == "600" ]]; then
        posture_status="pass"
    fi
    write_posture_case "secrets-mode" "posture.why.secrets-mode" "posture.how.secrets-mode" "${secrets_mode}" "${posture_status}" "posture.fix.secrets-mode"
}

# Root stays locked or keeps the hash Ubuntu wrote. The hash is not printed.
check_posture_root_lock() {
    local shadow_field="" result="absent" status="fail"
    shadow_field="$(awk -F: '$1=="root"{print $2}' /etc/shadow 2>/dev/null || true)"
    if [[ -n "${shadow_field}" ]]; then
        result="present"
        status="pass"
    fi
    write_posture_case "root-lock" "posture.why.root-lock" "posture.how.root-lock" "${result}" "${status}" "posture.fix.root-lock"
}

# The workstation sudo drop-in keeps apt from inheriting a tight umask.
check_posture_sudo_umask() {
    local dropin="/etc/sudoers.d/liltress-workstation-umask" result="absent" status="fail"
    if ! check_workstation; then
        write_posture_case "sudo-umask" "posture.why.sudo-umask" "posture.how.sudo-umask" "server" "pass" "posture.fix.sudo-umask"
        return 0
    fi
    if [[ -f "${dropin}" ]] && visudo -cf "${dropin}" >/dev/null 2>&1 && grep -q 'umask_override' "${dropin}"; then
        result="present"
        status="pass"
    fi
    write_posture_case "sudo-umask" "posture.why.sudo-umask" "posture.how.sudo-umask" "${result}" "${status}" "posture.fix.sudo-umask"
}

# Five minutes is the workstation password cache.
check_posture_sudo_timeout() {
    local dropin="/etc/sudoers.d/liltress-workstation-timeout" result="absent" status="fail"
    if ! check_workstation; then
        write_posture_case "sudo-timeout" "posture.why.sudo-timeout" "posture.how.sudo-timeout" "server" "pass" "posture.fix.sudo-timeout"
        return 0
    fi
    if [[ -f "${dropin}" ]] && visudo -cf "${dropin}" >/dev/null 2>&1 && grep -qx 'Defaults timestamp_timeout=5' "${dropin}"; then
        result="5"
        status="pass"
    fi
    write_posture_case "sudo-timeout" "posture.why.sudo-timeout" "posture.how.sudo-timeout" "${result}" "${status}" "posture.fix.sudo-timeout"
}

run_posture_account() {
    check_posture_root_lock
    check_posture_human_accounts
    check_posture_sudoers
    check_posture_sudo_umask
    check_posture_sudo_timeout
    check_posture_secrets_mode
}

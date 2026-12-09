#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-integrity.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read auditd, the integrity stamp mode, and debsums cron.
# Note       : Read-only. Stamp contents are not printed.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# systemctl prints a state even when the unit is down. An empty read is absence.
check_posture_auditd() {
    local state=""
    local status="fail"
    state="$(systemctl is-active auditd 2>/dev/null || true)"
    if [[ -z "${state}" ]]; then
        state="absent"
    fi
    if [[ "${state}" == "active" ]]; then
        status="pass"
    fi
    write_posture_case \
        "auditd" \
        "posture.why.auditd" \
        "posture.how.auditd" \
        "${state}" \
        "${status}" \
        "posture.fix.auditd"
}

# The case stores the mode. The stamp body is not read.
check_posture_fingerprint() {
    local base=""
    local stamp=""
    local mode="absent"
    local status="fail"
    base="${CONFIG_BASE_DIRECTORY:-${PRODUCT_ROOT:-}}"
    stamp="${base}/cron/integrity.sha256"
    if [[ -f "${stamp}" ]]; then
        mode="$(stat -c '%a' -- "${stamp}" 2>/dev/null || true)"
        if [[ -z "${mode}" ]]; then
            mode="absent"
        fi
    fi
    if [[ "${mode}" == "600" ]]; then
        status="pass"
    fi
    write_posture_case \
        "fingerprint" \
        "posture.why.fingerprint" \
        "posture.how.fingerprint" \
        "${mode}" \
        "${status}" \
        "posture.fix.fingerprint"
}

# Debian cron skips a name outside letters, digits, underscore, and hyphen.
# A comment that mentions debsums is not a job.
locate_posture_debsums_file() {
    local cron_file="$1"
    local cron_name=""
    local cron_text=""
    cron_name="$(basename -- "${cron_file}")"
    [[ "${cron_name}" =~ ^[A-Za-z0-9_-]+$ ]] || return 1
    if [[ "${cron_name}" == "debsums" ]]; then
        return 0
    fi
    cron_text="$(grep -I -vE '^[[:space:]]*(#|$)' -- "${cron_file}" 2>/dev/null || true)"
    grep -qE '(^|[^[:alnum:]_])debsums([^[:alnum:]_]|$)' <<<"${cron_text}"
}

locate_posture_debsums_cron() {
    local cron_path=""
    local cron_file=""
    for cron_path in /etc/cron.*; do
        [[ -d "${cron_path}" ]] || continue
        for cron_file in "${cron_path}"/*; do
            [[ -f "${cron_file}" ]] || continue
            if locate_posture_debsums_file "${cron_file}"; then
                return 0
            fi
        done
    done
    return 1
}

# An absent defaults file is safe only when cron never starts debsums.
check_posture_debsums() {
    local defaults="/etc/default/debsums"
    local result="mismatch"
    local status="fail"
    if [[ -f "${defaults}" ]] && grep -qxF 'CRON_CHECK=no' -- "${defaults}"; then
        result="CRON_CHECK=no"
        status="pass"
    elif [[ ! -e "${defaults}" ]] && ! locate_posture_debsums_cron; then
        result="absent"
        status="pass"
    elif locate_posture_debsums_cron; then
        result="cron"
    fi
    write_posture_case \
        "debsums" \
        "posture.why.debsums" \
        "posture.how.debsums" \
        "${result}" \
        "${status}" \
        "posture.fix.debsums"
}

run_posture_integrity() {
    check_posture_auditd
    check_posture_fingerprint
    check_posture_debsums
}

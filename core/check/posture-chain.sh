#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-chain.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the boot and periodic security chain.
# Note       : Read-only. No timer is started.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# The install root wins when the caller has set it.
get_posture_chain_base() {
    # shellcheck disable=SC2154
    if [[ -n "${CONFIG_BASE_DIRECTORY+x}" ]]; then
        printf '%s' "${CONFIG_BASE_DIRECTORY}"
        return 0
    fi
    # shellcheck disable=SC2154
    printf '%s' "${PRODUCT_ROOT:-}"
}

# Timer names follow the desktop marker.
get_posture_chain_prefix() {
    if check_workstation; then
        printf '%s' "w"
        return 0
    fi
    printf '%s' "s"
}

# Only enabled and static count as armed.
get_posture_timer_state() {
    local unit="$1"
    local state
    state="$(systemctl is-enabled "${unit}" 2>/dev/null || true)"
    case "${state}" in
        enabled | static)
            printf '%s' "${state}"
            return 0
            ;;
        "" | *\ *)
            printf '%s' "absent"
            ;;
        *)
            printf '%s' "${state}"
            ;;
    esac
    return 1
}

# The first armed unit is the one recorded.
get_posture_live_timer() {
    local prefix="$1"
    shift
    local suffix
    local unit
    local state
    local failed=""
    for suffix in "$@"; do
        unit="${prefix}-${suffix}"
        if state="$(get_posture_timer_state "${unit}")"; then
            printf '%s %s' "${unit}" "${state}"
            return 0
        fi
        failed+="${failed:+ }${unit} ${state}"
    done
    printf '%s' "${failed}"
    return 1
}

# The case id selects the three catalog keys.
write_posture_timer_case() {
    local case_id="$1"
    shift
    local prefix
    local found=""
    local result="absent"
    local status="fail"
    prefix="$(get_posture_chain_prefix)"
    if found="$(get_posture_live_timer "${prefix}" "$@")"; then
        result="${found}"
        status="pass"
    elif [[ -n "${found}" ]]; then
        result="${found}"
    fi
    write_posture_case "${case_id}" \
        "posture.why.${case_id}" \
        "posture.how.${case_id}" \
        "${result}" \
        "${status}" \
        "posture.fix.${case_id}"
}

# Bare names share the watchdog directory. Only gaps are kept.
get_posture_missing_scripts() {
    local base="$1"
    local root="${base}/service/cron/watchdogs"
    local name
    local missing=""
    local names=(
        chain-periodic.sh
        boot-scan.sh
        scan-auditd.sh
        scan-rkhunter.sh
        scan-chkrootkit.sh
        scan-debsums.sh
        scan-aide.sh
        scan-fingerprint.sh
        scan-egress.sh
        scan-clamav.sh
        reboot-notice.sh
    )
    for name in "${names[@]}"; do
        if [[ ! -f "${root}/${name}" ]]; then
            missing+="${missing:+ }${name}"
        fi
    done
    printf '%s' "${missing}"
}

# An empty database directory is not a built database.
check_posture_directory_filled() {
    local path="$1"
    local names
    names="$(find "${path}" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null || true)"
    if [[ -n "${names}" ]]; then
        return 0
    fi
    return 1
}

# A database file needs bytes. A directory needs one name.
check_posture_rkhunter_ready() {
    local path="$1"
    if [[ -f "${path}" && -s "${path}" ]]; then
        return 0
    fi
    if [[ -d "${path}" ]] && check_posture_directory_filled "${path}"; then
        return 0
    fi
    return 1
}

# The chain timer is tried before the scan timer.
check_posture_boot_timer() {
    write_posture_timer_case "boot-timer" "boot-chain.timer" "boot-scan.timer"
}

check_posture_periodic_timer() {
    write_posture_timer_case "periodic-timer" "periodic-scan.timer"
}

check_posture_scripts() {
    local base
    local missing
    local result="present"
    local status="pass"
    base="$(get_posture_chain_base)"
    missing="$(get_posture_missing_scripts "${base}")"
    if [[ -n "${missing}" ]]; then
        result="${missing}"
        status="fail"
    fi
    write_posture_case "scripts" \
        "posture.why.scripts" \
        "posture.how.scripts" \
        "${result}" \
        "${status}" \
        "posture.fix.scripts"
}

check_posture_aide_db() {
    local path
    local result="absent"
    local status="fail"
    for path in /var/lib/aide/aide.db /var/lib/aide/aide.db.gz; do
        if [[ -e "${path}" ]]; then
            result="${path}"
            status="pass"
            break
        fi
    done
    write_posture_case "aide-db" \
        "posture.why.aide-db" \
        "posture.how.aide-db" \
        "${result}" \
        "${status}" \
        "posture.fix.aide-db"
}

check_posture_rkhunter_db() {
    local path="/var/lib/rkhunter/db"
    local result="absent"
    local status="fail"
    if check_posture_rkhunter_ready "${path}"; then
        result="${path}"
        status="pass"
    elif [[ -e "${path}" ]]; then
        result="empty"
    fi
    write_posture_case "rkhunter-db" \
        "posture.why.rkhunter-db" \
        "posture.how.rkhunter-db" \
        "${result}" \
        "${status}" \
        "posture.fix.rkhunter-db"
}

check_posture_reboot_notice() {
    write_posture_timer_case "reboot-notice" "reboot-notice.timer"
}

# Boot must start the chain, on-access, the period, and the reboot notice.
check_posture_boot_steps() {
    local boot_file="" status="fail" result="absent"
    boot_file="$(get_posture_chain_base)/service/cron/watchdogs/boot-scan.sh"
    if [[ -f "${boot_file}" ]] \
        && grep -q 'chain-periodic.sh' "${boot_file}" \
        && grep -q 'arm-onaccess.sh' "${boot_file}" \
        && grep -q 'arm-periodic-scan.sh' "${boot_file}" \
        && grep -q 'reboot-notice.service' "${boot_file}"; then
        result="chain onaccess period notice"
        status="pass"
    fi
    write_posture_case "boot-steps" "posture.why.boot-steps" "posture.how.boot-steps" "${result}" "${status}" "posture.fix.boot-steps"
}

run_posture_chain() {
    check_posture_boot_timer
    check_posture_periodic_timer
    check_posture_scripts
    check_posture_boot_steps
    check_posture_aide_db
    check_posture_rkhunter_db
    check_posture_reboot_notice
}

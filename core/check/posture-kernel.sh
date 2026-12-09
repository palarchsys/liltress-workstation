#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-kernel.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read sysctl, tmp mounts, compiler mode, and the usb-storage blacklist.
# Note       : Read-only. No sysctl is written.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# An unread sysctl stays empty. The caller decides whether that is a failure.
read_posture_sysctl() {
    local key="$1"
    local value=""
    value="$(sysctl -n "${key}" 2>/dev/null || true)"
    printf '%s' "${value}"
}

# A path that rides on another filesystem is not a mount of its own, so findmnt stays quiet.
read_posture_mount_options() {
    local mount_point="$1"
    local options=""
    options="$(findmnt -n -o OPTIONS "${mount_point}" 2>/dev/null || true)"
    printf '%s' "${options}"
}

# noexec must be a whole option. A longer name that merely contains those letters does not count.
check_posture_mount_token() {
    local options="$1"
    local token="$2"
    [[ ",${options}," == *",${token},"* ]]
}

# The report keeps one short word for the mount: absent, noexec, or present.
shorten_posture_mount() {
    local options="$1"
    if [[ -z "${options}" ]]; then
        printf '%s' "absent"
    elif check_posture_mount_token "${options}" noexec; then
        printf '%s' "noexec"
    else
        printf '%s' "present"
    fi
}

# Partial ASLR leaves the heap predictable. Only 2 covers the stack, the heap, and the libraries.
check_posture_aslr() {
    local value="" status="fail"
    value="$(read_posture_sysctl kernel.randomize_va_space)"
    if [[ "${value}" == "2" ]]; then
        status="pass"
    fi
    write_posture_case "aslr" "posture.why.aslr" "posture.how.aslr" "kernel.randomize_va_space=${value:-absent}" "${status}" "posture.fix.aslr"
}

# 0 accepts spoofed sources. Both the strict mode 1 and the loose mode 2 filter them.
check_posture_rp_filter() {
    local value="" status="fail"
    value="$(read_posture_sysctl net.ipv4.conf.all.rp_filter)"
    if [[ "${value}" == "1" || "${value}" == "2" ]]; then
        status="pass"
    fi
    write_posture_case "rp-filter" "posture.why.rp-filter" "posture.how.rp-filter" "net.ipv4.conf.all.rp_filter=${value:-absent}" "${status}" "posture.fix.rp-filter"
}

# The tunnel and Docker NAT both require forwarding.
check_posture_ip_forward() {
    local value="" status="fail"
    value="$(read_posture_sysctl net.ipv4.ip_forward)"
    if [[ "${value}" == "1" ]]; then
        status="pass"
    fi
    write_posture_case "ip-forward" "posture.why.ip-forward" "posture.how.ip-forward" "net.ipv4.ip_forward=${value:-absent}" "${status}" "posture.fix.ip-forward"
}

# The workstation needs to execute from /tmp. The server denies execution on shared memory and on a dedicated /tmp.
check_posture_tmp_noexec() {
    local tmp_options="" shm_options="" status="pass" tmp_state="" shm_state=""
    tmp_options="$(read_posture_mount_options /tmp)"
    shm_options="$(read_posture_mount_options /dev/shm)"
    if check_workstation; then
        if check_posture_mount_token "${tmp_options}" noexec; then
            status="fail"
        fi
    elif ! check_posture_mount_token "${shm_options}" noexec; then
        status="fail"
    elif [[ -n "${tmp_options}" ]] && ! check_posture_mount_token "${tmp_options}" noexec; then
        status="fail"
    fi
    tmp_state="$(shorten_posture_mount "${tmp_options}")"
    shm_state="$(shorten_posture_mount "${shm_options}")"
    write_posture_case "tmp-noexec" "posture.why.tmp-noexec" "posture.how.tmp-noexec" "tmp=${tmp_state} shm=${shm_state}" "${status}" "posture.fix.tmp-noexec"
}

# Mode 700 would let only root run gcc. The workstation leaves the compiler available to its accounts.
check_posture_compilers() {
    local mode="" status="pass" result="absent"
    if [[ -e /usr/bin/gcc ]]; then
        mode="$(stat -L -c '%a' /usr/bin/gcc 2>/dev/null || true)"
        result="mode=${mode:-absent}"
        if check_workstation && [[ "${mode}" == "700" ]]; then
            status="fail"
        fi
    fi
    write_posture_case "compilers" "posture.why.compilers" "posture.how.compilers" "${result}" "${status}" "posture.fix.compilers"
}

# Removable disks stay usable on the workstation. The server may refuse the usb-storage module.
check_posture_usb_storage() {
    local status="pass" result="absent"
    if grep -R -q -- 'blacklist usb-storage' /etc/modprobe.d 2>/dev/null; then
        result="present"
        if check_workstation; then
            status="fail"
        fi
    fi
    write_posture_case "usb-storage" "posture.why.usb-storage" "posture.how.usb-storage" "${result}" "${status}" "posture.fix.usb-storage"
}

# Report order is the order of these reads.
run_posture_kernel() {
    check_posture_aslr
    check_posture_rp_filter
    check_posture_ip_forward
    check_posture_tmp_noexec
    check_posture_compilers
    check_posture_usb_storage
}

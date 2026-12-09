#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-usb.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the USBGuard policy target and service state.
# Note       : Read-only. No device rule is written.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# Both products ship ImplicitPolicyTarget=block. Storage usability stays outside this case.
check_posture_usbguard() {
    local active=""
    local policy="absent"
    local status="fail"
    local result=""
    active="$(systemctl is-active usbguard 2>/dev/null || true)"
    if [[ -r /etc/usbguard/usbguard-daemon.conf ]]; then
        policy="$(grep -m 1 '^ImplicitPolicyTarget=' /etc/usbguard/usbguard-daemon.conf 2>/dev/null || true)"
        policy="${policy:-absent}"
    fi
    if [[ "${active}" == "active" && "${policy}" == "ImplicitPolicyTarget=block" ]]; then
        status="pass"
    fi
    result="${active:-absent}, ${policy}"
    write_posture_case "usbguard" "posture.why.usbguard" "posture.how.usbguard" "${result}" "${status}" "posture.fix.usbguard"
}

# The public entry owns the USBGuard case and does not judge whether storage works.
run_posture_usb() {
    check_posture_usbguard
}

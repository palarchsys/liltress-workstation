#!/usr/bin/env bash
# =============================================================================
# File       : script/verify/posture-vpn.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the workstation VPN latch without printing keys.
# Note       : Read-only. No tunnel is started.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# The config root wins. The product root is only the fallback.
get_posture_vpn_path() {
    local state_root=""
    state_root="${CONFIG_BASE_DIRECTORY-}"
    if [[ -z "${state_root}" ]]; then
        state_root="${PRODUCT_ROOT-}"
    fi
    printf '%s/vpn/vpn.json\n' "${state_root}"
}

# The raw latch is never printed. Only one quoted field leaves this function.
read_posture_vpn_field() {
    local state_path="$1"
    local field_name="$2"
    local pattern=""
    local matched=""
    local value_text=""
    local quote_mark=""
    if [[ ! -f "${state_path}" ]]; then
        return 1
    fi
    case "${field_name}" in
        mode)
            pattern='"mode"[[:space:]]*:[[:space:]]*"[^"]*"'
            ;;
        default)
            pattern='"default"[[:space:]]*:[[:space:]]*"[^"]*"'
            ;;
        *)
            return 1
            ;;
    esac
    matched="$(grep -oE "${pattern}" -- "${state_path}" 2>/dev/null | head -n 1 || true)"
    if [[ -z "${matched}" ]]; then
        return 1
    fi
    # The key and its quotes stay out of the value.
    # 042 is the quote character wrapped around a JSON string.
    quote_mark="$(printf '\042')"
    value_text="${matched#*"${quote_mark}"}"
    value_text="${value_text#*"${quote_mark}"}"
    value_text="${value_text#*"${quote_mark}"}"
    value_text="${value_text%"${quote_mark}"}"
    case "${value_text}" in
        *"${quote_mark}"*)
            return 1
            ;;
    esac
    printf '%s\n' "${value_text}"
}

# The boolean true is the only mark that counts.
check_posture_vpn_valid() {
    local state_path="$1"
    if [[ ! -f "${state_path}" ]]; then
        return 1
    fi
    grep -qE '"valid"[[:space:]]*:[[:space:]]*true([^[:alnum:]_]|$)' -- "${state_path}"
}

# The latch passes only when its mode is the word on or the word off.
check_posture_vpn_mode() {
    local state_path=""
    local mode_text=""
    local status_text="fail"
    state_path="$(get_posture_vpn_path)"
    if mode_text="$(read_posture_vpn_field "${state_path}" "mode")"; then
        if [[ "${mode_text}" == "on" || "${mode_text}" == "off" ]]; then
            status_text="pass"
        fi
    else
        mode_text="absent"
    fi
    write_posture_case "vpn-mode" \
        "posture.why.vpn-mode" \
        "posture.how.vpn-mode" \
        "${mode_text}" \
        "${status_text}" \
        "posture.fix.vpn-mode"
}

# A saved string may be empty. A missing key is not a default.
check_posture_vpn_default() {
    local state_path=""
    local default_text=""
    local status_text="fail"
    state_path="$(get_posture_vpn_path)"
    if default_text="$(read_posture_vpn_field "${state_path}" "default")"; then
        status_text="pass"
    else
        default_text="absent"
    fi
    write_posture_case "vpn-default" \
        "posture.why.vpn-default" \
        "posture.how.vpn-default" \
        "${default_text}" \
        "${status_text}" \
        "posture.fix.vpn-default"
}

# Mode off is enough. Mode on needs one valid profile. Packet rules stay as they are.
check_posture_killswitch() {
    local state_path=""
    local mode_text=""
    local status_text="fail"
    local result_text="absent"
    state_path="$(get_posture_vpn_path)"
    if mode_text="$(read_posture_vpn_field "${state_path}" "mode")"; then
        if [[ "${mode_text}" == "off" ]]; then
            status_text="pass"
            result_text="off"
        elif [[ "${mode_text}" == "on" ]] && check_posture_vpn_valid "${state_path}"; then
            status_text="pass"
            result_text="valid"
        elif [[ "${mode_text}" == "on" ]]; then
            result_text="none"
        else
            result_text="${mode_text}"
        fi
    fi
    write_posture_case "killswitch" \
        "posture.why.killswitch" \
        "posture.how.killswitch" \
        "${result_text}" \
        "${status_text}" \
        "posture.fix.killswitch"
}

# The latch is read in this order: mode, default, then the kill switch.
run_posture_vpn() {
    check_posture_vpn_mode
    check_posture_vpn_default
    check_posture_killswitch
}

#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-panel.sh
# Updated at : 2026-12-15
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the installed panel listener, account, and sudoers.
# Note       : Read-only. The development zone is not started.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# One address per line. The report compares the sorted set.
read_posture_panel_ports() {
    ss -ltn 2>/dev/null | awk '/:8765([^0-9]|$)/ { print $4 }' || true
}

check_posture_panel_unit() {
    local state=""
    local status="fail"
    state="$(systemctl is-active liltress-panel.service 2>/dev/null || true)"
    state="${state%%$'\n'*}"
    if [[ "${state}" == "active" ]]; then
        status="pass"
    fi
    write_posture_case "panel-unit" "posture.why.panel-unit" "posture.how.panel-unit" "${state:-absent}" "${status}" "posture.fix.panel-unit"
}

check_posture_panel_bind() {
    local ports=""
    local tailnet=""
    local wanted=""
    local status="fail"
    ports="$(read_posture_panel_ports | sort -u | tr '\n' ' ')"
    tailnet="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
    wanted="${tailnet}:8765 127.0.0.1:8765 "
    if [[ "${tailnet}" == 100.* && "${ports}" == "${wanted}" ]]; then
        status="pass"
    fi
    write_posture_case "panel-bind" "posture.why.panel-bind" "posture.how.panel-bind" "${ports:-absent}" "${status}" "posture.fix.panel-bind"
}

read_posture_panel_ufw() {
    ufw status 2>/dev/null | grep '8765' || true
}

check_posture_panel_ufw() {
    local lines=""
    local foreign=""
    local status="fail"
    lines="$(read_posture_panel_ufw)"
    foreign="$(printf '%s\n' "${lines}" | grep -v 'tailscale0' || true)"
    if [[ -n "${lines}" && -z "${foreign}" ]]; then
        status="pass"
    fi
    write_posture_case "panel-ufw" "posture.why.panel-ufw" "posture.how.panel-ufw" "${lines:-absent}" "${status}" "posture.fix.panel-ufw"
}

# A star is only the argument tail of a panel command.
check_posture_panel_sudoers_star() {
    local line part
    local -a parts
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ "${line}" == *'*'* ]] || continue
        IFS=',' read -ra parts <<<"${line#*:}"
        for part in "${parts[@]}"; do
            part="${part#"${part%%[![:space:]]*}"}"
            part="${part%"${part##*[![:space:]]}"}"
            [[ "${part}" == *'*'* ]] || continue
            case "${part}" in
                "/usr/local/bin/liltress maintain target add *" | "/usr/local/bin/liltress maintain target del *" | \
                    "/usr/local/bin/liltress maintain alert show *" | "/usr/local/bin/liltress maintain alert archive *" | \
                    "/usr/local/bin/liltress maintain alert del *" | "/usr/local/bin/liltress vpn dirs *" | \
                    "/usr/local/bin/liltress vpn rm *" | "/usr/local/bin/liltress vpn import openvpn *" | \
                    "/usr/local/bin/liltress vpn import wireguard *" | "/usr/local/bin/liltress vpn test *" | \
                    "/usr/local/bin/liltress vpn switch *" | "/usr/local/bin/liltress vpn default *" | \
                    "/usr/local/bin/liltress vpn refresh-endpoint *") ;;
                *) return 1 ;;
            esac
        done
    done <"$1"
    return 0
}

check_posture_panel_sudoers_file() {
    local dropin="$1"
    local mode=""
    mode="$(stat -c '%a' "${dropin}" 2>/dev/null || true)"
    if [[ "${mode}" != "440" ]]; then
        printf '%s\n' "${mode:-absent}"
        return 0
    fi
    if grep -q 'demo_gestion' "${dropin}" || ! check_posture_panel_sudoers_star "${dropin}"; then
        printf '%s\n' "open"
        return 0
    fi
    printf '%s\n' "440"
}

check_posture_panel_sudoers_rule() {
    local dropin="$1"
    if ! grep -q '^panelkeeper ALL=(root) NOPASSWD:' "${dropin}"; then
        printf '%s\n' "user"
        return 0
    fi
    if ! grep -q '/usr/local/bin/liltress maintain target list' "${dropin}"; then
        printf '%s\n' "command"
        return 0
    fi
    if ! grep -q '/usr/local/bin/liltress maintain target apply' "${dropin}"; then
        printf '%s\n' "command"
        return 0
    fi
    if ! grep -Fq '/usr/local/bin/liltress maintain target add *' "${dropin}"; then
        printf '%s\n' "command"
        return 0
    fi
    if ! grep -Fq '/usr/local/bin/liltress maintain target del *' "${dropin}"; then
        printf '%s\n' "command"
        return 0
    fi
    if ! grep -q '/service/panel/script/read-text.sh' "${dropin}"; then
        printf '%s\n' "script"
        return 0
    fi
    if ! visudo -cf "${dropin}" >/dev/null 2>&1; then
        printf '%s\n' "visudo"
        return 0
    fi
    printf '%s\n' "ok"
}

check_posture_panel_sudoers() {
    local dropin="/etc/sudoers.d/liltress-panel"
    local result="absent"
    local status="fail"
    if [[ -f "${dropin}" ]]; then
        result="$(check_posture_panel_sudoers_file "${dropin}")"
        if [[ "${result}" == "440" ]]; then
            result="$(check_posture_panel_sudoers_rule "${dropin}")"
        fi
    fi
    if [[ "${result}" == "ok" ]]; then
        status="pass"
    fi
    write_posture_case "panel-sudoers" "posture.why.panel-sudoers" "posture.how.panel-sudoers" "${result}" "${status}" "posture.fix.panel-sudoers"
}

check_posture_panel_account() {
    local shell_path=""
    local status="fail"
    shell_path="$(getent passwd panelkeeper 2>/dev/null | awk -F: '{print $7}' || true)"
    if [[ "${shell_path}" == */nologin ]]; then
        status="pass"
    fi
    write_posture_case "panel-account" "posture.why.panel-account" "posture.how.panel-account" "${shell_path:-absent}" "${status}" "posture.fix.panel-account"
}

check_posture_panel_paths() {
    local unit="/etc/systemd/system/liltress-panel.service"
    local dropin="/etc/sudoers.d/liltress-panel"
    local status="fail"
    local result="absent"
    if [[ -f "${unit}" && -f "${dropin}" ]]; then
        result="present"
        if ! grep -q 'demo_gestion' "${unit}" && ! grep -q 'demo_gestion' "${dropin}"; then
            if grep -q '/opt/liltress-' "${unit}" && grep -q '/opt/liltress-' "${dropin}"; then
                status="pass"
                result="opt"
            fi
        fi
    fi
    write_posture_case "panel-paths" "posture.why.panel-paths" "posture.how.panel-paths" "${result}" "${status}" "posture.fix.panel-paths"
}

panel_install_base() {
    if [[ -d /opt/liltress-server/service/panel ]]; then
        printf '%s\n' /opt/liltress-server
        return 0
    fi
    printf '%s\n' /opt/liltress-workstation
}

check_posture_panel_pin() {
    local base pin mode status="fail" result="absent"
    base="$(panel_install_base)"
    pin="${base}/config/panel/pin"
    if [[ -f "${pin}" ]]; then
        mode="$(stat -c '%a' "${pin}" 2>/dev/null || true)"
        result="${mode:-absent}"
        if [[ "${mode}" == "600" ]]; then
            status="pass"
        fi
    fi
    write_posture_case "panel-pin" "posture.why.panel-pin" "posture.how.panel-pin" "${result}" "${status}" "posture.fix.panel-pin"
}

check_posture_panel_gate() {
    local base server status="fail" result="absent"
    base="$(panel_install_base)"
    server="${base}/service/panel/server.js"
    if [[ -f "${server}" ]] && grep -q 'status(401)' "${server}"; then
        status="pass"
        result="401"
    fi
    write_posture_case "panel-gate" "posture.why.panel-gate" "posture.how.panel-gate" "${result}" "${status}" "posture.fix.panel-gate"
}

run_posture_panel() {
    check_posture_panel_unit
    check_posture_panel_bind
    check_posture_panel_ufw
    check_posture_panel_sudoers
    check_posture_panel_account
    check_posture_panel_paths
    check_posture_panel_pin
    check_posture_panel_gate
}

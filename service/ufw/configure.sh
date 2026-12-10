#!/usr/bin/env bash
# =============================================================================
# File       : service/ufw/configure.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Apply the host firewall policy and the SSH limit.
# Note       : SSH stays limited to each known fixed prefix.
# -----------------------------------------------------------------------------


remove_ufw_marked() {
    local nums n
    mapfile -t nums < <(LANG=C LC_ALL=C LANGUAGE=C ufw status numbered \
        | awk -v open="${UFW_SSH_COMMENT_OPEN}" -v lan="${UFW_SSH_COMMENT_LAN}" '
            index($0, open) || index($0, lan) {
                if (match($0, /\[[[:space:]]*[0-9]+\]/)) {
                    token = substr($0, RSTART, RLENGTH)
                    gsub(/[^0-9]/, "", token)
                    print token
                }
            }
        ' \
        | sort -nr)
    for n in "${nums[@]+"${nums[@]}"}"; do
        [[ -n "${n}" ]] || continue
        run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw --force delete "${n}"
    done
}

ufw_configure_run_01_get() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    require_root
    get_ssh_port
    copy_backup /etc/default/ufw
    copy_backup /etc/ufw/before.rules
    copy_backup /etc/ufw/before6.rules
    strip_ufw_discovery
    # shellcheck disable=SC1091
    # shellcheck source=../../config/service/ufw/policy.conf
    source "$(locate_config_file service/ufw/policy.conf)"
    log_info "${INSTALL_WATCHER}" "configure.policy-incoming-outgoing-routed" "${UFW_DEFAULT_INCOMING}" "${UFW_DEFAULT_OUTGOING}" "${UFW_DEFAULT_ROUTED}"
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw default "${UFW_DEFAULT_INCOMING}" incoming
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw default "${UFW_DEFAULT_OUTGOING}" outgoing
    if grep -q '^DEFAULT_FORWARD_POLICY=' /etc/default/ufw; then
        sed -i "s/^DEFAULT_FORWARD_POLICY=.*/DEFAULT_FORWARD_POLICY=\"${UFW_FORWARD_POLICY}\"/" /etc/default/ufw
    else
        echo "$(get_text configure.default-forward-policy "${UFW_FORWARD_POLICY}")" >>/etc/default/ufw
    fi
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw default "${UFW_DEFAULT_ROUTED}" routed
}

ufw_configure_run_02_get() {
    if grep -q '^IPT_MODULES=' /etc/default/ufw; then
        if ! awk -F= '/^IPT_MODULES=/{print}' /etc/default/ufw | grep -q "${UFW_IPT_EXTRA}"; then
            ipt_val="$(awk -F= '/^IPT_MODULES=/{print substr($0, index($0,"=")+1)}' /etc/default/ufw)"
            ipt_val="${ipt_val#\"}"
            ipt_val="${ipt_val%\"}"
            ipt_val="${ipt_val#\'}"
            ipt_val="${ipt_val%\'}"
            sed -i "s|^IPT_MODULES=.*|IPT_MODULES=\"${ipt_val} ${UFW_IPT_EXTRA}\"|" /etc/default/ufw
        fi
    else
        echo "$(get_text configure.ipt-modules "${UFW_IPT_EXTRA}")" >>/etc/default/ufw
    fi
    if [[ -f /etc/ufw/sysctl.conf ]] && ! grep -q 'bridge-nf-call-iptables' /etc/ufw/sysctl.conf; then
        printf "$(get_text log.n)" >>/etc/ufw/sysctl.conf
        grep -v '^#' "$(locate_config_file service/ufw/bridge.conf)" >>/etc/ufw/sysctl.conf
    fi
    if grep -q '^IPV6=' /etc/default/ufw; then
        sed -i "s/^IPV6=.*/IPV6=${UFW_IPV6}/" /etc/default/ufw
    else
        echo "$(get_text configure.ipv6 "${UFW_IPV6}")" >>/etc/default/ufw
    fi
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw logging "${UFW_LOGGING}"
    log_info "${INSTALL_WATCHER}" "configure.ssh-limit-on-the-port-detected-tcp" "${SSH_PORT}"
}

ufw_configure_run_03_run() {
    ufw_configure_run_01_get "$@"
    ufw_configure_run_02_get "$@"
}

ufw_configure_run_04_show() {
    mapfile -t ssh_prefixes < <(ip -o addr show up scope global 2>/dev/null | awk '$2 != "tailscale0" && $2 != "wg-liltress" && $2 != "tun-liltress" {print $4}')
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw allow out 41641/udp comment "Tailscale direct"
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw allow out 3478/udp comment "Tailscale STUN"
    if ip -o -6 addr show up scope link 2>/dev/null | grep -q 'fe80:'; then
        ssh_prefixes+=("${UFW_LINK_LOCAL}")
    fi
    kept_prefixes=()
    for prefix in "${ssh_prefixes[@]+"${ssh_prefixes[@]}"}"; do
        mask="${prefix##*/}"
        [[ "${mask}" == "0" || "${mask}" == "${prefix}" ]] && continue
        kept_prefixes+=("${prefix}")
    done
    deduped_prefixes=()
}

ufw_configure_run_05_run() {
    for prefix in "${kept_prefixes[@]+"${kept_prefixes[@]}"}"; do
        already=0
        for seen_prefix in "${deduped_prefixes[@]+"${deduped_prefixes[@]}"}"; do
            if [[ "${seen_prefix}" == "${prefix}" ]]; then
                already=1
                break
            fi
        done
        if [[ "${already}" -eq 0 ]]; then
            deduped_prefixes+=("${prefix}")
        fi
    done
    kept_prefixes=()
    for prefix in "${deduped_prefixes[@]+"${deduped_prefixes[@]}"}"; do
        kept_prefixes+=("${prefix}")
    done
}

ufw_configure_run_06_remove() {
    if [[ ${#kept_prefixes[@]} -eq 0 ]]; then
        if ! LANG=C LC_ALL=C LANGUAGE=C ufw status | grep -qF "${UFW_SSH_COMMENT_OPEN}"; then
            run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw limit "${SSH_PORT}/tcp" comment "${UFW_SSH_COMMENT_OPEN}"
        fi
        log_warn "${INSTALL_WATCHER}" "configure.no-pr-fixe-connected-ssh-stays-opened-on-all-the"
    else
        remove_ufw_marked
        for prefix in "${kept_prefixes[@]}"; do
            run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw limit from "${prefix}" to any port "${SSH_PORT}" proto tcp comment "${UFW_SSH_COMMENT_LAN}"
        done
        log_success "${INSTALL_WATCHER}" "configure.ssh-limited-to-the-pr-fixes-connect-s" "${kept_prefixes[*]}"
    fi
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw allow in on lo
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw allow out on lo
    log_info "${INSTALL_WATCHER}" "configure.activation-of-ufw"
    run_silent "${INSTALL_WATCHER}" "configure.ufw.error" ufw --force enable
    run_optional "${INSTALL_WATCHER}" "configure.ufw.error" systemctl disable --now avahi-daemon.service avahi-daemon.socket
    if ! LANG=C LC_ALL=C LANGUAGE=C ufw status | grep -qw "Status: active"; then
        log_error "${INSTALL_WATCHER}" "configure.ufw-is-not-active-after-enable" "$(LANG=C LC_ALL=C LANGUAGE=C ufw status)"
    fi
    log_success "${INSTALL_WATCHER}" "configure.ufw-enabled-outgoing-allow"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/service/ufw/egress.sh"
}

ufw_configure_run_07_run() {
    ufw_configure_run_04_show "$@"
    ufw_configure_run_05_run "$@"
    ufw_configure_run_06_remove "$@"
}

ufw_configure_run() {
    ufw_configure_run_03_run "$@"
    ufw_configure_run_07_run "$@"
}

ufw_configure_run "$@"

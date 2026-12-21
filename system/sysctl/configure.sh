#!/usr/bin/env bash
# =============================================================================
# File       : system/sysctl/configure.sh
# Updated at : 2026-12-21
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Apply the workstation network and memory settings.
# Note       : IPv6 is off and user namespaces stay available.
# -----------------------------------------------------------------------------


# IPv4 and IPv6 network keys are written first.
write_sysctl_net() {
    local ip_forward=1
    local rp_filter=2
    tee /etc/sysctl.d/90-liltress-workstation.conf >/dev/null <<EOF

net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0
net.ipv4.conf.all.proxy_arp = 0
net.ipv4.conf.default.proxy_arp = 0
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = ${rp_filter}
net.ipv4.conf.default.rp_filter = ${rp_filter}
net.ipv4.ip_forward = ${ip_forward}
net.ipv4.conf.all.forwarding = ${ip_forward}

net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0
EOF
}

# Kernel keys follow, then the late copy is installed.
write_sysctl_host() {
    tee -a /etc/sysctl.d/90-liltress-workstation.conf >/dev/null <<EOF

net.core.bpf_jit_harden = 2

kernel.sysrq = 0
kernel.ctrl-alt-del = 0
kernel.unprivileged_bpf_disabled = 1
kernel.perf_event_paranoid = 3
kernel.randomize_va_space = 2
kernel.core_uses_pid = 1
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
kernel.kexec_load_disabled = 1
fs.suid_dumpable = 0
fs.protected_fifos = 2
fs.protected_regular = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
dev.tty.ldisc_autoload = 0
EOF
}

# The sysctl drop-in is written, then copied to the late file.
write_sysctl_file() {
    log_info "${INSTALL_WATCHER}" "configure.application-of-the-sysctl-ip-forward-1-rp-filter"
    write_sysctl_net
    write_sysctl_host
    cp -f /etc/sysctl.d/90-liltress-workstation.conf /etc/sysctl.d/99-zzz-liltress-workstation.conf
    chmod 644 /etc/sysctl.d/90-liltress-workstation.conf /etc/sysctl.d/99-zzz-liltress-workstation.conf
}

# The boot unit reapplies the late sysctl file.
write_sysctl_unit() {
    sed "s|__HF_BASE__|${CONFIG_BASE_DIRECTORY}|g" "$(locate_config_file system/sysctl/sysctl.service)" \
        >/etc/systemd/system/liltress-workstation-sysctl.service
    rm -f /etc/systemd/system/docker.service.wants/liltress-workstation-sysctl.service
    rm -f /etc/systemd/system/libvirtd.service.wants/liltress-workstation-sysctl.service
    run_silent "${INSTALL_WATCHER}" "configure.sysctl.error" systemctl daemon-reload
    run_silent "${INSTALL_WATCHER}" "configure.sysctl.error" systemctl enable --now liltress-workstation-sysctl.service
    run_silent "${INSTALL_WATCHER}" "configure.sysctl.error" sysctl --system
}

# New connections inherit a disabled IPv6 method.
write_ipv6_nm_file() {
    ensure_directory /etc/NetworkManager/conf.d 755
    grep -v '^#' "$(locate_config_file system/sysctl/networkmanager.conf)" \
        >/etc/NetworkManager/conf.d/91-liltress-workstation-ipv6.conf
    chmod 644 /etc/NetworkManager/conf.d/91-liltress-workstation-ipv6.conf
}

# Saved Ethernet and Wi-Fi connections stop asking for IPv6.
apply_ipv6_nm_connections() {
    local uuid ctype
    command -v nmcli >/dev/null 2>&1 || return 0
    while IFS=: read -r uuid ctype; do
        [[ -n "${uuid}" ]] || continue
        case "${ctype}" in
            802-3-ethernet | 802-11-wireless | gsm | cdma)
                run_optional "${INSTALL_WATCHER}" "configure.ipv6-nm.error" nmcli connection modify "${uuid}" \
                    ipv6.method disabled
                ;;
        esac
    done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null || true)
}

# NetworkManager reloads after the drop-in and the saved connections.
apply_ipv6_nm() {
    log_info "${INSTALL_WATCHER}" "configure.ipv6-nm"
    write_ipv6_nm_file
    apply_ipv6_nm_connections
    if command -v nmcli >/dev/null 2>&1; then
        run_optional "${INSTALL_WATCHER}" "configure.ipv6-nm.error" nmcli general reload
    fi
    log_success "${INSTALL_WATCHER}" "configure.ipv6-nm-applied"
}

sysctl_configure_01_apply() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    require_root
    log_info "${INSTALL_WATCHER}" "configure.ipv6-disabled-user-namespaces-active"
    write_sysctl_file
    write_sysctl_unit
    log_success "${INSTALL_WATCHER}" "configure.sysctl-applied"
}

sysctl_configure_02_ipv6() {
    apply_ipv6_nm
}

sysctl_configure() {
    sysctl_configure_01_apply "$@"
    sysctl_configure_02_ipv6
}

sysctl_configure "$@"

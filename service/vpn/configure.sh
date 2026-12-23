#!/usr/bin/env bash
# =============================================================================
# File       : service/vpn/configure.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Place the tunnel units, the route tables, and the network dispatcher.
# Note       : Each unit file receives the product directory.
# -----------------------------------------------------------------------------


render_vpn_unit() {
    local name="$1" src dest
    src="$(locate_config_file "service/vpn/${name}")" || log_error "${INSTALL_WATCHER}" "vpn.profile.invalid" "${name}"
    dest="/etc/systemd/system/${name}"
    if [[ -f "${dest}" ]]; then
        copy_backup "${dest}"
    fi
    sed "s|@ROOT@|${INSTALL_DIRECTORY}|g" "${src}" >"${dest}"
    chmod 644 "${dest}"
}

# Existing profile directories stay closed after configure.
set_vpn_profile_modes() {
    local home="$1"
    local proto=""
    local directory=""
    for proto in wireguard openvpn; do
        [[ -d "${home}/${proto}" ]] || continue
        chmod 700 "${home}/${proto}"
        for directory in "${home}/${proto}"/*; do
            [[ -d "${directory}" ]] || continue
            chmod 700 "${directory}"
        done
    done
}

vpn_configure_run_01_run() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    if [[ -z "${PRODUCT_ROOT:-}" ]]; then
        PRODUCT_ROOT="${INSTALL_DIRECTORY}"
        export PRODUCT_ROOT
    fi
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/config/global.conf"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/service/vpn/lib.sh"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/service/vpn/state.sh"
    require_root
}

vpn_configure_run_02_get() {
    home="$(get_vpn_home)"
    install -d -m 700 "${home}"
    install -d -m 700 "${home}/wireguard" "${home}/openvpn"
    write_vpn_state
    install -m 600 "$(locate_config_file service/vpn/vpn.conf)" "${home}/vpn.conf"
    if [[ ! -f "${home}/bypass.cidrs" ]]; then
        install -m 600 "$(locate_config_file service/vpn/bypass.cidrs)" "${home}/bypass.cidrs"
    fi
    chmod 600 "${home}/vpn.conf"
    if [[ -f "${home}/bypass.cidrs" ]]; then
        chmod 600 "${home}/bypass.cidrs"
    fi
    set_vpn_profile_modes "${home}"
    install -d -m 755 /etc/iproute2/rt_tables.d
    rt_file="/etc/iproute2/rt_tables.d/liltress-vpn.conf"
    if [[ -f "${rt_file}" ]]; then
        copy_backup "${rt_file}"
    fi
    printf '17820 w_vpn\n17821 w_direct\n' >"${rt_file}"
    chmod 644 "${rt_file}"
    disp_directory="/etc/NetworkManager/dispatcher.d"
    disp_dest="${disp_directory}/10-liltress-workstation-vpn"
    install -d -m 755 "${disp_directory}"
    if [[ -f "${disp_dest}" ]]; then
        copy_backup "${disp_dest}"
    fi
    sed "s|@ROOT@|${INSTALL_DIRECTORY}|g" "${INSTALL_DIRECTORY}/service/vpn/nm-dispatcher.sh" >"${disp_dest}"
    chmod 755 "${disp_dest}"
    render_vpn_unit w-vpn-killswitch.service
    render_vpn_unit w-vpn.service
    render_vpn_unit w-vpn-watch.service
    render_vpn_unit w-vpn-watch.timer
    run_silent "${INSTALL_WATCHER}" "vpn.install.fail" systemctl daemon-reload
    load_vpn_settings
    apply_vpn_systemd
    log_success "${INSTALL_WATCHER}" "vpn.configure.ok"
}

vpn_configure_run() {
    vpn_configure_run_01_run "$@"
    vpn_configure_run_02_get "$@"
}

vpn_configure_run "$@"

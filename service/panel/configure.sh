#!/usr/bin/env bash
# =============================================================================
# File       : service/panel/configure.sh
# Updated at : 2026-12-15
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render the panel scripts, the sudoers file, and the unit.
# Note       : A symlink is left unchanged so the shared source stays intact.
# -----------------------------------------------------------------------------


get_panel_product() {
    if [[ -f "${INSTALL_DIRECTORY}/script/verify/matrix.sh" ]]; then
        printf '%s\n' "server"
        return 0
    fi
    printf '%s\n' "workstation"
}

# Installed copies are regular files. The shared source keeps the token.
render_panel_script() {
    local name="$1"
    local path="${INSTALL_DIRECTORY}/service/panel/script/${name}"
    local root="${INSTALL_DIRECTORY}"
    local temp="${path}.tmp"
    if [[ -L "${path}" ]]; then
        log_error "${INSTALL_WATCHER}" "install.panel-link"
    fi
    sed "s|__PANEL_ROOT__|${root}|g" "${path}" >"${temp}"
    mv -f -- "${temp}" "${path}"
    chmod 755 "${path}"
}

write_panel_sudoers() {
    local out="/etc/sudoers.d/liltress-panel"
    local bin="/usr/local/bin/liltress"
    local root="${INSTALL_DIRECTORY}/service/panel/script"
    log_info "${INSTALL_WATCHER}" "install.panel-sudoers"
    printf '%s\n' "# Liltress panel" \
        "panelkeeper ALL=(root) NOPASSWD: ${bin} maintain target list, ${bin} maintain target apply, ${bin} maintain target add *, ${bin} maintain target del *, ${bin} maintain alert list, ${bin} maintain alert clear, ${bin} maintain alert show *, ${bin} maintain alert archive *, ${bin} maintain alert del *, ${bin} vpn list, ${bin} vpn dirs, ${bin} vpn dirs *, ${bin} vpn rm *, ${bin} vpn import openvpn *, ${bin} vpn import wireguard *, ${bin} vpn status, ${bin} vpn test *, ${bin} vpn switch *, ${bin} vpn mode on, ${bin} vpn mode off, ${bin} vpn default, ${bin} vpn default off, ${bin} vpn default *, ${bin} vpn refresh-endpoint *, ${bin} vpn bypass, ${bin} vpn bypass reload, ${root}/read-text.sh, ${root}/pin.sh" \
        >"${out}"
    chmod 440 "${out}"
    chown root:root "${out}"
    if command -v visudo >/dev/null 2>&1; then
        if ! visudo -cf "${out}" >/dev/null; then
            rm -f -- "${out}"
            log_error "${INSTALL_WATCHER}" "install.sudoers.invalid"
        fi
    fi
    log_success "${INSTALL_WATCHER}" "install.panel-sudoers-ready"
}

write_panel_unit() {
    local product="$1"
    local source="${INSTALL_DIRECTORY}/service/panel/keeper.service"
    local dest="/etc/systemd/system/liltress-panel.service"
    sed -e "s|__INSTALL_DIRECTORY__|${INSTALL_DIRECTORY}|g" \
        -e "s|__PANEL_PRODUCT__|${product}|g" \
        "${source}" >"${dest}"
    chmod 644 "${dest}"
}

enable_panel_unit() {
    run_silent "${INSTALL_WATCHER}" "install.panel.error" systemctl daemon-reload
    # A unit created in this step is not loaded. reset-failed then exits 1.
    if systemctl is-failed --quiet liltress-panel.service; then
        run_silent "${INSTALL_WATCHER}" "install.panel.error" systemctl reset-failed liltress-panel.service
    fi
    run_silent "${INSTALL_WATCHER}" "install.panel.error" systemctl enable --now liltress-panel.service
}

configure_panel_run() {
    local product=""
    product="$(get_panel_product)"
    log_info "${INSTALL_WATCHER}" "install.panel-configure"
    render_panel_script read-text.sh
    render_panel_script pin.sh
    chmod 755 "${INSTALL_DIRECTORY}/service/panel/tailnet.sh"
    write_panel_sudoers
    write_panel_unit "${product}"
    run_silent "${INSTALL_WATCHER}" "install.panel.error" bash "${INSTALL_DIRECTORY}/service/panel/script/pin.sh" issue
    enable_panel_unit
    log_success "${INSTALL_WATCHER}" "install.panel-configure-ready"
}

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root
configure_panel_run

#!/usr/bin/env bash
# =============================================================================
# File       : service/panel/install.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install Node.js, the panel account, and the panel modules.
# -----------------------------------------------------------------------------


install_panel_packages() {
    log_info "${INSTALL_WATCHER}" "install.panel-packages"
    run_silent_apt "${INSTALL_WATCHER}" "install -y nodejs node-corepack" "install.panel.error"
    log_success "${INSTALL_WATCHER}" "install.panel-packages-ready"
}

install_panel_account() {
    local login_shell="/usr/sbin/nologin"
    log_info "${INSTALL_WATCHER}" "install.panel-account"
    if ! getent passwd panelkeeper >/dev/null 2>&1; then
        run_silent "${INSTALL_WATCHER}" "install.panel.error" \
            useradd --system --create-home --home-dir /var/lib/liltress-panel \
            --shell "${login_shell}" panelkeeper
    fi
    log_success "${INSTALL_WATCHER}" "install.panel-account-ready"
}

install_panel_modules() {
    local panel="${INSTALL_DIRECTORY}/service/panel"
    log_info "${INSTALL_WATCHER}" "install.panel-modules"
    run_silent "${INSTALL_WATCHER}" "install.panel.error" \
        env COREPACK_ENABLE_DOWNLOAD_PROMPT=0 CI=1 \
        corepack npm ci --omit=dev --prefix "${panel}"
    log_success "${INSTALL_WATCHER}" "install.panel-modules-ready"
}

install_panel_run() {
    install_panel_packages
    install_panel_account
    install_panel_modules
}

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root
install_panel_run

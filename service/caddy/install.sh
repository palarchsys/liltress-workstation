#!/usr/bin/env bash
# =============================================================================
# File       : service/caddy/install.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install the local reverse proxy for the panel name.
# -----------------------------------------------------------------------------


# Ubuntu is enough when its index already lists the package.
check_caddy_package() {
    apt-cache show caddy >/dev/null 2>&1
}

# Cloudsmith is the fallback. A key that already verifies stays in place.
install_caddy_key() {
    local key="/etc/apt/keyrings/caddy-stable.gpg"
    ensure_directory /etc/apt/keyrings 755
    if check_repository_key "${key}"; then
        return 0
    fi
    rm -f -- "${key}"
    log_info "${INSTALL_WATCHER}" "install.caddy-key"
    install_repository_key "https://dl.cloudsmith.io/public/caddy/stable/gpg.key" "${key}"
    log_success "${INSTALL_WATCHER}" "install.caddy-key-ready"
}

install_caddy_repository() {
    local key="/etc/apt/keyrings/caddy-stable.gpg"
    local list="/etc/apt/sources.list.d/caddy-stable.list"
    local arch=""
    arch="$(dpkg --print-architecture)"
    log_info "${INSTALL_WATCHER}" "install.caddy-repository"
    tee "${list}" >/dev/null <<EOF
deb [arch=${arch} signed-by=${key}] https://dl.cloudsmith.io/public/caddy/stable/deb/debian any-version main
EOF
    chmod 644 "${list}"
    log_success "${INSTALL_WATCHER}" "install.caddy-repository-ready"
}

# A new list stays invisible until the package index is refreshed.
install_caddy_index() {
    if check_caddy_package; then
        return 0
    fi
    install_caddy_key
    install_caddy_repository
    stop_apt_daily
    DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a \
        run_silent "${INSTALL_WATCHER}" "install.caddy.error" apt-get update
}

install_caddy_run() {
    log_info "${INSTALL_WATCHER}" "install.caddy-package"
    install_caddy_index
    run_silent_apt "${INSTALL_WATCHER}" "install -y caddy" "install.caddy.error"
    log_success "${INSTALL_WATCHER}" "install.caddy-package-ready"
}

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root
install_caddy_run

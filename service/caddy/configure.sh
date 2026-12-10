#!/usr/bin/env bash
# =============================================================================
# File       : service/caddy/configure.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Publish the panel on the local name lil.tress.
# Note       : The site stays on the loopback and does not ask for a public certificate.
# -----------------------------------------------------------------------------


# The fragment is not the file Caddy loads. The installed copy is.
write_caddy_site() {
    local source=""
    source="$(locate_config_file service/caddy/site.conf)"
    install -m 644 "${source}" /etc/caddy/Caddyfile
}

# Caddy does not publish this name, so the hosts file must.
write_caddy_host() {
    local line="127.0.0.1 lil.tress"
    if grep -qxF "${line}" /etc/hosts; then
        return 0
    fi
    printf '%s\n' "${line}" >>/etc/hosts
}

enable_caddy_unit() {
    run_silent "${INSTALL_WATCHER}" "install.caddy.error" caddy validate --config /etc/caddy/Caddyfile
    run_silent "${INSTALL_WATCHER}" "install.caddy.error" systemctl daemon-reload
    run_silent "${INSTALL_WATCHER}" "install.caddy.error" systemctl enable --now caddy
    run_silent "${INSTALL_WATCHER}" "install.caddy.error" systemctl restart caddy
}

configure_caddy_run() {
    log_info "${INSTALL_WATCHER}" "install.caddy-configure"
    write_caddy_site
    log_info "${INSTALL_WATCHER}" "install.caddy-host"
    write_caddy_host
    enable_caddy_unit
    log_success "${INSTALL_WATCHER}" "install.caddy-ready"
}

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root
configure_caddy_run

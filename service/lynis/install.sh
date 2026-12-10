#!/usr/bin/env bash
# =============================================================================
# File       : service/lynis/install.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install the security auditor from its signed repository.
# -----------------------------------------------------------------------------


INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root

log_info "${INSTALL_WATCHER}" "install.creation-of-etc-apt-keyrings"
ensure_directory /etc/apt/keyrings 755

LYNIS_KEY="/etc/apt/keyrings/cisofy-software.gpg"
LYNIS_LIST="/etc/apt/sources.list.d/lynis.list"

if ! check_repository_key "${LYNIS_KEY}"; then
    rm -f -- "${LYNIS_KEY}"
    log_info "${INSTALL_WATCHER}" "install.download-of-the-key-gpg-lynis"
    install_repository_key "https://packages.cisofy.com/keys/cisofy-software-public.key" "${LYNIS_KEY}"
    log_success "${INSTALL_WATCHER}" "install.key-gpg-lynis-installed"
fi

log_info "${INSTALL_WATCHER}" "install.configuration-of-the-repository-lynis"
tee "${LYNIS_LIST}" >/dev/null <<EOF
deb [arch=$(dpkg --print-architecture) signed-by=${LYNIS_KEY}] https://packages.cisofy.com/community/lynis/deb/ stable main
EOF
chmod 644 "${LYNIS_LIST}"
log_success "${INSTALL_WATCHER}" "install.repository-lynis-configured"

log_info "${INSTALL_WATCHER}" "install.installation-of-lynis"
run_silent_apt "${INSTALL_WATCHER}" "install -y lynis --no-install-recommends" "install.lynis.error"
# Lynis ships no timer unit.
DPKG_MAINTSCRIPT_PACKAGE=lynis deb-systemd-helper purge lynis.timer >/dev/null 2>&1 || true
DPKG_MAINTSCRIPT_PACKAGE=lynis deb-systemd-helper purge lynis.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/timers.target.wants/lynis.timer \
    /var/lib/systemd/deb-systemd-helper-enabled/lynis.timer.dsh-also \
    /var/lib/systemd/deb-systemd-helper-enabled/lynis.service.dsh-also
systemctl daemon-reload >/dev/null 2>&1 || true
log_success "${INSTALL_WATCHER}" "install.lynis-installed"

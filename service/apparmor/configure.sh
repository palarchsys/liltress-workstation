#!/usr/bin/env bash
# =============================================================================
# File       : service/apparmor/configure.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Enable AppArmor, install the clamd snippet, and detect unshipped profiles.
# -----------------------------------------------------------------------------


INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
require_root

log_info "${INSTALL_WATCHER}" "configure.activation-of-apparmor"
run_silent "${INSTALL_WATCHER}" "configure.apparmor.error" systemctl enable --now apparmor
log_success "${INSTALL_WATCHER}" "configure.apparmor-enabled"
log_info "${INSTALL_WATCHER}" "configure.local-snippets-included-by-the-profiles-ubuntu"
# The Ubuntu profile does not allow the on-access trees or the virus event.
grep -v '^#' "$(locate_config_file service/apparmor/clamd-local.conf)" >/etc/apparmor.d/local/usr.sbin.clamd
log_success "${INSTALL_WATCHER}" "configure.snippet-clamav-local-kept"
log_info "${INSTALL_WATCHER}" "log.detection-of-the-profiles-userns"
bash "${INSTALL_DIRECTORY}/service/apparmor/detect-and-apply.sh" "${INSTALL_DIRECTORY}"
log_success "${INSTALL_WATCHER}" "configure.detection-of-the-profiles-finished"

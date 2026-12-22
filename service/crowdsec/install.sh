#!/usr/bin/env bash
# =============================================================================
# File       : service/crowdsec/install.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install CrowdSec from its package repository.
# Note       : A repository download is retried. An existing source stays when the refresh fails.
# -----------------------------------------------------------------------------


INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"

# A reset connection is tried again before the key download is treated as failed.
get_crowdsec_key() {
    local dest="$1"
    curl -fsSL --max-time 20 --retry 4 --retry-delay 2 --retry-all-errors \
        -o "${dest}" -- "https://packagecloud.io/crowdsec/crowdsec/gpgkey" 2>/dev/null
}

check_crowdsec_source() {
    [[ -s /etc/apt/keyrings/crowdsec_crowdsec-archive-keyring.gpg && -s /etc/apt/sources.list.d/crowdsec_crowdsec.list ]] || return 1
    dpkg-query -W crowdsec >/dev/null 2>&1
}

# The new key replaces the source only after the download and the dearmor succeed.
add_crowdsec_source() {
    local key="/etc/apt/keyrings/crowdsec_crowdsec-archive-keyring.gpg"
    local list="/etc/apt/sources.list.d/crowdsec_crowdsec.list"
    local body="" key_tmp=""
    ensure_directory /etc/apt/keyrings 755
    body="$(mktemp)"
    key_tmp="$(mktemp)"
    if get_crowdsec_key "${body}" \
        && gpg --batch --yes --dearmor -o "${key_tmp}" -- "${body}"; then
        install -m 644 "${key_tmp}" "${key}"
        chown root:root "${key}"
        sed "s|__KEY__|${key}|g" "$(locate_config_file service/crowdsec/package.list)" \
            | grep -v '^#' >"${list}"
        chmod 644 "${list}"
        grep -v '^#' "$(locate_config_file service/crowdsec/preferences.conf)" >/etc/apt/preferences.d/crowdsec
        chmod 644 /etc/apt/preferences.d/crowdsec
        rm -f -- "${body}" "${key_tmp}"
        return 0
    fi
    rm -f -- "${body}" "${key_tmp}"
    if check_crowdsec_source; then
        log_warn "${INSTALL_WATCHER}" "install.crowdsec.kept"
        return 0
    fi
    log_error "${INSTALL_WATCHER}" "install.crowdsec.error" "packagecloud.io"
}

# An already installed package stays when apt cannot refresh the repository.
apply_crowdsec_apt() {
    local command="$1"
    local -a args=()
    if ! check_crowdsec_source; then
        run_silent_apt "${INSTALL_WATCHER}" "${command}" "install.crowdsec.error"
        return 0
    fi
    read -r -a args <<<"${command}"
    stop_apt_daily
    sleep 1
    if DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get "${args[@]}" </dev/null >/dev/null 2>&1; then
        return 0
    fi
    log_warn "${INSTALL_WATCHER}" "install.crowdsec.kept"
}

install_crowdsec_package() {
    local cs_ver=""
    log_info "${INSTALL_WATCHER}" "install.record-of-the-repository-crowdsec"
    add_crowdsec_source
    apply_crowdsec_apt "update"
    log_success "${INSTALL_WATCHER}" "install.repository-crowdsec-saved"
    log_info "${INSTALL_WATCHER}" "install.installation-of-crowdsec"
    apply_crowdsec_apt "install -y crowdsec crowdsec-firewall-bouncer-nftables"
    cs_ver="$(dpkg-query -W -f '${Version}' crowdsec 2>/dev/null || true)"
    if [[ "${cs_ver}" == 1.4.* ]]; then
        log_error "${INSTALL_WATCHER}" "install.crowdsec-comes-of-the-repository-ubuntu-no-packa" "${cs_ver}"
    fi
    run_silent "${INSTALL_WATCHER}" "install.crowdsec.error" systemctl daemon-reload
    log_success "${INSTALL_WATCHER}" "install.crowdsec-installed" "${cs_ver}"
}
require_root

install_crowdsec_package

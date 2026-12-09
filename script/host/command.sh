#!/usr/bin/env bash
# =============================================================================
# File       : script/host/command.sh
# Updated at : 2026-12-06
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Expose the product liltress command to the four install accounts.
# Note       : The link target is the same file as ./liltress in the install root.
# -----------------------------------------------------------------------------


install_command_link() {
    local source="${INSTALL_DIRECTORY}/liltress"
    [[ -f "${source}" ]] || log_error "${INSTALL_WATCHER}" "log.file-not-found" "${source}"
    chmod 755 "${source}"
    mkdir -p /usr/local/bin
    ln -sfn "${source}" /usr/local/bin/liltress
}

write_command_profile() {
    printf '%s\n' '# liltress-command' 'export PATH="/usr/local/bin:${PATH}"' >/etc/profile.d/liltress.sh
    chmod 644 /etc/profile.d/liltress.sh
}

write_command_shell() {
    local file="$1"
    local owner="$2"
    local directory
    directory="$(dirname -- "${file}")"
    [[ -d "${directory}" ]] || return 0
    if [[ -f "${file}" ]] && grep -Fq '# liltress-command' "${file}"; then
        return 0
    fi
    if [[ ! -f "${file}" ]]; then
        install -o "${owner}" -m 644 /dev/null "${file}"
    fi
    printf '\n%s\n%s\n' '# liltress-command' 'export PATH="/usr/local/bin:${PATH}"' >>"${file}"
}

add_command_account() {
    local name="$1"
    local home
    [[ -n "${name}" ]] || return 0
    if [[ "${name}" == "root" ]]; then
        write_command_shell /root/.bashrc root
        return 0
    fi
    home="$(getent passwd "${name}" | awk -F: '{print $6}')"
    [[ -n "${home}" ]] || return 0
    write_command_shell "${home}/.bashrc" "${name}"
}

add_command_accounts() {
    local ssh_name="${MAIN_USER:-}"
    if [[ -z "${ssh_name}" ]]; then
        ssh_name="${SSH_USER:-}"
    fi
    get_current_user
    add_command_account "${CURRENT_USER}"
    add_command_account "${ssh_name}"
    add_command_account root
    add_command_account panelkeeper
}

install_command_run() {
    log_info "${INSTALL_WATCHER}" "install.command"
    install_command_link
    write_command_profile
    add_command_accounts
    log_success "${INSTALL_WATCHER}" "install.command-ready"
}

set -euo pipefail

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"
source "${INSTALL_DIRECTORY}/core/host/account.sh"
require_root
install_command_run

#!/usr/bin/env bash
# =============================================================================
# File       : service/tailscale/install.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install Tailscale from the signed apt repository.
# Note       : The daemon starts here. The login happens in configure.sh.
# Note       : A repository download is retried. An existing source stays when the refresh fails.
# -----------------------------------------------------------------------------


INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
source "${INSTALL_DIRECTORY}/config/global.conf"

read_os_codename() {
    local codename=""
    codename="$(sed -n 's/^VERSION_CODENAME=//p' /etc/os-release)"
    codename="${codename%\"}"
    codename="${codename#\"}"
    printf '%s\n' "${codename}"
}

# A reset connection is tried again before the download is treated as failed.
get_tailscale_file() {
    local url="$1"
    local dest="$2"
    curl -fsSL --max-time 20 --retry 4 --retry-delay 2 --retry-all-errors \
        -o "${dest}" -- "${url}" 2>/dev/null
}

# 0 when the suite answers, 1 when the index is absent, 2 when the host stays unreachable.
check_tailscale_suite() {
    local suite="$1"
    local code=""
    code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 \
        --retry 4 --retry-delay 2 --retry-all-errors \
        "https://pkgs.tailscale.com/stable/ubuntu/${suite}.tailscale-keyring.list" \
        2>/dev/null || true)"
    [[ "${code}" == "200" ]] && return 0
    [[ "${code}" == "404" ]] && return 1
    return 2
}

# A network failure stops the search. Only a missing index tries the next suite.
locate_tailscale_fallback() {
    local host="$1"
    local suite status=0
    for suite in resolute questing plucky oracular noble jammy; do
        [[ "${suite}" == "${host}" ]] && continue
        status=0
        check_tailscale_suite "${suite}" || status=$?
        [[ "${status}" -eq 0 ]] && printf '%s\n' "${suite}" && return 0
        [[ "${status}" -eq 2 ]] && return 2
    done
    return 1
}

locate_tailscale_suite() {
    local host status=0
    host="$(read_os_codename)"
    check_tailscale_suite "${host}" || status=$?
    if [[ "${status}" -eq 0 ]]; then
        printf '%s\n' "${host}"
        return 0
    fi
    if [[ "${status}" -eq 2 ]]; then
        return 2
    fi
    locate_tailscale_fallback "${host}"
}

check_tailscale_source() {
    local key="/usr/share/keyrings/tailscale-archive-keyring.gpg"
    [[ -s "${key}" && -s /etc/apt/sources.list.d/tailscale.list ]] || return 1
    command -v tailscale >/dev/null 2>&1
}

# The new files replace the source only after both downloads succeed.
add_tailscale_source() {
    local suite="$1"
    local key="/usr/share/keyrings/tailscale-archive-keyring.gpg"
    local key_tmp="" list_tmp=""
    install -d -m 755 /usr/share/keyrings /etc/apt/sources.list.d
    key_tmp="$(mktemp)"
    list_tmp="$(mktemp)"
    if get_tailscale_file "https://pkgs.tailscale.com/stable/ubuntu/${suite}.noarmor.gpg" "${key_tmp}" \
        && get_tailscale_file "https://pkgs.tailscale.com/stable/ubuntu/${suite}.tailscale-keyring.list" "${list_tmp}"; then
        install -m 644 "${key_tmp}" "${key}"
        install -m 644 "${list_tmp}" /etc/apt/sources.list.d/tailscale.list
        rm -f -- "${key_tmp}" "${list_tmp}"
        return 0
    fi
    rm -f -- "${key_tmp}" "${list_tmp}"
    if check_tailscale_source; then
        log_warn "${INSTALL_WATCHER}" "install.tailscale.kept"
        return 0
    fi
    log_error "${INSTALL_WATCHER}" "install.tailscale.missing"
}

# An already installed package stays when apt cannot refresh the repository.
apply_tailscale_apt() {
    if ! check_tailscale_source; then
        run_silent_apt "${INSTALL_WATCHER}" "update" "install.tailscale.missing"
        run_silent_apt "${INSTALL_WATCHER}" "install -y tailscale" "install.tailscale.missing"
        return 0
    fi
    stop_apt_daily
    sleep 1
    if DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get update </dev/null >/dev/null 2>&1 \
        && DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y tailscale </dev/null >/dev/null 2>&1; then
        return 0
    fi
    log_warn "${INSTALL_WATCHER}" "install.tailscale.kept"
}

install_tailscale_package() {
    local suite=""
    suite="$(locate_tailscale_suite)" || true
    log_info "${INSTALL_WATCHER}" "install.tailscale.start"
    if [[ -n "${suite}" ]]; then
        log_info "${INSTALL_WATCHER}" "install.tailscale.suite" "${suite}"
        add_tailscale_source "${suite}"
    elif check_tailscale_source; then
        log_warn "${INSTALL_WATCHER}" "install.tailscale.kept"
    else
        log_error "${INSTALL_WATCHER}" "install.tailscale.missing"
    fi
    apply_tailscale_apt
    systemctl enable --now tailscaled
    log_success "${INSTALL_WATCHER}" "install.tailscale.ready"
}
require_root

install_tailscale_package

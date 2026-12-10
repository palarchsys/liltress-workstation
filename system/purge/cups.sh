#!/usr/bin/env bash
# =============================================================================
# File       : system/purge/cups.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Drop printing packages that are present, and note when none are.
# -----------------------------------------------------------------------------


# A library stays when an installed package outside this purge still depends on it.
check_cups_holders() {
    local package="$1"
    local holder=""
    local holders=""
    if ! holders="$(apt-cache rdepends --installed --important "${package}" 2>/dev/null)"; then
        return 1
    fi
    while IFS= read -r holder; do
        if [[ -z "${holder}" || "${holder}" == "${package}" ]]; then
            continue
        fi
        if ! printf '%s\n' "${cups_pkgs[@]}" | grep -qx "${holder}"; then
            return 1
        fi
    done < <(printf '%s\n' "${holders}" | awk 'NR>2 {print $1}')
    return 0
}

# A later pass accepts a library once every depender is already selected.
add_cups_libraries() {
    local package=""
    local added=1
    while [[ "${added}" -eq 1 ]]; do
        added=0
        while IFS= read -r package; do
            if [[ -z "${package}" ]]; then
                continue
            fi
            if printf '%s\n' "${cups_pkgs[@]}" | grep -qx "${package}"; then
                continue
            fi
            if check_cups_holders "${package}"; then
                cups_pkgs+=("${package}")
                added=1
            fi
        done < <(dpkg-query -W -f '${Status} ${Package}\n' 'libcups*' 2>/dev/null | awk '/^install ok installed / {print $4}' || true)
    done
}

# Printing is leaving, so the installing account leaves lpadmin.
remove_cups_admin() {
    if id -nG "${CURRENT_USER}" 2>/dev/null | tr ' ' '\n' | grep -qx lpadmin; then
        gpasswd -d "${CURRENT_USER}" lpadmin >/dev/null || true
    fi
}

purge_cups_run_01_install() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    require_root
    get_current_user
    local_p=""
    local_unit=""
    cups_pkgs=()
    for local_p in cups cups-daemon cups-browsed cups-core-drivers cups-server-common cups-filters \
        bluez-cups cups-bsd cups-client cups-common cups-filters-core-drivers cups-ipp-utils \
        cups-pk-helper cups-ppdc ipp-usb legacy-printer-app python3-cups python3-cupshelpers; do
        if dpkg-query -W -f '${Status}\n' "${local_p}" 2>/dev/null | grep -q 'install ok'; then
            cups_pkgs+=("${local_p}")
        fi
    done
    while IFS= read -r local_p; do
        if [[ -n "${local_p}" ]]; then
            cups_pkgs+=("${local_p}")
        fi
    done < <(dpkg-query -W -f '${Status} ${Package}\n' 'printer-driver-*' 'system-config-printer-*' 2>/dev/null | awk '/^install ok installed / {print $4}' || true)
    if dpkg-statoverride --list /etc/cups/cupsd.conf >/dev/null 2>&1; then
        dpkg-statoverride --remove /etc/cups/cupsd.conf >/dev/null 2>&1 || true
    fi
    add_cups_libraries
}

purge_cups_run_02_install() {
    if [[ ${#cups_pkgs[@]} -gt 0 ]]; then
        log_info "${INSTALL_WATCHER}" "log.purge-of-cups" "${cups_pkgs[*]}"
        # The unit listens on every interface.
        timeout 20 systemctl mask --now legacy-printer-app.service >/dev/null 2>&1 || true
        for local_unit in cups.socket cups.path cups-browsed.socket cups-browsed.service cups.service ipp-usb.service legacy-printer-app.service; do
            timeout 20 systemctl disable --now "${local_unit}" >/dev/null 2>&1 || true
            timeout 20 systemctl stop "${local_unit}" >/dev/null 2>&1 || true
            systemctl kill "${local_unit}" >/dev/null 2>&1 || true
        done
        run_silent_apt "${INSTALL_WATCHER}" "purge -y ${cups_pkgs[*]}" "install.purge.error"
        remove_cups_admin
        log_success "${INSTALL_WATCHER}" "log.cups-purged"
    else
        log_info "${INSTALL_WATCHER}" "log.check-of-cups"
        timeout 20 systemctl mask --now legacy-printer-app.service >/dev/null 2>&1 || true
        remove_cups_admin
        log_success "${INSTALL_WATCHER}" "log.cups-absent"
    fi
}

purge_cups_run() {
    purge_cups_run_01_install "$@"
    purge_cups_run_02_install "$@"
}

purge_cups_run "$@"

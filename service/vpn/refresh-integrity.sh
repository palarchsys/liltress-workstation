#!/usr/bin/env bash
# =============================================================================
# File       : service/vpn/refresh-integrity.sh
# Updated at : 2026-12-16
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Refresh the integrity databases after a tunnel change.
# Note       : A stamp records that this visit ran.
# -----------------------------------------------------------------------------


# A long rebuild stays quiet. A line every fifteen seconds keeps the panel waiting.
announce_vpn_wait() {
    local pid="$1" name="$2"
    while kill -0 "${pid}" 2>/dev/null; do
        sleep 15
        if ! kill -0 "${pid}" 2>/dev/null; then
            return 0
        fi
        log_info "${INSTALL_WATCHER:-BASH}" "vpn.wait.still" "${name}"
    done
}

# A pipe holds the first sentence until the child exits. Line buffering lets it out.
start_vpn_loud() {
    if command -v stdbuf >/dev/null 2>&1; then
        stdbuf -oL -eL "$@" &
        return 0
    fi
    "$@" &
}

run_vpn_loud() {
    local label="$1" name="$2"
    shift 2
    local pid pulse rc=0
    log_info "${INSTALL_WATCHER:-BASH}" "${label}"
    start_vpn_loud "$@"
    pid=$!
    announce_vpn_wait "${pid}" "${name}" &
    pulse=$!
    wait "${pid}" || rc=$?
    wait "${pulse}" 2>/dev/null || true
    return "${rc}"
}

refresh_aide_database() {
    if [[ -f /etc/aide/aide.conf && -f "${root}/service/aide/refresh-db.sh" ]]; then
        if ! run_vpn_loud "vpn.integrity.aide-run" "AIDE" bash "${root}/service/aide/refresh-db.sh"; then
            log_warn "${INSTALL_WATCHER}" "vpn.integrity.aide"
        fi
        wrote=1
    else
        log_info "${INSTALL_WATCHER}" "vpn.integrity.skip" "aide"
    fi
}

refresh_rkhunter_database() {
    if command -v rkhunter >/dev/null 2>&1 && [[ -f "${root}/service/rkhunter/refresh-db.sh" ]]; then
        if ! run_vpn_loud "vpn.integrity.rkhunter-run" "rkhunter" bash "${root}/service/rkhunter/refresh-db.sh"; then
            log_warn "${INSTALL_WATCHER}" "vpn.integrity.rkhunter"
        fi
        wrote=1
    else
        log_info "${INSTALL_WATCHER}" "vpn.integrity.skip" "rkhunter"
    fi
}

refresh_path_stamp() {
    local base list stamp current path
    base="$(get_product_base)"
    list="${base}/config/service/integrity/paths.list"
    if [[ ! -f "${list}" ]]; then
        log_info "${INSTALL_WATCHER}" "vpn.integrity.skip" "integrity"
        return 0
    fi
    if ! stamp="$(get_watchdog_runtime_file "${base}" integrity.sha256)"; then
        log_error "${INSTALL_WATCHER}" "vpn.integrity.stamp"
        return 0
    fi
    current="$(mktemp)"
    trap 'rm -f "${current}"' EXIT
    while read -r path; do
        [[ -n "${path}" && "${path}" != \#* && -f "${path}" ]] || continue
        sha256sum -- "${path}"
    done <"${list}" | sort >"${current}"
    mkdir -p -- "$(dirname -- "${stamp}")"
    if ! cat "${current}" >"${stamp}"; then
        log_error "${INSTALL_WATCHER}" "vpn.integrity.stamp"
    fi
    chmod 600 "${stamp}"
    wrote=1
}

set -euo pipefail

if [[ "${VPN_SKIP_INTEGRITY:-0}" == "1" ]]; then
    exit 0
fi

if [[ -n "${VPN_INTEGRITY_MARK:-}" ]]; then
    printf 'ran\n' >>"${VPN_INTEGRITY_MARK}"
fi

if [[ "${EUID}" -ne 0 ]]; then
    exit 0
fi

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
# shellcheck disable=SC1091
source "${root}/core/boot/lib.sh"
# shellcheck disable=SC1091
source "${root}/config/global.conf"
# shellcheck disable=SC1091
source "${root}/core/watchdog/base.sh"

INSTALL_WATCHER="${INSTALL_WATCHER:-BASH}"
log_info "${INSTALL_WATCHER}" "vpn.integrity.start"
wrote=0

refresh_aide_database
refresh_rkhunter_database
refresh_path_stamp

if [[ "${wrote}" -eq 1 ]]; then
    log_success "${INSTALL_WATCHER}" "vpn.integrity.ok"
fi

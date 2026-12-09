#!/usr/bin/env bash
# =============================================================================
# File       : service/panel/script/read-text.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Print one allowlisted catalog file from the panel root.
# Note       : The root token is replaced on the installed copy.
# -----------------------------------------------------------------------------


# The marker is split so a later substitution leaves this comparison intact.
get_panel_root() {
    local root="${panel_root}"
    local marker="__PANEL_""ROOT__"
    if [[ "${root}" == "${marker}" ]]; then
        root="${PANEL_ROOT:-}"
    fi
    printf '%s\n' "${root}"
}

check_panel_name() {
    case "$1" in
        config/security_target/base.json | \
            config/security_target/entries.json | \
            config/security_target/forced.json | \
            config/security_action/values.json | \
            config/security_action/aide.json | \
            config/security_action/clamav.json | \
            config/security_action/clamonacc.json | \
            config/security_action/auditd.json | \
            config/security_action/fingerprint.json | \
            config/security_action/rkhunter.json | \
            config/security_action/chkrootkit.json | \
            config/security_action/usbguard.json | \
            config/service/usbguard/daemon.conf | \
            config/service/usbguard/hid.rules)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# A link that leaves the root is not a catalog file.
check_panel_file() {
    local root="$1"
    local file="$2"
    local real=""
    if [[ ! -f "${file}" ]]; then
        return 1
    fi
    if [[ -L "${file}" ]]; then
        real="$(readlink -f -- "${file}" 2>/dev/null || true)"
        [[ "${real}" == "${root}/"* ]] || return 1
    fi
    return 0
}

read_panel_text() {
    local relative="$1"
    local root=""
    local file=""
    root="$(get_panel_root)"
    if [[ -z "${root}" || ! -d "${root}" ]]; then
        return 1
    fi
    check_panel_name "${relative}" || return 1
    file="${root}/${relative}"
    check_panel_file "${root}" "${file}" || return 1
    cat -- "${file}"
}

set -euo pipefail
panel_root="__PANEL_ROOT__"
read_panel_text "${1:-}"

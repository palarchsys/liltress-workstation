#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/usbguard.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Allow one USBGuard device hash and keep that rule.
# Note       : The hash is the finding path written by the chain.
# -----------------------------------------------------------------------------


check_usbguard_hash() {
    [[ "${1:-}" =~ ^[A-Za-z0-9+/=]+$ ]]
}

require_usbguard_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf '%s\n' "run this command with sudo" >&2
        exit 1
    fi
}

allow_usbguard_present() {
    local hash="$1" line="" ident=""
    command -v usbguard >/dev/null 2>&1 || return 1
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ "${line}" == *"hash \"${hash}\""* ]] || continue
        ident="${line%%:*}"
        [[ "${ident}" =~ ^[0-9]+$ ]] || continue
        usbguard allow-device "${ident}"
        return 0
    done < <(usbguard list-devices 2>/dev/null || true)
}

run_usbguard_allow() {
    local hash="${1:-}"
    require_usbguard_root
    if ! check_usbguard_hash "${hash}"; then
        printf '%s\n' "usbguard hash missing" >&2
        exit 1
    fi
    command -v usbguard >/dev/null 2>&1 || exit 1
    usbguard append-rule "allow hash \"${hash}\""
    allow_usbguard_present "${hash}" || true
}

run_usbguard_allow "$@"

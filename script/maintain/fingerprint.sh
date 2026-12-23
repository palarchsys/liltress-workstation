#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/fingerprint.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Rewrite the fingerprint seal from the current watched files.
# Note       : The saved stamp stays in place until this refresh succeeds.
# -----------------------------------------------------------------------------


read_fingerprint_base() {
    local directory
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    printf '%s\n' "${directory}"
}

require_fingerprint_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf '%s\n' "run this command with sudo" >&2
        exit 1
    fi
}

run_fingerprint_refresh() {
    local root
    require_fingerprint_root
    root="$(read_fingerprint_base)"
    BASE="${root}"
    export BASE
    exec bash "${root}/service/cron/watchdogs/scan-fingerprint.sh" refresh
}

run_fingerprint_refresh "$@"

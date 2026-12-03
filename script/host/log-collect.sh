#!/usr/bin/env bash
# =============================================================================
# File       : script/host/log-collect.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Save a journal snapshot chosen by hand.
# -----------------------------------------------------------------------------


INSTALL_DIRECTORY="${1:-}"
if [[ -z "$INSTALL_DIRECTORY" ]]; then
    INSTALL_DIRECTORY="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." &>/dev/null && pwd)"
fi
export INSTALL_DIRECTORY

# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/config/global.conf"

require_root

collect_manual

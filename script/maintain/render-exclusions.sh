#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/render-exclusions.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render forced and user target lists into the generated fragments.
# Note       : The forced file is read and left unchanged.
# -----------------------------------------------------------------------------


render_exclusion_lists() {
    local root python forced entries
    root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    if [[ -d "${root}/python" ]]; then
        python="${root}/python"
    else
        python="${root}/../share/python"
    fi
    forced="${root}/config/security_target/forced.json"
    entries="${root}/config/security_target/entries.json"
    python3 "${python}/scan/exclusions.py" render "${forced}" "${entries}" "${root}" "$(date +%F)"
    rm -rf -- "${root}/config/security_target/generated"
}

set -euo pipefail

render_exclusion_lists

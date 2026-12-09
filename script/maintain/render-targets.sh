#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/render-targets.sh
# Updated at : 2026-12-06
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Render the base, the user rows, then the forced rows.
# Note       : The base file and the forced file are read and left unchanged.
# -----------------------------------------------------------------------------


render_target_lists() {
    local root python base entries
    root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    if [[ -d "${root}/python" ]]; then
        python="${root}/python"
    else
        python="${root}/../share/python"
    fi
    base="${root}/config/security_target/base.json"
    entries="${root}/config/security_target/entries.json"
    python3 "${python}/scan/targets.py" render "${base}" "${entries}" "${root}"
    rm -rf -- "${root}/config/security_target/generated"
}

set -euo pipefail

render_target_lists

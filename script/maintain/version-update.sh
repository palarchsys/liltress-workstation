#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/version-update.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Show the installed version, then update the published clone.
# Note       : The workshop tree keeps its links. This script refuses to pull there.
# -----------------------------------------------------------------------------


record_prepared_config() {
    local flag="$1"
    if [[ ! -f "${root}/config/global.conf" ]]; then
        return 0
    fi
    if ! grep -q '^CONFIG_PREPARED=1$' "${root}/config/global.conf"; then
        return 0
    fi
    git -C "${root}" update-index "${flag}" -- config/global.conf 2>/dev/null || true
}

copy_user_entries() {
    local file="${root}/config/security_target/entries.json"
    saved_entries=""
    if [[ -f "${file}" ]]; then
        saved_entries="$(mktemp)"
        cp -- "${file}" "${saved_entries}"
        git -C "${root}" checkout -- config/security_target/entries.json 2>/dev/null || true
    fi
}

write_user_entries() {
    local file="${root}/config/security_target/entries.json"
    if [[ -n "${saved_entries}" && -f "${saved_entries}" ]]; then
        cp -- "${saved_entries}" "${file}"
        rm -f -- "${saved_entries}"
        saved_entries=""
    fi
}
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ -f "${root}/VERSION" ]]; then
    printf '%s\n' "$(tr -d '[:space:]' <"${root}/VERSION")"
fi
if [[ -L "${root}/core" ]]; then
    printf '%s\n' "atelier: le pull reste réservé au clone publié sous /opt" >&2
    exit 1
fi
if [[ ! -d "${root}/.git" ]]; then
    exit 0
fi
record_prepared_config --skip-worktree
copy_user_entries
trap write_user_entries EXIT
previous="$(git -C "${root}" rev-parse HEAD)"
git -C "${root}" pull --ff-only
if [[ -x "${root}/liltress" ]]; then
    if ! bash "${root}/liltress" run; then
        record_prepared_config --no-skip-worktree
        git -C "${root}" checkout --detach "${previous}" >/dev/null 2>&1 || git -C "${root}" reset --hard "${previous}"
        record_prepared_config --skip-worktree
        printf '%s\n' "mise à jour annulée, retour à ${previous}" >&2
        exit 1
    fi
fi
record_prepared_config --skip-worktree
if [[ -f "${root}/VERSION" ]]; then
    printf '%s\n' "$(tr -d '[:space:]' <"${root}/VERSION")"
fi

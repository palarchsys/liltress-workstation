#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/version-update.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Update the published clone and keep the machine files.
# Note       : The workshop tree keeps its links. This script refuses to update there.
# Note       : A successful update rebuilds the AIDE, rkhunter, and fingerprint baselines.
# Note       : The audit stamp stays, so the next pass still reads events from before the update.
# -----------------------------------------------------------------------------


# A missing keep slot takes the machine file once.
copy_kept_file() {
    local src="$1"
    local dest="$2"
    if [[ ! -f "${dest}" && -f "${src}" ]]; then
        mkdir -p "$(dirname -- "${dest}")"
        cp -a "${src}" "${dest}"
    fi
}

# A saved file returns even when the checkout already wrote the path.
restore_kept_file() {
    local src="$1"
    local dest="$2"
    if [[ -f "${src}" ]]; then
        mkdir -p "$(dirname -- "${dest}")"
        cp -a "${src}" "${dest}"
    fi
}

require_update_workshop() {
    if [[ -L "${root}/core" ]]; then
        printf '%s\n' "atelier: le pull reste réservé au clone publié sous /opt" >&2
        exit 1
    fi
}

require_update_host() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf '%s\n' "Ce script doit être exécuté en root (sudo)." >&2
        exit 1
    fi
    if [[ "${root}" != /opt/* || "${root}" == "/opt" || "${root}" == *..* ]]; then
        printf '%s\n' "Racine d'install refusée : ${root}" >&2
        exit 1
    fi
}

require_update_git() {
    if [[ ! -d "${root}/.git" ]]; then
        printf '%s\n' "dépôt Git absent" >&2
        exit 1
    fi
}

init_update_keep() {
    tmp="$(mktemp -d)"
    chmod 700 "${tmp}"
    mkdir -p "${tmp}/keep"
    UPDATE_HELD=0
    trap 'clear_update_keep' EXIT
}

write_update_config() {
    if [[ -f "${root}/config/global.conf" ]] && grep -q '^CONFIG_PREPARED=1$' "${root}/config/global.conf"; then
        copy_kept_file "${root}/config/global.conf" "${tmp}/keep/global.conf"
    fi
    copy_kept_file "${root}/config/secrets.conf" "${tmp}/keep/secrets.conf"
    copy_kept_file "${root}/config/user.conf" "${tmp}/keep/user.conf"
}

write_update_scan() {
    local skip="${root}/config/service/clamav/scan-skip.paths"
    if [[ -f "${skip}" ]] && ! grep -q '__HOME__' "${skip}"; then
        copy_kept_file "${skip}" "${tmp}/keep/scan-skip.paths"
    fi
}

write_update_panel() {
    copy_kept_file "${root}/config/security_target/entries.json" "${tmp}/keep/entries.json"
    copy_kept_file "${root}/config/panel/pin" "${tmp}/keep/pin"
    copy_kept_file "${root}/config/panel/pin.stamp" "${tmp}/keep/pin.stamp"
    copy_kept_file "${root}/config/mail-test.sent" "${tmp}/keep/mail-test.sent"
}

take_update_cron() {
    local name
    if [[ ! -d "${root}/cron" ]]; then
        return 0
    fi
    mkdir -p "${tmp}/keep/cron"
    for name in cron_logs security_logs alerts archives quarantine; do
        if [[ -d "${root}/cron/${name}" && ! -e "${tmp}/keep/cron/${name}" ]]; then
            mv "${root}/cron/${name}" "${tmp}/keep/cron/${name}"
        fi
    done
}

write_update_runtime() {
    local name
    for name in docker secrets vpn; do
        if [[ ! -e "${tmp}/keep/${name}" && -d "${root}/${name}" ]]; then
            mv "${root}/${name}" "${tmp}/keep/${name}"
        fi
    done
    take_update_cron
}

write_update_keep() {
    write_update_config
    write_update_scan
    write_update_panel
    write_update_runtime
    UPDATE_HELD=1
}

# Published scripts and compose files stay. Runtime files return beside them.
apply_kept_docker() {
    local src="${tmp}/keep/docker"
    local dest="${root}/docker"
    local path rel base
    [[ -d "${src}" ]] || return 0
    mkdir -p "${dest}"
    while IFS= read -r -d '' path; do
        rel="${path#"${src}/"}"
        mkdir -p "${dest}/${rel}"
    done < <(find "${src}" -mindepth 1 -type d -print0)
    while IFS= read -r -d '' path; do
        rel="${path#"${src}/"}"
        base="${rel##*/}"
        if [[ "${base}" == *.sh || "${base}" == "docker-compose.yml" ]]; then
            continue
        fi
        mkdir -p "${dest}/$(dirname -- "${rel}")"
        cp -a "${path}" "${dest}/${rel}"
    done < <(find "${src}" -type f -print0)
    rm -rf "${src}"
}

apply_update_runtime() {
    local name
    if [[ -d "${tmp}/keep/docker" ]]; then
        apply_kept_docker
    fi
    if [[ -d "${tmp}/keep/secrets" ]]; then
        rm -rf "${root:?}/secrets"
        mv "${tmp}/keep/secrets" "${root}/secrets"
    fi
    if [[ -d "${tmp}/keep/cron" ]]; then
        mkdir -p "${root}/cron"
        for name in cron_logs security_logs alerts archives quarantine; do
            if [[ -d "${tmp}/keep/cron/${name}" ]]; then
                rm -rf "${root:?}/cron/${name:?}"
                mv "${tmp}/keep/cron/${name}" "${root}/cron/${name}"
            fi
        done
    fi
    if [[ -d "${tmp}/keep/vpn" ]]; then
        rm -rf "${root:?}/vpn"
        mv "${tmp}/keep/vpn" "${root}/vpn"
    fi
}

reset_update_keep() {
    restore_kept_file "${tmp}/keep/global.conf" "${root}/config/global.conf"
    if [[ -f "${tmp}/keep/secrets.conf" ]]; then
        restore_kept_file "${tmp}/keep/secrets.conf" "${root}/config/secrets.conf"
        chmod 600 "${root}/config/secrets.conf"
    fi
    if [[ -f "${tmp}/keep/scan-skip.paths" ]]; then
        restore_kept_file "${tmp}/keep/scan-skip.paths" "${root}/config/service/clamav/scan-skip.paths"
        chmod 644 "${root}/config/service/clamav/scan-skip.paths"
    fi
    if [[ -f "${tmp}/keep/entries.json" ]]; then
        restore_kept_file "${tmp}/keep/entries.json" "${root}/config/security_target/entries.json"
        chmod 644 "${root}/config/security_target/entries.json"
    fi
    restore_kept_file "${tmp}/keep/user.conf" "${root}/config/user.conf"
    restore_kept_file "${tmp}/keep/pin" "${root}/config/panel/pin"
    restore_kept_file "${tmp}/keep/pin.stamp" "${root}/config/panel/pin.stamp"
    restore_kept_file "${tmp}/keep/mail-test.sent" "${root}/config/mail-test.sent"
    apply_update_runtime
    UPDATE_HELD=0
}

clear_update_keep() {
    if [[ -n "${tmp:-}" && -d "${tmp}" ]]; then
        if [[ "${UPDATE_HELD:-0}" == 1 ]]; then
            reset_update_keep || true
        fi
        rm -rf "${tmp}"
        tmp=""
    fi
}

fetch_update_tree() {
    previous="$(git -C "${root}" rev-parse HEAD)"
    git -C "${root}" update-ref refs/liltress/previous "${previous}"
    if ! git -C "${root}" fetch -q --depth 1 origin main; then
        reset_update_keep
        printf '%s\n' "récupération de origin main refusée" >&2
        exit 1
    fi
    git -C "${root}" clean -fdq
    git -C "${root}" checkout -q -f -B main FETCH_HEAD
}

run_update_install() {
    if ! CHECK_TREE=1 bash "${root}/script/configure.sh" --check; then
        return 1
    fi
    bash "${root}/script/run.sh"
}

fail_update_tree() {
    reset_update_keep
    git -C "${root}" checkout -q -f -B main "${previous}"
    reset_update_keep
    git -C "${root}" update-ref -d refs/liltress/previous || true
    printf '%s\n' "mise à jour annulée, retour à ${previous}" >&2
    exit 1
}

finish_update_keep() {
    git -C "${root}" update-ref -d refs/liltress/previous || true
    UPDATE_HELD=0
    clear_update_keep
    trap - EXIT
}

# The server has no refresh-db.sh. REBUILD_BASE rebuilds the existing database.
refresh_update_aide() {
    if [[ -f "${root}/service/aide/refresh-db.sh" ]]; then
        bash "${root}/service/aide/refresh-db.sh"
        return $?
    fi
    REBUILD_BASE=1 bash "${root}/service/aide/init-db.sh" BASH "${root}"
}

refresh_update_rkhunter() {
    if [[ -f "${root}/service/rkhunter/refresh-db.sh" ]]; then
        bash "${root}/service/rkhunter/refresh-db.sh"
        return $?
    fi
    REBUILD_BASE=1 bash "${root}/service/rkhunter/init-db.sh" BASH "${root}"
}

refresh_update_seal() {
    BASE="${root}" CONFIG_BASE_DIRECTORY="${root}" \
        bash "${root}/service/cron/watchdogs/scan-fingerprint.sh" refresh
}

# The published files are already installed. The baselines follow that disk.
refresh_update_bases() {
    refresh_update_aide || return 1
    refresh_update_rkhunter || return 1
    refresh_update_seal
}

version_update_run() {
    root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    require_update_workshop
    require_update_host
    require_update_git
    init_update_keep
    write_update_keep
    fetch_update_tree
    reset_update_keep
    if ! run_update_install; then
        fail_update_tree
    fi
    if ! refresh_update_bases; then
        printf '%s\n' "reconstruction des bases refusée" >&2
        fail_update_tree
    fi
    finish_update_keep
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    set -euo pipefail
    version_update_run "$@"
fi

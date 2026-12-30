#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/version-update.sh
# Updated at : 2026-12-30
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Update the published clone and keep the machine files.
# Note       : The workshop tree keeps its links. This script refuses to update there.
# Note       : A successful update rebuilds the AIDE, rkhunter, and fingerprint baselines.
# Note       : The audit stamp stays, so the next pass still reads events from before the update.
# Note       : The boot pass and the chain stop before the checkout.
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

# Debug updates keep git progress on the terminal.
check_update_quiet() {
    [[ "${LILTRESS_NOQUIET:-}" != "1" ]]
}

run_update_fetch() {
    if check_update_quiet; then
        git -C "${root}" fetch -q --depth 1 origin main
        return $?
    fi
    git -C "${root}" fetch --depth 1 origin main
}

run_update_return() {
    local rev="$1"
    if check_update_quiet; then
        git -C "${root}" checkout -q -f -B main "${rev}"
        return 0
    fi
    git -C "${root}" checkout -f -B main "${rev}"
}

get_update_prefix() {
    case "${root##*/}" in
        liltress-workstation) printf 'w\n' ;;
        liltress-server | liltress) printf 's\n' ;;
    esac
}

locate_update_lock() {
    local runtime=""
    case "${root##*/}" in
        liltress-workstation) runtime="/var/lib/liltress-workstation/watchdog/watchdog-chain.lock" ;;
        liltress-server | liltress) runtime="/var/lib/liltress-server/watchdog/watchdog-chain.lock" ;;
    esac
    if [[ -n "${runtime}" && -e "${runtime}" ]]; then
        printf '%s\n' "${runtime}"
        return 0
    fi
    if [[ -e "${root}/cron/watchdog-chain.lock" ]]; then
        printf '%s\n' "${root}/cron/watchdog-chain.lock"
    fi
}

# A missing unit belongs to a machine that has not installed the chain yet.
# A present unit that stays active keeps the tree in place.
stop_update_unit() {
    local unit="$1"
    local state=""
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl cat "${unit}" >/dev/null 2>&1 || return 0
    systemctl stop "${unit}" >/dev/null 2>&1 || return 1
    state="$(systemctl show -p ActiveState --value "${unit}" 2>/dev/null || true)"
    case "${state}" in
        active | activating | reloading) return 1 ;;
    esac
}

# The bound stops the wait when the chain lock stays held.
wait_update_lock() {
    local lock="$1"
    [[ -n "${lock}" && -e "${lock}" ]] || return 0
    command -v flock >/dev/null 2>&1 || return 0
    exec 9>>"${lock}"
    if ! flock -w 90 9; then
        exec 9>&-
        return 1
    fi
    flock -u 9
    exec 9>&-
}

stop_update_chain() {
    local prefix=""
    prefix="$(get_update_prefix)"
    [[ -n "${prefix}" ]] || return 0
    stop_update_unit "${prefix}-boot-chain.timer" || return 1
    stop_update_unit "${prefix}-periodic-scan.timer" || return 1
    stop_update_unit "${prefix}-boot-scan.service" || return 1
    stop_update_unit "${prefix}-boot-chain.service" || return 1
    stop_update_unit "${prefix}-periodic-scan.service" || return 1
    wait_update_lock "$(locate_update_lock)"
}

fetch_update_tree() {
    previous="$(git -C "${root}" rev-parse HEAD)"
    git -C "${root}" update-ref refs/liltress/previous "${previous}"
    if ! run_update_fetch; then
        reset_update_keep
        printf '%s\n' "récupération de origin main refusée" >&2
        exit 1
    fi
    if ! stop_update_chain; then
        reset_update_keep
        printf '%s\n' "arrêt de chaîne refusé" >&2
        exit 1
    fi
    if check_update_quiet; then
        git -C "${root}" clean -fdq
        git -C "${root}" checkout -q -f -B main FETCH_HEAD
    else
        git -C "${root}" clean -fd
        git -C "${root}" checkout -f -B main FETCH_HEAD
    fi
}

run_update_install() {
    if ! CHECK_TREE=1 bash "${root}/script/configure.sh" --check; then
        return 1
    fi
    UPDATE_REBUILD=1 bash "${root}/script/run.sh"
}

fail_update_tree() {
    reset_update_keep
    run_update_return "${previous}"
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

# The newest install directory keeps the rebuild detail.
locate_update_log() {
    local latest="" dir=""
    [[ -d "${root}/log/install" ]] || return 0
    for dir in "${root}/log/install/"*; do
        [[ -d "${dir}" ]] || continue
        latest="${dir}"
    done
    [[ -n "${latest}" ]] || return 0
    INSTALL_LOG_DIR="${latest}"
    INSTALL_LOG_FILE="${latest}/install.log"
    export INSTALL_LOG_DIR INSTALL_LOG_FILE
}

load_update_frame() {
    INSTALL_DIRECTORY="${root}"
    PRODUCT_ROOT="${root}"
    INSTALL_WATCHER="${INSTALL_WATCHER:-BASH}"
    export INSTALL_DIRECTORY PRODUCT_ROOT INSTALL_WATCHER
    locate_update_log
    # shellcheck disable=SC1091
    source "${root}/core/log/log.sh"
}

# Tool detail stays in the install journal. The terminal keeps the step tree.
write_update_journal() {
    local output="$1"
    [[ -n "${INSTALL_LOG_FILE:-}" && -n "${output}" ]] || return 0
    printf '%s\n' "${output}" >>"${INSTALL_LOG_FILE}"
}

begin_update_step() {
    local label="$1"
    [[ "${INSTALL_WATCHER:-BASH}" == "GO" ]] && return 0
    begin_step_tree "${label}"
    record_bash_note success "$(get_text log.execution)"
}

finish_update_step() {
    [[ "${INSTALL_WATCHER:-BASH}" == "GO" ]] && return 0
    finish_step_tree
    record_section_step
}

run_update_logged() {
    local output="" rc=0
    set +e
    output="$("$@" 2>&1)"
    rc=$?
    set -e
    write_update_journal "${output}"
    if [[ "${rc}" -ne 0 ]]; then
        [[ -n "${output}" ]] && printf '%s\n' "${output}" >&2
        return "${rc}"
    fi
    return 0
}

# The server has no refresh-db.sh. REBUILD_BASE rebuilds the existing database.
refresh_update_aide() {
    if [[ -f "${root}/service/aide/refresh-db.sh" ]]; then
        begin_update_step "service/aide/refresh-db.sh"
    else
        begin_update_step "service/aide/init-db.sh"
    fi
    log_info "${INSTALL_WATCHER}" "log.the-calculation-of-the-fingerprints-can-take-sev"
    if [[ -f "${root}/service/aide/refresh-db.sh" ]]; then
        run_update_logged bash "${root}/service/aide/refresh-db.sh" || return 1
    else
        REBUILD_BASE=1 run_update_logged bash "${root}/service/aide/init-db.sh" BASH "${root}" || return 1
    fi
    log_success "${INSTALL_WATCHER}" "log.baseline-help-saved"
    finish_update_step
}

refresh_update_rkhunter() {
    begin_update_step "service/rkhunter/refresh-db.sh"
    log_info "${INSTALL_WATCHER}" "log.record-of-the-baseline-rkhunter"
    if [[ -f "${root}/service/rkhunter/refresh-db.sh" ]]; then
        run_update_logged bash "${root}/service/rkhunter/refresh-db.sh" || return 1
    else
        REBUILD_BASE=1 run_update_logged bash "${root}/service/rkhunter/init-db.sh" BASH "${root}" || return 1
    fi
    log_success "${INSTALL_WATCHER}" "log.baseline-rkhunter-saved"
    finish_update_step
}

# The runtime seal, or the older cron seal, must be present after refresh.
check_update_seal() {
    # shellcheck disable=SC1091
    source "${root}/core/host/rerun.sh"
    check_fingerprint_kept "${root}"
}

refresh_update_seal() {
    begin_update_step "service/cron/watchdogs/scan-fingerprint.sh"
    log_info "${INSTALL_WATCHER}" "watchdog.recording-of-the-fingerprint"
    run_update_logged env BASE="${root}" CONFIG_BASE_DIRECTORY="${root}" \
        bash "${root}/service/cron/watchdogs/scan-fingerprint.sh" refresh || return 1
    check_update_seal || return 1
    log_success "${INSTALL_WATCHER}" "watchdog.fingerprint-stored"
    finish_update_step
}

# The published files are already installed. The baselines follow that disk.
refresh_update_bases() {
    load_update_frame
    if [[ "${INSTALL_WATCHER:-BASH}" != "GO" ]]; then
        set_step_visible "$(get_text install.close.title)"
    fi
    refresh_update_aide || return 1
    refresh_update_rkhunter || return 1
    refresh_update_seal || return 1
    # shellcheck disable=SC1091
    source "${root}/core/watchdog/base.sh"
    record_install_audit_stamp "${root}"
    if [[ "${INSTALL_WATCHER:-BASH}" != "GO" ]]; then
        show_section_close
    fi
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
    # The checked-out script owns the install frame and the rebuild.
    # shellcheck disable=SC1091
    source "${root}/script/maintain/version-update.sh"
    if ! run_update_install; then
        fail_update_tree
    fi
    if ! refresh_update_bases; then
        printf '%s\n' "reconstruction des bases refusée" >&2
        fail_update_tree
    fi
    finish_update_keep
}

# Sourcing reloads the functions. Only the executed file starts the update.
if ! (return 0 2>/dev/null); then
    set -euo pipefail
    version_update_run "$@"
fi

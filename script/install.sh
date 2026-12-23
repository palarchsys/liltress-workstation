#!/usr/bin/env bash
# =============================================================================
# File       : script/install.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install the product tree from the GitHub archive.
# Note       : Prepared configuration returns after the archive is fetched.
# Note       : The configuration check runs before the runner starts.
# Note       : A reinstall stops the boot pass and the chain before the tree is replaced.
# Note       : A reinstall drops log/chain, log/alert, and log/access, and keeps log/install.
# Note       : Databases already present are rebuilt once after a successful runner.
# -----------------------------------------------------------------------------


check_install_root() {
    [[ -n "${INSTALL_ROOT}" && "${INSTALL_ROOT}" == /opt/* && "${INSTALL_ROOT}" != "/opt" && "${INSTALL_ROOT}" != "/" && "${INSTALL_ROOT}" != *..* && "${INSTALL_ROOT}" != *[[:space:]]* ]]
}

# A missing keep slot takes the machine file once.
copy_kept_file() {
    local src="$1"
    local dest="$2"
    if [[ ! -f "${dest}" && -f "${src}" ]]; then
        mkdir -p "$(dirname -- "${dest}")"
        cp -a "${src}" "${dest}"
    fi
}

# Panel marks, the test-mail stamp, and an older account file stay with the machine.
write_saved_user_state() {
    local root="$1"
    copy_kept_file "${root}/config/user.conf" "${tmp}/keep/user.conf"
    copy_kept_file "${root}/config/panel/pin" "${tmp}/keep/pin"
    copy_kept_file "${root}/config/panel/pin.stamp" "${tmp}/keep/pin.stamp"
    copy_kept_file "${root}/config/mail-test.sent" "${tmp}/keep/mail-test.sent"
}

write_prepared_files() {
    local root="$1"
    if [[ -f "${root}/config/global.conf" ]] && grep -q '^CONFIG_PREPARED=1$' "${root}/config/global.conf"; then
        cp -a "${root}/config/global.conf" "${tmp}/keep/global.conf"
    fi
    if [[ ! -f "${tmp}/keep/secrets.conf" && -f "${root}/config/secrets.conf" ]]; then
        cp -a "${root}/config/secrets.conf" "${tmp}/keep/secrets.conf"
    fi
    write_saved_user_state "${root}"
}

write_saved_scan_skip() {
    local root="$1"
    if [[ -f "${tmp}/keep/scan-skip.paths" ]]; then
        return 0
    fi
    if [[ -f "${root}/config/service/clamav/scan-skip.paths" ]] && ! grep -q '__HOME__' "${root}/config/service/clamav/scan-skip.paths"; then
        cp -a "${root}/config/service/clamav/scan-skip.paths" "${tmp}/keep/scan-skip.paths"
    fi
}

# The user catalog is not in the archive. A present file returns after the fetch.
write_saved_entries() {
    local root="$1"
    if [[ -f "${tmp}/keep/entries.json" ]]; then
        return 0
    fi
    if [[ -f "${root}/config/security_target/entries.json" ]]; then
        cp -a "${root}/config/security_target/entries.json" "${tmp}/keep/entries.json"
    fi
}

take_kept_cron() {
    local root="$1"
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

write_runtime_files() {
    local root="$1"
    local name
    for name in docker secrets; do
        if [[ ! -e "${tmp}/keep/${name}" && -d "${root}/${name}" ]]; then
            mv "${root}/${name}" "${tmp}/keep/${name}"
        fi
    done
    take_kept_cron "${root}"
    if [[ ! -e "${tmp}/keep/vpn" && -d "${root}/vpn" ]]; then
        mv "${root}/vpn" "${tmp}/keep/vpn"
    fi
}

# Published scripts and compose files stay. Runtime files return beside them.
apply_kept_docker() {
    local src="${tmp}/keep/docker"
    local dest="${INSTALL_ROOT}/docker"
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

# Saved runtime directories return beside the configuration files.
apply_kept_runtime() {
    local name
    if [[ -d "${tmp}/keep/docker" ]]; then
        apply_kept_docker
    fi
    if [[ -d "${tmp}/keep/secrets" ]]; then
        rm -rf "${INSTALL_ROOT:?}/secrets"
        mv "${tmp}/keep/secrets" "${INSTALL_ROOT}/secrets"
    fi
    if [[ -d "${tmp}/keep/cron" ]]; then
        mkdir -p "${INSTALL_ROOT}/cron"
        for name in cron_logs security_logs alerts archives quarantine; do
            if [[ -d "${tmp}/keep/cron/${name}" ]]; then
                rm -rf "${INSTALL_ROOT:?}/cron/${name:?}"
                mv "${tmp}/keep/cron/${name}" "${INSTALL_ROOT}/cron/${name}"
            fi
        done
    fi
    if [[ -d "${tmp}/keep/vpn" ]]; then
        rm -rf "${INSTALL_ROOT:?}/vpn"
        mv "${tmp}/keep/vpn" "${INSTALL_ROOT}/vpn"
    fi
}

# An older account file joins the private file, then disappears.
merge_kept_user() {
    local user="${tmp}/keep/user.conf"
    local secret="${tmp}/keep/secrets.conf"
    local line name
    [[ -f "${user}" && -f "${secret}" ]] || return 0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ "${line}" == [A-Z]*=* ]] || continue
        name="${line%%=*}"
        if ! grep -q "^${name}=" "${secret}"; then
            printf '%s\n' "${line}" >>"${secret}"
        fi
    done <"${user}"
    rm -f "${user}"
}

# Saved panel marks and the test-mail stamp return after the fetch.
reset_kept_user_state() {
    copy_kept_file "${tmp}/keep/user.conf" "${INSTALL_ROOT}/config/user.conf"
    copy_kept_file "${tmp}/keep/pin" "${INSTALL_ROOT}/config/panel/pin"
    copy_kept_file "${tmp}/keep/pin.stamp" "${INSTALL_ROOT}/config/panel/pin.stamp"
    copy_kept_file "${tmp}/keep/mail-test.sent" "${INSTALL_ROOT}/config/mail-test.sent"
}

reset_kept_files() {
    merge_kept_user
    if [[ -f "${tmp}/keep/global.conf" ]]; then
        cp -a "${tmp}/keep/global.conf" "${INSTALL_ROOT}/config/global.conf"
    fi
    if [[ -f "${tmp}/keep/secrets.conf" ]]; then
        cp -a "${tmp}/keep/secrets.conf" "${INSTALL_ROOT}/config/secrets.conf"
        chmod 600 "${INSTALL_ROOT}/config/secrets.conf"
    fi
    if [[ -f "${tmp}/keep/scan-skip.paths" ]]; then
        mkdir -p "${INSTALL_ROOT}/config/service/clamav"
        cp -a "${tmp}/keep/scan-skip.paths" "${INSTALL_ROOT}/config/service/clamav/scan-skip.paths"
        chmod 644 "${INSTALL_ROOT}/config/service/clamav/scan-skip.paths"
    fi
    if [[ -f "${tmp}/keep/entries.json" ]]; then
        mkdir -p "${INSTALL_ROOT}/config/security_target"
        cp -a "${tmp}/keep/entries.json" "${INSTALL_ROOT}/config/security_target/entries.json"
        chmod 644 "${INSTALL_ROOT}/config/security_target/entries.json"
    fi
    reset_kept_user_state
    apply_kept_runtime
}

# Any answer other than O stops. An open frame is closed first.
fail_install() {
    if [[ "${STEP_TREE:-0}" == "1" ]]; then
        finish_step_tree
    fi
    if [[ "${SECTION_OPEN:-0}" == "1" ]]; then
        show_section_close
    fi
    if declare -F log_info >/dev/null 2>&1; then
        log_info "${INSTALL_WATCHER}" "install.stopped"
    elif declare -F get_text >/dev/null 2>&1; then
        printf '%s\n' "$(get_text install.stopped)" >&2
    else
        printf '%s\n' "Stopped." >&2
    fi
    exit 0
}

# Clone output would sit above the frame.
show_product_title() {
    local title=""
    clear
    if [[ -f "${INSTALL_DIRECTORY}/script/verify/workstation.sh" ]]; then
        title="$(get_text log.liltress-workstation-hardening-workstation)"
    else
        title="$(get_text log.liltress-choice-of-the-profile)"
    fi
    show_title_box "${title}"
    printf '\n' >&2
}

# The home directory stays out of the two lines.
show_install_identity() {
    get_operating_system
    get_current_user
    log_info "${INSTALL_WATCHER}" "install.user" "${CURRENT_USER}"
    log_info "${INSTALL_WATCHER}" "install.os" "${OS_PRETTY}"
}

# The child has no step tree. This frame owns the check lines.
ask_config_gate() {
    begin_step_tree "script/config/check.sh"
    record_section_step
    log_info "${INSTALL_WATCHER}" "configure.configuration-check"
    if CHECK_TREE=1 bash "${INSTALL_ROOT}/script/configure.sh" --check; then
        log_success "${INSTALL_WATCHER}" "configure.configuration-conforms"
        log_success "${INSTALL_WATCHER}" "install.check.valid"
        return 0
    fi
    log_success "${INSTALL_WATCHER}" "install.check.invalid"
    return 1
}

# A database already on disk is rebuilt after the runner, on the replaced tree.
record_install_bases() {
    INSTALL_BASE_HELD=0
    if [[ -f /var/lib/aide/aide.db || -f /var/lib/aide/aide.db.gz || -f /var/lib/rkhunter/db/rkhunter.dat ]]; then
        INSTALL_BASE_HELD=1
    fi
}

get_install_prefix() {
    case "${INSTALL_ROOT##*/}" in
        liltress-workstation) printf 'w\n' ;;
        liltress-server | liltress) printf 's\n' ;;
    esac
}

locate_install_lock() {
    local runtime=""
    case "${INSTALL_ROOT##*/}" in
        liltress-workstation) runtime="/var/lib/liltress-workstation/watchdog/watchdog-chain.lock" ;;
        liltress-server | liltress) runtime="/var/lib/liltress-server/watchdog/watchdog-chain.lock" ;;
    esac
    if [[ -n "${runtime}" && -e "${runtime}" ]]; then
        printf '%s\n' "${runtime}"
        return 0
    fi
    if [[ -e "${INSTALL_ROOT}/cron/watchdog-chain.lock" ]]; then
        printf '%s\n' "${INSTALL_ROOT}/cron/watchdog-chain.lock"
    fi
}

# A missing unit belongs to a machine that has not installed the chain yet.
# A present unit that stays active keeps the tree in place.
stop_install_unit() {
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
wait_install_lock() {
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

stop_install_chain() {
    local prefix=""
    prefix="$(get_install_prefix)"
    [[ -n "${prefix}" ]] || return 0
    stop_install_unit "${prefix}-boot-chain.timer" || return 1
    stop_install_unit "${prefix}-periodic-scan.timer" || return 1
    stop_install_unit "${prefix}-boot-scan.service" || return 1
    stop_install_unit "${prefix}-boot-chain.service" || return 1
    stop_install_unit "${prefix}-periodic-scan.service" || return 1
    wait_install_lock "$(locate_install_lock)"
}

# git clean leaves ignored alert folders. The install journal stays.
remove_install_alerts() {
    rm -rf "${INSTALL_ROOT:?}/log/chain" "${INSTALL_ROOT:?}/log/alert" "${INSTALL_ROOT:?}/log/access"
}

# The caller stops the chain before this checkout or clone.
replace_install_tree() {
    if [[ -d "${INSTALL_ROOT}/.git" ]]; then
        git -C "${INSTALL_ROOT}" fetch -q --depth 1 origin "${BRANCH}"
        trap - EXIT
        write_runtime_files "${INSTALL_ROOT}"
        git -C "${INSTALL_ROOT}" clean -fdq
        git -C "${INSTALL_ROOT}" checkout -q -f -B "${BRANCH}" FETCH_HEAD
    else
        trap - EXIT
        write_runtime_files "${INSTALL_ROOT}"
        find "${INSTALL_ROOT}" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
        git clone -q --depth 1 --branch "${BRANCH}" "${REPO_URL}" "${INSTALL_ROOT}"
    fi
    remove_install_alerts
}

# The child already closed the frame. The parent must not redraw that close.
reset_install_frame() {
    STEP_TREE=0
    STEP_PENDING=""
    SECTION_OPEN=0
    SECTION_HAD_STEP=0
}

refresh_install_bases() {
    reset_install_frame
    root="${INSTALL_ROOT}"
    # shellcheck disable=SC1091
    source "${INSTALL_ROOT}/script/maintain/version-update.sh"
    refresh_update_bases
}

# The runner is a new process. It closes this line, then its own section.
# A held database is rebuilt after that runner returns.
run_launch_runner() {
    begin_step_tree "script/run.sh"
    record_section_step
    log_success "${INSTALL_WATCHER}" "install.run.started"
    export STEP_TREE STEP_PENDING SECTION_OPEN SECTION_HAD_STEP
    cd "${INSTALL_ROOT}"
    if [[ "${INSTALL_BASE_HELD:-0}" == "1" ]]; then
        UPDATE_REBUILD=1 bash "${INSTALL_ROOT}/script/run.sh"
    else
        bash "${INSTALL_ROOT}/script/run.sh"
    fi
    if [[ "${INSTALL_BASE_HELD:-0}" == "1" ]]; then
        refresh_install_bases
    fi
    exit 0
}

# A failed check closes the section and names the configurator.
run_launch_configurator() {
    finish_step_tree
    set_step_hidden "$(get_text install.configuration.title)"
    show_closing_note "$(get_text install.configuration.launch)" "$(get_text install.configuration.command)"
    exec bash "${INSTALL_ROOT}/script/configure.sh"
}

product_install_run_01_get() {
    set -euo pipefail

    INSTALL_WATCHER="${INSTALL_WATCHER:-BASH}"
    export INSTALL_WATCHER

    REPO_URL="${REPO_URL:-https://github.com/palarchsys/liltress-workstation}"
    BRANCH="${BRANCH:-main}"
    INSTALL_ROOT="${INSTALL_ROOT:-/opt/liltress-workstation}"

    if [[ "${EUID}" -ne 0 ]]; then
        if declare -F get_text >/dev/null 2>&1; then
            printf '%s\n' "$(get_text install.this-script-must-be-executed-as-root-sudo)" >&2
        else
            printf '%s\n' "This script must be run as root (sudo)." >&2
        fi
        exit 1
    fi

}

product_install_run_02_check() {
    if ! check_install_root; then
        if declare -F get_text >/dev/null 2>&1; then
            printf '%s\n' "$(get_text install.root-of-install-rejected "${INSTALL_ROOT}")" >&2
        else
            printf '%s\n' "Install root rejected: ${INSTALL_ROOT}" >&2
        fi
        exit 1
    fi

    export DEBIAN_FRONTEND=noninteractive
    apt-get install -y -qq ca-certificates git >/dev/null 2>&1

    tmp="$(mktemp -d)"
    chmod 700 "${tmp}"
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "${tmp}/keep"

}

product_install_run_03_write() {
    mkdir -p "${INSTALL_ROOT}"
    write_prepared_files "${INSTALL_ROOT}"
    write_saved_scan_skip "${INSTALL_ROOT}"
    write_saved_entries "${INSTALL_ROOT}"
    if [[ -f "${INSTALL_ROOT}/src/liltress" ]]; then
        write_prepared_files "${INSTALL_ROOT}/src"
        write_saved_scan_skip "${INSTALL_ROOT}/src"
        write_saved_entries "${INSTALL_ROOT}/src"
        write_runtime_files "${INSTALL_ROOT}/src"
    fi

    record_install_bases
    if ! stop_install_chain; then
        printf '%s\n' "Chain stop failed." >&2
        exit 1
    fi
    replace_install_tree

    if [[ ! -f "${INSTALL_ROOT}/config/global.conf" || ! -f "${INSTALL_ROOT}/liltress" ]]; then
        if declare -F log_error >/dev/null 2>&1; then
            log_error "${INSTALL_WATCHER}" "install.archive-github-invalid-config-global-conf-absent"
        elif declare -F get_text >/dev/null 2>&1; then
            printf '%s\n' "$(get_text install.archive-github-invalid-config-global-conf-absent)" >&2
            exit 1
        else
            printf '%s\n' "Invalid GitHub archive (config/global.conf absent)." >&2
            exit 1
        fi
    fi

    reset_kept_files
    trap 'rm -rf "$tmp"' EXIT
}

product_install_run_04_read() {
    rm -rf "${INSTALL_ROOT:?}/src"
    chmod 755 "${INSTALL_ROOT}/liltress"
    INSTALL_DIRECTORY="${INSTALL_ROOT}" bash -c '
    set -euo pipefail
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/config/global.conf"
    set_tree_modes
'

    INSTALL_DIRECTORY="${INSTALL_ROOT}"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/config/global.conf"
    read_language_file "${INSTALL_DIRECTORY}/config/global.conf"

    show_product_title
    show_install_identity
    printf '\n' >&2
    set_step_visible "$(get_text install.section)"
    if ask_config_gate; then
        run_launch_runner
    fi
    run_launch_configurator
}

product_install_run() {
    product_install_run_01_get "$@"
    product_install_run_02_check "$@"
    product_install_run_03_write "$@"
    product_install_run_04_read "$@"
}

product_install_run "$@"

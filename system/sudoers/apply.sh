#!/usr/bin/env bash
# =============================================================================
# File       : system/sudoers/apply.sh
# Updated at : 2026-12-30
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Build the sudoers file from the command catalog.
# Note       : An explicit output path skips the root demand.
# -----------------------------------------------------------------------------


check_part_wild() {
    [[ "${1}" == \<* || "${1}" == *"|"* || "${1}" == \[* ]]
}

# An exact command also accepts a trailing debug word. A wildcard already does.
add_sudoers_spec() {
    local spec="$1"
    local wild="$2"
    specs+=("${spec}")
    if [[ "${wild}" -eq 0 ]]; then
        specs+=("${spec} noquiet")
    fi
}

# The owner form drops the dash. The catalog still names the dashed command.
add_sudoers_alias() {
    local rest="$1"
    case "${rest}" in
        "configure --basic")
            add_sudoers_spec "${bin} configure basic" 0
            ;;
        "configure --avance")
            add_sudoers_spec "${bin} configure avance" 0
            ;;
        "verify alerts --no-send")
            add_sudoers_spec "${bin} verify alerts no-send" 0
            ;;
    esac
}

require_sudoers_user() {
    if [[ -z "${target_user}" || "${target_user}" == "root" ]] \
        || [[ ! "${target_user}" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]]; then
        log_error "${INSTALL_WATCHER}" "install.sudoers.user"
    fi
}

load_sudoers_user() {
    if [[ -z "${INSTALL_DIRECTORY}" || ! -d "${INSTALL_DIRECTORY}" ]]; then
        printf '%s\n' "répertoire d'installation absent" >&2
        exit 1
    fi
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/config/global.conf"
    if [[ -z "${SUDOERS_OUT:-}" ]]; then
        require_root
    fi
    log_info "${INSTALL_WATCHER}" "install.sudoers.start"
    target_user=""
    if [[ -f "${INSTALL_DIRECTORY}/script/verify/matrix.sh" ]]; then
        target_user="${MAIN_USER:-}"
    else
        target_user="${SSH_USER:-}"
    fi
    require_sudoers_user
    catalog="$(locate_config_file system/sudoers/commands.csv || true)"
    if [[ ! -f "${catalog}" ]]; then
        log_error "${INSTALL_WATCHER}" "log.file-not-found" "${catalog:-config/system/sudoers/commands.csv}"
    fi
}

collect_sudoers_specs() {
    local command rest spec part wild
    bin="${INSTALL_DIRECTORY}/liltress"
    specs=()
    while IFS= read -r command || [[ -n "${command}" ]]; do
        [[ -n "${command}" ]] || continue
        rest="${command}"
        rest="${rest#sudo }"
        rest="${rest#\"./liltress\" }"
        rest="${rest#./liltress }"
        spec="${bin}"
        wild=0
        set -f
        for part in ${rest}; do
            if check_part_wild "${part}"; then
                wild=1
                break
            fi
            spec="${spec} ${part}"
        done
        if [[ "${wild}" -eq 1 ]]; then
            spec="${spec} *"
        fi
        set +f
        add_sudoers_spec "${spec}" "${wild}"
        add_sudoers_alias "${rest}"
    done < <(
        python3 - "${catalog}" <<'PY'
import csv, sys
path = sys.argv[1]
allowed = {"liltress", "vpn", "verify", "maintain"}
with open(path, newline="", encoding="utf-8") as handle:
    for row in csv.DictReader(handle):
        group = (row.get("group") or "").strip()
        command = (row.get("command") or "").strip()
        if group in allowed and command and "maintain ssh-close" not in command:
            print(command)
PY
    )
}

write_sudoers_file() {
    local out last index
    if [[ "${#specs[@]}" -eq 0 ]]; then
        log_error "${INSTALL_WATCHER}" "install.sudoers.invalid"
    fi
    out="${SUDOERS_OUT:-/etc/sudoers.d/liltress-commands}"
    {
        printf '%s\n' "# Liltress"
        printf '%s ALL=(root) NOPASSWD: ' "${target_user}"
        last=$((${#specs[@]} - 1))
        index=0
        while [[ "${index}" -le "${last}" ]]; do
            if [[ "${index}" -eq 0 ]]; then
                printf '%s' "${specs[${index}]}"
            else
                printf ', \\\n    %s' "${specs[${index}]}"
            fi
            index=$((index + 1))
        done
        printf '\n'
    } >"${out}"
    chmod 440 "${out}"
    if [[ -z "${SUDOERS_OUT:-}" ]]; then
        chown root:root "${out}"
    fi
    if command -v visudo >/dev/null 2>&1; then
        if ! visudo -cf "${out}" >/dev/null; then
            rm -f "${out}"
            log_error "${INSTALL_WATCHER}" "install.sudoers.invalid"
        fi
    fi
    log_success "${INSTALL_WATCHER}" "install.sudoers.ok" "${target_user}"
}
set -euo pipefail

INSTALL_WATCHER="${1:-BASH}"
INSTALL_DIRECTORY="${2:-}"
export INSTALL_WATCHER INSTALL_DIRECTORY

load_sudoers_user
collect_sudoers_specs
write_sudoers_file

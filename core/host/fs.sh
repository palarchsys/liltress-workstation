#!/usr/bin/env bash
# =============================================================================
# File       : core/host/fs.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Create directories, keep one backup, and set modes on the installed tree.
# -----------------------------------------------------------------------------


# The caller owns roots.
add_config_roots() {
    if [[ -n "${INSTALL_DIRECTORY:-}" ]]; then
        roots+=("${INSTALL_DIRECTORY}")
    fi
    if [[ -n "${PRODUCT_ROOT:-}" ]]; then
        roots+=("${PRODUCT_ROOT}")
    fi
    if [[ -n "${CONFIG_BASE_DIRECTORY:-}" ]]; then
        roots+=("${CONFIG_BASE_DIRECTORY}")
    fi
    if [[ -n "${BASE:-}" ]]; then
        roots+=("${BASE}")
    fi
}

# The caller owns roots. The first parent that holds the shared tree is enough.
add_share_config_root() {
    local probe="" shared_parent=""
    for probe in "${INSTALL_DIRECTORY:-}" "${PRODUCT_ROOT:-}"; do
        [[ -n "${probe}" && -d "${probe}" ]] || continue
        if shared_parent="$(cd -- "${probe}/.." && pwd)"; then
            if [[ -d "${shared_parent}/share/core" && -d "${shared_parent}/share/config" ]]; then
                roots+=("${shared_parent}/share")
                return 0
            fi
        fi
    done
    return 0
}

locate_config_file() {
    local rel="$1"
    local root="" candidate=""
    local seen="|"
    local roots=()
    add_config_roots
    add_share_config_root
    for root in "${roots[@]}"; do
        [[ -n "${root}" ]] || continue
        [[ "${seen}" == *"|${root}|"* ]] && continue
        seen="${seen}${root}|"
        candidate="${root}/config/${rel}"
        if [[ -f "${candidate}" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

add_line() {
    local file="$1"
    local line="$2"
    local comment="${3:-}"
    if ! grep -qF "$line" "$file" 2>/dev/null; then
        [[ -n "$comment" ]] && echo "$comment" >>"$file"
        echo "$line" >>"$file"
    fi
}

copy_backup() {
    local file="$1"
    local backup="${file}.bak"
    [[ -f "$file" ]] || return 0
    [[ -f "$backup" ]] && return 0
    log_info "${INSTALL_WATCHER:-BASH}" "install.fs.info" "${file}"
    cp -a "$file" "$backup" && log_success "${INSTALL_WATCHER:-BASH}" "install.fs.success" "${backup}"
}

# Ubuntu accepts ping, mDNS, and SSDP before the policy. Those lines leave the installed copy.
strip_ufw_discovery() {
    local file=""
    for file in /etc/ufw/before.rules /etc/ufw/before6.rules; do
        [[ -f "${file}" ]] || continue
        sed -i -E \
            -e '/echo-request/d' \
            -e '/dport 5353/d' \
            -e '/dport 1900/d' \
            "${file}"
    done
}

# A missing account name falls back to root.
apply_directory_owner() {
    local directory="$1"
    local mode="$2"
    local user="$3"
    local group="$4"
    local effective_user="$user"
    local effective_group="$group"
    mkdir -p "$directory"
    chmod "$mode" "$directory"
    if ! id -u "$effective_user" >/dev/null 2>&1; then
        effective_user="root"
    fi
    if ! getent group "$effective_group" >/dev/null 2>&1; then
        effective_group="root"
    fi
    chown "${effective_user}:${effective_group}" "$directory" 2>/dev/null || true
}

ensure_directory() {
    local mode="700"
    local user="root"
    local group="root"
    local directories=()

    while [ $# -gt 0 ]; do
        case "$1" in
            [0-9]*)
                mode="$1"
                shift
                break
                ;;
            *)
                directories+=("$1")
                shift
                ;;
        esac
    done

    if [ $# -ge 1 ]; then
        user="$1"
    fi
    if [ $# -ge 2 ]; then
        group="$2"
    fi

    local directory=""
    for directory in "${directories[@]}"; do
        apply_directory_owner "$directory" "$mode" "$user" "$group"
    done
}

check_user() {
    local user="$1"
    id "$user" >/dev/null 2>&1
}

set_usb_rule() {
    local key="$1" value="$2"
    # shellcheck disable=SC2154
    if grep -q "^${key}=" "${daemon_conf}"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "${daemon_conf}"
    else
        printf '%s=%s\n' "${key}" "${value}" >>"${daemon_conf}"
    fi
}

load_usb_rule() {
    local line key value
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" || "${line}" == \#* ]] && continue
        key="${line%%=*}"
        value="${line#*=}"
        set_usb_rule "${key}" "${value}"
    done <"$(locate_config_file service/usbguard/daemon.conf)"
}

read_file_mode() {
    local mode="$1"
    local path="$2"
    [[ -e "${path}" ]] || return 0
    chmod "${mode}" "${path}"
}

# Directory modes outside cron, secrets, the log tree, and the VPN profile directories.
apply_tree_directory_modes() {
    local root="$1"
    local rel=""
    chmod 700 "${root}"
    chown root:root "${root}"
    if [[ -d "${root}/.git" ]]; then
        chmod 700 "${root}/.git"
        chown root:root "${root}/.git"
    fi
    find "${root}" \
        -path "${root}/.git" -prune -o \
        -path "${root}/cron" -prune -o \
        -path "${root}/secrets" -prune -o \
        -path "${root}/log" -prune -o \
        -path "${root}/vpn/wireguard" -prune -o \
        -path "${root}/vpn/openvpn" -prune -o \
        -type d -exec chmod 700 {} + -exec chown root:root {} +
    find "${root}" \
        -path "${root}/.git" -prune -o \
        -path "${root}/cron" -prune -o \
        -path "${root}/secrets" -prune -o \
        -path "${root}/log" -prune -o \
        -path "${root}/vpn/wireguard" -prune -o \
        -path "${root}/vpn/openvpn" -prune -o \
        -type f -exec chmod 600 {} + -exec chown root:root {} +
    for rel in vpn/wireguard vpn/openvpn; do
        [[ -d "${root}/${rel}" ]] || continue
        chmod 700 "${root}/${rel}"
        chown root:root "${root}/${rel}"
    done
}

apply_tree_script_modes() {
    local root="$1"
    local rel=""
    for rel in \
        liltress \
        script/configure.sh \
        script/run.sh \
        script/install.sh \
        core/mail/mail-test.sh \
        core/quarantine/restore.sh \
        service/aide/refresh-db.sh \
        service/apparmor/detect-and-apply.sh \
        service/rkhunter/refresh-db.sh \
        service/chkrootkit/ignore-log.sh \
        service/debsums/ignore-log.sh \
        system/sysctl/sysctl-apply.sh \
        system/sysctl/w-sysctl-apply.sh \
        service/unbound/nm-dispatcher.sh \
        service/panel/script/read-text.sh \
        service/panel/tailnet.sh \
        script/maintain/alerts.sh \
        script/maintain/fingerprint.sh \
        script/maintain/render-targets.sh \
        script/maintain/scan-skip.sh \
        script/maintain/targets.sh \
        script/maintain/usbguard.sh \
        script/maintain/version-update.sh; do
        read_file_mode 700 "${root}/${rel}"
    done
    if [[ -d "${root}/service/cron/watchdogs" ]]; then
        find "${root}/service/cron/watchdogs" -type f -name '*.sh' \
            ! -name 'common.sh' ! -name 'scan-skip-lib.sh' \
            -exec chown root:root {} + -exec chmod 700 {} +
    fi
    if [[ -d "${root}/service/vpn" ]]; then
        find "${root}/service/vpn" -type f -name '*.sh' \
            -exec chown root:root {} + -exec chmod 700 {} +
    fi
}

apply_tree_config_modes() {
    local root="$1"
    if [[ -d "${root}/config" ]]; then
        find "${root}/config" -type d -exec chmod 700 {} + -exec chown root:root {} +
        find "${root}/config" -type f ! -name 'secrets.conf' -exec chmod 600 {} + -exec chown root:root {} +
    fi
}

# A missing directory is left unchanged.
apply_secrets_directory_modes() {
    local root="$1"
    if [[ -d "${root}/secrets" ]]; then
        chmod 700 "${root}/secrets" || return 1
        chown root:root "${root}/secrets" || return 1
        find "${root}/secrets" -type f -exec chmod 600 {} + -exec chown root:root {} + || return 1
    fi
}

# A failed mode returns 1. Every command here checks its own status.
apply_tree_secret_modes() {
    local root="$1"
    if [[ -f "${root}/config/secrets.conf" ]]; then
        chmod 600 "${root}/config/secrets.conf" || return 1
        chown root:root "${root}/config/secrets.conf" || return 1
    fi
    apply_secrets_directory_modes "${root}" || return 1
    return 0
}

apply_tree_cron_modes() {
    local root="$1"
    local cron_user="$2"
    local log_mode="$3"
    local rel=""
    if [[ -d "${root}/cron" ]]; then
        chmod "${log_mode}" "${root}/cron"
        chown "root:${cron_user}" "${root}/cron"
    fi
    for rel in cron/cron_logs cron/security_logs cron/alerts cron/archives cron/quarantine; do
        if [[ -d "${root}/${rel}" ]]; then
            chmod "${log_mode}" "${root}/${rel}"
            chown "root:${cron_user}" "${root}/${rel}"
        fi
    done
}

# The desktop account stays out. Only a service that must cross the tree is added.
ensure_traverse_group() {
    getent group liltress-traverse >/dev/null 2>&1 && return 0
    groupadd --system liltress-traverse
}

add_traverse_member() {
    local account="$1"
    id -u "${account}" >/dev/null 2>&1 || return 0
    usermod -aG liltress-traverse "${account}"
}

grant_traverse_members() {
    ensure_traverse_group
    add_traverse_member panelkeeper
    add_traverse_member clamav
    add_traverse_member www-data
    add_traverse_member redis
    add_traverse_member cronexecutor
}

# Execute for the service group. No read, and no access for any other account.
open_traverse_dir() {
    local path="$1"
    [[ -d "${path}" ]] || return 0
    chown root:liltress-traverse "${path}"
    chmod 710 "${path}"
}

lock_root_file() {
    local path="$1"
    [[ -f "${path}" ]] || return 0
    chown root:root "${path}"
    chmod 700 "${path}"
}

# panelkeeper reads the panel tree. Root alone runs the two sudo scripts.
open_panel_tree() {
    local panel="$1/service/panel"
    [[ -d "${panel}" ]] || return 0
    if ! id -u panelkeeper >/dev/null 2>&1; then
        return 0
    fi
    chown -R root:panelkeeper "${panel}"
    find "${panel}" -type d -exec chmod 750 {} +
    find "${panel}" -type f -perm /111 -exec chmod 750 {} +
    find "${panel}" -type f ! -perm /111 -exec chmod 640 {} +
    lock_root_file "${panel}/script/pin.sh"
    lock_root_file "${panel}/tailnet.sh"
}

open_tree_passage() {
    local root="$1"
    open_traverse_dir "${root}"
    open_traverse_dir "${root}/service"
    open_panel_tree "${root}"
}

restart_tree_unit() {
    local unit="$1"
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl cat "${unit}" >/dev/null 2>&1 || return 0
    systemctl is-active --quiet "${unit}" || return 0
    systemctl try-restart "${unit}" || true
}

restart_locked_units() {
    restart_tree_unit liltress-panel.service
    restart_tree_unit clamav-daemon.service
    restart_tree_unit clamav-freshclam.service
}

# A daemon crosses log/ without listing the other journals.
set_service_log_path() {
    local root="$1"
    open_traverse_dir "${root}/log"
    open_traverse_dir "${root}/log/service"
}

# The blanket mode pass runs first. This puts the daemon owner back.
set_one_service_log() {
    local directory="$1" account="$2" group="$3"
    [[ -d "${directory}" ]] || return 0
    if ! id -u "${account}" >/dev/null 2>&1; then
        return 0
    fi
    chown "${account}:${group}" "${directory}"
    chmod 750 "${directory}"
    find "${directory}" -type f -exec chown "${account}:${group}" {} + -exec chmod 640 {} +
}

apply_service_log_owners() {
    local root="$1"
    set_service_log_path "${root}"
    set_one_service_log "${root}/log/service/clamav" clamav clamav
    set_one_service_log "${root}/log/service/nginx" www-data www-data
    set_one_service_log "${root}/log/service/redis" redis redis
    set_one_service_log "${root}/log/service/fail2ban" root root
}

apply_tree_log_modes() {
    local root="$1"
    if [[ -d "${root}/log" ]]; then
        find "${root}/log" -type d -exec chmod 750 {} + -exec chown root:root {} +
        find "${root}/log" -type f -exec chmod 640 {} + -exec chown root:root {} +
        apply_service_log_owners "${root}"
    fi
}

# A user catalog is created once. A later pass leaves the existing file.
ensure_target_entries() {
    local root="$1"
    local file="${root}/config/security_target/entries.json"
    if [[ -f "${file}" ]]; then
        return 0
    fi
    mkdir -p -- "${root}/config/security_target"
    printf '%s\n' '{}' >"${file}"
    chmod 644 "${file}"
}

# The fragment names the daemon journals. A missing fragment leaves rotation unchanged.
install_product_log_rotate() {
    local fragment=""
    if ! declare -F locate_config_file >/dev/null 2>&1; then
        return 0
    fi
    fragment="$(locate_config_file service/log/rotate.conf 2>/dev/null || true)"
    if [[ -z "${fragment}" || ! -f "${fragment}" ]]; then
        return 0
    fi
    sed "s|__HF_BASE__|${CONFIG_BASE_DIRECTORY}|g" "${fragment}" >/etc/logrotate.d/liltress
    chmod 644 /etc/logrotate.d/liltress
}

set_tree_modes() {
    local root="${CONFIG_BASE_DIRECTORY:?}"
    local cron_user="${CRON_USER:-}"
    local log_mode="750"
    [[ "${root}" == /opt/* && "${root}" != "/opt" ]] || return 1
    [[ -d "${root}" ]] || return 1
    ensure_target_entries "${root}"
    grant_traverse_members
    apply_tree_directory_modes "${root}"
    apply_tree_script_modes "${root}"
    apply_tree_config_modes "${root}"
    apply_tree_secret_modes "${root}" || return $?
    if [[ -n "${cron_user}" ]] && id -u "${cron_user}" >/dev/null 2>&1; then
        log_mode="770"
    else
        cron_user="root"
    fi
    apply_tree_cron_modes "${root}" "${cron_user}" "${log_mode}"
    apply_tree_log_modes "${root}"
    open_tree_passage "${root}"
    restart_locked_units
}

# A hyphen, a dot, an underscore, or a tilde stays literal.
pass_url_mark() {
    local byte="$1"
    [[ "${byte}" -eq 45 || "${byte}" -eq 46 || "${byte}" -eq 95 || "${byte}" -eq 126 ]]
}

# A digit or a letter stays literal.
pass_url_alnum() {
    local byte="$1"
    [[ ("${byte}" -ge 48 && "${byte}" -le 57) ||
        ("${byte}" -ge 65 && "${byte}" -le 90) ||
        ("${byte}" -ge 97 && "${byte}" -le 122) ]]
}

encode_url() {
    local s="$1" byte="" c="" out=""
    while IFS= read -r byte; do
        [[ -n "${byte}" ]] || continue
        if pass_url_mark "${byte}" || pass_url_alnum "${byte}"; then
            printf -v c '%b' "$(printf '\\%03o' "${byte}")"
            out+="${c}"
        else
            printf -v c "$(get_text install.02x)" "${byte}"
            out+="%${c}"
        fi
    done < <(printf '%s' "${s}" | od -An -tu1 -v | tr -s '[:space:]' '\n')
    printf '%s' "${out}"
}

persist_mode() {
    local mode="$1" path="$2" group="${3:-root}"
    [[ -e "${path}" ]] || return 0
    if dpkg-statoverride --list "${path}" >/dev/null 2>&1; then
        dpkg-statoverride --remove "${path}" >/dev/null
    fi
    dpkg-statoverride --update --add root "${group}" "${mode}" "${path}" >/dev/null
}

#!/usr/bin/env bash
# =============================================================================
# File       : service/auditd/configure.sh
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Write the audit rules of the machine and the desktop account.
# Note       : A virtual profile is kept only on a virtual machine.
# -----------------------------------------------------------------------------


auditd_configure_install() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
}

read_audit_fragment() {
    local name="$1"
    local fragment
    for fragment in \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/auditd/${name}" \
        "${INSTALL_DIRECTORY:-}/config/service/auditd/${name}"; do
        if [[ -n "${fragment}" && -f "${fragment}" ]]; then
            printf '%s\n' "${fragment}"
            return 0
        fi
    done
    return 1
}

add_audit_never() {
    local rules="$1"
    local file
    file="$(read_audit_fragment auditd-exclude.list || true)"
    [[ -n "${file}" && -f "${rules}" ]] || return 0
    python3 "$(locate_python_directory)/scan/publish-block.py" "${rules}" \
        "# BEGIN Liltress audit never" "# END Liltress audit never" \
        "${file}" never "${CONFIG_BASE_DIRECTORY}"
}

write_audit_watch() {
    local path="$1"
    local key="$2"
    local field="dir"
    local arch
    [[ -d "${path}" ]] || field="path"
    for arch in b64 b32; do
        printf '%s\n' "-a always,exit -F arch=${arch} -F ${field}=${path} -F perm=wa -F key=${key}"
    done
}

write_audit_list() {
    local profile path key file
    file="$(read_audit_fragment auditd-watches.list || true)"
    if [[ -z "${file}" ]]; then
        file="$(locate_config_file service/auditd/watches.list)"
    fi
    while read -r profile path key; do
        [[ -n "${profile}" && "${profile}" != \#* ]] || continue
        case "${profile}" in
            any) ;;
            virt) check_virtual_machine || continue ;;
            *) continue ;;
        esac
        path="${path//__HF_BASE__/${CONFIG_BASE_DIRECTORY}}"
        write_audit_watch "${path}" "${key}"
    done <"${file}"
}

write_audit_copy() {
    local name="$1"
    local rules="$2"
    local file=""
    file="$(read_audit_fragment "${name}")" || log_error "${INSTALL_WATCHER}" "configure.auditd.error"
    grep -v '^#' "${file}" >"${rules}"
}

write_audit_prelude() {
    local rules="/etc/audit/rules.d/00-liltress-workstation.rules"
    write_audit_copy prelude.rules "${rules}"
    add_audit_never "${rules}"
}

# Keep more rotated files so a watched write stays readable.
set_audit_conf() {
    local key="$1"
    local value="$2"
    local file="/etc/audit/auditd.conf"
    if grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}"; then
        sed -i -E "s|^[[:space:]]*${key}[[:space:]]*=.*|${key} = ${value}|" "${file}"
        return 0
    fi
    printf '%s = %s\n' "${key}" "${value}" >>"${file}"
}

write_audit_retention() {
    local file="/etc/audit/auditd.conf"
    [[ -f "${file}" ]] || return 0
    set_audit_conf max_log_file 32
    set_audit_conf num_logs 10
    set_audit_conf max_log_file_action ROTATE
}

# auditd restart starts audit-rules.service, which loads the same rules.
wait_audit_rules() {
    local state=""
    local n=0
    while ((n < 100)); do
        state="$(systemctl show -p ActiveState --value audit-rules.service 2>/dev/null || true)"
        [[ "${state}" == "activating" || "${state}" == "reloading" || "${state}" == "deactivating" ]] || return 0
        n=$((n + 1))
        sleep 0.1
    done
}

auditd_configure_install "$@"
require_root
get_current_user

log_info "${INSTALL_WATCHER}" "configure.configuration-of-auditd"

install -d -m 750 /etc/audit/rules.d
rm -f /etc/audit/rules.d/"${PROJECT_SLUG}".rules
write_audit_prelude
{
    write_audit_list
    for account_path in \
        "${CURRENT_HOME}/.ssh/authorized_keys" \
        "${CURRENT_HOME}/.bashrc" \
        "${CURRENT_HOME}/.profile" \
        "${CURRENT_HOME}/.bash_profile" \
        "${CURRENT_HOME}/.config/autostart" \
        "${CURRENT_HOME}/.config/systemd/user"; do
        [[ -e "${account_path}" ]] || continue
        write_audit_watch "${account_path}" account
    done
    grep -v '^#' "$(locate_config_file service/auditd/tail.rules)"
} >/etc/audit/rules.d/50-liltress-workstation.rules
write_audit_copy enable.rules /etc/audit/rules.d/99-liltress-workstation.rules
chmod 640 /etc/audit/rules.d/00-liltress-workstation.rules \
    /etc/audit/rules.d/50-liltress-workstation.rules \
    /etc/audit/rules.d/99-liltress-workstation.rules

write_audit_retention
run_silent "${INSTALL_WATCHER}" "configure.auditd.error" systemctl enable auditd
if systemctl is-active --quiet auditd; then
    run_silent "${INSTALL_WATCHER}" "configure.auditd.error" systemctl restart auditd
else
    run_silent "${INSTALL_WATCHER}" "configure.auditd.error" systemctl start auditd
fi

wait_audit_rules
run_silent "${INSTALL_WATCHER}" "configure.auditd.error" augenrules --load
log_success "${INSTALL_WATCHER}" "configure.auditd-enabled-2"

#!/usr/bin/env bash
# =============================================================================
# File       : service/usbguard/configure.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Write device rules from the present hardware and a keyboard rule.
# Note       : A missing keyboard rule leaves the service stopped.
# Note       : A non-empty rules file keeps the saved policy.
# Note       : Keyboard, mouse, and hub rules are added when they are missing.
# -----------------------------------------------------------------------------


# gsd-usb-protection inserts allow id *:* while the session is unlocked.
stop_usb_gnome() {
    local rule_id=""
    local rule_text=""
    install -d -m 755 /etc/systemd/user
    ln -sfn /dev/null /etc/systemd/user/org.gnome.SettingsDaemon.UsbProtection.service
    if [[ "${CURRENT_USER}" != "root" ]]; then
        systemctl --user --machine="${CURRENT_USER}@" daemon-reload >/dev/null 2>&1 || true
        systemctl --user --machine="${CURRENT_USER}@" kill org.gnome.SettingsDaemon.UsbProtection.service >/dev/null 2>&1 || true
    fi
    while IFS= read -r rule_id rule_text; do
        if [[ "${rule_text}" == *'allow id *:*'* ]]; then
            usbguard remove-rule "${rule_id%%:*}" >/dev/null 2>&1 || true
        fi
    done < <(usbguard list-rules 2>/dev/null || true)
}

write_usb_policy() {
    local rules="$1"
    : >"${rules}"
    if command -v usbguard >/dev/null 2>&1; then
        usbguard generate-policy >"${rules}.gen" 2>/dev/null || true
        if [[ -s "${rules}.gen" ]]; then
            cat "${rules}.gen" >"${rules}"
        fi
        rm -f "${rules}.gen"
    fi
    # Present-device allows stay in the saved policy.
    grep -vF 'allow id *:*' "${rules}" >"${rules}.keep" || true
    mv "${rules}.keep" "${rules}"
    chmod 600 "${rules}"
}

# A kept policy still needs the keyboard, mouse, and hub allows.
add_usb_hid_rules() {
    local rules="$1"
    local hid=""
    local line=""
    hid="$(locate_config_file service/usbguard/hid.rules)" || return 1
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" || "${line}" == \#* ]] && continue
        grep -qF "${line}" "${rules}" || printf '%s\n' "${line}" >>"${rules}"
    done <"${hid}"
    chmod 600 "${rules}"
}

usbguard_configure_run_01_get() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    require_root
    get_current_user
    log_info "${INSTALL_WATCHER}" "configure.write-of-the-rules-usbguard"
    install -d -m 750 /etc/usbguard /etc/usbguard/IPCAccessControl.d
    rules=/etc/usbguard/rules.conf
    if check_usb_rules_kept "${rules}"; then
        log_info "${INSTALL_WATCHER}" "log.usbguard-rules-kept"
    else
        write_usb_policy "${rules}"
    fi
    add_usb_hid_rules "${rules}" || true
    if ! grep -qF 'allow with-interface equals { 03:*:* }' "${rules}"; then
        log_warn "${INSTALL_WATCHER}" "configure.usbguard-left-stopped-the-rule-clavier-is-missin"
        run_optional "${INSTALL_WATCHER}" "configure.usbguard.error" systemctl disable --now usbguard
        exit 0
    fi
    daemon_conf=/etc/usbguard/usbguard-daemon.conf
    if [[ ! -f "${daemon_conf}" ]]; then
        install -m 600 /dev/null "${daemon_conf}"
    fi
    load_usb_rule
    set_usb_rule IPCAllowedUsers "root ${CURRENT_USER}"
    chmod 600 "${daemon_conf}"
}

usbguard_configure_run_02_locate() {
    ipc="/etc/usbguard/IPCAccessControl.d/${CURRENT_USER}"
    grep -v '^#' "$(locate_config_file service/usbguard/ipc.acl)" >"${ipc}"
    chmod 600 "${ipc}"
    stop_usb_gnome
    log_info "${INSTALL_WATCHER}" "configure.activation-of-usbguard"
    if systemctl enable --now usbguard >/dev/null 2>&1; then
        stop_usb_gnome
        log_success "${INSTALL_WATCHER}" "configure.active-usbguard-appareils-pr-sents-and-hid-autor"
    else
        log_warn "${INSTALL_WATCHER}" "configure.usbguard-did-not-started-service-left-stopped"
        run_optional "${INSTALL_WATCHER}" "configure.usbguard.error" systemctl disable --now usbguard
    fi
}

usbguard_configure_run() {
    usbguard_configure_run_01_get "$@"
    usbguard_configure_run_02_locate "$@"
}

usbguard_configure_run "$@"

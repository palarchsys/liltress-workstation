#!/usr/bin/env bash
# =============================================================================
# File       : core/host/rerun.sh
# Updated at : 2026-12-21
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Recognize install state that a later run must keep.
# Note       : A first pass still creates what is missing.
# -----------------------------------------------------------------------------


# A present password is the P state from passwd -S.
check_account_password_set() {
    local user="$1"
    local state=""
    [[ -n "${user}" ]] || return 1
    getent passwd "${user}" >/dev/null 2>&1 || return 1
    state="$(passwd -S "${user}" 2>/dev/null | awk '{ print $2 }')"
    [[ "${state}" == "P" ]]
}

check_users_password_kept() {
    local login="$1"
    check_account_password_set root || return 1
    check_account_password_set "${login}"
}

# A non-empty rules file is the saved USBGuard policy.
check_usb_rules_kept() {
    local rules="${1:-/etc/usbguard/rules.conf}"
    [[ -s "${rules}" ]]
}

# Compose file plus a non-empty secret file means the stack is already installed.
check_stack_kept() {
    local directory="$1"
    local secret="$2"
    [[ -n "${directory}" && -n "${secret}" ]] || return 1
    [[ -f "${directory}/docker-compose.yml" && -s "${secret}" ]]
}

read_server_profile() {
    local file="$1"
    local value=""
    [[ -f "${file}" ]] || return 1
    value="$(tr -d '[:space:]' <"${file}")"
    case "${value}" in
        MATRIX | LIVEKIT | WIREGUARD)
            printf '%s\n' "${value}"
            return 0
            ;;
    esac
    return 1
}

write_server_profile() {
    local file="$1"
    local value="$2"
    case "${value}" in
        MATRIX | LIVEKIT | WIREGUARD) ;;
        *) return 1 ;;
    esac
    umask 077
    printf '%s\n' "${value}" >"${file}"
    chmod 600 "${file}"
}

locate_fingerprint_stamp() {
    local base="$1"
    case "${base}" in
        /opt/liltress-workstation | /opt/liltress-workstation/*)
            printf '%s\n' "/var/lib/liltress-workstation/watchdog/integrity.sha256"
            return 0
            ;;
        /opt/liltress-server | /opt/liltress-server/* | /opt/liltress | /opt/liltress/*)
            printf '%s\n' "/var/lib/liltress-server/watchdog/integrity.sha256"
            return 0
            ;;
    esac
    printf '%s\n' "${base}/cron/integrity.sha256"
}

check_fingerprint_kept() {
    local base="$1"
    local stamp=""
    stamp="$(locate_fingerprint_stamp "${base}")"
    [[ -s "${stamp}" ]] && return 0
    [[ -s "${base}/cron/integrity.sha256" ]]
}

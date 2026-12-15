#!/usr/bin/env bash
# =============================================================================
# File       : service/panel/script/pin.sh
# Updated at : 2026-12-15
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Create, check, and replace the panel PIN, then mail it.
# Note       : A reset inside five minutes changes nothing and exits 2.
# -----------------------------------------------------------------------------


set -euo pipefail

# The marker is split so a later substitution leaves this comparison intact.
get_panel_root() {
    local root="${panel_root}"
    local marker="__PANEL_""ROOT__"
    if [[ "${root}" == "${marker}" ]]; then
        root="${INSTALL_DIRECTORY:-${PANEL_ROOT:-}}"
    fi
    printf '%s\n' "${root}"
}

panel_root="__PANEL_ROOT__"

pin_path() {
    printf '%s\n' "$(get_panel_root)/config/panel/pin"
}

pin_stamp() {
    printf '%s\n' "$(get_panel_root)/config/panel/pin.stamp"
}

read_pin() {
    tr -d '[:space:]' <"$(pin_path)"
}

make_pin() {
    od -An -tu1 -N8 /dev/urandom | awk '{ for (i = 1; i <= NF; i++) printf "%d", $i % 10 }'
}

store_pin() {
    local pin="$1"
    local dest
    dest="$(pin_path)"
    install -d -m 700 "$(dirname -- "${dest}")"
    umask 077
    printf '%s\n' "${pin}" >"${dest}"
    chmod 600 "${dest}"
    if [[ "$(id -u)" -eq 0 ]]; then
        chown root:root "${dest}" "$(dirname -- "${dest}")"
    fi
}

# A recent stamp keeps the current PIN.
pin_too_soon() {
    local stamp now seen
    stamp="$(pin_stamp)"
    [[ -f "${stamp}" ]] || return 1
    now="$(date +%s)"
    seen="$(tr -d '[:space:]' <"${stamp}")"
    [[ "${seen}" =~ ^[0-9]+$ ]] || return 1
    ((now - seen < 300))
}

mail_pin() {
    local pin="$1"
    local root
    root="$(get_panel_root)"
    # sudo clears the caller environment. The secret file is read only when this is set.
    INSTALL_DIRECTORY="${root}"
    export INSTALL_DIRECTORY
    # shellcheck disable=SC1091
    source "${root}/core/boot/lib.sh"
    # shellcheck disable=SC1091
    source "${root}/config/global.conf"
    # shellcheck disable=SC1091
    source "${root}/core/mail/mail.sh"
    DATE="$(date '+%Y-%m-%d %H:%M:%S')"
    MODULE_NAME="Panel"
    TITLE="$(get_text mail.panel.pin.title)"
    CONTENT="$(get_text mail.panel.pin.body "${pin}")"
    export DATE MODULE_NAME TITLE CONTENT
    send_install_mail
}

issue_pin() {
    local pin
    if [[ -f "$(pin_path)" ]]; then
        return 0
    fi
    pin="$(make_pin)"
    store_pin "${pin}"
    mail_pin "${pin}"
}

reset_pin() {
    local pin now
    if pin_too_soon; then
        return 2
    fi
    pin="$(make_pin)"
    mail_pin "${pin}"
    store_pin "${pin}"
    now="$(date +%s)"
    umask 077
    printf '%s\n' "${now}" >"$(pin_stamp)"
    chmod 600 "$(pin_stamp)"
}

check_pin() {
    local given="" stored=""
    IFS= read -r given || true
    [[ "${given}" =~ ^[0-9]{8}$ ]] || return 1
    stored="$(read_pin 2>/dev/null || true)"
    [[ -n "${stored}" && "${stored}" == "${given}" ]]
}

case "${1:-}" in
    issue) issue_pin ;;
    reset) reset_pin ;;
    check) check_pin ;;
    *) exit 2 ;;
esac

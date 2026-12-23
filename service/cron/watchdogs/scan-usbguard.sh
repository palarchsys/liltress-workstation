#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-usbguard.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Alert when USBGuard still holds a refused device from the last hour.
# Note       : A later allow for the same device drops that refusal.
# Note       : A silent pass writes one dated quiet line and does not alert.
# -----------------------------------------------------------------------------


read_usbguard_journal() {
    journalctl -u usbguard --since "70 minutes ago" --no-pager 2>/dev/null || true
}

strip_usbguard_value() {
    local text="$1" mark=""
    text="${text#"${text%%[![:space:]]*}"}"
    mark='"'
    if [[ "${text}" == "${mark}"* ]]; then
        text="${text#"${mark}"}"
        printf '%s\n' "${text%%"${mark}"*}"
        return 0
    fi
    mark="'"
    if [[ "${text}" == "${mark}"* ]]; then
        text="${text#"${mark}"}"
        printf '%s\n' "${text%%"${mark}"*}"
        return 0
    fi
    printf '%s\n' "${text%%[[:space:]]*}"
}

get_usbguard_field() {
    local line="$1" key="$2" rest=""
    if [[ "${line}" == *"${key}="* ]]; then
        rest="${line#*"${key}="}"
        strip_usbguard_value "${rest}"
        return 0
    fi
    if [[ "${line}" == *"${key} "* ]]; then
        rest="${line#*"${key}" }"
        strip_usbguard_value "${rest}"
        return 0
    fi
    printf '\n'
}

get_usbguard_hash() {
    get_usbguard_field "$1" hash
}

get_usbguard_system() {
    get_usbguard_field "$1" device.system_name
}

get_usbguard_device_id() {
    local line="$1" rest=""
    if [[ "${line}" == *" id "* ]]; then
        rest="${line#* id }"
        printf '%s\n' "${rest%% *}"
        return 0
    fi
    printf '\n'
}

get_usbguard_serial() {
    get_usbguard_field "$1" serial
}

# Hash, then system name, then id and serial.
get_usbguard_identity() {
    local line="$1" hash="" name="" ident="" serial=""
    hash="$(get_usbguard_hash "${line}")"
    if [[ -n "${hash}" ]]; then
        printf 'h:%s\n' "${hash}"
        return 0
    fi
    name="$(get_usbguard_system "${line}")"
    if [[ -n "${name}" ]]; then
        printf 'n:%s\n' "${name}"
        return 0
    fi
    ident="$(get_usbguard_device_id "${line}")"
    serial="$(get_usbguard_serial "${line}")"
    if [[ -n "${ident}" || -n "${serial}" ]]; then
        printf 'i:%s:%s\n' "${ident}" "${serial}"
        return 0
    fi
    printf '\n'
}

get_usbguard_new() {
    get_usbguard_field "$1" target.new
}

check_usbguard_allow() {
    local line="$1"
    if [[ "$(get_usbguard_new "${line}")" == "allow" ]]; then
        return 0
    fi
    if [[ "${line}" =~ ^[0-9]+:[[:space:]]+allow[[:space:]] ]]; then
        return 0
    fi
    return 1
}

# An authorization keeps the previous block target. Only a refusal is a hit.
check_usbguard_refusal() {
    local line="$1" new="" rule=""
    if check_usbguard_allow "${line}"; then
        return 1
    fi
    new="$(get_usbguard_new "${line}")"
    if [[ "${new}" == "block" || "${new}" == "reject" ]]; then
        return 0
    fi
    rule="$(get_usbguard_field "${line}" device.rule)"
    if [[ "${rule}" == block* || "${rule}" == reject* ]]; then
        return 0
    fi
    if [[ "${line}" == *[Dd]eny* || "${line}" == *[Rr]eject* ]]; then
        return 0
    fi
    return 1
}

list_usbguard_allowed() {
    local line="" identity=""
    command -v usbguard >/dev/null 2>&1 || return 0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        check_usbguard_allow "${line}" || continue
        identity="$(get_usbguard_identity "${line}")"
        [[ -n "${identity}" ]] || continue
        printf '%s\n' "${identity}"
    done < <(usbguard list-devices 2>/dev/null || true)
}

# An allow rule keeps the refusal closed even when the device is gone.
list_usbguard_rule_allows() {
    local line="" hash=""
    command -v usbguard >/dev/null 2>&1 || return 0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ "${line}" == *"allow hash "* ]] || continue
        hash="$(get_usbguard_hash "${line}")"
        [[ -n "${hash}" ]] || continue
        printf 'h:%s\n' "${hash}"
    done < <(usbguard list-rules 2>/dev/null || true)
}

check_usbguard_listed() {
    local identity="$1" allowed="$2"
    [[ -n "${identity}" && -n "${allowed}" ]] || return 1
    printf '%s\n' "${allowed}" | grep -Fxq -- "${identity}"
}

clear_usbguard_pending() {
    local pending="$1" identity="$2" next=""
    [[ -n "${identity}" && -f "${pending}" ]] || return 0
    next="$(mktemp)"
    grep -v -F -- "${identity}"$'\t' "${pending}" >"${next}" || true
    mv -- "${next}" "${pending}"
}

apply_usbguard_line() {
    local pending="$1" line="$2" identity=""
    [[ -n "${line}" ]] || return 0
    identity="$(get_usbguard_identity "${line}")"
    if check_usbguard_allow "${line}"; then
        clear_usbguard_pending "${pending}" "${identity}"
        return 0
    fi
    if check_usbguard_refusal "${line}"; then
        printf '%s\t%s\n' "${identity}" "${line}" >>"${pending}"
    fi
}

write_usbguard_open() {
    local pending="$1" allowed="$2" identity="" line=""
    [[ -f "${pending}" ]] || return 0
    while IFS=$'\t' read -r identity line || [[ -n "${identity}${line}" ]]; do
        if ! check_usbguard_listed "${identity}" "${allowed}"; then
            printf '%s\n' "${line}"
        fi
    done <"${pending}"
}

# Keep a refusal only when the same device was not allowed later or now.
collect_usbguard_hits() {
    local journal="" allowed="" pending="" line=""
    pending="$(mktemp)"
    journal="$(read_usbguard_journal)"
    allowed="$(list_usbguard_allowed)"
    allowed="${allowed}"$'\n'"$(list_usbguard_rule_allows)"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        apply_usbguard_line "${pending}" "${line}"
    done <<<"${journal}"
    write_usbguard_open "${pending}" "${allowed}"
    rm -f -- "${pending}"
}

usbguard_scan_run_01_run() {
    set -euo pipefail
    HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -r "${HERE}/watchdog.conf" ]]; then
        # shellcheck disable=SC1091
        source "${HERE}/watchdog.conf"
    fi
    if [[ -z "${BASE:-}" && -z "${CONFIG_BASE_DIRECTORY:-}" && -n "${CONFIG_BASE_DIRECTORY+x}" ]]; then
        exit 0
    fi
    # shellcheck disable=SC1091
    source "${HERE}/common.sh" || exit 1
    if [[ -z "${BASE:-}" ]]; then
        BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
    fi
}

usbguard_scan_run_02_get() {
    [[ "${USBGUARD_ENABLE:-1}" == "1" ]] || exit 0
    hits="$(collect_usbguard_hits)"
    STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
    LOG_DIR="${LOG_DIR:-${BASE}/log/watch}"
    ALERT_DIR="${ALERT_DIR:-${BASE}/log/alert}"
    mkdir -p -- "${LOG_DIR}" "${ALERT_DIR}"
    LOG_FILE="${LOG_DIR}/${STAMP}-usbguard.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-usbguard.txt"
    # A silent pass still writes this stamp so the chain does not reuse an older watch log.
    if [[ -z "${hits}" ]]; then
        log_pass "$(get_text hardening.usbguard.quiet)"
        exit 0
    fi
    printf '%s\n%s\n' "$(get_text hardening.usbguard.body)" "$(printf '%s\n' "${hits}" | head -n 40)" >"${LOG_FILE}"
    MODULE_NAME="USBGuard"
    log_alert "$(get_text hardening.usbguard.title)"
    exit 0
}

usbguard_scan_run() {
    usbguard_scan_run_01_run "$@"
    usbguard_scan_run_02_get "$@"
}

usbguard_scan_run "$@"

#!/usr/bin/env bash
# =============================================================================
# File       : script/run.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Launch the workstation hardening from the prepared configuration.
# Note       : An unprepared configuration stops before any change.
# -----------------------------------------------------------------------------


# Timestamped check lines stay in the journal. Alert lines still reach the terminal.
pass_fingerprint_line() {
    local line="$1"
    [[ "${line}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T ]] && return 1
    [[ "${line}" == *"$(get_text watchdog.recording-of-the-fingerprint)"* ]] && return 1
    [[ "${line}" == *"$(get_text watchdog.fingerprint-stored)"* ]] && return 1
    [[ -n "${line}" ]]
}

write_fingerprint_journal() {
    local output="$1"
    local line=""
    [[ -n "${INSTALL_LOG_FILE:-}" && -n "${output}" ]] || return 0
    printf '%s\n' "${output}" >>"${INSTALL_LOG_FILE}"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        pass_fingerprint_line "${line}" || continue
        printf '%s\n' "${line}" >&2
    done <<<"${output}"
}

run_install_fingerprint_scan() {
    local base="$1"
    local refresh="$2"
    local output="" rc=0
    set +e
    if [[ "${refresh}" == "refresh" ]]; then
        output="$(CONFIG_BASE_DIRECTORY="${base}" \
            bash "${INSTALL_DIRECTORY}/service/cron/watchdogs/scan-fingerprint.sh" refresh 2>&1)"
    else
        output="$(CONFIG_BASE_DIRECTORY="${base}" \
            bash "${INSTALL_DIRECTORY}/service/cron/watchdogs/scan-fingerprint.sh" 2>&1)"
    fi
    rc=$?
    set -e
    write_fingerprint_journal "${output}"
    return "${rc}"
}

# A missing seal is written. An existing seal stays unless refresh was asked.
ensure_install_fingerprint() {
    local base="$1"
    if check_fingerprint_kept "${base}"; then
        return 0
    fi
    run_install_fingerprint_scan "${base}" refresh || return $?
    check_fingerprint_kept "${base}"
}

# The first successful pass stores the seal. A later pass leaves an existing seal.
# The update rebuilds the seal after this pass.
record_install_fingerprint() {
    local base="${CONFIG_BASE_DIRECTORY:-${INSTALL_DIRECTORY}}"
    [[ "${UPDATE_REBUILD:-0}" == "1" ]] && return 0
    if [[ "${INSTALL_WATCHER:-BASH}" != "GO" ]]; then
        set_step_visible "$(get_text install.close.title)"
        begin_step_tree "service/cron/watchdogs/scan-fingerprint.sh"
        record_bash_note success "$(get_text log.execution)"
    fi
    if check_fingerprint_kept "${base}"; then
        log_info "${INSTALL_WATCHER}" "log.fingerprint-kept"
        run_install_fingerprint_scan "${base}" "" || return $?
    else
        log_info "${INSTALL_WATCHER}" "watchdog.recording-of-the-fingerprint"
        run_install_fingerprint_scan "${base}" refresh || return $?
        log_success "${INSTALL_WATCHER}" "watchdog.fingerprint-stored"
    fi
    ensure_install_fingerprint "${base}"
    if [[ "${INSTALL_WATCHER:-BASH}" != "GO" ]]; then
        finish_step_tree
        show_section_close
    fi
}

# A pending kernel or service change requests a reboot.
show_reboot_notice() {
    set_step_hidden "$(get_text run.close.done)"
    show_closing_note "$(get_text log.journals-title)" "$(show_path "${INSTALL_LOG_DIR}")"
    show_closing_note "$(get_text log.lynis-launch)" "$(get_text log.lynis-command)"
    # The name is local. It is shown before any reboot request so it can be bookmarked.
    show_closing_note "$(get_text log.panel-bookmark)" "$(get_text log.panel-address)"
    reboot_needed=0
    [[ -f /var/run/reboot-required ]] && reboot_needed=1
    if command -v needrestart >/dev/null 2>&1; then
        nr_out="$(needrestart -b -r l 2>/dev/null || true)"
        if printf '%s\n' "${nr_out}" | grep -qE '^NEEDRESTART-KSTA: [2-9]|^NEEDRESTART-SVC:|^NEEDRESTART-SESS:'; then
            reboot_needed=1
        fi
    fi
    if [[ "${reboot_needed}" -eq 1 ]]; then
        log_info "${INSTALL_WATCHER}" "log.a-reboot-is-recommended-kernel-libc"
    fi
}

run_install_action() {
    local name="$1"
    case "${name}" in
        sysctl)
            log_info "${INSTALL_WATCHER}" "log.application-of-sysctl"
            run_optional "${INSTALL_WATCHER}" "run.script.error" sysctl --system
            log_success "${INSTALL_WATCHER}" "log.sysctl-applied"
            ;;
        apt-upgrade)
            log_info "${INSTALL_WATCHER}" "log.installation-of-the-fixes-of-security"
            export DEBIAN_FRONTEND=noninteractive
            export NEEDRESTART_MODE=a
            run_silent_apt "${INSTALL_WATCHER}" "update" "run.script.error"
            run_silent_apt "${INSTALL_WATCHER}" "-o APT::Get::Always-Include-Phased-Updates=true upgrade -y --with-new-pkgs" "run.script.error"
            log_success "${INSTALL_WATCHER}" "log.fixes-of-security-installed"
            ;;
        reboot-notice)
            show_reboot_notice
            ;;
        *)
            log_error "${INSTALL_WATCHER}" "run.script.error.6" "${name}"
            ;;
    esac
}

# shellcheck disable=SC2155

# The watched files are already in their installed state.
finish_workstation_install() {
    record_install_fingerprint
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/core/watchdog/base.sh"
    record_install_audit_stamp "${INSTALL_DIRECTORY}"
    printf '\n' >&2
}

INSTALL_WATCHER="${INSTALL_WATCHER:-BASH}"
export INSTALL_WATCHER

INSTALL_DIRECTORY="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." &>/dev/null && pwd)"
export INSTALL_DIRECTORY

# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/script/config/check.sh"
if ! require_prepared_config "${INSTALL_DIRECTORY}"; then
    printf "$(get_text log.ninstallation-rejected-prepare-the-two-files-n)" >&2
    printf "$(get_text log.bash-liltress-configures "${INSTALL_DIRECTORY}")" >&2
    printf "$(get_text log.bash-liltress-check "${INSTALL_DIRECTORY}")" >&2
    exit 1
fi
readonly INSTALL_DIRECTORY

# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/config/global.conf"
# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"

require_root
chmod 755 "${INSTALL_DIRECTORY}/liltress"
get_operating_system
get_current_user
get_ssh_port

init_install_log
record_account_snapshot
trap install_exit EXIT

# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/service/unbound/dns.sh"
clear_dns_override

run_install_plan "${INSTALL_DIRECTORY}" "${INSTALL_DIRECTORY}/config/installer/installation.json"
finish_workstation_install

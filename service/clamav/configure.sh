#!/usr/bin/env bash
# =============================================================================
# File       : service/clamav/configure.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Prepare the on-access scanner and the quarantine directory.
# Note       : A missing clamonacc unit stops the script.
# Note       : The product VPN directory and vpn.json.tmp stay out of on-access scanning.
# Note       : ClamAV keeps /var/lib/clamav/tmp as its temporary directory.
# -----------------------------------------------------------------------------


record_onaccess_entry() {
    local path="$1"
    local entries today
    [[ -n "${path}" && -d "${path}" ]] || return 0
    entries="${CONFIG_BASE_DIRECTORY}/config/security_target/entries.json"
    today="$(date +%F)"
    # The new id belongs to the catalog. The install tree already has its own lines.
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" \
        python3 "$(locate_python_directory)/scan/targets.py" add "${entries}" "${path}" clamonacc include - install "${today}"
}

record_onaccess_places() {
    local entries
    record_onaccess_entry "${download_directory}"
    record_onaccess_entry "${desktop_directory}"
    record_onaccess_entry "${documents_directory}"
    record_onaccess_entry "${music_directory}"
    record_onaccess_entry "${pictures_directory}"
    record_onaccess_entry "${videos_directory}"
    entries="${CONFIG_BASE_DIRECTORY}/config/security_target/entries.json"
    python3 "$(locate_python_directory)/scan/targets.py" render \
        "${CONFIG_BASE_DIRECTORY}/config/security_target/base.json" "${entries}" "${CONFIG_BASE_DIRECTORY}"
}

ensure_xdg_directory() {
    local key="$1"
    local fallback="$2"
    local path
    path="$(sudo -u "${CURRENT_USER}" -H xdg-user-directory "${key}" 2>/dev/null || true)"
    [[ -n "${path}" && -d "${path}" ]] || path="${CURRENT_HOME}/${fallback}"
    install -d -m 755 -o "${CURRENT_USER}" -g "${CURRENT_USER}" "${path}"
    printf '%s\n' "${path}"
}

refresh_clamav_signatures() {
    local fresh_log
    log_info "${INSTALL_WATCHER}" "configure.update-of-the-signatures-can-take-1-2-min"
    run_optional "${INSTALL_WATCHER}" "configure.clamav.error" systemctl stop clamav-freshclam
    fresh_log="${INSTALL_LOG_DIR:-/var/log/liltress-workstation}/freshclam.log"
    mkdir -p "$(dirname "${fresh_log}")"
    if freshclam --quiet >"${fresh_log}" 2>&1; then
        log_success "${INSTALL_WATCHER}" "configure.signatures-clamav-mises-up-to-date"
    else
        log_warn "${INSTALL_WATCHER}" "configure.clamav.warn"
    fi
    log_info "${INSTALL_WATCHER}" "configure.activation-of-the-monitoring-clamav"
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl enable --now clamav-freshclam
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl enable --now clamav-daemon
}

set_clamav_directories() {
    get_current_user
    rm -f "${CONFIG_BASE_DIRECTORY}/cron/clamav.conf"
    download_directory="$(ensure_xdg_directory DOWNLOAD Downloads)"
    desktop_directory="$(ensure_xdg_directory DESKTOP Desktop)"
    documents_directory="$(ensure_xdg_directory DOCUMENTS Documents)"
    music_directory="$(ensure_xdg_directory MUSIC Music)"
    pictures_directory="$(ensure_xdg_directory PICTURES Pictures)"
    videos_directory="$(ensure_xdg_directory VIDEOS Videos)"
    event="${CONFIG_BASE_DIRECTORY}/service/cron/watchdogs/clamav-event.sh"
    clam_conf="/etc/clamav/clamd.conf"
    if id clamav >/dev/null 2>&1; then
        install -d -o clamav -g clamav -m 750 "$(dirname -- "${CLAMONACC_LOG}")"
    else
        install -d -m 750 "$(dirname -- "${CLAMONACC_LOG}")"
    fi
}

ensure_onaccess_marker() {
    if ! grep -q "${ONACCESS_MARKER}" "${clam_conf}" \
        && ! grep -q "High-Fortress User onaccess" "${clam_conf}"; then
        printf '\n# %s\n' "${ONACCESS_MARKER}" >>"${clam_conf}"
    fi
}

write_onaccess_identity() {
    grep -qx "OnAccessExcludeUname ${ONACCESS_EXCLUDE_UNAME}" "${clam_conf}" \
        || printf 'OnAccessExcludeUname %s\n' "${ONACCESS_EXCLUDE_UNAME}" >>"${clam_conf}"
    grep -qx "OnAccessExcludeRootUID ${ONACCESS_EXCLUDE_ROOTUID}" "${clam_conf}" \
        || printf 'OnAccessExcludeRootUID %s\n' "${ONACCESS_EXCLUDE_ROOTUID}" >>"${clam_conf}"
    if grep -q '^OnAccessMaxFileSize ' "${clam_conf}"; then
        sed -i "s|^OnAccessMaxFileSize .*|OnAccessMaxFileSize ${ONACCESS_MAX_FILE_SIZE}|" "${clam_conf}"
    else
        printf 'OnAccessMaxFileSize %s\n' "${ONACCESS_MAX_FILE_SIZE}" >>"${clam_conf}"
    fi
}

write_onaccess_event() {
    local virus_line
    grep -qx "OnAccessPrevention ${ONACCESS_PREVENTION}" "${clam_conf}" \
        || printf 'OnAccessPrevention %s\n' "${ONACCESS_PREVENTION}" >>"${clam_conf}"
    grep -qx "OnAccessExtraScanning ${ONACCESS_EXTRA_SCANNING}" "${clam_conf}" \
        || printf 'OnAccessExtraScanning %s\n' "${ONACCESS_EXTRA_SCANNING}" >>"${clam_conf}"
    virus_line="VirusEvent sudo -n --preserve-env=${CLAMAV_VIRUS_EVENT_PRESERVE} ${event}"
    if grep -q '^VirusEvent ' "${clam_conf}"; then
        sed -i "s|^VirusEvent .*|${virus_line}|" "${clam_conf}"
    else
        printf '%s\n' "${virus_line}" >>"${clam_conf}"
    fi
    if grep -q '^TemporaryDirectory ' "${clam_conf}"; then
        sed -i "s|^TemporaryDirectory .*|TemporaryDirectory ${CLAMAV_TEMPORARY_DIRECTORY}|" "${clam_conf}"
    else
        printf 'TemporaryDirectory %s\n' "${CLAMAV_TEMPORARY_DIRECTORY}" >>"${clam_conf}"
    fi
}

# The watched parent is split by dropping the VPN include, then the exclude is written.
write_onaccess_product_exclude() {
    local vpn="" tmp=""
    vpn="${CONFIG_BASE_DIRECTORY}/vpn"
    tmp="${vpn}/vpn.json.tmp"
    [[ -f "${clam_conf}" ]] || return 0
    sed -i "\\|^OnAccessIncludePath ${vpn}$|d" "${clam_conf}"
    grep -qxF "OnAccessExcludePath ^${vpn}$" "${clam_conf}" \
        || printf 'OnAccessExcludePath ^%s$\n' "${vpn}" >>"${clam_conf}"
    grep -qxF "OnAccessExcludePath ^${vpn}/[^/]*\\.tmp$" "${clam_conf}" \
        || printf 'OnAccessExcludePath ^%s/[^/]*\\.tmp$\n' "${vpn}" >>"${clam_conf}"
    grep -qxF "OnAccessExcludePath ^${tmp}$" "${clam_conf}" \
        || printf 'OnAccessExcludePath ^%s$\n' "${tmp}" >>"${clam_conf}"
}

write_onaccess_rules() {
    write_onaccess_identity
    write_onaccess_event
}

read_onaccess_mounts() {
    local file="${CONFIG_BASE_DIRECTORY}/config/service/clamav/clamonacc-mounts.list"
    ONACCESS_MOUNTS=0
    [[ -f "${file}" ]] || return 0
    if grep -q '^/' "${file}"; then
        ONACCESS_MOUNTS=1
    fi
}

apply_clamav_onaccess() {
    if [[ -f "${clam_conf}" ]]; then
        ensure_onaccess_marker
        record_onaccess_places
        read_onaccess_mounts
        write_onaccess_rules
    fi
}

write_clamav_sudoers() {
    install -d -m 755 -o clamav -g clamav "${CLAMAV_TEMPORARY_DIRECTORY}"
    # The event script needs the infected path and the virus name.
    tee /etc/sudoers.d/liltress-workstation-clamav >/dev/null <<EOF
Defaults!${event} env_keep += "CLAM_VIRUSEVENT_FILENAME CLAM_VIRUSEVENT_VIRUSNAME"
clamav ALL=(root) NOPASSWD: ${event}
EOF
    chmod 440 /etc/sudoers.d/liltress-workstation-clamav
    if ! visudo -cf /etc/sudoers.d/liltress-workstation-clamav >/dev/null; then
        rm -f /etc/sudoers.d/liltress-workstation-clamav
        log_error "${INSTALL_WATCHER}" "configure.sudoers-clamav-invalid"
    fi
    if id clamav >/dev/null 2>&1; then
        install -d -m 750 -o clamav -g clamav "${CLAMAV_QUARANTINE}"
    else
        install -d -m 750 "${CLAMAV_QUARANTINE}"
    fi
}

install_clamonacc_unit() {
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl daemon-reload
    run_optional "${INSTALL_WATCHER}" "configure.clamav.error" systemctl unmask clamav-clamonacc.service clamonacc.service
    clam_unit="clamav-clamonacc.service"
    if ! systemctl cat "${clam_unit}" >/dev/null 2>&1; then
        clam_unit="clamonacc.service"
    fi
    if ! systemctl cat "${clam_unit}" >/dev/null 2>&1; then
        log_error "${INSTALL_WATCHER}" "configure.unit-clamonacc-not-found-the-monitoring-continue"
    fi
    install -d -m 755 "/etc/systemd/system/${clam_unit}.d"
    tee "/etc/systemd/system/${clam_unit}.d/hfu.conf" >/dev/null <<EOF
[Service]
ExecStart=
ExecStart=${CLAMONACC_BIN} -F --log=${CLAMONACC_LOG} --move=${CLAMAV_QUARANTINE}
Restart=${CLAMONACC_RESTART}
RestartSec=${CLAMONACC_RESTART_SEC}
EOF
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl daemon-reload
}

run_clamonacc() {
    local clam_log zone_label
    export BASE="${CONFIG_BASE_DIRECTORY}"
    export SCAN_SKIP_HOME="${CURRENT_HOME}"
    # shellcheck disable=SC1091
    source "${INSTALL_DIRECTORY}/service/cron/watchdogs/scan-skip-lib.sh"
    ensure_scan_skip_file "${CURRENT_HOME}"
    bash "${INSTALL_DIRECTORY}/service/cron/watchdogs/apply-scan-skip.sh"
    write_onaccess_product_exclude
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl enable --now "${clam_unit}"
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl restart clamav-daemon
    run_silent "${INSTALL_WATCHER}" "configure.clamav.error" systemctl restart "${clam_unit}"
    sleep 3
    clam_log="${INSTALL_LOG_DIR:-/var/log/liltress-workstation}/clamonacc.log"
    mkdir -p "$(dirname -- "${clam_log}")"
    journalctl -u "${clam_unit}" -b --no-pager >"${clam_log}" 2>&1 || true
    if ! systemctl is-active --quiet "${clam_unit}"; then
        log_error "${INSTALL_WATCHER}" "configure.clamonacc-stays-not-active-detail-clamonacc-log" "${INSTALL_LOG_DIR:-/var/log/liltress-workstation}"
    fi
    if grep -q "can't exclude" "${clam_log}"; then
        log_error "${INSTALL_WATCHER}" "configure.clamonacc-exclude-stopped-the-watches" "${INSTALL_LOG_DIR:-/var/log/liltress-workstation}"
    fi
    if [[ "${ONACCESS_MOUNTS}" == "1" ]]; then
        zone_label="$(get_text configure.clamav-onaccess-zones-mounts)"
    else
        zone_label="$(get_text configure.clamav-onaccess-zones)"
    fi
    log_success "${INSTALL_WATCHER}" "configure.clamav-launched-in-monitoring-continues-on" "${zone_label}"
}

clamav_configure_run_restart() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    # shellcheck disable=SC1091
    # shellcheck source=../../config/service/clamav/onaccess.conf
    source "$(locate_config_file service/clamav/onaccess.conf)"
    read_onaccess_mounts
    require_root
    refresh_clamav_signatures
    set_clamav_directories
    apply_clamav_onaccess
    write_clamav_sudoers
    install_clamonacc_unit
    install_product_log_rotate
    run_clamonacc
}

clamav_configure_run_restart "$@"

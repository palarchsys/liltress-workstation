#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/apply-scan-skip.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Apply the on-access excludes and includes to the scanner configuration.
# Note       : Fixed excludes from onaccess.conf join the same block.
# Note       : The temporary file is created under the product run directory.
# Note       : Each OnAccessExcludePath value matches that directory only.
# Note       : A nested exclude is removed from the watched parent before the restart.
# -----------------------------------------------------------------------------


restart_scan_skip_service() {
    local unit
    if systemctl cat clamav-daemon.service >/dev/null 2>&1; then
        systemctl restart clamav-daemon
    fi
    for unit in clamav-clamonacc.service clamonacc.service; do
        if systemctl cat "${unit}" >/dev/null 2>&1; then
            systemctl restart "${unit}"
            return 0
        fi
    done
}

# Placeholders expand and the product source tree stays out.
apply_onaccess_placeholder() {
    local path
    local kept=()
    local rendered=""
    for path in "${ONACCESS_FIXED[@]+"${ONACCESS_FIXED[@]}"}"; do
        rendered="${path//__HF_BASE__/${BASE}}"
        rendered="${rendered//__BASE__/${BASE}}"
        [[ "${rendered}" == "${BASE}/src" ]] && continue
        kept+=("${rendered}")
    done
    ONACCESS_FIXED=("${kept[@]+"${kept[@]}"}")
}

load_onaccess_exclude() {
    local candidate found=""
    ONACCESS_FIXED_EXCLUDE="${ONACCESS_FIXED_EXCLUDE:-/var/lib/snapd /snap /var/lib/clamav/quarantine /var/lib/clamav/tmp /var/log}"
    for candidate in \
        "${INSTALL_DIRECTORY:-}/config/service/clamav/onaccess.conf" \
        "${BASE}/config/service/clamav/onaccess.conf" \
        "/opt/liltress-workstation/config/service/clamav/onaccess.conf"; do
        [[ -f "${candidate}" ]] || continue
        found="${candidate}"
        break
    done
    if [[ -n "${found}" ]]; then
        # shellcheck disable=SC1090
        source "${found}"
    fi
    ONACCESS_FIXED=()
    local path
    # The star is a path pattern. It must not expand in the shell.
    set -f
    # shellcheck disable=SC2086
    for path in ${ONACCESS_FIXED_EXCLUDE}; do
        [[ -n "${path}" ]] || continue
        ONACCESS_FIXED+=("${path}")
    done
    set +f
    apply_onaccess_placeholder
}

# The rendered list replaces the fixed excludes. The conf value remains the fallback.
load_clamonacc_fragment() {
    local file="${BASE}/config/service/clamav/clamonacc-skip.paths"
    local line
    [[ -f "${file}" ]] || return 1
    ONACCESS_FIXED=()
    while IFS= read -r line || [[ -n "${line}" ]]; do
        case "${line}" in
            "" | \#*) continue ;;
        esac
        ONACCESS_FIXED+=("${line}")
    done <"${file}"
    apply_onaccess_placeholder
}

read_scan_run_directory() {
    local candidate="" line=""
    for candidate in \
        "${BASE}/config/service/clamav/scan.conf" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/clamav/scan.conf" \
        "${INSTALL_DIRECTORY:-}/config/service/clamav/scan.conf"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
            case "${line}" in
                run-directory=*)
                    printf '%s\n' "${line#run-directory=}"
                    return 0
                    ;;
            esac
        done <"${candidate}"
    done
    printf '%s\n' "/run/liltress-workstation"
}

load_fixed_excludes() {
    if ! load_clamonacc_fragment; then
        load_onaccess_exclude
    fi
}

# A path kept in the old user file becomes one catalog row, then the fragments are rendered again.
record_user_skip() {
    local path today entries
    [[ ${#SCAN_SKIP_VALID[@]} -eq 0 ]] && return 0
    entries="${BASE}/config/security_target/entries.json"
    today="$(date +%F)"
    for path in "${SCAN_SKIP_VALID[@]}"; do
        python3 "$(locate_python_directory)/scan/targets.py" add "${entries}" "${path}" clamonacc exclude - scan-skip "${today}"
    done
    python3 "$(locate_python_directory)/scan/targets.py" render \
        "${BASE}/config/security_target/base.json" "${entries}" "${BASE}"
    load_fixed_excludes
}

log_scan_skip_bad() {
    local line
    [[ ${#SCAN_SKIP_BAD[@]} -gt 0 ]] || return 0
    if ! declare -F get_text >/dev/null 2>&1; then
        # shellcheck disable=SC1090
        source "${HERE}/text-load.sh"
    fi
    install -d -m 750 "${BASE}/log/watch"
    for line in "${SCAN_SKIP_BAD[@]}"; do
        printf "$(get_text watchdog.s-path-denied-s-n)" "$(date -Iseconds)" "${line}" | tee -a "${BASE}/log/watch/scan-skip.log"
    done
}

apply_onaccess_includes() {
    local conf="$1"
    local directory="$2"
    local -a mount_paths=()
    mapfile -t mount_paths < <(read_onaccess_mount_paths "${BASE}/config/service/clamav/clamonacc-mounts.list")
    ONACCESS_RUN_DIRECTORY="${directory}"
    publish_onaccess_includes "${conf}" ${mount_paths[@]+"${mount_paths[@]}"}
}

# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../../core/boot/python.sh"
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${HERE}/scan-skip-lib.sh"
if [[ -n "${SCAN_SKIP_HOME:-}" ]]; then
    ensure_scan_skip_file "${SCAN_SKIP_HOME}"
fi

load_fixed_excludes
collect_scan_skip_path
record_user_skip
log_scan_skip_bad
conf="/etc/clamav/clamd.conf"
if [[ -f "${conf}" ]]; then
    run_directory="$(read_scan_run_directory)"
    install -d -m 755 "${run_directory}"
    include_state="$(apply_onaccess_includes "${conf}" "${run_directory}")"
    tmp="$(mktemp -p "${run_directory}")"
    trap 'rm -f "${tmp}"' EXIT
    changed="$(
        python3 "$(locate_python_directory)/scan/skip-apply.py" "${conf}" "${tmp}" \
            "${BASE}/config/service/clamav/clamonacc-mounts.list" \
            "${#ONACCESS_FIXED[@]}" "${ONACCESS_FIXED[@]}"
    )"
    if [[ "${changed}" == "changed" || "${include_state}" == "changed" ]]; then
        cat "${tmp}" >"${conf}"
        restart_scan_skip_service
    fi
    rm -f "${tmp}"
    trap - EXIT
fi
exit 0

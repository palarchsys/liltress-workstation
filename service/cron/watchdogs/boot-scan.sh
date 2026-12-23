#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/boot-scan.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run the periodic chain, then arm access and the next pass.
# Note       : The reboot notice is last. It is not a scan.
# Note       : The timer measures OnUnitActiveSec from the service start.
# Note       : A failed chain still arms the later units, then returns that failure.
# -----------------------------------------------------------------------------


run_boot_link() {
    local script="$1"
    local label="$2"
    local status=0
    local errexit=0
    # Returning a failure must keep the caller errexit state.
    [[ $- == *e* ]] && errexit=1
    if [[ ! -x "${HERE}/${script}" ]]; then
        return 0
    fi
    set +e
    bash "${HERE}/${script}"
    status=$?
    if [[ "${status}" -ne 0 ]]; then
        log_alert "$(get_crash_sentence "${label}" "${status}")" || true
    fi
    if [[ "${errexit}" -eq 1 ]]; then
        set -e
    fi
    return "${status}"
}

run_boot_scan() {
    local unit=""
    local status=0
    local chain_status=0
    set +e
    run_boot_link chain-periodic.sh "chaîne"
    chain_status=$?
    run_boot_link arm-onaccess.sh "accès"
    run_boot_link arm-periodic-scan.sh "période"
    set -e
    # The timer measures OnUnitActiveSec from this start.
    command -v systemctl >/dev/null 2>&1 || return "${chain_status}"
    for unit in w-reboot-notice.service s-reboot-notice.service; do
        if systemctl cat "${unit}" >/dev/null 2>&1; then
            set +e
            systemctl start "${unit}"
            status=$?
            set -e
            if [[ "${status}" -ne 0 ]]; then
                log_alert "$(get_crash_sentence "avis de redémarrage" "${status}")" || true
            fi
            return "${chain_status}"
        fi
    done
    return "${chain_status}"
}

# Directories created after install must return to the log modes.
set_boot_log_modes() {
    chmod 750 -- "${LOG_DIR}" "${ALERT_DIR}"
    chown root:root "${LOG_DIR}" "${ALERT_DIR}" 2>/dev/null || true
}

# The product tree helper closes every log directory a later mkdir opened.
load_boot_fs() {
    local candidate=""
    for candidate in \
        "${BASE}/core/host/fs.sh" \
        "${HERE}/../../../core/host/fs.sh"; do
        if [[ -f "${candidate}" ]]; then
            # shellcheck disable=SC1090
            source "${candidate}"
            return 0
        fi
    done
}

apply_boot_log_tree() {
    load_boot_fs
    if declare -F apply_tree_log_modes >/dev/null 2>&1; then
        apply_tree_log_modes "${BASE}" || true
    fi
}

set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ -r "${HERE}/watchdog.conf" ]]; then
    # shellcheck disable=SC1091
    source "${HERE}/watchdog.conf"
fi
# shellcheck disable=SC1091
source "${HERE}/common.sh"
if [[ -z "${BASE:-}" ]]; then
    BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
fi
STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
LOG_DIR="${LOG_DIR:-${BASE}/log/watch}"
ALERT_DIR="${ALERT_DIR:-${BASE}/log/alert}"
mkdir -p -- "${LOG_DIR}" "${ALERT_DIR}"
set_boot_log_modes
LOG_FILE="${LOG_DIR}/${STAMP}-boot-scan.log"
ALERT_FILE="${ALERT_DIR}/${STAMP}-boot-scan.txt"
: >"${LOG_FILE}"
chmod 640 "${LOG_FILE}"
if [[ -f "${BASE}/cron/mail.conf" ]]; then
    set -a
    # shellcheck disable=SC1091
    source "${BASE}/cron/mail.conf"
    set +a
fi
export BASE
if [[ -n "${CONFIG_BASE_DIRECTORY:-}" ]]; then
    export CONFIG_BASE_DIRECTORY
fi
boot_status=0
run_boot_scan || boot_status=$?
apply_boot_log_tree
exit "${boot_status}"

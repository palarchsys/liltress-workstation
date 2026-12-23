#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/chain-periodic.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run the periodic scans, then one report, one decision and one mail.
# Note       : A held lock writes one journal line and returns.
# Note       : The scans record raw logs and do not send mail.
# Note       : A failed finish leaves the chain stamp unchanged.
# Note       : Every in-window rkhunter watch log is copied. The newest stays raw/rkhunter.log.
# -----------------------------------------------------------------------------


chain_python() {
    local candidate=""
    for candidate in \
        "${HERE}/../../../python" \
        "${HERE}/../../../../share/python" \
        "${PRODUCT_ROOT:-}/python" \
        "${BASE:-}/python" \
        "${INSTALL_DIRECTORY:-}/python" \
        "${INSTALL_DIRECTORY:-}/../share/python"; do
        if [[ -n "${candidate}" && -f "${candidate}/chain/report.py" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    printf '%s\n' "${HERE}/../../../python"
}

prepare_chain_dir() {
    local base="$1" stamp=""
    stamp="$(date +%Y%m%d-%H%M%S)"
    CHAIN_DIR="${base}/log/chain/${stamp}"
    mkdir -p -- "${CHAIN_DIR}/raw"
    export CHAIN_DIR
}

run_periodic_link() {
    local script="$1" status=0 raw=""
    [[ -x "${HERE}/${script}" ]] || return 0
    raw="${CHAIN_DIR}/raw/${script%.sh}.log"
    set +e
    WATCHDOG_HOLD_MAIL=1 bash "${HERE}/${script}" >"${raw}" 2>&1
    status=$?
    set -e
    printf 'exit %s\n' "${status}" >>"${raw}"
}

copy_service_log() {
    local base="$1" name="$2" found=""
    # The stamp leads so a longer service name does not match.
    found="$(ls -1t "${base}/log/watch/"????????-??????-"${name}.log" 2>/dev/null | head -n 1 || true)"
    [[ -n "${found}" ]] || return 0
    # A skipped check leaves the previous watch log. That older alert stays out.
    [[ "${found}" -ot "${CHAIN_DIR}" ]] && return 0
    cp -- "${found}" "${CHAIN_DIR}/raw/${name}.log"
}

# The newest in-window log stays raw/rkhunter.log. Older window logs stay readable.
copy_rkhunter_logs() {
    local base="$1" found="" kept="" extra=0 dest=""
    while IFS= read -r found; do
        [[ -n "${found}" && -f "${found}" ]] || continue
        [[ "${found}" -ot "${CHAIN_DIR}" ]] && continue
        if [[ -z "${kept}" ]]; then
            kept="${found}"
            dest="${CHAIN_DIR}/raw/rkhunter.log"
        else
            extra=$((extra + 1))
            dest="${CHAIN_DIR}/raw/rkhunter-window.log"
            [[ "${extra}" -eq 1 ]] || dest="${CHAIN_DIR}/raw/rkhunter-window-${extra}.log"
        fi
        cp -- "${found}" "${dest}"
    done < <(ls -1t "${base}/log/watch/"????????-??????-rkhunter.log 2>/dev/null || true)
}

# USBGuard writes a watch log on every enabled pass. An older alert log stays out.
copy_usbguard_log() {
    local base="$1" found=""
    found="$(ls -1t "${base}/log/watch/"????????-??????-usbguard.log 2>/dev/null | head -n 1 || true)"
    [[ -n "${found}" ]] || return 0
    [[ "${found}" -ot "${CHAIN_DIR}" ]] && return 0
    cp -- "${found}" "${CHAIN_DIR}/raw/usbguard.log"
}

finish_periodic_chain() {
    local base="$1" previous="$2" python="" old_stamp="" template=""
    python="$(chain_python)"
    old_stamp=""
    [[ -f "${previous}" ]] && old_stamp="$(tr -d '[:space:]' <"${previous}")"
    python3 "${python}/chain/report.py" "${CHAIN_DIR}" "${old_stamp}"
    python3 "${python}/chain/decide.py" "${CHAIN_DIR}" "${base}/config/security_action"
    python3 "${python}/chain/act.py" "${CHAIN_DIR}"
    python3 "${python}/chain/hold.py" "${CHAIN_DIR}"
    template="${HERE}/../../../template/mail-chain.html"
    [[ -f "${template}" ]] || template="${HERE}/../../../../share/template/mail-chain.html"
    if ! bash "${HERE}/chain-finish.sh" "${CHAIN_DIR}" "${template}"; then
        return 1
    fi
    date +%s >"${previous}"
    chmod 600 "${previous}" 2>/dev/null || true
}

run_periodic_chain() {
    local base="" lock_path="" previous=""
    base="$(get_product_base)"
    mkdir -p -- "${base}/cron" "${base}/log"
    lock_path="$(get_watchdog_runtime_file "${base}" watchdog-chain.lock)"
    exec 9>"${lock_path}"
    if ! flock -n 9; then
        printf '%s\n' "$(get_text watchdog.chain-lock-held)"
        return 0
    fi
    prepare_chain_dir "${base}"
    run_periodic_link chain-refresh-db.sh
    run_periodic_link scan-clamav.sh
    run_periodic_link chain-scan-integrity.sh
    run_periodic_link scan-fingerprint.sh
    run_periodic_link scan-egress.sh
    run_periodic_link scan-usbguard.sh
    copy_service_log "${base}" clamav
    copy_service_log "${base}" aide
    copy_rkhunter_logs "${base}"
    copy_service_log "${base}" chkrootkit
    copy_service_log "${base}" debsums
    copy_service_log "${base}" auditd
    copy_service_log "${base}" fingerprint
    copy_service_log "${base}" egress
    copy_usbguard_log "${base}"
    previous="$(get_watchdog_runtime_file "${base}" watchdog-chain.stamp)"
    finish_periodic_chain "${base}" "${previous}"
}

set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${HERE}/common.sh"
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
run_periodic_chain

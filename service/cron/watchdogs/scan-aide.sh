#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-aide.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Compare the integrity database and raise an alert when it differs.
# -----------------------------------------------------------------------------


set -euo pipefail
# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/common.sh"
LOG_FILE="${LOG_DIR}/${STAMP}-aide.log"
ALERT_FILE="${ALERT_DIR}/${STAMP}-aide.txt"
if ! command -v aide >/dev/null; then
    log_pass "$(get_text watchdog.help-absent-skip)"
    exit 0
fi
set +e
run_limited aide --config=/etc/aide/aide.conf --check >"${LOG_FILE}" 2>&1
rc=$?
set -e

if [[ "${rc}" -eq 0 ]]; then
    log_pass "$(get_text watchdog.help-no-change)"
elif [[ "${rc}" -ge 128 ]]; then
    log_alert "$(get_crash_sentence "AIDE" "${rc}")"
elif [[ "${rc}" -ge 1 && "${rc}" -le 7 ]]; then
    AIDE_REFRESH=1 \
        log_alert "$(get_text watchdog.help-changes-detected-code-detail "${rc}" "${LOG_FILE}")"
else
    log_alert "$(get_text watchdog.help-error-rc-detail "${rc}" "${LOG_FILE}")"
fi
find "${LOG_DIR}" \( -name '????????-??????-aide.log' -o -name 'aide-*.log' \) -mtime +30 -delete 2>/dev/null || true
exit 0

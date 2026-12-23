#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/scan-clamav.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Walk the configured roots and report infections.
# Note       : The on-access skip list stays inside the walk.
# Note       : An empty size cap keeps every regular file.
# Note       : Empty quarantine lock files are scanner leftovers.
# Note       : A mute clamd is an error. A residual quarantine does not mail again.
# -----------------------------------------------------------------------------


read_scan_run_directory() {
    local candidate="" line=""
    for candidate in \
        "${BASE:-}/config/service/clamav/scan.conf" \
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

read_scan_value() {
    local key="$1"
    local candidate="" line=""
    for candidate in \
        "${BASE:-}/config/service/clamav/scan.conf" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/clamav/scan.conf" \
        "${INSTALL_DIRECTORY:-}/config/service/clamav/scan.conf"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
            case "${line}" in
                ${key}=*)
                    printf '%s\n' "${line#*=}"
                    return 0
                    ;;
            esac
        done <"${candidate}"
    done
    return 1
}

locate_scan_file() {
    local name="$1"
    local candidate=""
    for candidate in \
        "${BASE:-}/config/service/clamav/${name}" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/clamav/${name}" \
        "${INSTALL_DIRECTORY:-}/config/service/clamav/${name}"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        printf '%s\n' "${candidate}"
        return 0
    done
    return 1
}

read_listed_paths() {
    local file="$1"
    local line="" rendered=""
    [[ -f "${file}" ]] || return 0
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" || "${line}" == \#* ]] && continue
        rendered="${line//__HF_BASE__/${BASE}}"
        rendered="${rendered//__BASE__/${BASE}}"
        printf '%s\n' "${rendered}"
    done <"${file}"
}

add_prune_term() {
    local path="$1"
    if [[ "${path}" == /* ]]; then
        PRUNE_TERMS+=(-path "${path}" -o -path "${path}/*" -o)
        return 0
    fi
    PRUNE_TERMS+=(-path "*/${path}" -o -path "*/${path}/*" -o)
}

load_scan_roots() {
    local file="" line=""
    SCAN_ROOTS=()
    file="${BASE:-}/config/service/clamav/clamav-roots.paths"
    if [[ ! -f "${file}" ]]; then
        file="$(locate_scan_file scan-roots.paths || true)"
    fi
    [[ -n "${file}" ]] || return 0
    while IFS= read -r line; do
        [[ -d "${line}" ]] || continue
        SCAN_ROOTS+=("${line}")
    done < <(read_listed_paths "${file}")
}

load_scan_prunes() {
    local file="" line=""
    PRUNE_TERMS=()
    file="${BASE:-}/config/service/clamav/clamav-prune.paths"
    if [[ ! -f "${file}" ]]; then
        file="$(locate_scan_file scan-prune.paths || true)"
    fi
    [[ -n "${file}" ]] || return 0
    while IFS= read -r line; do
        [[ -n "${line}" ]] || continue
        add_prune_term "${line}"
    done < <(read_listed_paths "${file}")
}

init_run_file() {
    local run_directory=""
    run_directory="$(read_scan_run_directory)"
    if ! install -d -m 755 "${run_directory}" 2>/dev/null; then
        run_directory="${BASE}/cron"
        mkdir -p -- "${run_directory}"
    fi
    mktemp -p "${run_directory}"
}

log_scan_pass() {
    printf '%s\n' "$*"
}

take_clamav_lock() {
    local run_directory=""
    run_directory="$(read_scan_run_directory)"
    install -d -m 755 "${run_directory}" 2>/dev/null || mkdir -p -- "${run_directory}"
    if [[ ! -d "${run_directory}" ]]; then
        run_directory="${BASE}/cron"
        mkdir -p -- "${run_directory}"
    fi
    exec 9>"${run_directory}/clamav.lock"
    if ! flock -n 9; then
        log_scan_pass "$(get_text watchdog.scan-clamav-already-in-progress)"
        exit 0
    fi
}

# Empty lock files are not infections. A lock that still holds bytes stays.
remove_empty_quarantine_lock() {
    [[ -d "${QUARANTINE_DIR}" ]] || return 0
    find "${QUARANTINE_DIR}" -type f -name '.clamav-quarantine-lock.*' -empty -delete 2>/dev/null || true
}

write_quarantine_note() {
    local count="$1"
    printf '%s\n' "$(get_text watchdog.quarantine)" >>"${LOG_FILE}"
    printf '%s\n' "$(get_text watchdog.count-of-files-in-quarantine "${count}")" >>"${LOG_FILE}"
    if [[ "${count}" -eq 0 ]]; then
        return 0
    fi
    find "${QUARANTINE_DIR}" -type f ! -name '.clamav-quarantine-lock.*' -printf '%p\n' 2>/dev/null | sort >>"${LOG_FILE}" || true
}

list_quarantine_files() {
    [[ -d "${QUARANTINE_DIR}" ]] || return 0
    find "${QUARANTINE_DIR}" -type f ! -name '.clamav-quarantine-lock.*' -printf '%p\n' 2>/dev/null | sort
}

locate_quarantine_stamp() {
    if declare -F get_watchdog_runtime_file >/dev/null 2>&1; then
        get_watchdog_runtime_file "${BASE}" clamav-quarantine.stamp
        return 0
    fi
    printf '%s\n' "${BASE}/cron/clamav-quarantine.stamp"
}

check_quarantine_fresh() {
    local stamp="" current=""
    stamp="$(locate_quarantine_stamp)"
    current="$(list_quarantine_files)"
    if [[ ! -f "${stamp}" ]]; then
        [[ -n "${current}" ]]
        return
    fi
    [[ "${current}" != "$(cat -- "${stamp}")" ]]
}

write_quarantine_stamp() {
    local stamp=""
    stamp="$(locate_quarantine_stamp)"
    mkdir -p -- "$(dirname -- "${stamp}")" 2>/dev/null || true
    list_quarantine_files >"${stamp}" || true
}

read_quarantine_unchanged() {
    if declare -F get_text >/dev/null 2>&1; then
        get_text watchdog.quarantine-unchanged
        return 0
    fi
    printf '%s\n' "inventaire de quarantaine inchangé"
}

finish_quarantine_alert() {
    if [[ "${count}" -gt 0 ]] && ! grep -Eq ' FOUND$' "${LOG_FILE}"; then
        if check_quarantine_fresh; then
            log_alert "$(get_text watchdog.clamscan-infection-s-see "${LOG_FILE}")"
        else
            printf '%s\n' "$(read_quarantine_unchanged)" >>"${LOG_FILE}"
        fi
    fi
    write_quarantine_stamp
}

# The chain raw log keeps the scanner text, not only the quiet stdout line.
write_scan_stdout() {
    [[ -f "${LOG_FILE}" ]] || return 0
    cat -- "${LOG_FILE}"
}

get_clam_mode() {
    CLAM_MODE=scan
    if [[ -S /run/clamav/clamd.ctl || -S /var/run/clamav/clamd.ctl ]]; then
        CLAM_MODE=daemon
        export CLAM_MODE
        return 0
    fi
    if command -v clamdscan >/dev/null 2>&1 && clamdscan --ping 3 >/dev/null 2>&1; then
        CLAM_MODE=daemon
    fi
    export CLAM_MODE
}

write_walk_list() {
    local list="$1"
    local max_size="$2"
    local -a size_terms=()
    if [[ "${#PRUNE_TERMS[@]}" -gt 0 ]]; then
        unset 'PRUNE_TERMS[-1]'
    fi
    if [[ -n "${max_size}" ]]; then
        size_terms+=(! -size "+${max_size}")
    fi
    if [[ "${#PRUNE_TERMS[@]}" -gt 0 ]]; then
        find "${SCAN_ROOTS[@]}" \( "${PRUNE_TERMS[@]}" \) -prune -o -type f "${size_terms[@]}" -print0 >"${list}" 2>>"${LOG_FILE}" || true
        return 0
    fi
    find "${SCAN_ROOTS[@]}" -type f "${size_terms[@]}" -print0 >"${list}" 2>>"${LOG_FILE}" || true
}

set_clamav_hits() {
    local line="" body="" virus="" origin="" response=""
    local -a found_lines=()
    mapfile -t found_lines < <(grep ' FOUND$' "${LOG_FILE}" || true)
    response="${HERE}/clamav-response.sh"
    if [[ -x "${BASE}/service/cron/watchdogs/clamav-response.sh" ]]; then
        response="${BASE}/service/cron/watchdogs/clamav-response.sh"
    fi
    for line in "${found_lines[@]+"${found_lines[@]}"}"; do
        body="${line% FOUND}"
        virus="${body##*: }"
        origin="${body%:*}"
        [[ "${virus}" == *Heuristics.Limits.Exceeded* ]] && continue
        [[ -n "${origin}" && -n "${virus}" ]] || continue
        CLAMAV_EVENT_FILE="${origin}" \
            CLAMAV_EVENT_VIRUS="${virus}" \
            CLAMAV_EVENT_KIND=periodic \
            CLAMAV_EVENT_MAIL=0 \
            CLAMAV_RESPONSE_STAMP="${STAMP}-$$" \
            bash "${response}" || true
    done
    log_alert "$(get_text watchdog.clamscan-infection-s-see "${LOG_FILE}")"
}

get_walk_kind() {
    local rc="$1"
    local kind=""
    kind="$(get_clamav_kind "${LOG_FILE}")"
    if grep -Eqi 'no reply from clamd' "${LOG_FILE}"; then
        printf '%s\n' "error"
        return 0
    fi
    if [[ "${kind}" == "ok" && "${rc}" -ne 0 ]]; then
        printf '%s\n' "error"
        return 0
    fi
    printf '%s\n' "${kind}"
}

report_walk_hits() {
    local rc="$1"
    local kind=""
    kind="$(get_walk_kind "${rc}")"
    report_clamav || true
    if [[ "${kind}" == "infected" ]]; then
        set_clamav_hits
        return 0
    fi
    if [[ "${kind}" == "error" ]]; then
        log_alert "$(get_text watchdog.clamscan-error-rc "${rc}")"
        return 0
    fi
    if [[ "${kind}" == "limit" ]]; then
        log_alert "$(grep -F 'Heuristics.Limits.Exceeded' "${LOG_FILE}" | head -n 1)"
        return 0
    fi
    if ! grep -q 'clamscan planté signal' "${LOG_FILE}"; then
        log_scan_pass "clamscan OK"
    fi
}

run_clamav_walk() {
    local list="" rc=0 max_size=""
    max_size="$(read_scan_value max-size || true)"
    list="$(init_run_file)"
    # list is local and is gone when EXIT runs.
    # shellcheck disable=SC2064
    trap "rm -f -- $(printf '%q' "${list}"); finish_command_frame" EXIT
    write_walk_list "${list}" "${max_size}"
    set +e
    trap '' PIPE
    list_clamav_scan "${list}" >>"${LOG_FILE}" 2>&1
    rc=$?
    trap - PIPE
    set -e
    report_walk_hits "${rc}"
}

clamav_scan_run_01_take() {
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
    source "${HERE}/common.sh"
    if [[ -z "${BASE:-}" ]]; then
        BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
    fi
    STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
    LOG_DIR="${LOG_DIR:-${BASE}/log/watch}"
    ALERT_DIR="${ALERT_DIR:-${BASE}/log/alert}"
    mkdir -p -- "${LOG_DIR}" "${ALERT_DIR}"
    LOG_FILE="${LOG_DIR}/${STAMP}-clamav.log"
    ALERT_FILE="${ALERT_DIR}/${STAMP}-clamav.txt"
    MODULE_NAME="Clamav"
    QUARANTINE_DIR="/var/lib/clamav/quarantine"
    : >"${LOG_FILE}"
    take_clamav_lock
    get_clam_mode
}

clamav_scan_run_02_get() {
    remove_empty_quarantine_lock
    if [[ "${CLAM_MODE}" != "daemon" ]] && ! command -v clamscan >/dev/null 2>&1; then
        log_scan_pass "$(get_text watchdog.clamscan-absent-skip)"
        exit 0
    fi
    count="$(find "${QUARANTINE_DIR}" -type f ! -name '.clamav-quarantine-lock.*' -printf '%p\n' 2>/dev/null | wc -l)"
    count="$(printf '%s\n' "${count}" | tr -d '[:space:]')"
    write_quarantine_note "${count}"
    load_scan_roots
    load_scan_prunes
    if [[ "${#SCAN_ROOTS[@]}" -eq 0 ]]; then
        finish_quarantine_alert
        write_scan_stdout
        exit 0
    fi
    run_clamav_walk
    remove_empty_quarantine_lock
    finish_quarantine_alert
    write_scan_stdout
    exit 0
}

clamav_scan_run() {
    clamav_scan_run_01_take "$@"
    clamav_scan_run_02_get "$@"
}

clamav_scan_run "$@"

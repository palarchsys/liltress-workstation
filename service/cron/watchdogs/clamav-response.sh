#!/usr/bin/env bash
# =============================================================================
# File       : service/cron/watchdogs/clamav-response.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Quarantine one detection and record the actions.
# Note       : Logs stay under the Liltress cron directories or /run.
# Note       : A detection never stops clamd, clamonacc, freshclam, or a Liltress process.
# Note       : The holder pid, exe, and reason are logged before any action.
# Note       : A detection isolates new outbound flows for NET_ISOLATE_SEC seconds.
# Note       : The postfix account may still open the submission connection during isolate.
# -----------------------------------------------------------------------------


read_spare_names() {
    local candidate="" line=""
    SPARE_NAMES=()
    for candidate in \
        "${BASE:-}/config/service/watchdog/spare.list" \
        "${CONFIG_BASE_DIRECTORY:-}/config/service/watchdog/spare.list" \
        "${INSTALL_DIRECTORY:-}/config/service/watchdog/spare.list"; do
        [[ -n "${candidate}" && -f "${candidate}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
            [[ -z "${line}" || "${line}" == \#* ]] && continue
            SPARE_NAMES+=("${line}")
        done <"${candidate}"
        return 0
    done
    SPARE_NAMES=(systemd sshd unbound fail2ban)
}

read_logger_tag() {
    local tag="${BASE:-liltress}"
    tag="${tag##*/}"
    if [[ -z "${tag}" ]]; then
        tag="liltress"
    fi
    printf '%s\n' "${tag}"
}

check_clamav_denied() {
    local comm="$1"
    local name
    [[ -n "${comm}" ]] || return 1
    for name in "${SPARE_NAMES[@]+"${SPARE_NAMES[@]}"}"; do
        [[ "${comm}" == "${name}" || "${comm}" == "${name}"* ]] && return 0
    done
    return 1
}

# The directory belongs to the scanner account when that account exists.
ensure_clamav_directory() {
    local quarantine="$1"
    if id clamav >/dev/null 2>&1; then
        install -d -m 750 -o clamav -g clamav "${quarantine}"
    else
        install -d -m 750 "${quarantine}"
    fi
}

# An empty, missing, or unnamed path has no holder.
check_clamav_target() {
    local target="$1"
    [[ -n "${target}" && "${target}" != "absent" && "${target}" != "inconnue" && -e "${target}" ]]
}

read_clamav_holder() {
    local target="$1"
    local pid=""
    if command -v lsof >/dev/null 2>&1; then
        pid="$(lsof -t -- "${target}" 2>/dev/null | head -n 1 || true)"
    fi
    if [[ -z "${pid}" ]] && command -v fuser >/dev/null 2>&1; then
        pid="$(fuser -- "${target}" 2>/dev/null | awk '{print $1; exit}' || true)"
    fi
    printf '%s\n' "${pid}"
}

read_clamav_exe() {
    local pid="$1"
    readlink -f "/proc/${pid}/exe" 2>/dev/null || true
}

read_clamav_comm() {
    local pid="$1"
    cat "/proc/${pid}/comm" 2>/dev/null || true
}

# Scanner binaries stay up even when the account is not root.
check_clamav_scanner() {
    local comm="$1"
    local exe="$2"
    local base=""
    base="$(basename -- "${exe}")"
    case "${comm}" in
        clamd | clamonacc | freshclam | clamscan | clamdscan) return 0 ;;
    esac
    case "${base}" in
        clamd | clamonacc | freshclam | clamscan | clamdscan) return 0 ;;
    esac
    return 1
}

# A product executable or command line under BASE is a Liltress process.
check_clamav_product() {
    local pid="$1"
    local exe="$2"
    local cmd=""
    if [[ -n "${BASE:-}" && "${exe}" == "${BASE}"/* ]]; then
        return 0
    fi
    cmd="$(tr '\0' ' ' <"/proc/${pid}/cmdline" 2>/dev/null || true)"
    [[ -n "${cmd}" ]] || return 1
    [[ -n "${BASE:-}" && "${cmd}" == *"${BASE}"* ]]
}

read_holder_text() {
    local key="$1"
    local fallback="$2"
    if declare -F get_text >/dev/null 2>&1; then
        get_text "${key}"
        return 0
    fi
    printf '%s\n' "${fallback}"
}

# The holder is named before quarantine, signal, or isolate.
record_clamav_holder() {
    local target="" pid="" exe="" comm="" reason=""
    for target in "${file}" "${stored}"; do
        check_clamav_target "${target}" || continue
        pid="$(read_clamav_holder "${target}")"
        [[ -n "${pid}" && "${pid}" =~ ^[0-9]+$ ]] || continue
        exe="$(read_clamav_exe "${pid}")"
        comm="$(read_clamav_comm "${pid}")"
        reason="holder"
        if check_clamav_scanner "${comm}" "${exe}"; then
            reason="scanner"
        elif check_clamav_product "${pid}" "${exe}"; then
            reason="product"
        fi
        printf 'holder pid=%s exe=%s reason=%s\n' "${pid}" "${exe:-absent}" "${reason}" >>"${LOG_FILE}"
        return 0
    done
    printf 'holder pid=none exe=none reason=absent\n' >>"${LOG_FILE}"
}

# Pid 1, a root owner, the scanner, and a Liltress process stay untouched.
signal_clamav_pid() {
    local pid="$1"
    local comm uid exe
    if [[ "${pid}" == "1" ]]; then
        action_process="processus non arrêté : pid 1"
        return 0
    fi
    uid="$(stat -c '%u' "/proc/${pid}" 2>/dev/null || echo 0)"
    if [[ "${uid}" == "0" ]]; then
        action_process="processus non arrêté : uid 0"
        return 0
    fi
    comm="$(read_clamav_comm "${pid}")"
    exe="$(read_clamav_exe "${pid}")"
    if check_clamav_scanner "${comm}" "${exe}"; then
        action_process="$(read_holder_text watchdog.process-scanner-left "processus non arrêté : scanner")"
        return 0
    fi
    if check_clamav_product "${pid}" "${exe}" || check_clamav_denied "${comm}"; then
        action_process="processus non arrêté : ${comm:-produit}"
        return 0
    fi
    if [[ -z "${comm}" ]]; then
        action_process="processus non arrêté : nom absent"
        return 0
    fi
    if kill -TERM "${pid}" 2>/dev/null; then
        action_process="processus ${pid} (${comm}) arrêté"
    else
        action_process="processus ${pid} non arrêté : signal refusé"
    fi
    return 0
}

signal_clamav_holder() {
    local target pid
    action_process="processus non arrêté : aucun détenteur"
    for target in "${file}" "${stored}"; do
        check_clamav_target "${target}" || continue
        pid="$(read_clamav_holder "${target}")"
        [[ -n "${pid}" && "${pid}" =~ ^[0-9]+$ ]] || continue
        signal_clamav_pid "${pid}"
        return 0
    done
}

# Postfix keeps the submission port. Other new outbound flows stay rejected.
add_isolate_postfix() {
    local uid=""
    uid="$(id -u postfix 2>/dev/null || true)"
    [[ "${uid}" =~ ^[0-9]+$ ]] || return 0
    nft add rule inet w_isolate output meta skuid "${uid}" accept
}

# The timer removes the table after the chosen delay.
arm_isolate_timer() {
    local sec="$1"
    if command -v systemd-run >/dev/null 2>&1; then
        systemctl stop w-net-release.timer >/dev/null 2>&1 || true
        systemd-run --unit=w-net-release --on-active="${sec}" --collect nft delete table inet w_isolate >/dev/null 2>&1 \
            || true
        action_network="isolation ${sec}s"
    else
        action_network="isolation posée sans minuteur"
    fi
}

apply_net_isolate() {
    local sec
    sec="${NET_ISOLATE_SEC:-120}"
    if [[ ! "${sec}" =~ ^[0-9]+$ ]] || [[ "${sec}" -lt 30 ]] || [[ "${sec}" -gt 300 ]]; then
        sec=120
    fi
    if ! command -v nft >/dev/null 2>&1; then
        action_network="isolation non appliquée : nft absent"
        return 0
    fi
    nft delete table inet w_isolate >/dev/null 2>&1 || true
    nft add table inet w_isolate
    nft add chain inet w_isolate output '{ type filter hook output priority 0 ; policy accept ; }'
    nft add rule inet w_isolate output ct state established,related accept
    nft add rule inet w_isolate output ip daddr 127.0.0.0/8 accept
    nft add rule inet w_isolate output ip6 daddr ::1 accept
    nft add rule inet w_isolate output meta l4proto '{ tcp, udp }' th dport 53 accept
    add_isolate_postfix
    nft add rule inet w_isolate output reject
    arm_isolate_timer "${sec}"
}

# A failed move keeps the original path.
apply_clamav_move() {
    local source="$1"
    local dest="$2"
    local success="$3"
    local failure="$4"
    if mv -- "${source}" "${dest}"; then
        action_quarantine="${success}"
    else
        stored="${source}"
        action_quarantine="${failure}"
    fi
}

# A file already in the quarantine directory is kept or renamed.
apply_clamav_copy() {
    local quarantine="$1"
    local base="$2"
    local dest="$3"
    if [[ "${file}" == "${quarantine}/"* && -e "${file}" ]]; then
        if [[ "${base}" =~ ^[0-9]{8}-[0-9]{6}- ]]; then
            stored="${file}"
            action_quarantine="déjà en quarantaine"
            return 0
        fi
        apply_clamav_move "${file}" "${dest}" "renommé en quarantaine" "renommage refusé"
        return 0
    fi
    return 1
}

apply_clamav_quarantine() {
    local quarantine base stamp dest
    quarantine="${CLAMAV_QUARANTINE_DIR:-/var/lib/clamav/quarantine}"
    ensure_clamav_directory "${quarantine}"
    base="$(basename -- "${file}")"
    [[ -n "${base}" && "${base}" != "/" ]] || base="inconnu"
    stamp="$(date +%Y%m%d-%H%M%S-%N)"
    dest="${quarantine}/${stamp}-${base}"
    stored="${dest}"
    if apply_clamav_copy "${quarantine}" "${base}" "${dest}"; then
        return 0
    fi
    if [[ -e "${file}" ]]; then
        apply_clamav_move "${file}" "${dest}" "déplacé en quarantaine" "déplacement refusé"
        return 0
    fi
    if [[ -e "${quarantine}/${base}" ]]; then
        apply_clamav_move "${quarantine}/${base}" "${dest}" "renommé en quarantaine" "renommage refusé"
        return 0
    fi
    stored="absent"
    action_quarantine="fichier déjà absent"
}

clamav_response_watchdog_run_01_run() {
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
    if [[ -z "${LOG_FILE:-}" ]]; then
        LOG_FILE="${LOG_DIR}/${STAMP}-clamav-response.log"
    fi
}

clamav_response_watchdog_run_02_read() {
    if [[ -f "${BASE}/cron/egress.conf" ]]; then
        # shellcheck disable=SC1091
        source "${BASE}/cron/egress.conf"
    fi
    read_spare_names
    file="${CLAMAV_EVENT_FILE:-${CLAM_VIRUSEVENT_FILENAME:-inconnu}}"
    virus="${CLAMAV_EVENT_VIRUS:-${CLAM_VIRUSEVENT_VIRUSNAME:-inconnu}}"
    kind="${CLAMAV_EVENT_KIND:-onaccess}"
    case "${kind}" in
        periodic) kind_label="scan périodique" ;;
        *) kind_label="accès" ;;
    esac
    action_quarantine="quarantaine non appliquée"
    action_process="processus non arrêté : aucun détenteur"
    action_network="isolation non appliquée"
    stored="inconnue"
}

clamav_response_watchdog_run_03_run() {
    clamav_response_watchdog_run_01_run "$@"
    clamav_response_watchdog_run_02_read "$@"
}

clamav_response_watchdog_run_04_apply() {
    record_clamav_holder
    if check_watchdog_immediate clamav quarantine; then
        apply_clamav_quarantine
        if declare -F record_quarantine_origin >/dev/null 2>&1; then
            case "${action_quarantine}" in
                "déplacé en quarantaine" | "renommé en quarantaine")
                    record_quarantine_origin clamav "${file}" "${stored}" "${virus}" || true
                    ;;
                "déjà en quarantaine")
                    add_existing_restore "${stored}" || true
                    ;;
            esac
        fi
        signal_clamav_holder
        apply_net_isolate
    fi
    response_stamp="${CLAMAV_RESPONSE_STAMP:-${STAMP}}"
    printf '%s\n' "${stored}" >"${LOG_DIR}/${response_stamp}-clamav-response.path"
    printf '%s\n' \
        "Date : $(date -Iseconds)" \
        "Type : ${kind_label}" \
        "Signature : ${virus}" \
        "Fichier : $(basename -- "${file}")" \
        "Emplacement d'origine : ${file}" \
        "Actions : ${action_quarantine} ; ${action_process} ; ${action_network}" \
        "Quarantaine : ${stored}" \
        "Recommandation : Ne remettez pas ce fichier en place. Lisez le journal avant toute autre action." \
        >>"${LOG_FILE}"
    logger -t "$(read_logger_tag)" -p auth.warning \
        "ClamAV ${virus} type=${kind_label} origine=${file} quarantaine=${stored} actions=${action_quarantine}"
}

clamav_response_watchdog_run() {
    clamav_response_watchdog_run_03_run "$@"
    clamav_response_watchdog_run_04_apply "$@"
}

clamav_response_watchdog_run "$@"

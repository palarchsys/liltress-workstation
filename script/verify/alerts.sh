#!/usr/bin/env bash
# =============================================================================
# File       : script/verify/alerts.sh
# Updated at : 2026-12-30
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Report whether the alert timers and the mail path are ready.
# Note       : Each timer name is one argument of the text lookup.
# -----------------------------------------------------------------------------


show_alert_usage() {
    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
        cat <<'EOF'
Usage : sudo bash script/verify/alerts.sh [--no-send]

Contrôle le timer de démarrage, le timer périodique,
ClamAV à l'accès, et le chemin du courrier. Sans --no-send, un seul message d'essai part
quand les alertes sont activées. Le sujet se termine par « Contrôle ».
EOF
        exit 0
    fi
}

load_alert_text() {
    _text_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    _text_hops=0
    while [[ "${_text_hops}" -lt 8 && "${_text_directory}" != "/" ]]; do
        if [[ -f "${_text_directory}/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/text-load.sh"
            break
        fi
        if [[ -f "${_text_directory}/share/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/share/core/text/text-load.sh"
            break
        fi
        if [[ -f "${_text_directory}/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${_text_directory}/core/text/text-load.sh"
            break
        fi
        _text_directory="$(dirname -- "${_text_directory}")"
        _text_hops=$((_text_hops + 1))
    done
    unset _text_directory _text_hops
    if ! declare -F load_installed_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    load_installed_text
}

require_alert_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-script-with-sudo-sudo-bash-verify-alert)" >&2
        exit 1
    fi
}

read_alert_mode() {
    send=1
    case "${1:-}" in
        "") ;;
        --no-send | no-send) send=0 ;;
        *)
            printf 'Option inconnue : %s\n' "$1" >&2
            exit 2
            ;;
    esac
    if [[ $# -gt 1 ]]; then
        printf 'Option inconnue : %s\n' "$2" >&2
        exit 2
    fi
}

locate_alert_root() {
    local directory=""
    local hops=0
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    while [[ "${hops}" -lt 8 && "${directory}" != "/" ]]; do
        if [[ -f "${directory}/config/global.conf" && -f "${directory}/core/check/verify.sh" ]]; then
            printf '%s\n' "${directory}"
            return 0
        fi
        directory="$(dirname -- "${directory}")"
        hops=$((hops + 1))
    done
    return 1
}

fail_alert_load() {
    printf '%s\n' "configuration absente" >&2
    exit 1
}

load_alert_context() {
    if ! INSTALL_DIRECTORY="$(locate_alert_root)"; then
        fail_alert_load
    fi
    export INSTALL_DIRECTORY
    # shellcheck disable=SC1091
    if ! source "${INSTALL_DIRECTORY}/config/global.conf"; then
        fail_alert_load
    fi
    BASE="${CONFIG_BASE_DIRECTORY:-/opt/liltress-workstation}"
    BIN="${BASE}/service/cron/watchdogs"
    LOG_DIR="${BASE}/log/watch"
    set -u
    FAIL=0
    WARN=0
    REASONS=()
    # shellcheck disable=SC1091
    if ! source "${INSTALL_DIRECTORY}/core/check/verify.sh"; then
        fail_alert_load
    fi
    printf "$(get_text log.liltress-workstation-checks-that-send-an-alert-n)"
    printf "$(get_text log.date-2 "$(date -Iseconds)")"
    printf "$(get_text log.host "$(hostname -s 2>/dev/null || hostname)")"
    printf "$(get_text log.base "${BASE}")"
    if [[ "${MAIL_ALERTS:-0}" == "1" ]]; then
        printf "$(get_text log.alerts-enabled-n)"
    else
        printf "$(get_text log.alerts-off-n)"
    fi
}

check_alert_timers() {
    local timer_word periodic_word
    report_section "PASSE AU DEMARRAGE"
    timer_word="$(check_unit_word w-boot-chain.timer)"
    printf "$(get_text log.36s "w-boot-chain.timer")" "${timer_word}"
    [[ "${timer_word}" == "OK" ]] || record_fail "timer de la chaîne de démarrage ${timer_word}"
    periodic_word="$(check_unit_word w-periodic-scan.timer)"
    printf "$(get_text log.36s "w-periodic-scan.timer")" "${periodic_word}"
    [[ "${periodic_word}" == "OK" ]] || record_fail "timer de la chaîne périodique ${periodic_word}"
}

check_alert_boot_script() {
    if [[ -x "${BIN}/boot-scan.sh" ]] \
        && grep -q 'chain-periodic.sh' "${BIN}/boot-scan.sh" \
        && grep -q 'arm-onaccess.sh' "${BIN}/boot-scan.sh" \
        && grep -q 'arm-periodic-scan.sh' "${BIN}/boot-scan.sh" \
        && grep -q 'reboot-notice.service' "${BIN}/boot-scan.sh"; then
        record_pass "boot-scan.sh exécutable : chaîne, accès, période, avis"
    else
        record_fail "boot-scan.sh absent ou incomplet dans ${BIN}"
    fi
}

check_alert_skip() {
    local skip_cmd="${BASE}/script/maintain/scan-skip.sh"
    local skip_list="${BASE}/config/service/clamav/scan-skip.paths"
    [[ -f "${skip_list}" ]] || skip_list="${BASE}/cron/scan-skip.paths"
    if [[ ! -f "${skip_cmd}" ]]; then
        record_fail "$(get_text log.scan-skip-absent)"
    elif [[ ! -x "${skip_cmd}" ]]; then
        record_fail "$(get_text log.scan-skip-not-executable)"
    fi
    if [[ ! -f "${skip_list}" ]]; then
        record_fail "$(get_text log.scan-skip-list-absent)"
    fi
    if [[ -x "${skip_cmd}" && -f "${skip_list}" ]]; then
        record_pass "commande scan-skip.sh et liste des chemins"
    fi
}

check_alert_modules() {
    local pair label script word
    printf '%-16s %-12s %s\n' "Module" "Script" "Lancé par"
    for pair in "Aide scan-aide.sh" "Rkhunter scan-rkhunter.sh" "Chkrootkit scan-chkrootkit.sh" "Clamav scan-clamav.sh" "Debsums scan-debsums.sh"; do
        label="${pair%% *}"
        script="${pair##* }"
        word="ABSENT"
        if [[ -x "${BIN}/${script}" ]]; then
            word="OK"
        elif [[ -f "${BIN}/${script}" ]]; then
            word="NON_EXEC"
        fi
        printf '%-16s %-20s %s\n' "${label}" "${word}" "chaîne périodique"
        [[ "${word}" == "OK" ]] || record_fail "${label} : ${BIN}/${script} inutilisable"
    done
}

check_alert_virus_event() {
    if [[ -x "${BIN}/clamav-event.sh" ]] && grep -q 'clamav-event.sh' /etc/clamav/clamd.conf 2>/dev/null; then
        record_pass "ClamAV à l'accès : VirusEvent pointe vers clamav-event.sh"
    else
        record_fail "ClamAV à l'accès : VirusEvent ou clamav-event.sh absent"
    fi
}

check_alert_clamav_response() {
    if [[ -x "${BIN}/clamav-response.sh" ]]; then
        record_pass "réponse ClamAV exécutable"
    else
        record_fail "clamav-response.sh absent de ${BIN}"
    fi
}

check_alert_onaccess() {
    if grep -q '^OnAccessIncludePath /tmp$' /etc/clamav/clamd.conf 2>/dev/null \
        && grep -q '^OnAccessIncludePath /var/tmp$' /etc/clamav/clamd.conf 2>/dev/null \
        && ! grep -q '^OnAccessIncludePath /$' /etc/clamav/clamd.conf 2>/dev/null \
        && ! grep -q '^OnAccessIncludePath /home$' /etc/clamav/clamd.conf 2>/dev/null; then
        record_pass "surveillance continue sur /tmp et /var/tmp, sans / ni /home"
    else
        record_fail "surveillance continue incomplète"
    fi
}

check_alert_quarantine() {
    if grep -q '/var/lib/clamav/quarantine' /etc/clamav/clamd.conf 2>/dev/null \
        && grep -q '/var/lib/clamav/tmp' /etc/clamav/clamd.conf 2>/dev/null; then
        record_pass "quarantaine et temporaire ClamAV exclus"
    else
        record_fail "quarantaine ou temporaire ClamAV non exclus"
    fi
}

check_alert_units() {
    local clam_unit word unit
    report_section "SERVICES"
    clam_unit="clamav-clamonacc.service"
    if [[ "$(check_unit_word clamonacc.service)" == "OK" ]]; then
        clam_unit="clamonacc.service"
    fi
    for unit in clamav-daemon.service clamav-freshclam.service "${clam_unit}" fail2ban.service auditd.service crowdsec.service crowdsec-firewall-bouncer.service; do
        word="$(check_unit_word "${unit}")"
        printf "$(get_text log.36s "${unit}")" "${word}"
        [[ "${word}" == "OK" ]] || record_fail "service ${unit} ${word}"
    done
    if [[ "${MAIL_ALERTS:-0}" == "1" ]]; then
        word="$(check_unit_word postfix.service)"
        printf "$(get_text log.36s "postfix.service")" "${word}"
        [[ "${word}" == "OK" ]] || record_fail "postfix ${word}"
    else
        record_pass "postfix non exigé : alertes coupées"
    fi
    printf "$(get_text log.fail2ban-auditd-and-crowdsec-n-have-no-mail-clea)"
}

get_alert_boot_value() {
    systemctl show w-boot-scan.service -p "${1}" --value --no-pager 2>/dev/null
}

get_alert_start_epoch() {
    local when="$1"
    local epoch=0
    if [[ -n "${when}" && "${when}" != "n/a" ]]; then
        epoch="$(date -d "${when}" +%s 2>/dev/null || echo 0)"
    fi
    printf '%s\n' "${epoch}"
}

# systemd job ids stay in this boot's journal after a oneshot unloads.
get_alert_journal_mark() {
    local rows last
    rows="$(journalctl -b -u w-boot-scan.service --no-pager -o cat --output-fields=MESSAGE_ID \
        MESSAGE_ID=39f53479d3a045ac8e11786248231fbf \
        + -u w-boot-scan.service MESSAGE_ID=be02cf6855d2428ba40df7e9d022f03d \
        + -u w-boot-scan.service MESSAGE_ID=d9b373ed55a64feb8242e02dbe79a49c \
        2>/dev/null || true)"
    last="$(printf '%s\n' "${rows}" | grep -E '^[0-9a-f]{32}$' | tail -1 || true)"
    if [[ "${last}" == "39f53479d3a045ac8e11786248231fbf" ]]; then
        printf '%s\n' "success"
        return 0
    fi
    if [[ "${last}" == "be02cf6855d2428ba40df7e9d022f03d" || "${last}" == "d9b373ed55a64feb8242e02dbe79a49c" ]]; then
        printf '%s\n' "failed"
        return 0
    fi
    printf '\n'
}

read_alert_journal_when() {
    local started when
    started="$(journalctl -b -u w-boot-scan.service --no-pager -o short-iso -n 1 \
        MESSAGE_ID=7d4958e842da4a758f6c1cdc7b36dcc5 2>/dev/null | head -1 || true)"
    when="journal"
    if [[ "${started}" =~ ^[0-9]{4}- ]]; then
        when="${started%% *}"
    fi
    printf '%s\n' "${when}"
}

show_alert_boot_lines() {
    printf "$(get_text log.last-start-of-the-password-s-n)" "${1}"
    printf "$(get_text log.result-systemd-s-n)" "${2}"
}

check_alert_boot_journal() {
    local mark when
    mark="$(get_alert_journal_mark)"
    if [[ "${mark}" == "success" ]]; then
        when="$(read_alert_journal_when)"
        show_alert_boot_lines "${when}" "success"
        return 0
    fi
    if [[ "${mark}" == "failed" ]]; then
        record_fail "w-boot-scan.service échec dans le journal de ce démarrage"
        return 0
    fi
    record_warn "la passe de démarrage n'a pas encore de résultat systemd"
}

check_alert_boot_result() {
    local state exit_when start_when result epoch boot_epoch
    report_section "DERNIER PASSAGE"
    state="$(get_alert_boot_value ActiveState)"
    if [[ "${state}" == "active" || "${state}" == "activating" ]]; then
        record_warn "w-boot-scan.service état=${state}"
        return 0
    fi
    exit_when="$(get_alert_boot_value ExecMainExitTimestamp)"
    start_when="$(get_alert_boot_value ExecMainStartTimestamp)"
    epoch="$(get_alert_start_epoch "${start_when}")"
    boot_epoch="$(date -d "$(uptime -s)" +%s 2>/dev/null || echo 0)"
    # An unloaded oneshot clears ExecMainExitTimestamp and reports Result=success.
    if [[ -z "${exit_when}" || "${epoch}" -lt "${boot_epoch}" ]]; then
        check_alert_boot_journal
        return 0
    fi
    result="$(get_alert_boot_value Result)"
    show_alert_boot_lines "${exit_when}" "${result}"
    if [[ "${result}" != "success" ]]; then
        record_fail "w-boot-scan.service result=${result:-?} début=${start_when}"
    fi
}

check_alert_journals() {
    local name file when label
    printf '%-16s %-12s %s\n' "Module" "Journal" "Modifié"
    for name in aide integrity rkhunter auditd chkrootkit clamav debsums egress; do
        file="$(find "${LOG_DIR}" -name "????????-??????-${name}.log" -type f 2>/dev/null | sort | tail -1 || true)"
        if [[ -z "${file}" ]]; then
            file="$(find "${BASE}/cron/security_logs" -name "${name}-*.log" -type f 2>/dev/null | sort | tail -1 || true)"
        fi
        label="${name}"
        if [[ "${name}" == "auditd" ]]; then
            label="Auditd"
        fi
        if [[ -n "${file}" ]]; then
            when="$(date -d "@$(stat -c %Y "${file}")" '+%Y-%m-%d %H:%M' 2>/dev/null || stat -c %y "${file}")"
            printf "$(get_text log.16s-12s "${label}")" "présent" "${when}"
        else
            printf "$(get_text log.16s-12s "${label}")" "absent" "pas encore de passage"
        fi
    done
}

check_alert_mail() {
    report_section "CHEMIN DU COURRIER"
    if [[ -x "${BIN}/send.sh" ]]; then
        record_pass "send.sh exécutable"
    else
        record_fail "send.sh absent de ${BIN}"
    fi
    if [[ -f "${BASE}/template/${MAIL_TEMPLATE:-mail.html}" ]]; then
        record_pass "modèle HTML présent"
    else
        record_fail "modèle HTML absent de ${BASE}/template"
    fi
    if command -v mail >/dev/null 2>&1; then
        record_pass "commande mail présente"
    else
        record_fail "commande mail absente"
    fi
    if [[ "${MAIL_ALERTS:-0}" == "1" && -z "${WATCHDOG_MAIL:-}" ]]; then
        record_fail "alertes activées sans destinataire"
    elif [[ "${MAIL_ALERTS:-0}" == "1" ]]; then
        record_pass "destinataire défini"
    else
        record_pass "aucun destinataire exigé : alertes coupées"
    fi
}

read_alert_ack() {
    local started="$1"
    local ack=""
    for _ in 1 2 3 4 5; do
        sleep 4
        ack="$(journalctl -u postfix --since "@${started}" --no-pager 2>/dev/null | grep -E 'status=(sent|deferred|bounced)' | tail -1 || true)"
        [[ -n "${ack}" ]] && break
    done
    printf '%s\n' "${ack}"
}

record_alert_ack() {
    local ack="$1"
    if [[ "${ack}" == *status=sent* ]]; then
        record_pass "essai parti (status=sent, sujet se terminant par Contrôle)"
    elif [[ "${ack}" == *status=deferred* || "${ack}" == *status=bounced* ]]; then
        record_fail "essai non remis (SMTP deferred ou bounced)"
    elif [[ -z "$(mailq 2>/dev/null | sed -n '1p' | grep -v 'Mail queue is empty' || true)" ]]; then
        record_warn "essai accepté localement, accusé SMTP pas encore dans le journal"
    else
        record_fail "essai encore en file d'attente"
    fi
}

run_alert_probe() {
    local stamp started probe
    stamp="$(date +%Y%m%d-%H%M%S)"
    export DATE="$(date '+%Y-%m-%d %H:%M:%S')"
    export MODULE_NAME="Contrôle"
    export TITLE="Contrôle des alertes"
    export CONTENT="Contrôle Liltress Workstation. Ce message confirme que les alertes partent. Jeton ${stamp}."
    export NOTE=""
    export NOTE_CMD=""
    export PROJECT_NAME="${PROJECT_NAME:-Liltress Workstation}"
    export MAIL_TEMPLATE="${MAIL_TEMPLATE:-mail.html}"
    started="$(date +%s)"
    probe="$(bash "${BIN}/send.sh" 2>&1 || true)"
    if printf '%s\n' "${probe}" | grep -q 'Mail non envoyé'; then
        record_fail "essai refusé par send.sh"
        printf '%s\n' "${probe}" | sed -n '1,8p'
    else
        record_alert_ack "$(read_alert_ack "${started}")"
    fi
}

check_alert_send() {
    if [[ "${send}" -eq 0 ]]; then
        record_pass "essai non lancé (--no-send)"
    elif [[ "${MAIL_ALERTS:-0}" != "1" ]]; then
        record_pass "essai non lancé : alertes coupées"
    elif [[ "${FAIL}" -ne 0 ]]; then
        record_warn "essai non lancé : le chemin du courrier a déjà un échec"
    else
        run_alert_probe
    fi
}

finish_alert_report() {
    if [[ "${#REASONS[@]}" -gt 0 ]]; then
        report_section "A CORRIGER"
        printf '%s\n' "${REASONS[@]}"
    fi
    report_section "RESULTAT"
    if [[ "${FAIL}" -eq 0 && "${WARN}" -eq 0 ]]; then
        printf "$(get_text log.result-ok-n)"
        exit 0
    fi
    if [[ "${FAIL}" -eq 0 ]]; then
        printf "$(get_text log.result-ok-s-dot-s-to-confirmer-n)" "${WARN}"
        exit 0
    fi
    printf "$(get_text log.result-s-failure-s-s-dot-s-to-confirmer-n)" "${FAIL}" "${WARN}"
    exit 1
}

show_alert_usage "$@"
load_alert_text "$@"
require_alert_root "$@"
read_alert_mode "$@"
load_alert_context "$@"
check_alert_timers "$@"
check_alert_boot_script "$@"
check_alert_skip "$@"
check_alert_modules "$@"
check_alert_virus_event "$@"
check_alert_clamav_response "$@"
check_alert_onaccess "$@"
check_alert_quarantine "$@"
check_alert_units "$@"
check_alert_boot_result "$@"
check_alert_journals "$@"
check_alert_mail "$@"
check_alert_send "$@"
finish_alert_report "$@"

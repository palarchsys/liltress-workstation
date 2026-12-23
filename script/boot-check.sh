#!/usr/bin/env bash
# =============================================================================
# File       : script/boot-check.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Record the boot chain and the service quotas.
# Note       : An unprivileged start stops before the chain.
# Note       : The hourly scan is not an écart before its first OnBootSec.
# Note       : A restored debsums journal stays OK even if a leftover rc line remains.
# Note       : A debsums journal whose last line is erreur rc=2 stays OK when no changed or missing file remains.
# Note       : A leftover changed or missing file in a debsums journal stays an écart.
# Note       : A ClamAV journal with an inaccessible file is an écart.
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../core/boot/python.sh"

get_millisecond() {
    python3 "$(locate_python_directory)/host/boot-duration.py" "$1"
}

# Ten milliseconds of CPUQuotaPerSecUSec are one percent of one CPU.
get_boot_quota_percent() {
    local ms="$1"
    if [[ "${ms}" =~ ^[0-9]+$ ]]; then
        printf '%s' "$((ms / 10))"
        return 0
    fi
    printf '%s' "0"
}

read_boot_mail_alerts() {
    local value=""
    [[ -f "${BASE}/config/global.conf" ]] || return 1
    value="$(grep -E '^MAIL_ALERTS=' "${BASE}/config/global.conf" | tail -1 | cut -d= -f2-)"
    value="${value#\"}"
    value="${value%\"}"
    [[ "${value}" == "1" ]]
}

get_latest_log() {
    local name="$1" directory found="" pattern=""
    for directory in "${BASE}/log/watch" "/var/lib/liltress-workstation/watchdog/security_logs" "${BASE}/cron/security_logs"; do
        [[ -d "${directory}" ]] || continue
        for pattern in "????????-??????-${name}.log" "${name}-*.log"; do
            found="$(find "${directory}" -maxdepth 1 -type f -name "${pattern}" -newermt "$(uptime -s)" -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | cut -d' ' -f2-)"
            [[ -n "${found}" ]] && break
        done
        [[ -n "${found}" ]] && break
    done
    printf '%s\n' "${found}"
}

record_boot_mark() {
    case "$1" in
        OK) ok_n=$((ok_n + 1)) ;;
        ECART) ecart_n=$((ecart_n + 1)) ;;
        EN_COURS) cours_n=$((cours_n + 1)) ;;
    esac
    printf "$(get_text log.10s "$1")"$'\n' "$2"
}

get_periodic_onboot() {
    local spec="" hours=""
    spec="$(sed -n 's/^OnBootSec=//p' /etc/systemd/system/w-periodic-scan.timer 2>/dev/null | tail -1 || true)"
    hours="${spec%h}"
    if [[ "${spec}" == *h && "${hours}" =~ ^[0-9]+$ ]]; then
        printf '%s' "$((hours * 3600))"
        return 0
    fi
    printf '%s' '3600'
}

check_periodic_timer() {
    local enabled="" active=""
    enabled="$(systemctl is-enabled w-periodic-scan.timer 2>/dev/null || echo absent)"
    active="$(systemctl is-active w-periodic-scan.timer 2>/dev/null || echo absent)"
    [[ "${enabled}" == "enabled" && "${active}" == "active" ]]
}

# The first hourly pass is not due until OnBootSec has elapsed.
check_periodic_pending() {
    local unit="$1"
    local age=0
    [[ "${unit}" == "w-periodic-scan.service" ]] || return 1
    check_periodic_timer || return 1
    [[ "${boot_epoch}" -gt 0 ]] || return 1
    age="$(($(date +%s) - boot_epoch))"
    [[ "${age}" -lt "$(get_periodic_onboot)" ]]
}

# A restored sum stays OK even when a leftover rc line remains from this boot.
check_debsums_restored_log() {
    local log_file="$1"
    grep -Eq 'somme rétablie|sommes rétablies|La somme correspond' "${log_file}" || return 1
    grep -Eq '(changed|missing) file /' "${log_file}" && return 1
    return 0
}

# Code 2 with no remaining changed or missing file is a clean pass.
check_debsums_clean_rc2() {
    local log_file="$1"
    local last_line="$2"
    printf '%s' "${last_line}" | grep -Eq 'erreur rc=2([^0-9]|$)' || return 1
    grep -Eq '(changed|missing) file /' "${log_file}" && return 1
    return 0
}

# A restored sum or a filtered code 2 with no remaining file stays OK.
check_debsums_clean_log() {
    local log_file="$1"
    local last_line="$2"
    check_debsums_restored_log "${log_file}" && return 0
    check_debsums_clean_rc2 "${log_file}" "${last_line}"
}

# ClamAV access errors are an écart even when the last line is not planté.
check_clamav_access_log() {
    local log_file="$1"
    grep -Eq "Can't access file" "${log_file}"
}

# A leftover changed or missing file stays an écart, as does a crash line.
check_boot_journal_fail() {
    local name="$1"
    local log_file="$2"
    local last_line="$3"
    if [[ "${name}" == "debsums" ]] && grep -Eq '(changed|missing) file /' "${log_file}"; then
        return 0
    fi
    printf '%s' "${last_line}" | grep -Eq 'planté|erreur rc='
}

record_boot_journal() {
    local name="$1"
    local log_file="$2"
    local last_line=""
    last_line="$(grep -E '.' "${log_file}" | tail -1 || true)"
    if [[ -z "${last_line}" ]]; then
        record_boot_mark ECART "${name} $(basename "${log_file}") vide"
        return 0
    fi
    if [[ "${name}" == "debsums" ]] && check_debsums_clean_log "${log_file}" "${last_line}"; then
        record_boot_mark OK "${name} $(basename "${log_file}") | ${last_line}"
        return 0
    fi
    if [[ "${name}" == "clamav" ]] && check_clamav_access_log "${log_file}"; then
        record_boot_mark ECART "${name} $(basename "${log_file}") | ${last_line}"
        return 0
    fi
    if check_boot_journal_fail "${name}" "${log_file}" "${last_line}"; then
        record_boot_mark ECART "${name} $(basename "${log_file}") | ${last_line}"
        return 0
    fi
    record_boot_mark OK "${name} $(basename "${log_file}") | ${last_line}"
}

get_journal_mark() {
    local unit="$1"
    local rows last started when
    rows="$(journalctl -b -u "${unit}" --no-pager -o cat --output-fields=MESSAGE_ID \
        MESSAGE_ID=39f53479d3a045ac8e11786248231fbf \
        + -u "${unit}" MESSAGE_ID=be02cf6855d2428ba40df7e9d022f03d \
        + -u "${unit}" MESSAGE_ID=d9b373ed55a64feb8242e02dbe79a49c \
        2>/dev/null || true)"
    last="$(printf '%s\n' "${rows}" | grep -E '^[0-9a-f]{32}$' | tail -1 || true)"
    if [[ "${last}" == "39f53479d3a045ac8e11786248231fbf" ]]; then
        started="$(journalctl -b -u "${unit}" --no-pager -o short-iso -n 1 \
            MESSAGE_ID=7d4958e842da4a758f6c1cdc7b36dcc5 2>/dev/null | head -1 || true)"
        when="journal"
        if [[ "${started}" =~ ^[0-9]{4}- ]]; then
            when="${started%% *}"
        fi
        record_boot_mark OK "${unit} result=success début=${when} (journal)"
        return 0
    fi
    if [[ "${last}" == "be02cf6855d2428ba40df7e9d022f03d" || "${last}" == "d9b373ed55a64feb8242e02dbe79a49c" ]]; then
        record_boot_mark ECART "${unit} échec dans le journal de ce démarrage"
        return 0
    fi
    if [[ "${chain_state}" == "active" || "${chain_state}" == "activating" ]]; then
        record_boot_mark EN_COURS "${unit} pas encore lancé par la chaîne"
        return 0
    fi
    if check_periodic_pending "${unit}"; then
        record_boot_mark OK "${unit} pas encore dû"
        return 0
    fi
    record_boot_mark ECART "${unit} pas lancé depuis ce démarrage"
}

check_boot_unit() {
    local unit="$1"
    local state result when epoch
    state="$(systemctl show -p ActiveState --value "${unit}")"
    if [[ "${state}" == "active" || "${state}" == "activating" ]]; then
        record_boot_mark EN_COURS "${unit} état=${state}"
        return 0
    fi
    result="$(systemctl show -p Result --value "${unit}")"
    when="$(systemctl show -p ExecMainStartTimestamp --value "${unit}")"
    epoch=0
    if [[ -n "${when}" && "${when}" != "n/a" ]]; then
        epoch="$(date -d "${when}" +%s 2>/dev/null || echo 0)"
    fi
    if [[ "${epoch}" -lt "${boot_epoch}" ]]; then
        get_journal_mark "${unit}"
        return 0
    fi
    if [[ "${result}" == "success" ]]; then
        record_boot_mark OK "${unit} result=success début=${when}"
    else
        record_boot_mark ECART "${unit} result=${result:-?} début=${when}"
    fi
}

workstation_boot_check_run_01_get() {
    set -u
    BASE="${BASE:-/opt/liltress-workstation}"
    if [[ -f "${BASE}/bin/log.sh" ]]; then
        # shellcheck disable=SC1091
        source "${BASE}/bin/log.sh"
    elif [[ -f "${BASE}/service/cron/watchdogs/log.sh" ]]; then
        # shellcheck disable=SC1091
        source "${BASE}/service/cron/watchdogs/log.sh"
    elif [[ -f "${BASE}/core/log/log.sh" ]]; then
        # shellcheck disable=SC1091
        source "${BASE}/core/log/log.sh"
    fi
    if ! declare -F get_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    if [[ -f "${BASE}/config/global.conf" ]]; then
        read_language_file "${BASE}/config/global.conf"
    fi
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
    ok_n=0
    ecart_n=0
    cours_n=0
}

workstation_boot_check_run_03_get() {
    nproc_n="$(nproc)"
    limit=50
    nice_want=19
    global_conf=""
    for candidate in \
        "${BASE}/config/global.conf" \
        "${BASE}/config/global.conf"; do
        if [[ -f "${candidate}" ]]; then
            global_conf="${candidate}"
            break
        fi
    done
    if [[ -n "${global_conf}" ]]; then
        value="$(grep -E '^WATCHDOG_CPU_LIMIT=' "${global_conf}" | tail -1 | cut -d= -f2-)"
        [[ "${value}" =~ ^[0-9]+$ ]] && limit="${value}"
        value="$(grep -E '^WATCHDOG_LIMIT_NICE=' "${global_conf}" | tail -1 | cut -d= -f2-)"
        [[ "${value}" =~ ^[0-9]+$ ]] && nice_want="${value}"
    fi
    want_pct=$((limit * nproc_n))
    want_ms=$((want_pct * 10))
    boot_epoch="$(date -d "$(uptime -s)" +%s 2>/dev/null || echo 0)"
    printf '%s\n' "$(get_text log.host-date-start-nproc "$(hostname)" "$(date -Iseconds)" "$(uptime -s)" "${nproc_n}")"
    printf '%s\n' "$(get_text log.expected-chain-after-multi-user-target-nice-io-i "${nice_want}" "${want_pct}")"
    printf "$(get_text log.n)"
    printf "$(get_text log.persistent-services-n)"
}

workstation_boot_check_run_04_record() {
    for unit in ssh clamav-daemon clamav-freshclam crowdsec crowdsec-firewall-bouncer fail2ban auditd apparmor unattended-upgrades unbound systemd-resolved; do
        enabled="$(systemctl is-enabled "${unit}" 2>/dev/null || echo absent)"
        active="$(systemctl is-active "${unit}" 2>/dev/null || echo absent)"
        if [[ "${active}" == "active" ]]; then
            record_boot_mark OK "${unit} enabled=${enabled} active=${active}"
        else
            record_boot_mark ECART "${unit} enabled=${enabled} active=${active}"
        fi
    done
    if systemctl is-active --quiet clamav-clamonacc.service || systemctl is-active --quiet clamonacc.service; then
        record_boot_mark OK "clamonacc actif"
    else
        record_boot_mark ECART "clamonacc inactif"
    fi
}

workstation_boot_check_run_05_record() {
    if systemctl is-active --quiet usbguard; then
        record_boot_mark OK "usbguard actif"
    elif [[ -f /etc/usbguard/rules.conf ]] && ! grep -qF 'allow with-interface equals { 03:*:* }' /etc/usbguard/rules.conf; then
        record_boot_mark OK "usbguard arrêté : ligne clavier/souris absente"
    else
        record_boot_mark ECART "usbguard inactif"
    fi
    ufw_line="$(ufw status 2>/dev/null | head -1 || true)"
    if printf '%s' "${ufw_line}" | grep -Eqi 'inactive|inactif'; then
        record_boot_mark ECART "ufw ${ufw_line}"
    elif printf '%s' "${ufw_line}" | grep -Eqi 'active|actif'; then
        record_boot_mark OK "ufw ${ufw_line}"
    else
        record_boot_mark ECART "ufw ${ufw_line:-illisible}"
    fi
}

workstation_boot_check_run_06_record() {
    if read_boot_mail_alerts; then
        if systemctl is-active --quiet postfix; then
            record_boot_mark OK "postfix actif"
        else
            record_boot_mark ECART "postfix inactif"
        fi
    else
        record_boot_mark OK "alertes e-mail coupées"
    fi
    root_login="$(sshd -T 2>/dev/null | awk 'tolower($1)=="permitrootlogin"{print tolower($2); exit}')"
    password_auth="$(sshd -T 2>/dev/null | awk 'tolower($1)=="passwordauthentication"{print tolower($2); exit}')"
    if [[ "${root_login}" == "no" && "${password_auth}" == "yes" ]]; then
        record_boot_mark OK "sshd PermitRootLogin=no PasswordAuthentication=yes"
    else
        record_boot_mark ECART "sshd PermitRootLogin=${root_login:-?} PasswordAuthentication=${password_auth:-?}"
    fi
    printf '\n===== minuteries =====\n'
}

workstation_boot_check_run_02_show() {
    unit_file="/etc/systemd/system/${unit}.service"
    file_quota="$(grep -E '^CPUQuota=' "${unit_file}" 2>/dev/null | cut -d= -f2-)"
    file_nice="$(grep -E '^Nice=' "${unit_file}" 2>/dev/null | cut -d= -f2-)"
    file_io="$(grep -E '^IOSchedulingClass=' "${unit_file}" 2>/dev/null | cut -d= -f2-)"
    show_quota="$(systemctl show -p CPUQuotaPerSecUSec --value "${unit}.service")"
    got_ms="$(get_millisecond "${show_quota}")"
    got_pct="$(get_boot_quota_percent "${got_ms}")"
    show_io="$(systemctl show -p IOSchedulingClass --value "${unit}.service")"
    if [[ "${file_quota}" == "${want_pct}%" && "${file_nice}" == "${nice_want}" && "${file_io}" == "idle" &&
        "${got_ms}" == "${want_ms}" && ("${show_io}" == "idle" || "${show_io}" == "3") ]]; then
        record_boot_mark OK "${unit} CPUQuota=${file_quota} effectif=${got_pct}%"
    else
        record_boot_mark ECART "${unit} fichier=${file_quota:-absent} effectif=${got_pct}% attendu=${want_pct}%"
    fi
}

workstation_boot_check_run_07_scan() {
    for timer in w-boot-chain w-periodic-scan w-reboot-notice; do
        enabled="$(systemctl is-enabled "${timer}.timer" 2>/dev/null || echo absent)"
        active="$(systemctl is-active "${timer}.timer" 2>/dev/null || echo absent)"
        if [[ "${enabled}" == "enabled" && "${active}" == "active" ]]; then
            record_boot_mark OK "${timer}.timer"
        else
            record_boot_mark ECART "${timer}.timer enabled=${enabled} active=${active}"
        fi
    done
    if [[ -f /etc/systemd/system/w-boot-scan.timer ]]; then
        record_boot_mark ECART "w-boot-scan.timer encore présent"
    else
        record_boot_mark OK "w-boot-scan.timer absent"
    fi
    if grep -q '^OnBootSec=' /etc/systemd/system/w-reboot-notice.timer 2>/dev/null; then
        record_boot_mark ECART "l'avis de redémarrage a un délai fixe au démarrage"
    else
        record_boot_mark OK "l'avis de redémarrage n'a pas de délai fixe au démarrage"
    fi
    printf '\n===== plafond CPU =====\n'
    for unit in w-boot-scan w-periodic-scan w-reboot-notice; do
        workstation_boot_check_run_02_show "$@"
    done
    chain_state="$(systemctl show -p ActiveState --value w-boot-chain.service)"
    printf "$(get_text log.n-passes-of-this-start-n)"
}

workstation_boot_check_run_08_record() {
    if [[ "${chain_state}" == "active" || "${chain_state}" == "activating" ]]; then
        record_boot_mark EN_COURS "w-boot-chain.service état=${chain_state}"
    else
        chain_result="$(systemctl show -p Result --value w-boot-chain.service)"
        chain_when="$(systemctl show -p ExecMainStartTimestamp --value w-boot-chain.service)"
        chain_epoch=0
        if [[ -n "${chain_when}" && "${chain_when}" != "n/a" ]]; then
            chain_epoch="$(date -d "${chain_when}" +%s 2>/dev/null || echo 0)"
        fi
        if [[ "${chain_epoch}" -ge "${boot_epoch}" && "${chain_result}" == "success" ]]; then
            record_boot_mark OK "w-boot-chain.service result=success début=${chain_when}"
        else
            record_boot_mark ECART "w-boot-chain.service result=${chain_result:-?} début=${chain_when:-jamais}"
        fi
    fi
    # A oneshot unit without a timer is unloaded: ExecMainStartTimestamp
    # disappears and Result becomes success. This boot's journal keeps
    # the job id, independent of language.
    # 7d4958e8 start, 39f53479 success, be02cf68 or d9b373ed failure.
}

workstation_boot_check_run_09_run() {
    workstation_boot_check_run_03_get "$@"
    workstation_boot_check_run_04_record "$@"
    workstation_boot_check_run_05_record "$@"
    workstation_boot_check_run_06_record "$@"
    workstation_boot_check_run_07_scan "$@"
    workstation_boot_check_run_08_record "$@"
}

workstation_boot_check_run_10_check() {
    check_boot_unit w-boot-scan.service
    check_boot_unit w-periodic-scan.service
    check_boot_unit w-reboot-notice.service
    printf "$(get_text log.n-journals-since-this-start-n)"
}

workstation_boot_check_run_11_get() {
    for name in aide rkhunter chkrootkit debsums clamav auditd integrity egress reboot-notice; do
        log_file="$(get_latest_log "${name}")"
        if [[ -z "${log_file}" ]]; then
            if [[ "${chain_state}" == "active" || "${chain_state}" == "activating" ]]; then
                record_boot_mark EN_COURS "${name} : journal pas encore écrit"
            else
                record_boot_mark ECART "${name} : aucun journal depuis le démarrage"
            fi
            continue
        fi
        record_boot_journal "${name}" "${log_file}"
    done
    printf "$(get_text log.n)"
}

workstation_boot_check_run_12_get() {
    if [[ "${ecart_n}" -eq 0 && "${cours_n}" -eq 0 ]]; then
        printf "$(get_text log.check-of-start-ok-n)"
        exit 0
    fi
    if [[ "${ecart_n}" -eq 0 ]]; then
        printf "$(get_text log.check-of-start-in-progress-n)"
        exit 1
    fi
    printf "$(get_text log.check-of-start-carts-n)"
    exit 1
}

workstation_boot_check_run_13_run() {
    workstation_boot_check_run_11_get "$@"
    workstation_boot_check_run_12_get "$@"
}

workstation_boot_check_run() {
    workstation_boot_check_run_01_get "$@"
    workstation_boot_check_run_09_run "$@"
    workstation_boot_check_run_10_check "$@"
    workstation_boot_check_run_13_run "$@"
}

workstation_boot_check_run "$@"

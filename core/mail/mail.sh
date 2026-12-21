#!/usr/bin/env bash
# =============================================================================
# File       : core/mail/mail.sh
# Updated at : 2026-12-21
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Find the alert template and build the message.
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../boot/python.sh"

check_mail_template_name() {
    [[ "${1:-}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*\.html$ ]]
}

# Install, config, and the caller directory are searched in that order.
collect_mail_configs() {
    local here="$1"
    local -n mail_confs="$2"
    mail_confs=()
    [[ -n "${INSTALL_DIRECTORY:-}" ]] && mail_confs+=("${INSTALL_DIRECTORY}/config/global.conf")
    [[ -n "${CONFIG_BASE_DIRECTORY:-}" ]] && mail_confs+=("${CONFIG_BASE_DIRECTORY}/config/global.conf")
    if [[ -n "${here}" ]]; then
        mail_confs+=(
            "${here}/../../config/global.conf"
            "${here}/../../../config/global.conf"
            "${here}/../config/global.conf"
        )
    fi
}

get_mail_name() {
    local here="${1:-}"
    local conf line
    local -a confs=()
    collect_mail_configs "${here}" confs
    for conf in "${confs[@]}"; do
        [[ -f "${conf}" ]] || continue
        line=$(awk -F= '/^MAIL_TEMPLATE=/{gsub(/"/,"",$2); gsub(/[[:space:]]/,"",$2); print $2; exit}' "${conf}")
        if [[ -n "${line}" ]]; then
            printf '%s\n' "${line}"
            return 0
        fi
    done
    if [[ -n "${MAIL_TEMPLATE:-}" ]]; then
        printf '%s\n' "${MAIL_TEMPLATE}"
        return 0
    fi
    printf '%s\n' "mail.html"
}

# Install, config, base, and the caller directory are searched in that order.
collect_mail_template_directories() {
    local here="$1"
    local -n mail_directories="$2"
    mail_directories=()
    [[ -n "${INSTALL_DIRECTORY:-}" ]] && mail_directories+=("${INSTALL_DIRECTORY}/template")
    [[ -n "${CONFIG_BASE_DIRECTORY:-}" ]] && mail_directories+=("${CONFIG_BASE_DIRECTORY}/template")
    [[ -n "${BASE:-}" ]] && mail_directories+=("${BASE}/template")
    if [[ -n "${here}" ]]; then
        mail_directories+=(
            "${here}/../../template"
            "${here}/../../../template"
            "${here}/../template"
        )
    fi
}

locate_mail_template() {
    local here="${1:-}"
    local name directory
    local -a directories=()
    name="$(get_mail_name "${here}")"
    check_mail_template_name "${name}" || return 1
    collect_mail_template_directories "${here}" directories
    for directory in "${directories[@]}"; do
        if [[ -f "${directory}/${name}" ]]; then
            printf '%s\n' "${directory}/${name}"
            return 0
        fi
    done
    return 1
}

# The phrase catalog is loaded from the first file that exists.
source_mail_log() {
    local mail_here="" mail_candidate=""
    mail_here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    for mail_candidate in \
        "${mail_here}/log.sh" \
        "${PRODUCT_ROOT:-}/core/log/log.sh" \
        "${INSTALL_DIRECTORY:-}/core/log/log.sh" \
        "${INSTALL_DIRECTORY:-}/core/log/log.sh"; do
        if [[ -n "${mail_candidate}" && -f "${mail_candidate}" ]]; then
            # shellcheck disable=SC1090
            source "${mail_candidate}"
            break
        fi
    done
}

# Phrase labels stay on the caller. A missing reader keeps the English lines.
apply_mail_labels() {
    if declare -F get_text >/dev/null 2>&1; then
        load_text "${LANGUAGE:-en}"
        mail_module="$(get_text mail.module)"
        mail_read="$(get_text mail.read)"
        mail_seen="$(get_text mail.seen)"
        mail_check="$(get_text mail.check)"
        mail_next="$(get_text mail.next)"
        mail_redacted="$(get_text mail.redacted)"
        mail_redacted_key="$(get_text mail.redacted-key)"
        mail_unreadable="$(get_text mail.template-unreadable)"
        mail_no_pre="$(get_text mail.template-no-pre)"
        return 0
    fi
    mail_module="Module:"
    mail_read="The journal is at the top. Each finding then shows the command, a normal example, and a worrying example."
    mail_seen="Journal"
    mail_check="How to read the finding"
    mail_next="What to do next"
    mail_redacted="[redacted]"
    mail_redacted_key="[private key redacted]"
    mail_unreadable="unreadable template: {1}"
    mail_no_pre="template without a pre tag"
}

# The caller owns mail_seen. A caller label replaces the catalog line.
apply_mail_seen_label() {
    if [[ -n "${MAIL_SEEN_LABEL:-}" ]]; then
        mail_seen="${MAIL_SEEN_LABEL}"
    elif [[ "${MAIL_HIDE_SEEN:-}" == "1" ]]; then
        mail_seen=""
    fi
}

render_mail() {
    local template="$1"
    local mail_module="" mail_redacted="" mail_redacted_key="" mail_unreadable="" mail_no_pre=""
    [[ -f "${template}" ]] || return 1
    if ! declare -F get_text >/dev/null 2>&1; then
        source_mail_log
    fi
    apply_mail_labels
    apply_mail_seen_label
    if [[ -n "${MAIL_EXTRA_TITLE:-}" ]]; then
        mail_check="${MAIL_EXTRA_TITLE}"
    fi
    if [[ -n "${MAIL_EXTRA:-}" && -z "${ADVICE:-}" ]]; then
        ADVICE="${MAIL_EXTRA}"
        export ADVICE
    fi
    # shellcheck disable=SC2154
    MAIL_TEMPLATE_FILE="${template}" \
        MAIL_REDACT="${MAIL_REDACT:-0}" \
        MAIL_LANG="${LANGUAGE:-en}" \
        MAIL_MODULE="${mail_module}" \
        MAIL_READ="${mail_read}" \
        MAIL_SEEN="${mail_seen}" \
        MAIL_CHECK="${mail_check}" \
        MAIL_NEXT="${mail_next}" \
        TEXT_REDACTED="${mail_redacted}" \
        TEXT_REDACTED_KEY="${mail_redacted_key}" \
        TEXT_TEMPLATE_UNREADABLE="${mail_unreadable}" \
        TEXT_TEMPLATE_NO_PRE="${mail_no_pre}" \
        python3 "$(locate_python_directory)/mail/render.py"
}

apply_postfix() {
    local line key value host
    host="$(hostname -f)"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" || "${line}" == \#* ]] && continue
        key="${line%%=*}"
        value="${line#*=}"
        value="${value//__HOSTNAME__/${host}}"
        value="${value//__RELAYHOST__/${relayhost}}"
        value="${value//__PROJECT_NAME__/${PROJECT_NAME}}"
        value="${value//__SASL_TYPE__/${sasl_type}}"
        postconf -e "${key} = ${value}"
    done <"$(locate_config_file service/postfix/main.keys)"
}

# The chroot resolver is copied again on start. The retired btree map is removed after reload.
finish_postfix_runtime() {
    local data_directory="" resolv="/var/spool/postfix/etc/resolv.conf"
    if [[ -f /etc/resolv.conf ]]; then
        install -d -m 755 /var/spool/postfix/etc
        cp -f /etc/resolv.conf "${resolv}"
    fi
    if [[ -f "${resolv}" ]]; then
        chown root:root "${resolv}"
    fi
    data_directory="$(postconf -h data_directory 2>/dev/null || true)"
    if [[ -n "${data_directory}" ]]; then
        rm -f "${data_directory}/smtp_scache.db"
    fi
}

# The caller owns about.
load_mail_about() {
    case "${MODULE_NAME:-}" in
        Aide) about="$(get_text log.integrity-of-the-files-watched-by-help-help-chec)" ;;
        Chkrootkit) about="$(get_text watchdog.about.chkrootkit)" ;;
        Rkhunter) about="$(get_text log.search-of-rootkits-and-files-changed-rkhunter-ch)" ;;
        Clamav) about="$(get_text log.files-reported-by-clamav-quarantine-and-journals)" ;;
        Auditd) about="$(get_text log.events-of-audit-abnormal-ausearch)" ;;
        Debsums) about="$(get_text log.files-of-packages-whose-the-checksum-a-changed-d)" ;;
        Fail2ban) about="$(get_text log.bans-fail2ban-of-the-derni-res-24-h)" ;;
        Crowdsec) about="$(get_text log.decisions-and-alerts-crowdsec-of-the-derni-res-2)" ;;
        Ufw) about="$(get_text log.packages-blocked-by-ufw)" ;;
        "Matrix Credentials") about="$(get_text log.credentials-matrix-element-and-postgres-created)" ;;
        "Keycloak Credentials") about="$(get_text log.credentials-keycloak-and-portal-client)" ;;
        "Livekit Credentials") about="$(get_text log.credentials-livekit-sfu-and-token-service)" ;;
        "Wireguard Credentials") about="$(get_text log.credentials-of-the-vpn-wg-easy)" ;;
        "Users Credentials") about="" ;;
        "Nginx htpasswd") about="$(get_text log.password-of-the-zone-of-administration-nginx)" ;;
        *) about="$(get_text watchdog.about.module "${MODULE_NAME:-$(get_text watchdog.module.unknown)}")" ;;
    esac
}

read_account_mail_row() {
    local label="$1"
    local value="$2"
    local pad=$((18 - ${#label}))
    if ((pad < 1)); then
        pad=1
    fi
    printf '%s%*s: %s' "${label}" "${pad}" "" "${value}"
}

# Labels follow the chosen language. The colons stay in one column.
write_account_mail() {
    local login="$1"
    CONTENT="$(read_account_mail_row "$(get_text mail.account.project)" "${PROJECT_NAME} (liltress)")"
    CONTENT+=$'\n'"$(read_account_mail_row "$(get_text mail.account.base)" "${CONFIG_BASE_DIRECTORY}")"
    CONTENT+=$'\n\n'"$(read_account_mail_row "$(get_text mail.account.root-password)" "${ROOT_PASSWORD}")"
    CONTENT+=$'\n\n'"$(read_account_mail_row "$(get_text mail.account.ssh-login)" "${login}")"
    CONTENT+=$'\n'"$(read_account_mail_row "$(get_text mail.account.ssh-password)" "${MAIN_PASSWORD}")"
    CONTENT+=$'\n\n'"$(read_account_mail_row "$(get_text mail.account.ssh-port)" "${SSH_PORT}")"
    CONTENT+=$'\n'"$(read_account_mail_row "$(get_text mail.account.ssh-auth)" "$(get_text mail.account.ssh-auth-value)")"
    local pin_file="${CONFIG_BASE_DIRECTORY:-${INSTALL_DIRECTORY:-}}/config/panel/pin"
    local pin=""
    if [[ -n "${pin_file}" && -r "${pin_file}" ]]; then
        pin="$(tr -d '[:space:]' <"${pin_file}")"
        CONTENT+=$'\n\n'"$(read_account_mail_row "$(get_text mail.account.pin)" "${pin}")"
    fi
    TITLE="$(get_text mail.account.title)"
    MAIL_SEEN_LABEL="$(get_text mail.account.heading)"
    export CONTENT TITLE MAIL_SEEN_LABEL
}

# Every subject is product, host, then the translated title.
get_mail_subject() {
    local host object
    host="${HOSTNAME:-$(hostname -s 2>/dev/null || hostname)}"
    object="${1:-${TITLE:-${MODULE_NAME:-}}}"
    printf '%s - %s - %s' "${PROJECT_NAME:-Liltress}" "${host}" "${object}"
}

# Alerts stay off, so the message is kept in the credential file.
record_mail_credentials() {
    local cred_file="/root/liltress-credentials.txt"
    umask 077
    {
        printf '\n----- %s — %s -----\n' "${DATE}" "${MODULE_NAME:-message}"
        printf '%s\n' "${MAIL_CONTENT}"
    } >>"${cred_file}"
    chmod 600 "${cred_file}"
    printf "$(get_text log.credentials-saved-in-s-n)" "${cred_file}"
}

send_install_mail() {
    local detail="" tpl="" about=""
    if ! declare -F get_text >/dev/null 2>&1; then
        # shellcheck disable=SC1091
        source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
        # shellcheck disable=SC1091
        source "${INSTALL_DIRECTORY}/config/global.conf"
    fi
    DATE="$(date '+%Y-%m-%d %H:%M:%S')"
    HOSTNAME="${HOSTNAME:-$(hostname -s 2>/dev/null || hostname)}"
    load_mail_about
    detail="$(printf '%s' "${CONTENT:-}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [[ -z "${detail}" ]]; then
        echo "$(get_text watchdog.mail-not-sent-empty-body "${MODULE_NAME:-?}")" >&2
        return 0
    fi
    if [[ -n "${about}" ]]; then
        CONTENT="${about}

${detail}"
    else
        CONTENT="${detail}"
    fi
    export TITLE PROJECT_NAME HOSTNAME DATE MODULE_NAME CONTENT
    tpl="$(locate_mail_template "${INSTALL_DIRECTORY:-}")" || {
        echo "$(get_text watchdog.mail-not-sent-template-html-not-found "${MODULE_NAME}")" >&2
        return 0
    }
    if ! MAIL_CONTENT="$(render_mail "${tpl}")"; then
        echo "$(get_text watchdog.mail-not-sent-template-html-invalid "${MODULE_NAME}")" >&2
        return 0
    fi
    if [[ "${MAIL_ALERTS:-0}" != "1" ]]; then
        record_mail_credentials
        return 0
    fi
    echo "${MAIL_CONTENT}" | mail -s "$(get_mail_subject)" \
        -a "Content-Type: text/html; charset=UTF-8" \
        "${WATCHDOG_MAIL}"
}

# One stamp means the configuration test already left. Installation does not send it again.
mail_test_stamp_path() {
    local root="${INSTALL_DIRECTORY:-${CONFIG_BASE_DIRECTORY:-}}"
    printf '%s\n' "${root}/config/mail-test.sent"
}

mail_test_was_sent() {
    local stamp=""
    stamp="$(mail_test_stamp_path)"
    [[ -n "${stamp}" && -f "${stamp}" ]]
}

mark_mail_test_sent() {
    local dest=""
    dest="$(mail_test_stamp_path)"
    [[ -n "${dest}" ]] || return 1
    install -d -m 700 "$(dirname -- "${dest}")"
    umask 077
    date -Iseconds >"${dest}"
    chmod 600 "${dest}"
}

# Configure drops INSTALL_DIRECTORY. The product root remains beside this file.
mail_product_root() {
    local root="${INSTALL_DIRECTORY:-${CONFIG_BASE_DIRECTORY:-}}"
    if [[ -n "${root}" ]]; then
        printf '%s\n' "${root}"
        return 0
    fi
    (cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
}

# The alert page sits with the other mail models.
locate_alert_mail_template() {
    local root="$1" candidate=""
    for candidate in \
        "${root}/template/mail-alert.html" \
        "${root}/service/cron/watchdogs/mail-alert.html"; do
        if [[ -f "${candidate}" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

# The same fields feed the configuration trial and the installation trial.
fill_install_test_mail() {
    local mail_host="" mail_date="" mail_root="" located=""
    mail_root="$(mail_product_root)"
    mail_host="$(hostname -s 2>/dev/null || hostname)"
    mail_date="$(date '+%Y-%m-%d %H:%M:%S')"
    TITLE="$(get_text mail.install.test.title)"
    MODULE_NAME="${TITLE}"
    HOSTNAME="${mail_host}"
    DATE="${mail_date}"
    MAIL_SUBTITLE="${PROJECT_NAME} • ${mail_host} • ${mail_date}"
    MAIL_FOOTER="${PROJECT_NAME}"
    MAIL_BLOCK_SERVICES="$(get_text mail.install.test.block)"
    MAIL_SERVICES="$(get_text mail.install.test.body)"
    CONTENT="${MAIL_SERVICES}"
    MAIL_FILES=""
    MAIL_ACTIONS=""
    MAIL_IGNORE=""
    MAIL_TEMPLATE_FILE=""
    if located="$(locate_alert_mail_template "${mail_root}")"; then
        MAIL_TEMPLATE_FILE="${located}"
    fi
    export TITLE MODULE_NAME PROJECT_NAME WATCHDOG_MAIL HOSTNAME DATE
    export MAIL_SUBTITLE MAIL_FOOTER MAIL_BLOCK_SERVICES MAIL_SERVICES CONTENT
    export MAIL_FILES MAIL_ACTIONS MAIL_IGNORE MAIL_TEMPLATE_FILE
}

render_filled_test_mail() {
    [[ -f "${MAIL_TEMPLATE_FILE}" ]] || return 1
    MAIL_CONTENT="$(render_mail "${MAIL_TEMPLATE_FILE}")" || return 1
    export MAIL_CONTENT
}

ensure_swaks() {
    command -v swaks >/dev/null 2>&1 && return 0
    [[ "${EUID}" -eq 0 ]] || return 1
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq swaks >/dev/null
}

# A dead relay never reaches an SMTP code.
mail_trial_down() {
    local text="$1"
    [[ "${text}" == *"timed out"* || "${text}" == *"Timeout"* || "${text}" == *"Connection refused"* || "${text}" == *"No route to host"* ]]
}

# The last 4xx or 5xx answer is the one the sender sees.
mail_trial_code() {
    printf '%s\n' "$1" | awk '
        /^<~\*?[[:space:]]+[45][0-9][0-9]/ {
            code = $2
            sub(/[^0-9].*/, "", code)
        }
        END { print code }
    '
}

mail_trial_key() {
    local text="$1" code=""
    if mail_trial_down "${text}"; then
        printf '%s\n' "mail.trial.unreachable"
        return 0
    fi
    code="$(mail_trial_code "${text}")"
    case "${code}" in
        555 | 501 | 553) printf '%s\n' "mail.trial.address" ;;
        535 | 534 | 454) printf '%s\n' "mail.trial.auth" ;;
        *) printf '%s\n' "mail.trial.refused" ;;
    esac
}

# The relay transcript stays in the temp file. The tree shows one warning.
report_mail_trial() {
    local text="" secret="${POSTFIX_MAIL_PASSWORD:-}"
    text="$(cat "$1")"
    if [[ -n "${secret}" ]]; then
        text="${text//${secret}/}"
    fi
    log_warn "${INSTALL_WATCHER:-BASH}" "$(mail_trial_key "${text}")"
}

# The configuration trial uses the installation message, sent straight to the relay.
send_config_test_mail() {
    local body="" host="" port="" subject="" out=""
    fill_install_test_mail
    if ! render_filled_test_mail; then
        log_warn "${INSTALL_WATCHER:-BASH}" "mail.template-absent"
        return 1
    fi
    if ! ensure_swaks; then
        log_warn "${INSTALL_WATCHER:-BASH}" "mail.trial.swaks"
        return 1
    fi
    host="${POSTFIX_MAIL_SMTP%:*}"
    port="${POSTFIX_MAIL_SMTP##*:}"
    subject="${PROJECT_NAME} - ${HOSTNAME} - ${TITLE}"
    body="$(mktemp)"
    printf '%s\n' "${MAIL_CONTENT}" >"${body}"
    out="$(mktemp)"
    if swaks --to "${WATCHDOG_MAIL}" --from "${POSTFIX_MAIL_ADDRESS}" \
        --server "${host}" --port "${port}" \
        --auth LOGIN \
        --auth-user "${POSTFIX_SMTP_LOGIN}" \
        --auth-password "${POSTFIX_MAIL_PASSWORD}" \
        --tls --timeout 25 \
        --header "Subject: ${subject}" \
        --header "Content-Type: text/html; charset=UTF-8" \
        --body @"${body}" >"${out}" 2>&1; then
        rm -f "${body}" "${out}"
        mark_mail_test_sent
        return 0
    fi
    report_mail_trial "${out}"
    rm -f "${body}" "${out}"
    return 1
}

# The trial uses the alert template. A stamp from configuration skips the second send.
send_install_test_mail() {
    if mail_test_was_sent; then
        log_info "${INSTALL_WATCHER}" "log.mail-test-already-sent"
        return 0
    fi
    if [[ "${MAIL_ALERTS:-0}" != "1" ]]; then
        log_info "${INSTALL_WATCHER}" "log.alerts-e-mail-off-no-message-of-end-not-is-sent"
        return 0
    fi
    if [[ -z "${WATCHDOG_MAIL:-}" ]]; then
        log_error "${INSTALL_WATCHER}" "log.g-watchdog-mail-is-empty-l-e-mail-of-end-of-inst"
    fi
    log_info "${INSTALL_WATCHER}" "log.send-of-the-e-mail-of-test-to" "${WATCHDOG_MAIL}"
    fill_install_test_mail
    if ! bash "$(mail_product_root)/service/cron/watchdogs/send.sh"; then
        log_error "${INSTALL_WATCHER}" "log.l-e-mail-of-test-toward-was-not-accepted-by-post" "${WATCHDOG_MAIL}"
    fi
    mark_mail_test_sent
}

ask_install_test_mail() {
    if mail_test_was_sent; then
        log_info "${INSTALL_WATCHER}" "log.mail-test-already-sent"
        log_success "${INSTALL_WATCHER}" "log.mail-test-already-sent"
        return 0
    fi
    send_install_test_mail
    [[ "${MAIL_ALERTS:-0}" == "1" ]] || return 0
    ask_yes "$(get_text install.mail-test-received)" || log_error "${INSTALL_WATCHER}" "install.stopped"
    log_success "${INSTALL_WATCHER}" "log.e-mail-of-test-sent-to" "${WATCHDOG_MAIL}"
}

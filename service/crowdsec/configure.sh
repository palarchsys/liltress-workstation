#!/usr/bin/env bash
# =============================================================================
# File       : service/crowdsec/configure.sh
# Updated at : 2026-12-22
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Install the collections and the firewall bouncer.
# Note       : An invalid block duration stops the script.
# Note       : A local DNS timeout is retried before the hub refresh stops.
# -----------------------------------------------------------------------------


record_crowdsec_output() {
    local output="$1"
    if [[ -n "${INSTALL_LOG_FILE:-}" && -n "${output}" ]]; then
        printf '%s\n' "${output}" >>"${INSTALL_LOG_FILE}"
    fi
}

check_crowdsec_timeout() {
    [[ "$1" == *"i/o timeout"* ]]
}

wait_crowdsec_dns() {
    local attempt=0
    while ((attempt < 5)); do
        if timeout 5 getent ahostsv4 version.crowdsec.net >/dev/null 2>&1; then
            return 0
        fi
        attempt=$((attempt + 1))
        sleep 2
    done
    return 0
}

# cscli asks version.crowdsec.net; a local resolver timeout is retried.
refresh_crowdsec_hub() {
    local output="" status=0 attempt=1
    wait_crowdsec_dns
    while ((attempt <= 5)); do
        status=0
        output="$(cscli hub update 2>&1)" || status=$?
        record_crowdsec_output "${output}"
        if [[ "${status}" -eq 0 ]]; then
            return 0
        fi
        if ((attempt == 5)) || ! check_crowdsec_timeout "${output}"; then
            log_error "${INSTALL_WATCHER}" "configure.crowdsec.error" "${output:-exit ${status}}"
        fi
        log_warn "${INSTALL_WATCHER}" "configure.crowdsec-dns-retry"
        sleep 2
        attempt=$((attempt + 1))
    done
}

install_crowdsec_collections() {
    local error_key="$1" output="" status=0 attempt=1
    while ((attempt <= 5)); do
        status=0
        output="$(cscli collections install --force "${collections[@]}" 2>&1)" || status=$?
        record_crowdsec_output "${output}"
        if [[ "${status}" -eq 0 ]]; then
            return 0
        fi
        if ((attempt == 5)) || ! check_crowdsec_timeout "${output}"; then
            log_error "${INSTALL_WATCHER}" "${error_key}" "${output:-exit ${status}}"
        fi
        log_warn "${INSTALL_WATCHER}" "configure.crowdsec-dns-retry"
        sleep 2
        attempt=$((attempt + 1))
    done
}

crowdsec_configure_run_01_locate() {
    INSTALL_WATCHER="${1:-BASH}"
    INSTALL_DIRECTORY="${2:-}"
    export INSTALL_WATCHER INSTALL_DIRECTORY
    source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
    source "${INSTALL_DIRECTORY}/config/global.conf"
    require_root
    log_info "${INSTALL_WATCHER}" "configure.installation-of-the-collections-crowdsec"
    refresh_crowdsec_hub
    mapfile -t collections < <(grep -vE '^[[:space:]]*(#|$)' "$(locate_config_file service/crowdsec/collections.list)")
    install_crowdsec_collections "configure.crowdsec.error"
    log_success "${INSTALL_WATCHER}" "configure.collections-linux-sshd-postfix-and-allowlist-ins"
    log_info "${INSTALL_WATCHER}" "configure.search-of-the-collections-optional"
    while read -r name; do
        [[ -n "${name}" && "${name}" != \#* ]] || continue
        if cscli collections install --force "${name}" >/dev/null 2>&1; then
            log_info "${INSTALL_WATCHER}" "configure.collection-present-1" "${name}"
        else
            log_warn "${INSTALL_WATCHER}" "configure.collection-absent-of-the-hub" "${name}"
        fi
    done <"$(locate_config_file service/crowdsec/optional.list)"
    log_success "${INSTALL_WATCHER}" "configure.optional-collections-processed"
    log_info "${INSTALL_WATCHER}" "configure.configuration-of-the-duration-of-block"
    # shellcheck disable=SC1091
    # shellcheck source=../../config/service/crowdsec/ban.conf
    source "$(locate_config_file service/crowdsec/ban.conf)"
    if [[ ! "${CROWDSEC_BAN_DURATION}" =~ ^[0-9]+[smhd]$ ]]; then
        log_error "${INSTALL_WATCHER}" "configure.duration-of-block-invalid"
    fi
    grep -v '^#' "$(locate_config_file service/crowdsec/profiles.yaml)" \
        | sed "s/duration: .*/duration: ${CROWDSEC_BAN_DURATION}/" \
            >/etc/crowdsec/profiles.yaml
    log_success "${INSTALL_WATCHER}" "configure.block-installed" "${CROWDSEC_BAN_DURATION}"
}

crowdsec_configure_run_02_read() {
    log_info "${INSTALL_WATCHER}" "configure.configuration-of-the-journals-read-by-crowdsec"
    {
        grep -v '^#' "$(locate_config_file service/crowdsec/acquisition-journal.yaml)"
        if [[ -f /var/log/syslog ]]; then
            grep -v '^#' "$(locate_config_file service/crowdsec/acquisition-syslog.yaml)"
        fi
    } >/etc/crowdsec/acquisitions.yaml
    chmod 644 /etc/crowdsec/acquisitions.yaml
    # auth.log and mail.log are not fed while ForwardToSyslog=no. The package copies read them again.
    rm -f /etc/crowdsec/acquis.d/setup.sshd.yaml \
        /etc/crowdsec/acquis.d/setup.postfix.yaml \
        /etc/crowdsec/acquis.d/setup.linux.yaml
    log_success "${INSTALL_WATCHER}" "configure.journals-ssh-system-and-mail-configured"
    log_info "${INSTALL_WATCHER}" "configure.binding-of-the-bouncer-nftables-to-the-api-local"
    cscli bouncers delete firewall-bouncer >/dev/null 2>&1 || true
    raw="$(cscli bouncers add firewall-bouncer 2>&1)"
    key="$(printf '%s\n' "${raw}" | grep -oE '[A-Za-z0-9/=+]{40,}' | tail -n1)"
    if [[ -z "${key}" ]]; then
        log_error "${INSTALL_WATCHER}" "configure.key-of-the-bouncer-crowdsec-not-found"
    fi
    bouncer_cfg="/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml"
    if [[ ! -f "${bouncer_cfg}" ]]; then
        log_error "${INSTALL_WATCHER}" "configure.file-bouncer-absent" "${bouncer_cfg}"
    fi
    sed -i "s|^[[:space:]]*api_key:.*|api_key: ${key}|" "${bouncer_cfg}"
    log_success "${INSTALL_WATCHER}" "configure.bouncer-nftables-linked-to-the-api-local"
    log_info "${INSTALL_WATCHER}" "configure.activation-of-crowdsec-and-of-the-bouncer"
    grep -v '^#' "$(locate_config_file service/crowdsec/audit.rules)" \
        >/etc/audit/rules.d/w-crowdsec.rules
    chmod 640 /etc/audit/rules.d/w-crowdsec.rules
}

crowdsec_configure_run_03_load() {
    run_silent "${INSTALL_WATCHER}" "configure.crowdsec.error" augenrules --load
    run_silent "${INSTALL_WATCHER}" "configure.crowdsec.error" systemctl enable --now crowdsec
    run_silent "${INSTALL_WATCHER}" "configure.crowdsec.error" systemctl enable --now crowdsec-firewall-bouncer
    run_silent "${INSTALL_WATCHER}" "configure.crowdsec.error" systemctl restart crowdsec
    run_silent "${INSTALL_WATCHER}" "configure.crowdsec.error" systemctl restart crowdsec-firewall-bouncer
    log_success "${INSTALL_WATCHER}" "configure.crowdsec-and-the-bouncer-enabled"
}

crowdsec_configure_run() {
    crowdsec_configure_run_01_locate "$@"
    crowdsec_configure_run_02_read "$@"
    crowdsec_configure_run_03_load "$@"
}

crowdsec_configure_run "$@"

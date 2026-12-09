#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-mail.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read whether Postfix listens only on localhost.
# Note       : Read-only. No mail is sent.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# The fourth column is the listener. The queues and the peer are discarded.
read_posture_mail_field() {
    local line="$1"
    local state_name recv_count send_count endpoint peer_name
    read -r state_name recv_count send_count endpoint peer_name <<<"${line}"
    : "${state_name}" "${recv_count}" "${send_count}" "${peer_name}"
    printf '%s\n' "${endpoint}"
}

# Port 25 is local only on 127.0.0.1 and ::1.
read_posture_mail_kind() {
    local endpoint="$1"
    local host port
    if [[ "${endpoint}" == \[*\]:* ]]; then
        host="${endpoint#\[}"
        host="${host%%\]:*}"
    else
        host="${endpoint%:*}"
    fi
    # ss adds %iface on a scoped address. Compare the host only.
    host="${host%%%*}"
    port="${endpoint##*:}"
    if [[ "${port}" != "25" ]]; then
        printf '2\n'
        return 0
    fi
    case "${host}" in
        127.0.0.1 | ::1)
            printf '0\n'
            ;;
        *)
            printf '1\n'
            ;;
    esac
}

# A closed port 25 passes. A listener off loopback fails the case.
collect_posture_mail_listeners() {
    local raw="$1"
    local line endpoint kind address_text status
    status="pass"
    address_text=""
    while IFS= read -r line; do
        if [[ "${line}" != LISTEN* ]]; then
            continue
        fi
        endpoint="$(read_posture_mail_field "${line}")"
        kind="$(read_posture_mail_kind "${endpoint}")"
        if [[ "${kind}" == "2" ]]; then
            continue
        fi
        if [[ "${kind}" == "1" ]]; then
            status="fail"
        fi
        if [[ -n "${address_text}" ]]; then
            address_text="${address_text} ${endpoint}"
        else
            address_text="${endpoint}"
        fi
    done <<<"${raw}"
    printf '%s\n' "${status}"
    printf '%s\n' "${address_text}"
}

# The case id and the three catalog keys stay together.
write_posture_mail_case() {
    local result_text="$1"
    local status="$2"
    write_posture_case \
        "postfix-local" \
        "posture.why.postfix-local" \
        "posture.how.postfix-local" \
        "${result_text}" \
        "${status}" \
        "posture.fix.postfix-local"
}

# A missing ss cannot show that SMTP is bound to loopback.
check_posture_postfix_local() {
    local raw status address_text result_text
    local -a rows
    if ! raw="$(ss -lnt 2>/dev/null)"; then
        write_posture_mail_case "ss -lnt failed" "fail"
        return 0
    fi
    mapfile -t rows < <(collect_posture_mail_listeners "${raw}")
    status="${rows[0]:-fail}"
    address_text="${rows[1]:-}"
    if [[ -z "${address_text}" ]]; then
        result_text="port 25 is not listening"
    else
        result_text="port 25 listens on ${address_text}"
    fi
    write_posture_mail_case "${result_text}" "${status}"
}

# Alerts need a running local relay. A disabled alert setting skips the daemon.
check_posture_postfix_active() {
    local result="alerts off" status="pass"
    if [[ "${MAIL_ALERTS:-0}" == "1" ]]; then
        result="$(systemctl is-active postfix 2>/dev/null || true)"
        status="fail"
        if [[ "${result}" == "active" ]]; then
            status="pass"
        fi
    fi
    write_posture_case "postfix-active" "posture.why.postfix-active" "posture.how.postfix-active" "${result}" "${status}" "posture.fix.postfix-active"
}

# Listen address, then whether the relay is running when alerts are on.
run_posture_mail() {
    check_posture_postfix_local
    check_posture_postfix_active
}

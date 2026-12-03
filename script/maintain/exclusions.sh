#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/exclusions.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Maintain the user target list and render it over the forced list.
# Note       : forced.json is read and never written. entries.json receives the rows.
# Note       : clamav is the full walk. clamonacc is the on-access list.
# -----------------------------------------------------------------------------


read_exclusion_python() {
    local directory
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    if [[ -d "${directory}/python" ]]; then
        printf '%s\n' "${directory}/python"
        return 0
    fi
    if [[ -d "${directory}/../share/python" ]]; then
        printf '%s\n' "${directory}/../share/python"
        return 0
    fi
    printf '%s\n' "dossier python introuvable" >&2
    return 1
}

load_exclusion_text() {
    local directory hops
    directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    hops=0
    while [[ "${hops}" -lt 8 && "${directory}" != "/" ]]; do
        if [[ -f "${directory}/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${directory}/core/text/text-load.sh"
            return 0
        fi
        if [[ -f "${directory}/share/core/text/text-load.sh" ]]; then
            # shellcheck disable=SC1090
            source "${directory}/share/core/text/text-load.sh"
            return 0
        fi
        directory="$(dirname -- "${directory}")"
        hops=$((hops + 1))
    done
}

init_exclusion() {
    load_exclusion_text
    if ! declare -F get_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    load_installed_text
    if [[ -z "${BASE:-}" ]]; then
        BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    fi
    export BASE
    EXCLUSION_FILE="${BASE}/config/security_target/entries.json"
    EXCLUSION_FORCED="${BASE}/config/security_target/forced.json"
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
}

show_usage() {
    printf '%s\n' "$(get_text log.exclusion-usage)" >&2
}

report_exclusion_error() {
    case "$1" in
        path) printf '%s\n' "$(get_text log.exclusion-path)" >&2 ;;
        tools) printf '%s\n' "$(get_text log.exclusion-tools)" >&2 ;;
        action) printf '%s\n' "$(get_text log.exclusion-action)" >&2 ;;
        spec) printf '%s\n' "$(get_text log.exclusion-spec)" >&2 ;;
        reason) printf '%s\n' "$(get_text log.exclusion-reason)" >&2 ;;
        id) printf '%s\n' "$(get_text log.exclusion-absent)" >&2 ;;
        forced) printf '%s\n' "$(get_text log.exclusion-forced)" >&2 ;;
        *) printf '%s\n' "$(get_text log.exclusion-yaml)" >&2 ;;
    esac
}

refresh_aide_roots() {
    local conf="/etc/aide/aide.conf"
    local fragment="${BASE}/config/service/aide/aide-roots.list"
    local path rendered
    [[ -f "${conf}" && -f "${fragment}" ]] || return 0
    while IFS= read -r path || [[ -n "${path}" ]]; do
        [[ -n "${path}" && "${path}" != \#* ]] || continue
        rendered="${path//__HF_BASE__/${BASE}}"
        if grep -qE "^${rendered}[[:space:]]+All([[:space:]]|$)" "${conf}"; then
            continue
        fi
        printf '%s All\n' "${rendered}" >>"${conf}"
    done <"${fragment}"
}

refresh_audit_never() {
    local rules fragment path
    fragment="${BASE}/config/service/auditd/auditd-exclude.list"
    [[ -f "${fragment}" ]] || return 0
    for rules in /etc/audit/rules.d/00-liltress-workstation.rules /etc/audit/rules.d/00-liltress.rules; do
        [[ -f "${rules}" ]] || continue
        while IFS= read -r path || [[ -n "${path}" ]]; do
            [[ -n "${path}" && "${path}" != \#* ]] || continue
            if grep -q "dir=${path}" "${rules}"; then
                continue
            fi
            printf '%s\n' "-a never,exit -F dir=${path}" >>"${rules}"
        done <"${fragment}"
    done
}

restart_target_services() {
    if ! command -v systemctl >/dev/null 2>&1; then
        return 0
    fi
    if systemctl cat clamav-daemon.service >/dev/null 2>&1; then
        systemctl restart clamav-daemon || true
    fi
    if systemctl cat auditd.service >/dev/null 2>&1; then
        augenrules --load || true
    fi
}

run_exclusion_apply() {
    local python
    python="$(read_exclusion_python)"
    python3 "${python}/scan/exclusions.py" render "${EXCLUSION_FORCED}" "${EXCLUSION_FILE}" "${BASE}" "$(date +%F)"
    refresh_aide_roots
    python3 "${python}/scan/exclusions.py" splice /etc/aide/aide.conf "${BASE}/config/service/aide/aide.rules"
    python3 "${python}/scan/exclusions.py" splice /etc/rkhunter.conf.local "${BASE}/config/service/rkhunter/rkhunter-allow.conf"
    refresh_audit_never
    bash "${BASE}/service/cron/watchdogs/apply-scan-skip.sh"
    restart_target_services
    printf '%s\n' "$(get_text log.exclusion-applied)"
}

read_exclusion_options() {
    exclusion_path=""
    exclusion_tool=""
    exclusion_action=""
    exclusion_spec="-"
    exclusion_reason=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --path | --tool | --action | --spec | --reason) ;;
            *) return 1 ;;
        esac
        case "$1" in
            --path) exclusion_path="${2:-}" ;;
            --tool) exclusion_tool="${2:-}" ;;
            --action) exclusion_action="${2:-}" ;;
            --spec) exclusion_spec="${2:-}" ;;
            --reason) exclusion_reason="${2:-}" ;;
        esac
        shift 2
    done
}

run_exclusion_add() {
    local err id
    if ! read_exclusion_options "$@"; then
        show_usage
        exit 1
    fi
    if [[ -z "${exclusion_path}" || -z "${exclusion_tool}" || -z "${exclusion_action}" || -z "${exclusion_reason}" ]]; then
        show_usage
        exit 1
    fi
    err="$(mktemp)"
    if ! id="$(python3 "$(read_exclusion_python)/scan/exclusions.py" add "${EXCLUSION_FILE}" "${exclusion_path}" "${exclusion_tool}" "${exclusion_action}" "${exclusion_spec}" "${exclusion_reason}" "$(date +%F)" 2>"${err}")"; then
        report_exclusion_error "$(cat "${err}")"
        rm -f "${err}"
        exit 1
    fi
    rm -f "${err}"
    printf '%s\n' "$(get_text log.exclusion-added "${id}")"
    run_exclusion_apply
}

run_exclusion_list() {
    local tool=""
    if [[ "${1:-}" == "--tool" ]]; then
        tool="${2:-}"
        if [[ -z "${tool}" ]]; then
            show_usage
            exit 1
        fi
    elif [[ -n "${1:-}" ]]; then
        show_usage
        exit 1
    fi
    python3 "$(read_exclusion_python)/scan/exclusions.py" list "${EXCLUSION_FILE}" "${tool}" "${EXCLUSION_FORCED}"
}

run_exclusion_remove() {
    local err
    if [[ $# -ne 1 ]]; then
        show_usage
        exit 1
    fi
    err="$(mktemp)"
    if ! python3 "$(read_exclusion_python)/scan/exclusions.py" remove "${EXCLUSION_FILE}" "$1" "${EXCLUSION_FORCED}" 2>"${err}"; then
        report_exclusion_error "$(cat "${err}")"
        rm -f "${err}"
        exit 1
    fi
    rm -f "${err}"
    printf '%s\n' "$(get_text log.exclusion-removed "$1")"
    run_exclusion_apply
}

run_exclusion_review() {
    local days=90
    if [[ "${1:-}" == "--older-than" ]]; then
        days="${2:-}"
        days="${days%d}"
        if [[ ! "${days}" =~ ^[0-9]+$ ]]; then
            show_usage
            exit 1
        fi
    elif [[ -n "${1:-}" ]]; then
        show_usage
        exit 1
    fi
    python3 "$(read_exclusion_python)/scan/exclusions.py" review "${EXCLUSION_FILE}" "$(date +%F)" "${days}"
}

run_exclusion_command() {
    case "${1:-}" in
        add)
            shift
            run_exclusion_add "$@"
            ;;
        list)
            shift
            run_exclusion_list "$@"
            ;;
        del)
            shift
            run_exclusion_remove "$@"
            ;;
        apply) run_exclusion_apply ;;
        review)
            shift
            run_exclusion_review "$@"
            ;;
        *)
            show_usage
            exit 1
            ;;
    esac
}

set -euo pipefail

init_exclusion
run_exclusion_command "$@"

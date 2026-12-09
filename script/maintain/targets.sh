#!/usr/bin/env bash
# =============================================================================
# File       : script/maintain/targets.sh
# Updated at : 2026-12-09
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Maintain the user target list and render it over the base list.
# Note       : base.json is read and never written. entries.json receives the rows.
# Note       : clamav is the full walk. clamonacc is the on-access list.
# -----------------------------------------------------------------------------


read_target_python() {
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

load_target_text() {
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

# Quiet keeps the exit status and skips the phrase catalog.
emit_target_note() {
    if [[ "${LILTRESS_QUIET:-}" == "1" ]]; then
        [[ "$1" == "out" ]] && printf '%s\n' ok
        return 0
    fi
    if [[ "$1" == "out" ]]; then
        printf '%s\n' "$(get_text "${@:2}")"
        return 0
    fi
    printf "$(get_text "${@:2}")" >&2
}

init_target() {
    if [[ "${LILTRESS_QUIET:-}" != "1" ]]; then
        load_target_text
        # text-load.sh names the loader. get_text arrives when that loader runs.
        if ! declare -F load_installed_text >/dev/null 2>&1; then
            printf '%s\n' "get_text absent" >&2
            exit 1
        fi
        # Target sentences live in this file. The rest of the catalog stays unread.
        TEXT_FILE=log.txt
        export TEXT_FILE
        load_installed_text
    fi
    if [[ -z "${BASE:-}" ]]; then
        BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    fi
    export BASE
    TARGET_FILE="${BASE}/config/security_target/entries.json"
    TARGET_BASE="${BASE}/config/security_target/base.json"
    if [[ "${EUID}" -ne 0 ]]; then
        emit_target_note err log.run-this-command-with-sudo-n
        exit 1
    fi
}

show_usage() {
    emit_target_note err log.target-usage
}

report_target_error() {
    case "$1" in
        path) emit_target_note err log.target-path ;;
        tools) emit_target_note err log.target-tools ;;
        action) emit_target_note err log.target-action ;;
        spec) emit_target_note err log.target-spec ;;
        reason) emit_target_note err log.target-reason ;;
        id) emit_target_note err log.target-absent ;;
        base) emit_target_note err log.target-base ;;
        forced) emit_target_note err log.target-forced ;;
        *) emit_target_note err log.target-yaml ;;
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
            # A placeholder is not a directory audit can name.
            path="${path//__HF_BASE__/${BASE}}"
            if grep -q "dir=${path}" "${rules}"; then
                continue
            fi
            printf '%s\n' "-a never,exit -F dir=${path}" >>"${rules}"
            # The load below runs only after a rule was actually added.
            AUDIT_RULES_CHANGED=1
        done <"${fragment}"
    done
}

restart_target_services() {
    # A scan reads its path file when the job runs. The on-access file restarts its own daemon.
    [[ "${AUDIT_RULES_CHANGED:-}" == "1" ]] || return 0
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl cat auditd.service >/dev/null 2>&1 || return 0
    augenrules --load || true
}

run_target_apply() {
    local python tool="${1:-}"
    python="$(read_target_python)"
    python3 "${python}/scan/targets.py" render "${TARGET_BASE}" "${TARGET_FILE}" "${BASE}"
    # A bare apply still publishes every tool. A named tool publishes only its own step.
    case "${tool}" in
        aide)
            refresh_aide_roots
            python3 "${python}/scan/targets.py" splice /etc/aide/aide.conf "${BASE}/config/service/aide/aide.rules" "${BASE}"
            ;;
        rkhunter)
            python3 "${python}/scan/targets.py" splice /etc/rkhunter.conf.local "${BASE}/config/service/rkhunter/rkhunter-allow.conf" "${BASE}"
            ;;
        clamonacc)
            bash "${BASE}/service/cron/watchdogs/apply-scan-skip.sh"
            ;;
        auditd)
            refresh_audit_never
            restart_target_services
            ;;
        clamav | fingerprint | chkrootkit | alert) ;;
        *)
            refresh_aide_roots
            python3 "${python}/scan/targets.py" splice /etc/aide/aide.conf "${BASE}/config/service/aide/aide.rules" "${BASE}"
            python3 "${python}/scan/targets.py" splice /etc/rkhunter.conf.local "${BASE}/config/service/rkhunter/rkhunter-allow.conf" "${BASE}"
            refresh_audit_never
            bash "${BASE}/service/cron/watchdogs/apply-scan-skip.sh"
            restart_target_services
            ;;
    esac
    emit_target_note out log.target-applied
}

read_target_options() {
    target_path=""
    target_tool=""
    target_action=""
    target_spec="-"
    target_reason=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --path | --tool | --action | --spec | --reason) ;;
            *) return 1 ;;
        esac
        case "$1" in
            --path) target_path="${2:-}" ;;
            --tool) target_tool="${2:-}" ;;
            --action) target_action="${2:-}" ;;
            --spec) target_spec="${2:-}" ;;
            --reason) target_reason="${2:-}" ;;
        esac
        shift 2
    done
}

finish_target_add() {
    local result="$1"
    local kind ident
    kind="${result%%$'\t'*}"
    if [[ "${kind}" == "same" ]]; then
        emit_target_note out log.target-present
        return 0
    fi
    if [[ "${kind}" == "removed" ]]; then
        ident="${result#*$'\t'}"
        emit_target_note out log.target-removed "${ident}"
        run_target_apply "${target_tool}"
        return 0
    fi
    emit_target_note out log.target-added "${result}"
    run_target_apply "${target_tool}"
}

run_target_add() {
    local err id
    if ! read_target_options "$@"; then
        show_usage
        exit 1
    fi
    if [[ -z "${target_path}" || -z "${target_tool}" || -z "${target_action}" || -z "${target_reason}" ]]; then
        show_usage
        exit 1
    fi
    err="$(mktemp)"
    if ! id="$(python3 "$(read_target_python)/scan/targets.py" add "${TARGET_FILE}" "${target_path}" "${target_tool}" "${target_action}" "${target_spec}" "${target_reason}" "$(date +%F)" 2>"${err}")"; then
        report_target_error "$(cat "${err}")"
        rm -f "${err}"
        exit 1
    fi
    rm -f "${err}"
    finish_target_add "${id}"
}

run_target_list() {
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
    python3 "$(read_target_python)/scan/targets.py" list "${TARGET_FILE}" "${tool}" "${TARGET_BASE}"
}

run_target_remove() {
    local err
    if [[ $# -ne 1 ]]; then
        show_usage
        exit 1
    fi
    err="$(mktemp)"
    if ! python3 "$(read_target_python)/scan/targets.py" remove "${TARGET_FILE}" "$1" "${TARGET_BASE}" 2>"${err}"; then
        report_target_error "$(cat "${err}")"
        rm -f "${err}"
        exit 1
    fi
    rm -f "${err}"
    emit_target_note out log.target-removed "$1"
    # The id starts with its tool. clamonacc shares the first letters of clamav.
    case "$1" in
        clamonacc-*) run_target_apply clamonacc ;;
        clamav-*) run_target_apply clamav ;;
        aide-*) run_target_apply aide ;;
        auditd-*) run_target_apply auditd ;;
        fingerprint-*) run_target_apply fingerprint ;;
        rkhunter-*) run_target_apply rkhunter ;;
        chkrootkit-*) run_target_apply chkrootkit ;;
        alert-*) run_target_apply alert ;;
        *) run_target_apply ;;
    esac
}

run_target_command() {
    case "${1:-}" in
        add)
            shift
            run_target_add "$@"
            ;;
        list)
            shift
            run_target_list "$@"
            ;;
        del)
            shift
            run_target_remove "$@"
            ;;
        apply) run_target_apply ;;
        *)
            show_usage
            exit 1
            ;;
    esac
}

set -euo pipefail

# A list is the python table. Opening the phrase catalog is not part of that read.
if [[ "${EUID}" -eq 0 && "${1:-}" == "list" && -z "${2:-}" ]]; then
    shift
    if [[ -z "${BASE:-}" ]]; then
        BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    fi
    export BASE
    TARGET_FILE="${BASE}/config/security_target/entries.json"
    TARGET_BASE="${BASE}/config/security_target/base.json"
    run_target_list "$@"
    exit 0
fi
init_target
run_target_command "$@"

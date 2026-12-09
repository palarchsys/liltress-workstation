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

init_target() {
    load_target_text
    # text-load.sh names the loader. get_text arrives when that loader runs.
    if ! declare -F load_installed_text >/dev/null 2>&1; then
        printf '%s\n' "get_text absent" >&2
        exit 1
    fi
    load_installed_text
    if [[ -z "${BASE:-}" ]]; then
        BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    fi
    export BASE
    TARGET_FILE="${BASE}/config/security_target/entries.json"
    TARGET_BASE="${BASE}/config/security_target/base.json"
    if [[ "${EUID}" -ne 0 ]]; then
        printf "$(get_text log.run-this-command-with-sudo-n)" >&2
        exit 1
    fi
}

show_usage() {
    printf '%s\n' "$(get_text log.target-usage)" >&2
}

report_target_error() {
    case "$1" in
        path) printf '%s\n' "$(get_text log.target-path)" >&2 ;;
        tools) printf '%s\n' "$(get_text log.target-tools)" >&2 ;;
        action) printf '%s\n' "$(get_text log.target-action)" >&2 ;;
        spec) printf '%s\n' "$(get_text log.target-spec)" >&2 ;;
        reason) printf '%s\n' "$(get_text log.target-reason)" >&2 ;;
        id) printf '%s\n' "$(get_text log.target-absent)" >&2 ;;
        base) printf '%s\n' "$(get_text log.target-base)" >&2 ;;
        forced) printf '%s\n' "$(get_text log.target-forced)" >&2 ;;
        *) printf '%s\n' "$(get_text log.target-yaml)" >&2 ;;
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

run_target_apply() {
    local python
    python="$(read_target_python)"
    python3 "${python}/scan/targets.py" render "${TARGET_BASE}" "${TARGET_FILE}" "${BASE}"
    refresh_aide_roots
    python3 "${python}/scan/targets.py" splice /etc/aide/aide.conf "${BASE}/config/service/aide/aide.rules" "${BASE}"
    python3 "${python}/scan/targets.py" splice /etc/rkhunter.conf.local "${BASE}/config/service/rkhunter/rkhunter-allow.conf" "${BASE}"
    refresh_audit_never
    bash "${BASE}/service/cron/watchdogs/apply-scan-skip.sh"
    restart_target_services
    printf '%s\n' "$(get_text log.target-applied)"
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
        printf '%s\n' "$(get_text log.target-present)"
        return 0
    fi
    if [[ "${kind}" == "removed" ]]; then
        ident="${result#*$'\t'}"
        printf '%s\n' "$(get_text log.target-removed "${ident}")"
        run_target_apply
        return 0
    fi
    printf '%s\n' "$(get_text log.target-added "${result}")"
    run_target_apply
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
    printf '%s\n' "$(get_text log.target-removed "$1")"
    run_target_apply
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

init_target
run_target_command "$@"

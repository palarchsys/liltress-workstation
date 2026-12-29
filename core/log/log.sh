#!/usr/bin/env bash
# =============================================================================
# File       : core/log/log.sh
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Load the journal and open the step that is already named.
# -----------------------------------------------------------------------------


# The caller owns bootstrap_file. The walk stops at the first file.
locate_log_bootstrap() {
    local bootstrap_candidate="$1"
    local hops=0
    while [[ -z "${bootstrap_file}" && -n "${bootstrap_candidate}" && "${bootstrap_candidate}" != "/" && "${hops}" -lt 16 ]]; do
        if [[ -f "${bootstrap_candidate}/core/boot/bootstrap.sh" ]]; then
            bootstrap_file="${bootstrap_candidate}/core/boot/bootstrap.sh"
            return 0
        fi
        if [[ -f "${bootstrap_candidate}/share/core/boot/bootstrap.sh" ]]; then
            bootstrap_file="${bootstrap_candidate}/share/core/boot/bootstrap.sh"
            return 0
        fi
        bootstrap_candidate="$(dirname -- "${bootstrap_candidate}")"
        hops=$((hops + 1))
    done
    return 0
}

load_log_bootstrap() {
    local log_directory=""
    local bootstrap_file=""
    log_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -f "${log_directory}/../boot/bootstrap.sh" ]]; then
        bootstrap_file="${log_directory}/../boot/bootstrap.sh"
    fi
    if [[ -z "${bootstrap_file}" ]]; then
        locate_log_bootstrap "${log_directory}"
    fi
    if [[ -z "${bootstrap_file}" ]]; then
        printf 'bootstrap.sh introuvable depuis %s\n' "${log_directory}" >&2
        exit 1
    fi
    # shellcheck disable=SC1090
    source "${bootstrap_file}"
}

# A child keeps the open tree and leaves its last note for the owner.
arm_command_child() {
    [[ "${COMMAND_FRAME:-0}" == "1" ]] || return 0
    [[ "${STEP_TREE:-0}" == "1" ]] || return 0
    [[ "${LILTRESS_FRAME:-}" != "1" ]] || return 0
    trap 'record_step_last' EXIT
}

if ! declare -F source_core >/dev/null 2>&1; then
    load_log_bootstrap
fi
source_core text/text.sh
source_core log/display.sh
source_core log/journal.sh

load_product_text

arm_command_child

if [[ -n "${STEP_LABEL:-}" && "${STEP_TREE:-0}" != "1" && "${INSTALL_WATCHER:-BASH}" != "GO" ]]; then
    begin_step_tree "${STEP_LABEL}"
    record_bash_note success "$(get_text log.execution)"
    unset STEP_LABEL
    trap 'finish_step_tree' EXIT
fi

# The launcher loads this file, then replaces itself. The command opens the frame.
if [[ "${LILTRESS_FRAME:-}" == "1" && "${BASH_SOURCE[1]:-}" != *launch.sh ]]; then
    begin_command_frame "${LILTRESS_COMMAND:-commande}" "${LILTRESS_LABEL:-commande}"
fi

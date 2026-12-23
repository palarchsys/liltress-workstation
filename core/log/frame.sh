#!/usr/bin/env bash
# =============================================================================
# File       : core/log/frame.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Open the installer frame around one typed command.
# Note       : A protocol listing stays outside this frame.
# -----------------------------------------------------------------------------


# The installer title is the command title.
get_command_title() {
    local root="${PRODUCT_ROOT:-${INSTALL_DIRECTORY:-.}}"
    if [[ -f "${root}/script/verify/workstation.sh" ]]; then
        get_text log.liltress-workstation-hardening-workstation
    else
        get_text log.liltress-choice-of-the-profile
    fi | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

# A later child must not open a second frame.
finish_command_frame() {
    [[ "${COMMAND_FRAME:-0}" == "1" ]] || return 0
    finish_step_tree
    if [[ "${SECTION_OPEN:-0}" == "1" ]]; then
        show_section_close
    fi
    COMMAND_FRAME=0
    export COMMAND_FRAME
}

# Help lines stay whole. The tree clip would hide a command.
show_command_line() {
    local line="$1"
    printf '%s%s\n' "$(render_step_bar)" "${line}" >&2
}

# The caller owns the section name and the script label.
begin_command_frame() {
    local section="$1"
    local label="$2"
    [[ "${INSTALL_WATCHER:-BASH}" == "GO" ]] && return 0
    [[ "${LILTRESS_QUIET:-}" == "1" ]] && return 0
    [[ "${CHECK_TREE:-}" == "1" ]] && return 0
    [[ "${COMMAND_FRAME:-0}" == "1" ]] && return 0
    [[ "${SECTION_OPEN:-0}" == "1" ]] && return 0
    show_title_box "$(get_command_title)"
    printf '\n' >&2
    set_step_visible "${section}"
    begin_step_tree "${label}"
    record_bash_note success "$(get_text log.execution)"
    COMMAND_FRAME=1
    LILTRESS_FRAME=0
    export COMMAND_FRAME LILTRESS_FRAME
    trap 'finish_command_frame' EXIT
}

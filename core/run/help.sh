#!/usr/bin/env bash
# =============================================================================
# File       : core/run/help.sh
# Updated at : 2026-12-31
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Show the grouped help screen and take the debug switch.
# Note       : Help keeps the 94-column title box, the commands section and the arguments section.
# -----------------------------------------------------------------------------


# Quiet and the debug switch cannot share one command.
check_launch_switch() {
    local word="" quiet=0 debug=0
    for word in "$@"; do
        case "${word}" in
            --quiet) quiet=1 ;;
            noquiet | -noquiet) debug=1 ;;
        esac
    done
    if [[ "${quiet}" -eq 1 && "${debug}" -eq 1 ]]; then
        printf '%s\n' "noquiet et --quiet ne peuvent pas être utilisés ensemble" >&2
        exit 2
    fi
}

# The caller owns LAUNCH_WORDS. The debug word never reaches a child script.
take_launch_words() {
    local word=""
    LAUNCH_WORDS=()
    check_launch_switch "$@"
    if take_quiet_argument "${1:-}"; then
        shift
    fi
    for word in "$@"; do
        case "${word}" in
            noquiet | -noquiet)
                export LILTRESS_NOQUIET=1
                continue
                ;;
        esac
        LAUNCH_WORDS+=("${word}")
    done
}

# A catalog line keeps the owner indent. The section bar supplies the rest.
show_launch_help_line() {
    local line="$1"
    if [[ "${line}" == "  "* ]]; then
        line="${line#  }"
    fi
    if declare -F check_noquiet >/dev/null 2>&1 && check_noquiet; then
        printf '%s\n' "${line}"
        return 0
    fi
    if [[ -z "${line}" ]]; then
        section_gap
        return 0
    fi
    show_command_line "${line}"
}

show_launch_help_lines() {
    local text="$1"
    local line=""
    while IFS= read -r line || [[ -n "${line}" ]]; do
        show_launch_help_line "${line}"
    done <<<"${text}"
}

# The product catalog names the trees. An unknown tree falls back to the short usage.
get_launch_help_tree() {
    local root="$1"
    if [[ -f "${root}/script/verify/workstation.sh" ]]; then
        get_text launch.help.workstation
        return 0
    fi
    if [[ -f "${root}/script/verify/matrix.sh" ]]; then
        get_text launch.help.server
        return 0
    fi
    get_text launch.usage "${root}"
}

# Arguments stay apart from the command trees. Each product names its own list.
get_launch_help_arguments() {
    local root="$1"
    if [[ -f "${root}/script/verify/workstation.sh" ]]; then
        get_text launch.help.argument.workstation
        return 0
    fi
    if [[ -f "${root}/script/verify/matrix.sh" ]]; then
        get_text launch.help.argument.server
        return 0
    fi
    get_text launch.help.argument
}

show_launch_help() {
    local root="$1"
    local tree="" arguments=""
    local quiet_held=""
    # Quiet skips the catalog for protocol listings. Help still needs its phrases.
    if ! declare -F get_text >/dev/null 2>&1; then
        quiet_held="${LILTRESS_QUIET:-}"
        LILTRESS_QUIET=0
        load_launch_text "${root}" help
        LILTRESS_QUIET="${quiet_held}"
    fi
    tree="$(get_launch_help_tree "${root}")"
    arguments="$(get_launch_help_arguments "${root}")"
    if declare -F check_noquiet >/dev/null 2>&1 && check_noquiet; then
        printf '%s\n\n%s\n' "${tree}" "${arguments}"
        return 0
    fi
    if ! declare -F show_title_box >/dev/null 2>&1; then
        printf '%s\n\n%s\n' "${tree}" "${arguments}"
        return 0
    fi
    printf '\n' >&2
    show_title_box "$(get_text launch.help.title)"
    printf '\n' >&2
    show_section_open "$(get_text launch.help.section)"
    show_launch_help_lines "${tree}"
    show_section_close
    show_section_open "$(get_text launch.help.arguments)"
    show_launch_help_lines "${arguments}"
    show_section_close
}

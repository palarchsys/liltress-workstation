#!/usr/bin/env bash
# =============================================================================
# File       : core/config/config-validators.sh
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Check configuration values and store the alert switch.
# -----------------------------------------------------------------------------


check_email() {
    [[ "$1" =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]]
}

check_port() {
    local min="$2" max="$3"
    [[ "$1" =~ ^[0-9]+$ ]] || return 1
    ((10#$1 >= min && 10#$1 <= max)) || return 1
    return 0
}

check_smtp() {
    local host port
    [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?:[0-9]+$ ]] || return 1
    host="${1%:*}"
    port="${1##*:}"
    [[ "${host}" != *..* && "${host}" != .* && "${host}" != *. ]] || return 1
    check_port "${port}" 1 65535
}

check_absolute_path() {
    [[ "$1" =~ ^/[A-Za-z0-9._/-]+$ && "$1" != *..* ]]
}

check_drive_remote() {
    [[ "$1" =~ ^[A-Za-z0-9-]{1,32}$ ]]
}

check_drive_path() {
    local value="$1"
    [[ -n "${value}" ]] || return 1
    [[ "${value}" != /* ]] || return 1
    [[ "${value}" != *..* ]] || return 1
    [[ "${value}" != *:* ]] || return 1
    [[ "${value}" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]{0,127}$ ]] || return 1
    [[ "${value}" != */ ]] || return 1
    return 0
}

# A failed copy stops before the probe file is removed.
run_drive_probe() {
    local remote="$1" path="$2" config="$3" probe="$4" err="$5"
    RCLONE_CONFIG="${config}" rclone mkdir "${remote}:${path}" >"${err}" 2>&1 \
        && RCLONE_CONFIG="${config}" rclone copyto "${probe}" "${remote}:${path}/liltress-probe.txt" >"${err}" 2>&1 \
        && RCLONE_CONFIG="${config}" rclone deletefile "${remote}:${path}/liltress-probe.txt" >"${err}" 2>&1
}

check_drive_probe() {
    local remote="$1" path="$2" config="$3"
    local probe err
    [[ -n "${remote}" && -n "${path}" && -f "${config}" ]] || return 1
    command -v rclone >/dev/null 2>&1 || return 1
    probe="$(mktemp)"
    err="$(mktemp)"
    printf '%s\n' "liltress" >"${probe}"
    if run_drive_probe "${remote}" "${path}" "${config}" "${probe}" "${err}"; then
        rm -f "${probe}" "${err}"
        return 0
    fi
    rm -f "${probe}" "${err}"
    return 1
}

check_app_password() {
    local value="$1" i c tick=$'\x60'
    [[ "${#value}" -ge 8 && "${#value}" -le 128 ]] || return 1
    for ((i = 0; i < ${#value}; i++)); do
        c="${value:i:1}"
        case "${c}" in
            [[:space:]] | '"' | "'" | '$' | '\' | "${tick}")
                return 1
                ;;
        esac
    done
    return 0
}

reset_config() {
    CONFIG_ERRORS=()
}

log_config_error() {
    CONFIG_ERRORS+=("$1")
}

emit_config() {
    local e
    if [[ ${#CONFIG_ERRORS[@]} -eq 0 ]]; then
        return 0
    fi
    # The install frame already prints the result. A raw error would break that frame.
    if [[ "${CHECK_TREE:-}" == "1" ]]; then
        return 1
    fi
    for e in "${CONFIG_ERRORS[@]}"; do
        if [[ "${COMMAND_FRAME:-0}" == "1" ]]; then
            render_step_branch
            if [[ -n "${STEP_PENDING:-}" ]]; then
                show_command_line "├── ${STEP_PENDING}"
            fi
            STEP_PENDING="$(render_step_note fault "$(get_text configure.error "${e}")")"
        else
            printf '%s\n' "$(get_text configure.error "${e}")" >&2
        fi
    done
    return 1
}

# Only 0 and 1 are accepted.
read_mail_alerts_value() {
    local value="${MAIL_ALERTS:-0}"
    [[ "${value}" =~ ^[01]$ ]] || return 1
    printf '%s\n' "${value}"
}

# Replaces the MAIL_ALERTS line in an existing global.conf.
# The other lines stay. A missing line is inserted before the secrets.conf source.
render_mail_alerts() {
    local dest="$1"
    local value="$2"
    local line=""
    local found=0
    local -a body=()
    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${line}" == MAIL_ALERTS=* ]]; then
            body+=("MAIL_ALERTS=${value}")
            found=1
            continue
        fi
        if [[ "${found}" -eq 0 && "${line}" == 'if [[ -n "${INSTALL_DIRECTORY:-}"'* ]]; then
            body+=("MAIL_ALERTS=${value}")
            body+=("")
            found=1
        fi
        body+=("${line}")
    done <"${dest}"
    if [[ "${found}" -eq 0 ]]; then
        body+=("MAIL_ALERTS=${value}")
    fi
    printf '%s\n' "${body[@]}"
}

write_mail_alerts() {
    local dest="$1"
    local value=""
    local tmp=""
    value="$(read_mail_alerts_value)" || return 1
    [[ -f "${dest}" ]] || return 1
    tmp="$(mktemp)"
    render_mail_alerts "${dest}" "${value}" >"${tmp}"
    cat "${tmp}" >"${dest}"
    rm -f "${tmp}"
}

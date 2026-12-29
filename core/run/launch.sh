#!/usr/bin/env bash
# =============================================================================
# File       : core/run/launch.sh
# Updated at : 2026-12-26
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Dispatch a product command to the matching script.
# -----------------------------------------------------------------------------


# Sources the first log engine that exists.
source_launch_log() {
    local root="$1"
    local launch_here="" launch_candidate=""
    launch_here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    for launch_candidate in \
        "${launch_here}/../log/log.sh" \
        "${root}/core/log/log.sh" \
        "${root}/core/log/log.sh"; do
        if [[ -n "${launch_candidate}" && -f "${launch_candidate}" ]]; then
            # shellcheck disable=SC1090
            source "${launch_candidate}"
            return 0
        fi
    done
    return 0
}

load_launch_text() {
    local root="$1"
    # These scripts print their own protocol. The phrase catalog is not part of it.
    if [[ "${LILTRESS_QUIET:-}" == "1" ]]; then
        return 0
    fi
    case "${2:-} ${3:-}" in
        "maintain target" | "maintain alert" | "vpn list") return 0 ;;
    esac
    if [[ -z "${PRODUCT_ROOT:-}" ]]; then
        PRODUCT_ROOT="${root}"
        export PRODUCT_ROOT
    fi
    if ! declare -F get_text >/dev/null 2>&1; then
        source_launch_log "${root}"
    fi
    if declare -F read_language_file >/dev/null 2>&1 \
        && [[ -f "${root}/config/global.conf" ]]; then
        read_language_file "${root}/config/global.conf"
    elif declare -F load_text >/dev/null 2>&1; then
        load_text "${LANGUAGE:-en}"
    fi
}

run_launch_unknown() {
    local root="$1"
    local name="$2"
    if declare -F begin_command_frame >/dev/null 2>&1; then
        begin_command_frame "help" "liltress"
    fi
    if [[ "${COMMAND_FRAME:-0}" == "1" ]]; then
        record_bash_note fault "$(get_text launch.unknown-command "${name}")"
        show_command_line "$(get_text launch.usage-liltress-help "${root}")"
        finish_command_frame
        exit 2
    fi
    printf '%s\n' "$(get_text launch.unknown-command "${name}")" >&2
    printf '%s\n' "$(get_text launch.usage-liltress-help "${root}")" >&2
    exit 2
}

run_launch_exec() {
    local root="$1"
    local path="$2"
    shift 2
    if [[ ! -f "${path}" ]]; then
        run_launch_unknown "${root}" "${path}"
    fi
    exec bash "${path}" "$@"
}

run_launch_product() {
    local root="$1"
    if [[ -f "${root}/script/verify/workstation.sh" ]]; then
        printf '%s\n' workstation
    elif [[ -f "${root}/script/verify/matrix.sh" ]]; then
        printf '%s\n' server
    else
        printf '%s\n' unknown
    fi
}

# These tools print their own lines. The frame stays around that output.
run_launch_install_tool() {
    local sub="$1"
    local repo="$2"
    shift 2
    case "${sub}" in
        apt-update)
            begin_command_frame "install" "apt-get"
            apt-get update
            ;;
        apt-packages)
            begin_command_frame "install" "apt-get"
            apt-get install -y ca-certificates curl git swaks tar
            ;;
        clone)
            begin_command_frame "install" "git"
            git clone "${repo}" "$@"
            ;;
    esac
    exit "$?"
}

run_launch_install() {
    local root="$1"
    shift
    local sub="${1:-}"
    local url="" repo=""
    shift || true
    case "$(run_launch_product "${root}")" in
        workstation)
            url="https://raw.githubusercontent.com/palarchsys/liltress-workstation/main/script/install.sh"
            repo="https://github.com/palarchsys/liltress-workstation"
            ;;
        server)
            url="https://raw.githubusercontent.com/palarchsys/liltress-server/main/script/install.sh"
            repo="https://github.com/palarchsys/liltress-server"
            ;;
        *)
            run_launch_unknown "${root}" "install"
            ;;
    esac
    case "${sub}" in
        apt-update | apt-packages | clone)
            run_launch_install_tool "${sub}" "${repo}" "$@"
            ;;
        remote)
            curl -fsSL "${url}" | bash
            exit "$?"
            ;;
        *)
            run_launch_unknown "${root}" "install ${sub}"
            ;;
    esac
}

run_launch_verify() {
    local root="$1"
    shift
    local sub="${1:-}"
    local profile=""
    shift || true
    case "${sub}" in
        alerts)
            run_launch_exec "${root}" "${root}/script/verify/alerts.sh" "$@"
            ;;
        workstation)
            run_launch_exec "${root}" "${root}/script/verify/workstation.sh" BASH "${root}"
            ;;
        boot-check)
            run_launch_exec "${root}" "${root}/script/boot-check.sh" "$@"
            ;;
        boot)
            run_launch_exec "${root}" "${root}/script/verify/boot.sh" "$@"
            ;;
        chkrootkit)
            run_launch_exec "${root}" "${root}/script/verify/chkrootkit-false-positive.sh" "$@"
            ;;
        matrix | livekit | wireguard)
            profile="$(printf '%s' "${sub}" | tr '[:lower:]' '[:upper:]')"
            run_launch_exec "${root}" "${root}/script/verify/${sub}.sh" "${root}" "${profile}"
            ;;
        posture)
            run_launch_exec "${root}" "${root}/script/verify/posture.sh" "${root}" "$@"
            ;;
        *)
            run_launch_unknown "${root}" "verify ${sub}"
            ;;
    esac
}

# Workstation refresh-db wins. The server rebuilds with init-db.
run_launch_maintain_aide() {
    local root="$1"
    shift
    if [[ -f "${root}/service/aide/refresh-db.sh" ]]; then
        run_launch_exec "${root}" "${root}/service/aide/refresh-db.sh" "$@"
    fi
    REBUILD_BASE=1 run_launch_exec "${root}" "${root}/service/aide/init-db.sh" BASH "${root}"
}

# Known scan tools replace this process. An unknown name returns 1.
run_launch_maintain_scan() {
    local root="$1"
    local sub="$2"
    shift 2
    case "${sub}" in
        aide)
            run_launch_maintain_aide "${root}" "$@"
            ;;
        rkhunter)
            run_launch_exec "${root}" "${root}/service/rkhunter/refresh-db.sh" "$@"
            ;;
        chkrootkit)
            run_launch_exec "${root}" "${root}/service/chkrootkit/ignore-log.sh" "$@"
            ;;
        debsums)
            run_launch_exec "${root}" "${root}/service/debsums/ignore-log.sh" "$@"
            ;;
        scan-skip)
            run_launch_exec "${root}" "${root}/script/maintain/scan-skip.sh" "$@"
            ;;
        target)
            if [[ ! -f "${root}/script/maintain/targets.sh" ]]; then
                return 1
            fi
            run_launch_exec "${root}" "${root}/script/maintain/targets.sh" "$@"
            ;;
        alert)
            if [[ ! -f "${root}/script/maintain/alerts.sh" ]]; then
                return 1
            fi
            run_launch_exec "${root}" "${root}/script/maintain/alerts.sh" "$@"
            ;;
        fingerprint) run_launch_exec "${root}" "${root}/script/maintain/fingerprint.sh" "$@" ;;
        usbguard) run_launch_exec "${root}" "${root}/script/maintain/usbguard.sh" "$@" ;;
        *)
            return 1
            ;;
    esac
}

# Host tools replace this process. An unknown name returns 1.
run_launch_maintain_host() {
    local root="$1"
    local sub="$2"
    shift 2
    case "${sub}" in
        mirrors)
            run_launch_exec "${root}" "${root}/service/cron/watchdogs/record-mirrors.sh" "$@"
            ;;
        web)
            run_launch_exec "${root}" "${root}/docker/web/update.sh" "$@"
            ;;
        recover-pam)
            run_launch_exec "${root}" "${root}/system/recover-pam.sh" "$@"
            ;;
        restore)
            run_launch_exec "${root}" "${root}/core/quarantine/restore.sh" "$@"
            ;;
        mail)
            run_launch_exec "${root}" "${root}/core/mail/mail-test.sh" "$@"
            ;;
        update)
            run_launch_exec "${root}" "${root}/script/maintain/version-update.sh" "$@"
            ;;
        ssh-close)
            if [[ ! -f "${root}/script/ssh-close.sh" ]]; then
                return 1
            fi
            run_launch_exec "${root}" "${root}/script/ssh-close.sh" "$@"
            ;;
        *)
            return 1
            ;;
    esac
}

run_launch_maintain() {
    local root="$1"
    shift
    local sub="${1:-}"
    shift || true
    # A bare list is a table. The phrase catalog is not part of it.
    if [[ "${sub}" == "target" && "${1:-}" == "list" && -z "${2:-}" && -f "${root}/python/scan/targets.py" ]]; then
        exec python3 "${root}/python/scan/targets.py" list "${root}/config/security_target/entries.json" "" "${root}/config/security_target/base.json"
    fi
    run_launch_maintain_scan "${root}" "${sub}" "$@" && return 0
    run_launch_maintain_host "${root}" "${sub}" "$@" && return 0
    run_launch_unknown "${root}" "maintain ${sub}"
}

run_launch_watchdog() {
    local root="$1"
    local name="${2:-}"
    local script=""
    shift 2 || true
    if [[ ! "${name}" =~ ^[A-Za-z0-9._-]+$ ]]; then
        run_launch_unknown "${root}" "${name}"
    fi
    case "${name}" in
        chain) script="chain-periodic.sh" ;;
        aide | rkhunter | chkrootkit | clamav | debsums | auditd) script="scan-${name}.sh" ;;
        *) script="${name}.sh" ;;
    esac
    run_launch_exec "${root}" "${root}/service/cron/watchdogs/${script}" "$@"
}

# Root stays. Another account is sent through sudo, except help and a repository clone.
require_launch_root() {
    local root="$1"
    local cmd="$2"
    shift 2
    [[ "${EUID}" -eq 0 ]] && return 0
    # The elevated command must see the same quiet switch. sudo drops the variable.
    local quiet=()
    if [[ "${LILTRESS_QUIET:-}" == "1" ]]; then
        quiet=(--quiet)
    fi
    case "${cmd}" in
        help | -h | --help) return 0 ;;
        install)
            if [[ "${1:-}" != "clone" ]]; then
                exec sudo -- "${root}/liltress" ${quiet[@]+"${quiet[@]}"} "${cmd}" "$@"
            fi
            return 0
            ;;
        *)
            exec sudo -- "${root}/liltress" ${quiet[@]+"${quiet[@]}"} "${cmd}" "$@"
            ;;
    esac
}

# The frame keeps every help line, including a long one.
show_launch_help_frame() {
    local usage="$1"
    local extra="$2"
    local line=""
    while IFS= read -r line || [[ -n "${line}" ]]; do
        show_command_line "├── ${line}"
    done <<<"${usage}"
    [[ -n "${extra}" ]] || return 0
    show_command_line "├──"
    while IFS= read -r line || [[ -n "${line}" ]]; do
        show_command_line "├── ${line}"
    done <<<"${extra}"
}

# extra stays visible to the caller.
show_launch_help() {
    local root="$1"
    local usage=""
    usage="$(get_text launch.usage "${root}")"
    extra=""
    if [[ -f "${root}/script/verify/workstation.sh" ]]; then
        extra="$(get_text launch.usage.extra.workstation)"
        if [[ "${extra}" == "launch.usage.extra.workstation" ]]; then
            extra=""
        fi
    elif [[ -f "${root}/script/verify/matrix.sh" ]]; then
        extra="$(get_text launch.usage.extra.server)"
        if [[ "${extra}" == "launch.usage.extra.server" ]]; then
            extra=""
        fi
    fi
    if declare -F begin_command_frame >/dev/null 2>&1; then
        begin_command_frame "help" "liltress"
    fi
    if [[ "${COMMAND_FRAME:-0}" == "1" ]]; then
        render_step_branch
        show_launch_help_frame "${usage}" "${extra}"
        record_bash_note success "$(get_text log.help-shown)"
        return 0
    fi
    printf '%s\n' "${usage}"
    if [[ -n "${extra}" ]]; then
        printf '\n%s\n' "${extra}"
    fi
}

# Known script names replace this process. The caller owns launch_known.
run_launch_script() {
    local root="$1"
    local cmd="$2"
    shift 2
    launch_known=0
    case "${cmd}" in
        configure)
            launch_known=1
            exec bash "${root}/script/configure.sh" "$@"
            ;;
        check)
            launch_known=1
            exec bash "${root}/script/configure.sh" --check "$@"
            ;;
        run)
            launch_known=1
            exec bash "${root}/script/run.sh" "$@"
            ;;
        lynis)
            launch_known=1
            exec bash "${root}/core/run/lynis.sh" "${root}" "$@"
            ;;
        logs)
            launch_known=1
            exec bash "${root}/script/host/log-collect.sh" "$@"
            ;;
    esac
    return 0
}

# The panel asks for no phrases. The switch is not a command name.
take_quiet_argument() {
    [[ "${1:-}" == "--quiet" ]] || return 1
    export LILTRESS_QUIET=1
}

# Listings read by the panel keep their raw lines.
check_launch_protocol() {
    local cmd="$1"
    local sub="${2:-}"
    local arg="${3:-}"
    [[ "${LILTRESS_QUIET:-}" == "1" ]] && return 0
    case "${cmd} ${sub} ${arg}" in
        "maintain target list" | "maintain alert "*) return 0 ;;
        "vpn list "*) return 0 ;;
    esac
    [[ "${cmd}" == "vpn" && "${sub}" == "list" ]] && return 0
    [[ "${cmd}" == "maintain" && "${sub}" == "alert" ]] && return 0
    return 1
}

# configure, run, and update already draw the installer frame.
set_launch_frame() {
    local root="$1"
    local cmd="$2"
    local sub="${3:-}"
    local arg="${4:-}"
    LILTRESS_FRAME=0
    LILTRESS_COMMAND="${cmd}"
    LILTRESS_LABEL="${sub:-${cmd}}"
    if check_launch_protocol "${cmd}" "${sub}" "${arg}"; then
        export LILTRESS_FRAME LILTRESS_COMMAND LILTRESS_LABEL
        return 0
    fi
    LILTRESS_COMMAND="$(get_command_word "${cmd}")"
    LILTRESS_LABEL="$(get_command_label "${cmd}" "${sub}")"
    case "${cmd}" in
        configure | run) ;;
        maintain)
            [[ "${sub}" == "update" ]] || LILTRESS_FRAME=1
            ;;
        install)
            [[ "${sub}" == "remote" ]] || LILTRESS_FRAME=1
            ;;
        *)
            LILTRESS_FRAME=1
            ;;
    esac
    export LILTRESS_FRAME LILTRESS_COMMAND LILTRESS_LABEL
    PRODUCT_ROOT="${root}"
    export PRODUCT_ROOT
}

# The first verbs already left through run_launch_script.
run_launch_rest() {
    local root="$1"
    local cmd="$2"
    shift 2
    case "${cmd}" in
        vpn)
            if [[ -f "${root}/service/vpn/cli.sh" ]]; then
                exec bash "${root}/service/vpn/cli.sh" "$@"
            fi
            run_launch_unknown "${root}" "${cmd}"
            ;;
        verify)
            run_launch_verify "${root}" "$@"
            ;;
        maintain)
            run_launch_maintain "${root}" "$@"
            ;;
        timer | cron)
            run_launch_watchdog "${root}" "$@"
            ;;
        install)
            run_launch_install "${root}" "$@"
            ;;
        help | -h | --help)
            show_launch_help "${root}"
            ;;
        *)
            run_launch_unknown "${root}" "${cmd}"
            ;;
    esac
}

run_launch() {
    local root="$1"
    shift
    take_quiet_argument "${1:-}" && shift
    local cmd="${1:-help}"
    local launch_known=0
    shift || true
    require_launch_root "${root}" "${cmd}" "$@"
    load_launch_text "${root}" "${cmd}" "${1:-}"
    set_launch_frame "${root}" "${cmd}" "${1:-}" "${2:-}"
    run_launch_script "${root}" "${cmd}" "$@"
    if [[ "${launch_known}" -eq 1 ]]; then
        return 0
    fi
    run_launch_rest "${root}" "${cmd}" "$@"
}

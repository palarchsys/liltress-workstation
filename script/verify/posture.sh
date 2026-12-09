#!/usr/bin/env bash
# =============================================================================
# File       : script/verify/posture.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run the workstation posture report.
# Note       : Read-only. The report file is the only output.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
load_posture_root() {
    local root="$1"
    # lib.sh adopts PRODUCT_ROOT when the variable is already set.
    export PRODUCT_ROOT="${root}"
    export INSTALL_DIRECTORY="${root}"
    export INSTALL_WATCHER="BASH"
    source "${root}/core/boot/lib.sh"
    if [[ -f "${root}/config/global.conf" ]]; then
        source "${root}/config/global.conf"
    fi
    require_root
}

source_posture_checks() {
    local root="$1"
    source "${root}/core/check/posture-report.sh"
    source "${root}/core/check/posture-network.sh"
    source "${root}/core/check/posture-apparmor.sh"
    source "${root}/core/check/posture-chain.sh"
    source "${root}/core/check/posture-ssh.sh"
    source "${root}/core/check/posture-account.sh"
    source "${root}/core/check/posture-kernel.sh"
    source "${root}/core/check/posture-integrity.sh"
    source "${root}/core/check/posture-scanner.sh"
    source "${root}/core/check/posture-usb.sh"
    source "${root}/core/check/posture-mail.sh"
    source "${root}/core/check/posture-package.sh"
    source "${root}/core/check/posture-panel.sh"
    source "${root}/script/verify/posture-vpn.sh"
}

run_posture_all() {
    run_posture_network
    run_posture_apparmor
    run_posture_chain
    run_posture_ssh
    run_posture_account
    run_posture_kernel
    run_posture_integrity
    run_posture_scanner
    run_posture_usb
    run_posture_mail
    run_posture_package
    run_posture_panel
    run_posture_vpn
}

run_posture() {
    local domain="$1"
    if [[ -z "${domain}" || "${domain}" == "all" ]]; then
        run_posture_all
        return
    fi
    case "${domain}" in
        network) run_posture_network ;;
        apparmor) run_posture_apparmor ;;
        chain) run_posture_chain ;;
        ssh) run_posture_ssh ;;
        account) run_posture_account ;;
        kernel) run_posture_kernel ;;
        integrity) run_posture_integrity ;;
        scanner) run_posture_scanner ;;
        usb) run_posture_usb ;;
        mail) run_posture_mail ;;
        package) run_posture_package ;;
        panel) run_posture_panel ;;
        vpn) run_posture_vpn ;;
        *)
            printf '%s\n' "$(get_text posture.unknown "${domain}")" >&2
            exit 2
            ;;
    esac
}

run_posture_main() {
    local root="$1"
    local domain="${2:-}"
    load_posture_root "${root}"
    source_posture_checks "${root}"
    open_posture_report
    run_posture "${domain}"
    close_posture_report
    if [[ "${POSTURE_FAIL}" -gt 0 ]]; then
        exit 1
    fi
}

set -euo pipefail
run_posture_main "$@"

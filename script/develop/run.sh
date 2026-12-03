#!/usr/bin/env bash
# =============================================================================
# File       : script/develop/run.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Launch every suite and keep the summary.
# -----------------------------------------------------------------------------


set -euo pipefail

T_TEST_DIRECTORY="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
T_ROOT="${T_TEST_DIRECTORY}"
while [[ -n "${T_ROOT}" && "${T_ROOT}" != "/" ]]; do
    if [[ -f "${T_ROOT}/config/global.conf" ]]; then
        break
    fi
    T_ROOT="$(dirname -- "${T_ROOT}")"
done
if [[ ! -f "${T_ROOT}/config/global.conf" ]]; then
    printf 'config/global.conf introuvable depuis %s\n' "${T_TEST_DIRECTORY}" >&2
    exit 1
fi

PROFILE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            PROFILE="${2:-}"
            if [[ -z "${PROFILE}" ]]; then
                echo "Missing value for --profile" >&2
                exit 2
            fi
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [--profile MATRIX|LIVEKIT|WIREGUARD|ALL|WORKSTATION]"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 2
            ;;
    esac
done

if [[ -z "${PROFILE}" ]]; then
    if [[ -f "${T_ROOT}/config/global.conf" ]] && grep -qE '^(SERVER_TYPE="WORKSTATION"|PROJECT_SLUG="liltress-workstation")$' "${T_ROOT}/config/global.conf"; then
        PROFILE="WORKSTATION"
    else
        PROFILE="ALL"
    fi
fi

case "${PROFILE}" in
    MATRIX|LIVEKIT|WIREGUARD|ALL|WORKSTATION) ;;
    *)
        echo "Invalid --profile: ${PROFILE}" >&2
        exit 2
        ;;
esac

product_ws=0
if [[ -f "${T_ROOT}/config/global.conf" ]] && grep -qE '^(SERVER_TYPE="WORKSTATION"|PROJECT_SLUG="liltress-workstation")$' "${T_ROOT}/config/global.conf"; then
    product_ws=1
fi
if [[ "${product_ws}" -eq 1 && "${PROFILE}" != "WORKSTATION" ]]; then
    echo "Profil ${PROFILE} refusé pour le poste." >&2
    exit 2
fi
if [[ "${product_ws}" -eq 0 && "${PROFILE}" == "WORKSTATION" ]]; then
    echo "Profil WORKSTATION refusé pour le serveur." >&2
    exit 2
fi

if [[ -f "${T_ROOT}/core/check/test-harness.sh" ]]; then
    # shellcheck disable=SC1091
    source "${T_ROOT}/core/check/test-harness.sh"
elif [[ -f "${T_ROOT}/../share/core/check/test-harness.sh" ]]; then
    # shellcheck disable=SC1091
    source "${T_ROOT}/../share/core/check/test-harness.sh"
else
    printf 'test-harness.sh introuvable depuis %s\n' "${T_ROOT}" >&2
    exit 1
fi

if [[ -f "${T_TEST_DIRECTORY}/lib.sh" ]]; then
    # shellcheck disable=SC1091
    source "${T_TEST_DIRECTORY}/lib.sh"
fi

if [[ -x "${T_ROOT}/script/maintain/render-exclusions.sh" ]]; then
    bash "${T_ROOT}/script/maintain/render-exclusions.sh"
fi

t_begin
t_run_suite
t_finish

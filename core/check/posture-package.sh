#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-package.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the Ubuntu floor, the Pro token presence, and an existing Lynis score.
# Note       : Read-only.
# Note       : Lynis is not launched.
# Note       : The token is not printed.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# The image release is read here so a logging helper is not required.
read_posture_version_id() {
    local version_id=""

    if [[ ! -r /etc/os-release ]]; then
        printf '\n'
        return 0
    fi
    version_id="$(
        # shellcheck disable=SC1091
        . /etc/os-release
        printf '%s\n' "${VERSION_ID:-}"
    )"
    printf '%s\n' "${version_id}"
}

# Interim releases start at 26.10. An April minor is the long-term release.
check_posture_workstation_release() {
    local major="$1"
    local minor="$2"

    if [[ "${minor}" -eq 4 ]]; then
        return 0
    fi
    if [[ "${major}" -gt 26 ]]; then
        return 0
    fi
    [[ "${major}" -eq 26 && "${minor}" -ge 10 ]]
}

# Older than 26.04 fails both products. The server keeps the April minor.
check_posture_version_floor() {
    local major="$1"
    local minor="$2"

    if [[ "${major}" -lt 26 ]]; then
        return 1
    fi
    if [[ "${major}" -eq 26 && "${minor}" -lt 4 ]]; then
        return 1
    fi
    if check_workstation; then
        check_posture_workstation_release "${major}" "${minor}"
        return
    fi
    [[ "${minor}" -eq 4 ]]
}

# A release that cannot be parsed stays a failure and keeps the raw text.
check_posture_ubuntu_floor() {
    local version_id=""
    local major=0
    local minor=0
    local status="fail"
    local result_text="absent"

    version_id="$(read_posture_version_id)"
    if [[ -n "${version_id}" ]]; then
        result_text="${version_id}"
    fi
    if [[ "${version_id}" =~ ^([0-9]+)\.([0-9]+) ]]; then
        major=$((10#${BASH_REMATCH[1]}))
        minor=$((10#${BASH_REMATCH[2]}))
        if check_posture_version_floor "${major}" "${minor}"; then
            status="pass"
        fi
    fi
    write_posture_case \
        "ubuntu-floor" \
        "posture.why.ubuntu-floor" \
        "posture.how.ubuntu-floor" \
        "${result_text}" \
        "${status}" \
        "posture.fix.ubuntu-floor"
}

# Presence is enough. The secret value stays out of the report.
check_posture_pro_token() {
    local config_root=""
    local secrets_file=""
    local status="fail"
    local result_text="absent"

    config_root="${CONFIG_BASE_DIRECTORY:-${PRODUCT_ROOT:-}}"
    secrets_file="${config_root}/config/secrets.conf"
    if [[ -f "${secrets_file}" ]] && grep -q -e '^UBUNTU_PRO_TOKEN=.' -- "${secrets_file}"; then
        status="pass"
        result_text="present"
    fi
    write_posture_case \
        "pro-token" \
        "posture.why.pro-token" \
        "posture.how.pro-token" \
        "${result_text}" \
        "${status}" \
        "posture.fix.pro-token"
}

# Lynis keeps reports in its log directory and under the product journal.
collect_posture_lynis_roots() {
    local product_log="${PRODUCT_ROOT:-}/log"

    if [[ -d /var/log/lynis ]]; then
        printf '%s\n' "/var/log/lynis"
    fi
    if [[ -n "${PRODUCT_ROOT:-}" && -d "${product_log}" ]]; then
        printf '%s\n' "${product_log}"
    fi
}

# Only a line that already contains the index is a saved score.
read_posture_lynis_line() {
    local report="$1"

    if [[ ! -f "${report}" ]]; then
        return 0
    fi
    grep -E -m 1 -I \
        'hardening_index=[0-9]+|Hardening index[[:space:]]*[:=][[:space:]]*[0-9]+' \
        "${report}" 2>/dev/null || true
}

# The newest saved report wins. A missing report is left empty.
locate_posture_lynis_report() {
    local search_roots=()
    local candidate=""
    local newest=""
    local newest_stamp=0
    local stamp=0

    mapfile -t search_roots < <(collect_posture_lynis_roots)
    if [[ "${#search_roots[@]}" -eq 0 ]]; then
        return 0
    fi
    while IFS= read -r -d '' candidate; do
        if [[ -z "$(read_posture_lynis_line "${candidate}")" ]]; then
            continue
        fi
        stamp="$(stat -c '%Y' "${candidate}" 2>/dev/null || printf '0')"
        if [[ "${stamp}" -gt "${newest_stamp}" ]]; then
            newest_stamp="${stamp}"
            newest="${candidate}"
        fi
    done < <(find "${search_roots[@]}" -type f -print0 2>/dev/null)
    printf '%s\n' "${newest}"
}

# No audit is launched. The number is copied from the newest saved line.
read_posture_lynis_score() {
    local report=""
    local line=""

    report="$(locate_posture_lynis_report)"
    if [[ -z "${report}" ]]; then
        return 0
    fi
    line="$(read_posture_lynis_line "${report}")"
    printf '%s\n' "${line}" | grep -o -E '[0-9]+' | head -n 1
}

# The configured floor wins. An empty floor follows the product default.
get_posture_lynis_floor() {
    local floor="${LYNIS_MIN_SCORE:-}"

    if [[ "${floor}" =~ ^[0-9]+$ ]]; then
        printf '%s\n' "${floor}"
        return 0
    fi
    if check_workstation; then
        printf '%s\n' "80"
        return 0
    fi
    printf '%s\n' "90"
}

# A missing report passes. A stored score must meet the floor.
check_posture_lynis_score() {
    local score=""
    local floor=""
    local status="pass"
    local result_text="absent"

    score="$(read_posture_lynis_score)"
    if [[ "${score}" =~ ^[0-9]+$ ]]; then
        floor="$(get_posture_lynis_floor)"
        result_text="${score}"
        status="fail"
        if [[ "${score}" -ge "${floor}" ]]; then
            status="pass"
        fi
    fi
    write_posture_case \
        "lynis-score" \
        "posture.why.lynis-score" \
        "posture.how.lynis-score" \
        "${result_text}" \
        "${status}" \
        "posture.fix.lynis-score"
}

# Ubuntu, the Pro token, then the saved Lynis score.
run_posture_package() {
    check_posture_ubuntu_floor
    check_posture_pro_token
    check_posture_lynis_score
}

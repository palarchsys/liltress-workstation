#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-report.sh
# Updated at : 2026-12-05
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Write the four-part posture report.
# Note       : Read-only. The report file is the only output.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# Phrases come from the sibling catalog when the caller has not loaded it.
if ! declare -F get_text >/dev/null 2>&1; then
    report_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    # shellcheck disable=SC1091
    source "${report_directory}/../text/text.sh"
    unset report_directory
fi

# The result block stays one line, and a long command trace stays short.
clean_posture_result() {
    local raw_text="$1"
    local flat_text=""
    flat_text="${raw_text//$'\r\n'/ }"
    flat_text="${flat_text//$'\n'/ }"
    flat_text="${flat_text//$'\r'/ }"
    printf '%s\n' "${flat_text:0:240}"
}

# The file name carries the product so workstation and server logs stay apart.
build_posture_path() {
    local product_root=""
    local product_kind="server"
    local time_stamp=""
    product_root="${PRODUCT_ROOT:-.}"
    if declare -F check_workstation >/dev/null 2>&1; then
        if check_workstation; then
            product_kind="workstation"
        fi
    fi
    time_stamp="$(date +%Y%m%d-%H%M%S)"
    printf '%s/log/posture/posture-%s-%s\n' "${product_root}" "${time_stamp}" "${product_kind}"
}

# Each heading stands alone so the four parts stay easy to read.
append_posture_case() {
    local case_id="$1"
    local why_heading="$2"
    local why_text="$3"
    local test_heading="$4"
    local how_text="$5"
    local result_heading="$6"
    local result_text="$7"
    local conclusion_heading="$8"
    local conclusion_text="$9"
    printf '%s\n\n%s\n%s\n\n%s\n%s\n\n%s\n%s\n\n%s\n%s\n' \
        "## ${case_id}" \
        "${why_heading}" \
        "${why_text}" \
        "${test_heading}" \
        "${how_text}" \
        "${result_heading}" \
        "${result_text}" \
        "${conclusion_heading}" \
        "${conclusion_text}" \
        >>"${POSTURE_REPORT}"
}

# A second call starts a new bilan and resets both counters.
open_posture_report() {
    local report_parent=""
    POSTURE_PASS=0
    POSTURE_FAIL=0
    export POSTURE_PASS POSTURE_FAIL
    if [[ -z "${POSTURE_REPORT:-}" ]]; then
        POSTURE_REPORT="$(build_posture_path)"
    fi
    report_parent="$(dirname -- "${POSTURE_REPORT}")"
    mkdir -p -- "${report_parent}"
    printf '%s\n\n' "# Bilan" >"${POSTURE_REPORT}"
}

# Any status other than pass is a failure and takes the fix sentence.
write_posture_case() {
    local case_id="$1"
    local why_key="$2"
    local how_key="$3"
    local result_text="$4"
    local status_text="$5"
    local fix_key="$6"
    local why_text=""
    local how_text=""
    local fix_text=""
    local conclusion_text=""
    result_text="$(clean_posture_result "${result_text}")"
    why_text="$(get_text "${why_key}")"
    how_text="$(get_text "${how_key}")"
    if [[ "${status_text}" == "pass" ]]; then
        conclusion_text="$(get_text "posture.conclusion.pass")"
        POSTURE_PASS=$((POSTURE_PASS + 1))
    else
        fix_text="$(get_text "${fix_key}")"
        conclusion_text="$(get_text "posture.conclusion.fail" "${result_text}" "${fix_text}")"
        POSTURE_FAIL=$((POSTURE_FAIL + 1))
    fi
    append_posture_case "${case_id}" "$(get_text "posture.heading.why")" "${why_text}" \
        "$(get_text "posture.heading.test")" "${how_text}" \
        "$(get_text "posture.heading.result")" "${result_text}" \
        "$(get_text "posture.heading.conclusion")" "${conclusion_text}"
}

# The path is the only line the caller needs.
close_posture_report() {
    printf '%s\n' "${POSTURE_REPORT}"
}

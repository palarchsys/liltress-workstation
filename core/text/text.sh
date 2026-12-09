#!/usr/bin/env bash
# =============================================================================
# File       : core/text/text.sh
# Updated at : 2026-12-09
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Load catalog phrases and fill numbered placeholders.
# Note       : A placeholder keeps its whole number, so {10} is not {1}. The value is inserted as text.
# -----------------------------------------------------------------------------


check_language() {
    case "${1:-}" in
        en | fr | de | es) return 0 ;;
        *) return 1 ;;
    esac
}

# The caller owns text_base.
take_text_base() {
    if declare -F get_product_base >/dev/null 2>&1; then
        text_base="$(get_product_base)"
        return 0
    fi
    if [[ -n "${BASE:-}" ]]; then
        text_base="${BASE}"
        return 0
    fi
    if [[ -n "${CONFIG_BASE_DIRECTORY:-}" ]]; then
        text_base="${CONFIG_BASE_DIRECTORY}"
        return 0
    fi
    text_base="/opt/liltress"
}

# An empty or missing path is skipped. The canonical directory is printed.
read_text_candidate() {
    local candidate="$1"
    local resolved=""
    [[ -n "${candidate}" && -d "${candidate}" ]] || return 1
    resolved="$(cd -- "${candidate}" && pwd -P)" || return 1
    printf '%s\n' "${resolved}"
}

collect_text_directories() {
    local -n directory_dest="$2"
    local lang="$1"
    local text_here="" text_product="" text_base="" candidate="" resolved="" seen="|"
    text_here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    text_product="${PRODUCT_ROOT:-}"
    if [[ -z "${text_product}" ]]; then
        text_product="$(cd -- "${text_here}/../.." && pwd)"
    fi
    take_text_base
    directory_dest=()
    local -a text_candidates=(
        "$(cd -- "${text_here}/../.." && pwd)/locale/${lang}"
        "${text_product}/locale/${lang}"
        "${INSTALL_DIRECTORY:-}/locale/${lang}"
        "${text_base}/locale/${lang}"
        "${text_base}/locale/${lang}"
        "${INSTALL_DIRECTORY:-}/locale/${lang}"
    )
    if [[ -n "${TEXT_DIR:-}" ]]; then
        text_candidates+=("${TEXT_DIR}/${lang}")
    fi
    for candidate in "${text_candidates[@]}"; do
        resolved="$(read_text_candidate "${candidate}")" || continue
        [[ "${seen}" == *"|${resolved}|"* ]] && continue
        seen+="${resolved}|"
        directory_dest+=("${resolved}")
    done
}

# The caller owns stripped. Trailing line breaks are removed here.
strip_text_newlines() {
    stripped="$1"
    while [[ "${stripped}" == *$'\n' ]]; do
        stripped="${stripped%$'\n'}"
    done
}

# A phrase file is data. The same blocks are read without a shell test on every line.
read_text_file() {
    local file="$1"
    local -n text_dest="$2"
    local key="" value="" packed=""
    packed="$(mktemp)"
    awk '
        function flush() {
            if (!open) {
                return
            }
            sub(/\n+$/, "", value)
            printf "%s%c%s%c", key, 0, value, 0
        }
        $0 ~ /^\[([a-z][a-z0-9-]*(\.[a-z0-9-]+)+|LABEL_[A-Z][A-Z0-9]*(_[A-Z0-9]+)*)\]$/ {
            flush()
            key = substr($0, 2, length($0) - 2)
            value = ""
            open = 1
            next
        }
        {
            if (open) {
                value = value $0 "\n"
            }
        }
        END { flush() }
    ' "${file}" >"${packed}"
    while IFS= read -r -d '' key && IFS= read -r -d '' value; do
        text_dest["${key}"]="${value}"
    done <"${packed}"
    rm -f "${packed}"
}

# A catalog already loaded is left as it is.
skip_text_reload() {
    [[ "${TEXT_LANGUAGE:-}" == "${lang}" && "${TEXT_READY:-0}" == "1" && "${TEXT_DIR_LOADED:-}" == "${TEXT_DIR:-}" ]] || return 1
    export LANGUAGE
    return 0
}

# Every phrase file in the directory is stored in the named array.
read_text_catalog() {
    local directory="$1"
    local array_name="$2"
    local file=""
    for file in "${directory}"/*.txt; do
        [[ -f "${file}" ]] || continue
        # One named file is enough when the caller already knows which phrases it prints.
        if [[ -n "${TEXT_FILE:-}" && "${file##*/}" != "${TEXT_FILE}" ]]; then
            continue
        fi
        read_text_file "${file}" "${array_name}"
    done
}

# Directory lists are joined with a colon.
record_text_directories() {
    local joined=""
    joined="$(
        IFS=:
        printf '%s' "${english_directories[*]}"
    )"
    TEXT_EN_DIRS="${joined}"
    joined="$(
        IFS=:
        printf '%s' "${selected_directories[*]}"
    )"
    TEXT_LANG_DIRS="${joined}"
}

# English phrases also fill the selected catalog.
copy_english_text() {
    local key=""
    for key in "${!TEXT_ENGLISH[@]}"; do
        TEXT_SELECTED["${key}"]="${TEXT_ENGLISH[${key}]}"
    done
}

# English fills the selected catalog. Another language is read into it.
load_selected_text() {
    local lang="$1"
    shift
    local directory=""
    if [[ "${lang}" == "en" ]]; then
        copy_english_text
        return 0
    fi
    for directory in "$@"; do
        read_text_catalog "${directory}" TEXT_SELECTED
    done
}

load_text() {
    local lang="${1:-${LANGUAGE:-en}}"
    local directory=""
    if ! check_language "${lang}"; then
        lang="en"
    fi
    if [[ -z "${LANGUAGE:-}" ]]; then
        LANGUAGE="en"
    fi
    skip_text_reload && return 0
    declare -gA TEXT_ENGLISH=()
    declare -gA TEXT_SELECTED=()
    local -a english_directories=() selected_directories=()
    collect_text_directories en english_directories
    if [[ "${lang}" == "en" ]]; then
        selected_directories=("${english_directories[@]}")
    else
        collect_text_directories "${lang}" selected_directories
    fi
    for directory in "${english_directories[@]}"; do
        read_text_catalog "${directory}" TEXT_ENGLISH
    done
    load_selected_text "${lang}" "${selected_directories[@]}"
    record_text_directories
    TEXT_LANGUAGE="${lang}"
    TEXT_DIR_LOADED="${TEXT_DIR:-}"
    TEXT_READY=1
    export LANGUAGE TEXT_EN_DIRS TEXT_LANG_DIRS
}

# The value is inserted as text. The catalog is not evaluated.
apply_text() {
    local text="$1"
    shift
    local -a text_args=("$@")
    local text_out="" text_rest="${text}" text_head="" text_num="" text_mark=""
    while [[ "${text_rest}" == *'{'* ]]; do
        text_head="${text_rest%%\{*}"
        text_rest="${text_rest#*\{}"
        text_out+="${text_head}"
        if [[ "${text_rest}" =~ ^([0-9]+)\} ]]; then
            text_num="${BASH_REMATCH[1]}"
            text_mark="${BASH_REMATCH[0]}"
            text_rest="${text_rest#"${text_mark}"}"
            if ((text_num >= 1 && text_num <= ${#text_args[@]})); then
                text_out+="${text_args[$((text_num - 1))]}"
            else
                text_out+="{${text_num}}"
            fi
        else
            text_out+="{"
        fi
    done
    printf '%s' "${text_out}${text_rest}"
}

# A stale catalog is loaded again for this language.
ensure_text_language() {
    local lang="$1"
    if [[ "${TEXT_LANGUAGE:-}" != "${lang}" || "${TEXT_READY:-0}" != "1" || "${TEXT_DIR_LOADED:-}" != "${TEXT_DIR:-}" ]]; then
        load_text "${lang}"
    fi
}

get_text() {
    local key="$1"
    shift
    local lang="${LANGUAGE:-en}" text=""
    if ! check_language "${lang}"; then
        lang="en"
    fi
    ensure_text_language "${lang}"
    if [[ -n "${TEXT_SELECTED[${key}]+x}" ]]; then
        text="${TEXT_SELECTED[${key}]}"
    elif [[ -n "${TEXT_ENGLISH[${key}]+x}" ]]; then
        text="${TEXT_ENGLISH[${key}]}"
    else
        printf '%s' "${key}"
        return 0
    fi
    if [[ "$#" -eq 0 ]]; then
        printf '%s' "${text}"
        return 0
    fi
    apply_text "${text}" "$@"
}

# The caller owns found. A later block with the same key replaces it.
read_text_key_file() {
    local file="$1" key="$2"
    local line="" current="" value=""
    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${line}" =~ ^\[([a-z][a-z0-9-]*(\.[a-z0-9-]+)+|LABEL_[A-Z][A-Z0-9]*(_[A-Z0-9]+)*)\]$ ]]; then
            if [[ "${current}" == "${key}" ]]; then
                strip_text_newlines "${value}"
                found="${stripped}"
            fi
            current="${BASH_REMATCH[1]}"
            value=""
            continue
        fi
        if [[ -n "${current}" ]]; then
            value+="${line}"$'\n'
        fi
    done <"${file}"
    if [[ "${current}" == "${key}" ]]; then
        strip_text_newlines "${value}"
        found="${stripped}"
    fi
}

read_text_record() {
    local lang="$1" key="$2"
    local -a directories=()
    local directory="" file="" found=""
    collect_text_directories "${lang}" directories
    for directory in "${directories[@]}"; do
        for file in "${directory}"/*.txt; do
            [[ -f "${file}" ]] || continue
            read_text_key_file "${file}" "${key}"
        done
    done
    printf '%s' "${found}"
}

# A missing language in the main file can live in the sibling file.
take_language_file() {
    local sibling=""
    if [[ -f "${file}" ]] && ! grep -qE '^LANGUAGE=' -- "${file}"; then
        sibling="$(dirname -- "${file}")/user.conf"
        if [[ -f "${sibling}" ]] && grep -qE '^LANGUAGE=' -- "${sibling}"; then
            file="${sibling}"
        fi
    fi
}

read_language_file() {
    local file="$1" line="" value=""
    if [[ -z "${LANGUAGE:-}" ]]; then
        LANGUAGE="en"
    fi
    take_language_file
    if [[ -f "${file}" ]]; then
        line="$(grep -E '^LANGUAGE=' -- "${file}" | head -n 1 || true)"
        if [[ -n "${line}" ]]; then
            value="${line#LANGUAGE=}"
            value="${value%\"}"
            value="${value#\"}"
            value="${value%\'}"
            value="${value#\'}"
            if check_language "${value}"; then
                LANGUAGE="${value}"
            elif [[ -z "${value}" ]]; then
                LANGUAGE="en"
            fi
        fi
    fi
    if ! check_language "${LANGUAGE}"; then
        LANGUAGE="en"
    fi
    export LANGUAGE
    load_text "${LANGUAGE}"
}

# Command substitution starts a subshell. A catalog loaded there is discarded.
# Load once in this shell so later lookups reuse the arrays.
load_product_text() {
    local lang_file=""
    if [[ -n "${PRODUCT_ROOT:-}" && -f "${PRODUCT_ROOT}/config/global.conf" ]]; then
        lang_file="${PRODUCT_ROOT}/config/global.conf"
    elif [[ -n "${INSTALL_DIRECTORY:-}" && -f "${INSTALL_DIRECTORY}/config/global.conf" ]]; then
        lang_file="${INSTALL_DIRECTORY}/config/global.conf"
    fi
    if [[ -n "${lang_file}" ]]; then
        read_language_file "${lang_file}"
        return 0
    fi
    if [[ -n "${LANGUAGE:-}" ]]; then
        load_text "${LANGUAGE}"
    fi
}

# One question uses the language already selected. An empty entry keeps it.
ask_language() {
    local current="${LANGUAGE:-en}" choice=""
    check_language "${current}" || current="en"
    ask_line "$(get_text configure.language.hint)" choice || choice=""
    choice="${choice#"${choice%%[![:space:]]*}"}"
    choice="${choice%"${choice##*[![:space:]]}"}"
    case "${choice}" in
        "") LANGUAGE="${current}" ;;
        1 | en | EN) LANGUAGE="en" ;;
        2 | fr | FR) LANGUAGE="fr" ;;
        3 | de | DE) LANGUAGE="de" ;;
        4 | es | ES) LANGUAGE="es" ;;
        *) LANGUAGE="en" ;;
    esac
    export LANGUAGE
    TEXT_READY=0
    load_text "${LANGUAGE}"
}

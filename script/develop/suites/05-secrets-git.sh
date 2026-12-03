#!/usr/bin/env bash
# =============================================================================
# File       : script/develop/suites/05-secrets-git.sh
# Updated at : 2026-11-16
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Confirm secrets stay outside git.
# -----------------------------------------------------------------------------


t_section "secrets hors git"
MONO="$(cd -- "${T_ROOT}/.." && pwd)"
for repo in server workstation web; do
    if git -C "${MONO}/${repo}" ls-files | grep -E '(^|/)secrets\.conf$|\.env$|human\.tsv$' >/dev/null; then
        t_fail "secrets:${repo}" "fichier sensible indexé"
    else
        t_pass "secrets:${repo}" "index propre"
    fi
    if git -C "${MONO}/${repo}" ls-files | grep -E '(^|/)AGENTS\.md$' >/dev/null; then
        t_fail "agents:${repo}" "AGENTS.md indexé"
    else
        t_pass "agents:${repo}" "aucun AGENTS.md"
    fi
done

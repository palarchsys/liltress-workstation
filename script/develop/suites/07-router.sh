#!/usr/bin/env bash
# =============================================================================
# File       : script/develop/suites/07-router.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Confirm the router tables and the command lists.
# -----------------------------------------------------------------------------



# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../../core/boot/python.sh"


t_section "routeur"
root=""
here="${T_ROOT}"
while [[ "${here}" != "/" ]]; do
    if [[ -f "${here}/agents/route.sh" ]]; then
        root="${here}"
        break
    fi
    here="$(dirname -- "${here}")"
done

if [[ -z "${root}" ]]; then
    t_fail "route.check" "agents/route.sh introuvable au-dessus de ${T_ROOT}"
elif bash "${root}/agents/route.sh" --check > "${ARTIFACTS}/route.txt"; then
    t_pass "route.check" "fichiers cités présents"
else
    t_fail "route.check" "$(tr '\n' ' ' < "${ARTIFACTS}/route.txt")"
fi

if [[ -n "${root}" ]] && python3 "$(locate_python_directory)/check/commands.py" csv "${root}/agents/maps/commands.csv" "${root}/share/core/run/launch.sh" > "${ARTIFACTS}/commands.txt" 2>&1
then
    t_pass "commands.csv" "liste alignée sur les commandes"
else
    t_fail "commands.csv" "$(tr '\n' ' ' < "${ARTIFACTS}/commands.txt" 2>/dev/null || true)"
fi

if [[ -n "${root}" ]]; then
    t_check_route() {
        local id="$1"
        local query="$2"
        local expect="$3"
        local got
        got="$(bash "${root}/agents/route.sh" "${query}")"
        if [[ "${got}" == "${expect}" ]]; then
            t_pass "route.${id}" "${query}"
        else
            t_fail "route.${id}" "${got}"
        fi
    }

    t_check_route history "historique version antérieure" $'agents/laws/history.md\nagents/laws/style.md'
    t_check_route tests "test" "agents/maps/tests.md"
    t_check_route probe "anomalie sonde" $'agents/laws/logs.md\nagents/maps/probe.md'
    t_check_route install "installeur" $'agents/laws/install.md\nagents/maps/core.md'
    t_check_route git.gitignore "gitignore" "agents/laws/git.md"
    t_check_route names.inventaire "inventaire des noms" $'agents/laws/names.md\nagents/maps/names.md'
    t_check_route names.keep-variable "variable" "agents/laws/naming.md"
    t_check_route compat.postfix "compatibilité postfix" $'agents/laws/compat.md\nagents/maps/versions.md'
    t_check_route compat.sasl "sasl 26.10" $'agents/laws/compat.md\nagents/maps/versions.md'
    t_check_route compat.esm "esm-infra" $'agents/laws/compat.md\nagents/maps/versions.md'
    t_check_route watchdog "watchdog" $'agents/laws/watchdog.md\nagents/maps/watchdog.md'
    t_check_route mail "mail" $'agents/laws/mail.md\nagents/maps/core.md'
    t_check_route parallel "parallèle" $'agents/laws/parallel.md\nagents/maps/owners.md'

    core_gap=""
    while IFS= read -r core_file; do
        core_name="$(basename -- "${core_file}")"
        if ! grep -q "/${core_name}" "${root}/agents/maps/core.md"; then
            core_gap="${core_gap} ${core_name}"
        fi
    done < <(find "${root}/share/core" -name '*.sh' -type f | sort)
    if [[ -z "${core_gap}" ]]; then
        t_pass "route.core.files" "chaque script de share/core est dans l'index"
    else
        t_fail "route.core.files" "absents de core.md :${core_gap}"
    fi

    suite_gap=""
    while IFS= read -r suite_file; do
        suite_rel="${suite_file#"${root}/"}"
        if ! grep -q "${suite_rel}" "${root}/agents/maps/tests.md"; then
            suite_gap="${suite_gap} ${suite_rel}"
        fi
    done < <(find "${root}/workstation/script/develop/suites" "${root}/server/script/develop/suites" -name '[0-9][0-9]-*.sh' -type f | sort)
    if [[ -z "${suite_gap}" ]]; then
        t_pass "route.tests.files" "chaque suite est dans l'index"
    else
        t_fail "route.tests.files" "absentes de tests.md :${suite_gap}"
    fi

    help_user="$(bash "${root}/workstation/liltress" help)"
    help_server="$(bash "${root}/server/liltress" help)"
    if [[ "${help_user}" == *"verify workstation"* && "${help_user}" == *"maintain scan-skip"* && "${help_user}" == *"maintain exclude"* && "${help_user}" != *"--basic"* ]]; then
        t_pass "help.user" "commandes du poste"
    else
        t_fail "help.user" "écran poste incomplet"
    fi
    if [[ "${help_server}" == *"--basic"* && "${help_server}" == *"--avance"* && "${help_server}" == *"verify matrix"* && "${help_server}" == *"scan-skip"* && "${help_server}" != *"maintain exclude"* ]]; then
        t_pass "help.server" "commandes du serveur"
    else
        t_fail "help.server" "écran serveur incomplet"
    fi

    if python3 "$(locate_python_directory)/check/commands.py" order "${root}" > "${ARTIFACTS}/order.txt" 2>&1
    then
        t_pass "order.maps" "tableaux alignés sur le plan d'installation"
    else
        t_fail "order.maps" "$(tr '\n' ' ' < "${ARTIFACTS}/order.txt" 2>/dev/null || true)"
    fi

    if bash "${root}/scripts/render-install.sh" --print workstation | cmp -s - "${root}/workstation/script/install.sh" \
        && bash "${root}/scripts/render-install.sh" --print server | cmp -s - "${root}/server/script/install.sh" \
        && bash "${root}/scripts/render-install.sh" --print workstation | grep -q 'liltress-workstation' \
        && bash "${root}/scripts/render-install.sh" --print workstation | grep -q 'scan-skip.paths' \
        && bash "${root}/scripts/render-install.sh" --print server | grep -q 'liltress-server' \
        && bash "${root}/scripts/render-install.sh" --print server | grep -q 'scan-skip.paths'
    then
        t_pass "install.template" "rendu égal aux deux install.sh"
    else
        t_fail "install.template" "le rendu diffère du fichier"
    fi

    if bash "${root}/agents/search.sh" render_install | grep -q 'scripts/render-install.sh'; then
        t_pass "search.hit" "motif trouvé"
    else
        t_fail "search.hit" "render-install.sh absent du résultat"
    fi
    status=0
    bash "${root}/agents/search.sh" >/dev/null 2>&1 || status=$?
    if [[ "${status}" -eq 2 ]]; then
        t_pass "search.usage" "sans motif, code 2"
    else
        t_fail "search.usage" "code ${status}"
    fi
    scope="$(bash "${root}/agents/search.sh" gold_gaming_trophy.png || true)"
    if [[ "${scope}" == *next_step* ]]; then
        t_fail "search.scope" "next_step est dans le résultat"
    else
        t_pass "search.scope" "next_step hors recherche"
    fi

    sudo_ok=1
    bash -n "${root}/share/system/sudoers/apply.sh" || sudo_ok=0
    [[ -L "${root}/workstation/system/sudoers/apply.sh" ]] || sudo_ok=0
    [[ -L "${root}/server/system/sudoers/apply.sh" ]] || sudo_ok=0
    if ! python3 - "${root}" > "${ARTIFACTS}/sudoers-extract.txt" << 'PY'
import csv
import sys
from pathlib import Path
root = Path(sys.argv[1])
allowed = {
    "workstation": {"liltress", "vpn", "verify", "maintain"},
    "server": {"liltress", "verify", "maintain"},
}
lines = (root / "census" / "commands" / "commands.csv").read_text(encoding="utf-8").splitlines(keepends=True)
for product, groups in allowed.items():
    expect = [lines[0]]
    for line in lines[1:]:
        if not line.strip():
            continue
        row = next(csv.reader([line]))
        if row[1] == product and row[2] in groups:
            expect.append(line if line.endswith("\n") else line + "\n")
    got = (root / product / "config" / "system" / "sudoers" / "commands.csv").read_text(encoding="utf-8")
    if got != "".join(expect):
        print(product)
        sys.exit(1)
PY
    then
        sudo_ok=0
    fi
    ws_out="${ARTIFACTS}/sudoers-workstation"
    sv_out="${ARTIFACTS}/sudoers-server"
    rm -f "${ws_out}" "${sv_out}"
    if ! SUDOERS_OUT="${ws_out}" SUDO_USER=liltress bash "${root}/workstation/system/sudoers/apply.sh" BASH "${root}/workstation" > "${ARTIFACTS}/sudoers-ws.log" 2>&1; then
        sudo_ok=0
    fi
    if ! SUDOERS_OUT="${sv_out}" MAIN_USER=liltress bash "${root}/server/system/sudoers/apply.sh" BASH "${root}/server" > "${ARTIFACTS}/sudoers-sv.log" 2>&1; then
        sudo_ok=0
    fi
    grep -q 'liltress vpn ' "${ws_out}" || sudo_ok=0
    grep -q 'liltress verify workstation' "${ws_out}" || sudo_ok=0
    grep -q 'liltress maintain aide' "${ws_out}" || sudo_ok=0
    grep -q 'NOPASSWD: ALL' "${ws_out}" && sudo_ok=0
    grep -Eq 'liltress (timer|cron|install)( |$)' "${ws_out}" && sudo_ok=0
    grep -q 'liltress vpn ' "${sv_out}" && sudo_ok=0
    grep -q 'liltress verify matrix' "${sv_out}" || sudo_ok=0
    grep -q 'liltress maintain aide' "${sv_out}" || sudo_ok=0
    grep -q 'NOPASSWD: ALL' "${sv_out}" && sudo_ok=0
    grep -Eq 'liltress (timer|cron|install)( |$)' "${sv_out}" && sudo_ok=0
    if command -v visudo >/dev/null 2>&1; then
        visudo -cf "${ws_out}" >/dev/null 2>&1 || sudo_ok=0
        visudo -cf "${sv_out}" >/dev/null 2>&1 || sudo_ok=0
    fi
    if [[ "${sudo_ok}" -eq 1 ]]; then
        t_pass "sudoers.render" "extraits et règles sans mot de passe"
    else
        t_fail "sudoers.render" "poste $(tr '\n' ' ' < "${ARTIFACTS}/sudoers-ws.log" 2>/dev/null) serveur $(tr '\n' ' ' < "${ARTIFACTS}/sudoers-sv.log" 2>/dev/null)"
    fi
fi

t_section "exclusions du poste"
exclude_work="$(mktemp -d)"
exclude_src="${exclude_work}/entries.json"
exclude_forced="${exclude_work}/forced.json"
exclude_py="$(locate_python_directory)/scan/exclusions.py"
exclude_today="2026-11-23"
printf '%s\n' '{}' >"${exclude_src}"
printf '%s\n' '{}' >"${exclude_forced}"
exclude_id="$(python3 "${exclude_py}" add "${exclude_src}" "/var/tmp/liltress-exclude" "clamav" "exclude" "-" "cache" "${exclude_today}")"
python3 "${exclude_py}" add "${exclude_src}" "/var/tmp/liltress-exclude" "aide" "exclude" "-" "cache" "${exclude_today}" >/dev/null
python3 "${exclude_py}" render "${exclude_forced}" "${exclude_src}" "${exclude_work}/out" "${exclude_today}"
exclude_ok=1
grep -qx '/var/tmp/liltress-exclude' "${exclude_work}/out/config/service/clamav/clamav-prune.paths" || exclude_ok=0
grep -qx '!/var/tmp/liltress-exclude' "${exclude_work}/out/config/service/aide/aide.rules" || exclude_ok=0
python3 "${exclude_py}" remove "${exclude_src}" "${exclude_id}" || exclude_ok=0
python3 "${exclude_py}" render "${exclude_forced}" "${exclude_src}" "${exclude_work}/out" "${exclude_today}"
[[ ! -s "${exclude_work}/out/config/service/clamav/clamav-prune.paths" ]] || exclude_ok=0
printf '%s\n' '{"clamav":[{"id":"clamav-exclude-09","path":"/forced-first","action":"exclude","added":"2026-11-23"}]}' >"${exclude_forced}"
python3 "${exclude_py}" add "${exclude_src}" "/user-second" "clamav" "exclude" "-" "order" "${exclude_today}" >/dev/null
python3 "${exclude_py}" render "${exclude_forced}" "${exclude_src}" "${exclude_work}/out" "${exclude_today}"
order_file="${exclude_work}/out/config/service/clamav/clamav-prune.paths"
[[ "$(grep -v '^#' "${order_file}" | head -n 1)" == "/forced-first" ]] || exclude_ok=0
grep -qx '/user-second' "${order_file}" || exclude_ok=0
printf '%s\n' '{"clamav":[{"id":"clamav-exclude-01","path":"/kept","action":"exclude","added":"2026-11-23"}]}' >"${exclude_forced}"
python3 "${exclude_py}" remove "${exclude_src}" clamav-exclude-01 "${exclude_forced}" && exclude_ok=0
grep -q 'clamav-exclude-01' "${exclude_forced}" || exclude_ok=0
printf '%s\n' '{}' >"${exclude_src}"
python3 "${exclude_py}" add "${exclude_src}" "/var/tmp/liltress-old" "alert" "exclude" "-" "old" "2020-01-01" >/dev/null
python3 "${exclude_py}" review "${exclude_src}" "${exclude_today}" 90 | grep -q $'^old\t' || exclude_ok=0
printf 'rule\n' >"${exclude_work}/aide.conf"
exclude_before="$(cat "${exclude_work}/aide.conf")"
python3 "${exclude_py}" splice "${exclude_work}/aide.conf" "${exclude_work}/missing"
[[ "$(cat "${exclude_work}/aide.conf")" == "${exclude_before}" ]] || exclude_ok=0
printf '!/var/tmp/liltress-exclude\n' >"${exclude_work}/rules"
python3 "${exclude_py}" splice "${exclude_work}/aide.conf" "${exclude_work}/rules"
grep -q 'BEGIN Liltress exclusions' "${exclude_work}/aide.conf" || exclude_ok=0
printf '\n' >"${exclude_work}/rules"
python3 "${exclude_py}" splice "${exclude_work}/aide.conf" "${exclude_work}/rules"
[[ "$(cat "${exclude_work}/aide.conf")" == "${exclude_before}" ]] || exclude_ok=0
grep -q 'script/maintain/exclusions.sh' "${T_ROOT}/../share/core/run/launch.sh" || exclude_ok=0
[[ -L "${T_ROOT}/../server/script/maintain/exclusions.sh" ]] || exclude_ok=0
[[ -L "${T_ROOT}/script/maintain/exclusions.sh" ]] || exclude_ok=0
rm -rf "${exclude_work}"
if [[ "${exclude_ok}" -eq 1 ]]; then
    t_pass "exclude.roundtrip" "fragment, échéance, retrait et bloc marqué"
else
    t_fail "exclude.roundtrip" "les deux listes n'alimentent pas les fragments"
fi

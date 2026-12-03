#!/usr/bin/env bash
# =============================================================================
# File       : script/develop/suites/03-functions.sh
# Updated at : 2026-11-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Confirm the kept functions and the workstation base.
# -----------------------------------------------------------------------------


t_require_function() {
    local name="$1"
    local where="$2"
    if grep -RInE "^${name}[[:space:]]*\\(\\)" ${where} >/dev/null 2>&1; then
        t_pass "fn:${name}" "présente"
    else
        t_fail "fn:${name}" "absente de ${where}"
    fi
}
t_section "fonctions conservées"
MONO="$(cd -- "${T_ROOT}/.." && pwd)"

for name in set_color_blue require_root set_step_visible log_error run_silent run_optional run_silent_apt run_step \
    add_line copy_backup ensure_directory check_user init_install_log \
    collect_install_log publish_repo_logs install_exit \
    copy_installed_logs; do
    t_require_function "${name}" "${MONO}/share/core"
done
for name in get_current_user get_operating_system check_ubuntu_base check_desktop_account write_account_table \
    record_account_snapshot strip_virt_groups check_account_drift read_sshd_value get_sshd_value get_ssh_port \
    check_virtual_machine check_app check_password_unchanged check_ubuntu_pro \
    collect_workstation_logs; do
    t_require_function "${name}" "${MONO}/share/core"
done
for name in check_email check_port check_smtp check_absolute_path check_drive_remote check_drive_path check_drive_probe check_app_password; do
    t_require_function "${name}" "${MONO}/share/core/config/config-validators.sh"
done
t_require_function check_pro_token "${T_ROOT}/script/config/check.sh"
t_require_function check_localhost_port "${MONO}/share/core/host/matrix.sh"

t_section "base ubuntu"
if bash -s -- "${T_ROOT}" << 'OSBASE'
set -euo pipefail
root="$1"
INSTALL_DIRECTORY="${root}"
# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
grep -q 'source /etc/os-release' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"
grep -q 'dpkg --compare-versions' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"
grep -q 'ge "26.04"' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"
grep -q 'check_ubuntu_lts' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"
grep -qF '!= "ubuntu"' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"
if grep -q 'anduinos' "${INSTALL_DIRECTORY}/core/host/ubuntu.sh"; then
    exit 1
fi

pass_os() {
    local ID="$1"
    local ID_LIKE="$2"
    local UBUNTU_CODENAME="$3"
    local PRETTY_NAME="$4"
    local VERSION_ID="${5:-}"
    local expect_version="$6"
    local expect_code="$7"
    unset UBUNTU_BASE_VERSION UBUNTU_BASE_CODENAME
    check_ubuntu_base
    [[ "${UBUNTU_BASE_VERSION}" == "${expect_version}" ]]
    [[ "${UBUNTU_BASE_CODENAME}" == "${expect_code}" ]]
}

fail_os() {
    local needle="$1"
    local id="$2"
    local like="$3"
    local code="$4"
    local pretty="$5"
    local version="${6:-}"
    local out rc
    set +e
    out=$(
        ID="${id}" ID_LIKE="${like}" UBUNTU_CODENAME="${code}" \
            PRETTY_NAME="${pretty}" VERSION_ID="${version}" \
            check_ubuntu_base 2>&1
    )
    rc=$?
    set -e
    [[ "${rc}" -ne 0 ]]
    printf '%s\n' "${out}" | grep -q '26.04'
    printf '%s\n' "${out}" | grep -qF "${needle}"
}

pass_os ubuntu debian resolute "Ubuntu 26.04 LTS" "26.04" 26.04 resolute
pass_os ubuntu debian resolute "Ubuntu 26.04.1 LTS" "26.04.1" 26.04 resolute
pass_os ubuntu debian stonking "Ubuntu 26.10" "26.10" 26.10 stonking
pass_os ubuntu debian later "Ubuntu 28.04 LTS" "28.04" 28.04 later
pass_os ubuntu debian "" "Ubuntu 26.04" "26.04" 26.04 inconnu
fail_os AnduinOS anduinos "" resolute "AnduinOS" "1.4"
fail_os "Linux Mint" linuxmint "ubuntu debian" resolute "Linux Mint" "22"
fail_os "Custom derivative" custom "" resolute "Custom derivative" ""
fail_os 25.10 ubuntu debian questing "Ubuntu 25.10" "25.10"
fail_os 24.04 ubuntu debian noble "Ubuntu 24.04 LTS" "24.04"
fail_os 22.04 ubuntu debian jammy "Ubuntu 22.04 LTS" "22.04"
fail_os aucune ubuntu debian "" "Ubuntu" ""
fail_os Fedora fedora fedora "" "Fedora" "42"
OSBASE
then
    t_pass "fn.os.base" "Ubuntu seul, 26.04 ou plus récent"
else
    t_fail "fn.os.base" "la base Ubuntu n'accepte pas 26.04 ou plus récent"
fi
if grep -q '!= "26.04"' "${T_ROOT}/core/host/ubuntu.sh"; then
    t_fail "fn.os.strict" "la version est comparée par égalité stricte sur VERSION_ID"
else
    t_pass "fn.os.strict" "la version est comparée au plancher 26.04"
fi

t_section "sshd -T casse"
if bash -s -- "${T_ROOT}" << 'SSHCASE'
set -euo pipefail
root="$1"
INSTALL_DIRECTORY="${root}"
# shellcheck disable=SC1091
source "${INSTALL_DIRECTORY}/core/boot/lib.sh"
canon=$'Port 22\nPermitRootLogin no\nPasswordAuthentication yes\nAllowTcpForwarding no\n'
lower=$'port 2222\npermitrootlogin no\npasswordauthentication yes\n'
[[ "$(printf '%s\n' "${canon}" | read_sshd_value permitrootlogin)" == "no" ]]
[[ "$(printf '%s\n' "${canon}" | read_sshd_value PermitRootLogin)" == "no" ]]
[[ "$(printf '%s\n' "${canon}" | read_sshd_value port)" == "22" ]]
[[ "$(printf '%s\n' "${lower}" | read_sshd_value port)" == "2222" ]]
[[ "$(printf '%s\n' "${lower}" | read_sshd_value permitrootlogin)" == "no" ]]
grep -q 'get_sshd_value permitrootlogin' "${root}/service/ssh/configure.sh"
grep -q 'get_sshd_value permitrootlogin' "${root}/../server/service/ssh/configure.sh"
grep -q 'get_sshd_value allowtcpforwarding' "${root}/script/verify/workstation.sh"
grep -q 'tolower($1)=="permitrootlogin"' "${root}/script/boot-check.sh"
if grep -RInE "awk '/\\^permitrootlogin " "${root}/service" "${root}/verify" "${root}/../server/service" >/dev/null 2>&1; then
    exit 1
fi
SSHCASE
then
    t_pass "fn.sshd.case" "sshd -T lu en minuscules et en casse canonique"
else
    t_fail "fn.sshd.case" "la lecture de sshd -T reste figée en minuscules"
fi

t_section "journaux dans logs/"
if grep -q 'trap install_exit EXIT' "${T_ROOT}/script/run.sh" \
   && grep -q 'INSTALL_LOG_DIR="${root}/log/install/${name}"' "${MONO}/share/core/log/install-log.sh" \
   && grep -F -q '[[ "${code}" -ne 0 ]]' "${MONO}/share/core/log/install-log.sh"; then
    t_pass "logs.wire" "le poste écrit dans logs/ et copie les logiciels seulement en échec"
else
    t_fail "logs.wire" "journaux du poste encore hors de logs/, ou copie même en succès"
fi
t_require_function render_mail "${MONO}/share/core/mail/mail.sh"
t_require_function locate_mail_template "${MONO}/share/core/mail/mail.sh"

t_section "mode test du poste"
if ! grep -q 'MODE_TEST' "${T_ROOT}/config/global.conf" \
   && ! grep -q '^SERVER_TYPE=' "${T_ROOT}/config/global.conf" \
   && ! grep -q 'MODE_TEST' "${T_ROOT}/script/config/check.sh" \
   && ! grep -q 'SERVER_TYPE' "${T_ROOT}/script/config/check.sh" \
   && ! grep -q 'MODE_TEST' "${T_ROOT}/script/configure.sh" \
   && ! grep -q 'SERVER_TYPE' "${T_ROOT}/script/run.sh" \
   && ! grep -RIn --include='*.sh' 'SERVER_TYPE' \
        "${T_ROOT}/system" "${T_ROOT}/service" "${T_ROOT}/verify" | grep -q . \
   && ! grep -q 'MODE_TEST:-0' "${MONO}/share/core/log/log.sh"; then
    t_pass "user.mode-test" "MODE_TEST absent du poste, SERVER_TYPE absent"
else
    t_fail "user.mode-test" "MODE_TEST ou SERVER_TYPE encore présent sur le poste"
fi

stage="$(mktemp -d)"
if bash -c '
    set -euo pipefail
    # shellcheck disable=SC1090
    source "$1"
    set_config_default
    write_global_config "$2/global.conf"
    ! grep -q "^MODE_TEST=" "$2/global.conf"
    ! grep -q "^RCLONE_" "$2/global.conf"
    ! grep -q "^SERVER_TYPE=" "$2/global.conf"
' bash "${T_ROOT}/script/config/check.sh" "${stage}"; then
    t_pass "user.mode-test.write" "le fichier réécrit omet MODE_TEST et RCLONE, sans SERVER_TYPE"
else
    t_fail "user.mode-test.write" "la réécriture garde MODE_TEST, RCLONE ou SERVER_TYPE"
fi
rm -rf "${stage}"

tree="$(mktemp -d)"
cat > "${tree}/one.sh" << 'EOF'
#!/usr/bin/env bash
printf 'A:%s:%s:%s\n' "$1" "$2" "${3-}"
EOF
cat > "${tree}/two.sh" << 'EOF'
#!/usr/bin/env bash
printf 'B:%s:%s:%s\n' "$1" "$2" "${3-}"
EOF
out="$(PRODUCT_ROOT="${T_ROOT}" bash -c '
    set -euo pipefail
    unset SERVER_TYPE || true
    # shellcheck disable=SC1090
    source "$1"
    run_step "$2" "one.sh"
    run_step "$2" MATRIX "two.sh"
' bash "${T_ROOT}/core/boot/lib.sh" "${tree}" 2>/dev/null)" || out=""
if [[ "${out}" == "A:BASH:${tree}:"$'\n'"B:BASH:${tree}:MATRIX" ]]; then
    t_pass "user.mode-test.steps" "le poste lance l'étape sans profil, le serveur garde le sien"
else
    t_fail "user.mode-test.steps" "arguments reçus : ${out}"
fi
rm -rf "${tree}"

log_work="$(mktemp -d)"
if PRODUCT_ROOT="${T_ROOT}" bash -c '
    set -euo pipefail
    unset SERVER_TYPE || true
    # shellcheck disable=SC1090
    source "$1"
    INSTALL_DIRECTORY="$2"
    export INSTALL_DIRECTORY
    PROJECT_SLUG=liltress-workstation
    PROJECT_NAME=HF
    unset UBUNTU_BASE_VERSION || true
    OS_PRETTY="Ubuntu"
    OS_VERSION_ID="26.10"
    export OS_PRETTY OS_VERSION_ID
    init_install_log
    [[ "${INSTALL_LOG_DIR}" == "${INSTALL_DIRECTORY}/log/install/install-"*"-workstation" ]]
    grep -Fqx "os          : Ubuntu 26.10" "${INSTALL_LOG_DIR}/meta.txt"
    grep -Fqx "os          : Ubuntu 26.10" "${INSTALL_LOG_DIR}/install.log"
    OS_PRETTY="Ubuntu 26.10"
    export OS_PRETTY
    init_install_log
    grep -Fqx "os          : Ubuntu 26.10" "${INSTALL_LOG_DIR}/meta.txt"
    ! grep -Fqx "os          : Ubuntu 26.10 26.10" "${INSTALL_LOG_DIR}/meta.txt"
    [[ "$(stat -c %a "${INSTALL_DIRECTORY}/log")" == "750" ]]
    [[ "$(stat -c %a "${INSTALL_DIRECTORY}/log/install")" == "750" ]]
    [[ "$(stat -c %a "${INSTALL_LOG_DIR}")" == "750" ]]
    [[ "$(stat -c %a "${INSTALL_LOG_DIR}/install.log")" == "640" ]]
' bash "${T_ROOT}/core/boot/lib.sh" "${log_work}"; then
    t_pass "user.mode-test.logname" "journal nommé install-*-workstation, version de distribution écrite une fois"
else
    t_fail "user.mode-test.logname" "le journal du poste omet -user ou la version de distribution"
fi
rm -rf "${log_work}"

if timeout 3 bash -c '
    set -euo pipefail
    # shellcheck disable=SC1090
    source "$1"
    work="$(mktemp -d)"
    trap "rm -rf -- \"${work}\"" EXIT
    mkdir -p "${work}/inst/script" "${work}/inst/config" "${work}/base"
    printf x > "${work}/inst/liltress"
    printf x > "${work}/inst/script/run.sh"
    printf C > "${work}/inst/config/global.conf"
    inst="$(cd -- "${work}/inst" && pwd -P)"
    base="$(cd -- "${work}/base" && pwd -P)"
    out="$(INSTALL_DIRECTORY="${inst}" CONFIG_BASE_DIRECTORY="${base}" offer_remove_installer 2>&1)"
    [[ "${out}" != *"sudo rm -rf ${inst}"* ]]
    [[ -f "${inst}/liltress" && -f "${inst}/config/global.conf" ]]
    out="$(MODE_TEST=1 MODE_DEV=1 INSTALL_DIRECTORY="${inst}" CONFIG_BASE_DIRECTORY="${base}" offer_remove_installer 2>&1)"
    [[ "${out}" != *"sudo rm -rf ${inst}"* ]]
    [[ -f "${inst}/liltress" && -f "${inst}/config/global.conf" ]]
' bash "${MONO}/share/core/log/log.sh"; then
    t_pass "user.mode-test.skip" "la fin ne propose pas de supprimer le dossier de fonctionnement"
else
    t_fail "user.mode-test.skip" "la commande de retrait est encore affichée ou les fichiers ont bougé"
fi

#!/usr/bin/env bash
# =============================================================================
# File       : script/develop/suites/09-watchdog-branches.sh
# Updated at : 2026-12-03
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Run each workstation watchdog branch in a sandbox.
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../../core/boot/python.sh"


t_clear_holder() {
    if [[ -n "${holder_pid}" ]]; then
        kill -TERM "${holder_pid}" 2>/dev/null || true
        wait "${holder_pid}" 2>/dev/null || true
        holder_pid=""
    fi
}

t_add_tools() {
    local dest="$1"
    local name src
    mkdir -p "${dest}"
    for name in bash sha256sum sort install mktemp date grep head stat awk basename cmp comm cat cp chmod mkdir rm ln dirname readlink tee python3 sleep mv tr sed cut; do
        src="$(type -P "${name}" || true)"
        if [[ -n "${src}" ]]; then
            ln -sfn "${src}" "${dest}/${name}"
        fi
    done
}

t_set_user() {
    local name="$1"
    t_clear_holder
    work="${ARTIFACTS}/branch/${name}"
    rm -rf "${work}"
    base="${work}/base"
    bin="${base}/cron/bin"
    mkdir -p "${bin}" "${work}/path" "${work}/run" "${work}/samples" "${work}/bin" "${work}/quarantine"
    t_add_tools "${work}/path"
    cp "${T_ROOT}/service/cron/watchdogs/common.sh" "${bin}/common.sh"
    cp "${T_ROOT}/service/cron/watchdogs/${name}" "${bin}/${name}"
    chmod 755 "${bin}/${name}"
    cat > "${bin}/watchdog.sh" << EOF
log_alert() { printf '%s\n' "\$*" >> "${base}/alert.log"; }
get_crash_sentence() { printf 'crash %s %s' "\$1" "\$2"; }
arm_crash_mail() { :; }
run_limited() { "\$@"; }
EOF
    cat > "${work}/path/lsof" << EOF
#!/bin/bash
if [[ -s "${work}/holder.pid" ]]; then
    cat "${work}/holder.pid"
fi
exit 0
EOF
    chmod 755 "${work}/path/lsof"
    printf '%s\n' '#!/bin/bash' 'exit 0' > "${work}/path/fuser"
    chmod 755 "${work}/path/fuser"
    printf '%s\n' '#!/bin/bash' 'exit 0' > "${work}/path/logger"
    chmod 755 "${work}/path/logger"
    cat > "${work}/path/id" << 'EOF'
#!/bin/bash
if [[ "${1:-}" == "clamav" ]]; then
    exit 1
fi
exec /usr/bin/id "$@"
EOF
    chmod 755 "${work}/path/id"
    cat > "${work}/path/systemctl" << EOF
#!/bin/bash
printf '%s\n' "\$*" >> "${work}/systemctl.log"
exit 0
EOF
    chmod 755 "${work}/path/systemctl"
    cat > "${work}/path/systemd-run" << EOF
#!/bin/bash
printf '%s\n' "\$*" >> "${work}/systemd-run.log"
exit 0
EOF
    chmod 755 "${work}/path/systemd-run"
    cat > "${work}/path/nft" << EOF
#!/bin/bash
printf '%s\n' "\$*" >> "${work}/nft.log"
exit 0
EOF
    chmod 755 "${work}/path/nft"
}

t_write_runner() {
    local script="$1"
    local extra="${2:-}"
    local script_args="${3:-}"
    cat > "${work}/run.sh" << EOF
#!/usr/bin/env bash
export PATH="${work}/path"
export BASE="${base}"
export CLAMAV_QUARANTINE_DIR="${work}/quarantine"
${extra}
set +e
/usr/bin/bash "${script}" ${script_args} > "${work}/stdout.txt" 2> "${work}/stderr.txt"
printf '%s\n' "\$?" > "${work}/status"
EOF
}

t_show_box() {
    local proc_bind="${1:-}"
    local -a args
    args=(
        --die-with-parent
        --ro-bind / /
        --bind "${work}" "${work}"
        --tmpfs /tmp
        --bind "${work}/run" /run
        --dev /dev
        --setenv PATH "${work}/path"
        --setenv HOME "${work}"
        --setenv BASE "${base}"
    )
    if [[ -n "${proc_bind}" ]]; then
        args+=(--bind "${proc_bind}" /proc)
    else
        args+=(--proc /proc)
    fi
    bwrap "${args[@]}" /usr/bin/bash "${work}/run.sh"
}

t_run_user() {
    local script="$1"
    local proc_bind="${2:-}"
    local extra="${3:-}"
    local script_args="${4:-}"
    t_write_runner "${script}" "${extra}" "${script_args}"
    if ! t_show_box "${proc_bind}"; then
        printf '%s\n' "bwrap" > "${work}/status"
    fi
}

t_check_got_status() {
    cat "${work}/status" 2>/dev/null || printf '%s\n' "missing"
}

t_check_stdout() {
    grep -F -q -- "$1" "${work}/stdout.txt" 2>/dev/null
}

t_check_alert() {
    if [[ -f "${base}/alert.log" ]] && grep -F -q -- "$1" "${base}/alert.log"; then
        return 0
    fi
    if [[ -d "${base}/cron/alerts" ]]; then
        grep -R -F -q -- "$1" "${base}/cron/alerts"
        return $?
    fi
    return 1
}

t_no_alert() {
    if [[ -s "${base}/alert.log" ]]; then
        return 1
    fi
    if [[ -d "${base}/cron/alerts" ]] && find "${base}/cron/alerts" -type f -size +0c -print -quit | grep -q .; then
        return 1
    fi
    return 0
}

t_log_has() {
    grep -R -F -q -- "$1" "${base}/cron/security_logs" 2>/dev/null
}

t_set_holder() {
    local name="$1"
    local exe="${work}/bin/${name}"
    local tries=0
    # Bash execs a lone sleep and renames itself. read returns when input ends.
    cp "$(type -P python3)" "${exe}"
    chmod 755 "${exe}"
    "${exe}" -c 'import time; time.sleep(120)' </dev/null &
    holder_pid=$!
    printf '%s\n' "${holder_pid}" > "${work}/holder.pid"
    until [[ -r "/proc/${holder_pid}/comm" ]] || [[ "${tries}" -ge 50 ]]; do
        sleep 0.02
        tries=$((tries + 1))
    done
}

t_set_ausearch_stub() {
    local code="$1"
    local body="$2"
    cat > "${work}/path/ausearch" << EOF
#!/bin/bash
printf '%s\n' "${body}"
exit ${code}
EOF
    chmod 755 "${work}/path/ausearch"
}

t_set_journal_stub() {
    local body="$1"
    cat > "${work}/path/journalctl" << EOF
#!/bin/bash
printf '%s\n' "${body}"
exit 0
EOF
    chmod 755 "${work}/path/journalctl"
}

t_check_user_sec() {
    local id="$1"
    local raw="$2"
    local expect="$3"
    t_set_user clamav-response.sh
    printf 'note\n' > "${work}/samples/note.txt"
    printf 'NET_ISOLATE_SEC=%s\n' "${raw}" > "${base}/cron/egress.conf"
    t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${work}/samples/note.txt
export CLAMAV_EVENT_VIRUS=Eicar"
    if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "isolation ${expect}s" \
        && grep -q -- "--on-active=${expect}" "${work}/systemd-run.log"; then
        t_pass "${id}" "durée ${expect}"
    else
        t_fail "${id}" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/systemd-run.log" 2>/dev/null || true)"
    fi
}

t_section "branches des contrôles poste"

holder_pid=""
work=""
bin=""
base=""
parent="$(cd -- "${T_ROOT}/.." && pwd)"
probe="${parent}/scripts/vm-probe.sh"

if ! command -v bwrap >/dev/null 2>&1; then
    t_fail "branch.bwrap" "bwrap absent"
else
    t_pass "branch.bwrap" "bwrap présent"
fi

t_set_user scan-fingerprint.sh
t_run_user "${bin}/scan-fingerprint.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "liste d'intégrité absente" && t_no_alert; then
    t_pass "branch.usr.integrity.missing" "liste absente, pas de courrier"
else
    t_fail "branch.usr.integrity.missing" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-fingerprint.sh
printf 'alpha\n' > "${base}/file-a"
mkdir -p "${base}/config/service/integrity"
cat > "${base}/config/service/integrity/paths.list" << EOF
# comment
/no/such/liltress-file
${base}/file-a
EOF
t_run_user "${bin}/scan-fingerprint.sh"
stamp="${base}/cron/integrity.sha256"
mode="$(stat -c '%a' "${stamp}" 2>/dev/null || echo missing)"
lines="$(grep -c . "${stamp}" 2>/dev/null || echo 0)"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "empreinte initiale écrite" \
    && [[ "${mode}" == "600" ]] && [[ "${lines}" == "1" ]] && t_no_alert; then
    t_pass "branch.usr.integrity.first" "empreinte initiale, mode 600"
    t_pass "branch.usr.integrity.skip" "un seul fichier retenu"
else
    t_fail "branch.usr.integrity.first" "statut $(t_check_got_status) mode ${mode} lignes ${lines} $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
    t_fail "branch.usr.integrity.skip" "lignes ${lines}"
fi
saved="$(mktemp)"
cp "${stamp}" "${saved}"
t_run_user "${bin}/scan-fingerprint.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "intégrité inchangée" && cmp -s "${saved}" "${stamp}" && t_no_alert; then
    t_pass "branch.usr.integrity.same" "empreinte inchangée"
else
    t_fail "branch.usr.integrity.same" "statut $(t_check_got_status)"
fi
printf 'beta\n' > "${base}/file-a"
t_run_user "${bin}/scan-fingerprint.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "intégrité : empreinte modifiée" && ! cmp -s "${saved}" "${stamp}"; then
    t_pass "branch.usr.integrity.change" "courrier"
else
    t_fail "branch.usr.integrity.change" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi
printf 'gamma\n' > "${base}/file-a"
cat > "${bin}/send.sh" << EOF
#!/bin/bash
printf '%s\n' "\${MAIL_SERVICE:-}" "\${TITLE:-}" > "${base}/subject.log"
exit 0
EOF
chmod 755 "${bin}/send.sh"
t_run_user "${bin}/scan-fingerprint.sh" "" "export MAIL_ALERTS=1
export WATCHDOG_MAIL=alert@example.test
export CRON_BIN_PATH=${bin}"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "intégrité : empreinte modifiée" \
    && grep -F -q 'Fingerprint' "${base}/subject.log" \
    && grep -F -q 'Alerte intégrité' "${base}/subject.log"; then
    t_pass "branch.usr.integrity.subject" "objet Fingerprint"
else
    t_fail "branch.usr.integrity.subject" "statut $(t_check_got_status) $(tr '\n' ' ' < "${base}/subject.log" 2>/dev/null || true)"
fi
rm -rf "${base}/cron/alerts" "${base}/alert.log" "${base}/subject.log"
printf 'delta\n' > "${base}/file-a"
t_run_user "${bin}/scan-fingerprint.sh" "" "" refresh
sha256sum -- "${base}/file-a" > "${work}/expect.sha"
if [[ "$(t_check_got_status)" == "0" ]] && t_no_alert && cmp -s "${work}/expect.sha" "${stamp}" \
    && grep -F -q 'Empreinte enregistrée' "${work}/stdout.txt" "${work}/stderr.txt"; then
    t_pass "branch.usr.integrity.refresh" "empreinte réécrite, pas de courrier"
else
    t_fail "branch.usr.integrity.refresh" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi
rm -f "${saved}" "${work}/expect.sha"

t_set_user scan-auditd.sh
rm -f "${work}/path/ausearch"
t_run_user "${bin}/scan-auditd.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "ausearch absent" && [[ ! -e "${base}/cron/behavior.stamp" ]] && t_no_alert; then
    t_pass "branch.usr.behavior.absent" "ausearch absent"
else
    t_fail "branch.usr.behavior.absent" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-auditd.sh
printf '%s\n' 'nope' > "${base}/cron/behavior.stamp"
t_set_ausearch_stub 0 "unused"
t_run_user "${bin}/scan-auditd.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "repère initial écrit" \
    && grep -Eq '^[0-9]{2}/[0-9]{2}/[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2}$' "${base}/cron/behavior.stamp" \
    && [[ "$(stat -c '%a' "${base}/cron/behavior.stamp")" == "600" ]]; then
    t_pass "branch.usr.behavior.stamp" "repère réécrit"
else
    t_fail "branch.usr.behavior.stamp" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-auditd.sh
printf '%s\n' '01/02/2026 03:04:05' > "${base}/cron/behavior.stamp"
cp "${base}/cron/behavior.stamp" "${work}/saved.stamp"
t_set_ausearch_stub 1 "no match"
t_run_user "${bin}/scan-auditd.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "aucune exécution temporaire" \
    && ! cmp -s "${work}/saved.stamp" "${base}/cron/behavior.stamp" && t_no_alert; then
    t_pass "branch.usr.behavior.clean" "silence et repère avancé"
else
    t_fail "branch.usr.behavior.clean" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-auditd.sh
printf '%s\n' '01/02/2026 03:04:05' > "${base}/cron/behavior.stamp"
cp "${base}/cron/behavior.stamp" "${work}/saved.stamp"
t_set_ausearch_stub 130 "boom"
t_run_user "${bin}/scan-auditd.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "Le contrôle audit a planté" \
    && cmp -s "${work}/saved.stamp" "${base}/cron/behavior.stamp"; then
    t_pass "branch.usr.behavior.nonzero" "signal, repère conservé"
else
    t_fail "branch.usr.behavior.nonzero" "statut $(t_check_got_status)"
fi

t_set_user scan-auditd.sh
printf '%s\n' '01/02/2026 03:04:05' > "${base}/cron/behavior.stamp"
t_set_ausearch_stub 0 "type=EXECVE key=exec-tmp"
t_run_user "${bin}/scan-auditd.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "exécution depuis un répertoire temporaire"; then
    t_pass "branch.usr.behavior.hit" "courrier"
else
    t_fail "branch.usr.behavior.hit" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
rm -f "${work}/path/journalctl"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "journalctl absent" && [[ ! -e "${base}/cron/egress.stamp" ]]; then
    t_pass "branch.usr.egress.absent" "journalctl absent"
else
    t_fail "branch.usr.egress.absent" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' 'nope' > "${base}/cron/egress.stamp"
t_set_journal_stub "unused"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "repère initial écrit" \
    && grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$' "${base}/cron/egress.stamp"; then
    t_pass "branch.usr.egress.stamp" "repère réécrit"
else
    t_fail "branch.usr.egress.stamp" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
cp "${base}/cron/egress.stamp" "${work}/saved.stamp"
t_set_journal_stub "kernel: nothing"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "aucun flux sortant inattendu" \
    && ! cmp -s "${work}/saved.stamp" "${base}/cron/egress.stamp" && t_no_alert; then
    t_pass "branch.usr.egress.clean" "silence et repère avancé"
else
    t_fail "branch.usr.egress.clean" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
t_set_journal_stub "w-egress OUT=eth0"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "aucun flux sortant suspect" && t_no_alert; then
    t_pass "branch.usr.egress.plain" "ligne sans exécutable, pas de courrier"
else
    t_fail "branch.usr.egress.plain" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
t_set_journal_stub "$(printf '%s\n' \
    'oct. 25 06:10:42 host kernel: w-egress IN= OUT=lo SRC=127.0.0.1 DST=224.0.0.251 PROTO=UDP SPT=5353 DPT=5353' \
    'oct. 25 06:10:43 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=224.0.0.251 PROTO=UDP SPT=5353 DPT=5353' \
    'oct. 25 06:10:53 host kernel: w-egress IN= OUT=enp1s0 SRC=fe80::1 DST=ff02:0000:0000:0000:0000:0000:0000:00fb PROTO=UDP SPT=5353 DPT=5353' \
    'oct. 25 06:10:43 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=185.125.190.122 PROTO=TCP SPT=46814 DPT=4460' \
    'oct. 25 06:10:44 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=192.168.122.255 PROTO=UDP SPT=47406 DPT=161' \
    'oct. 25 06:11:54 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=91.189.91.111 PROTO=UDP SPT=50257 DPT=123' \
    'oct. 25 06:12:00 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=192.168.122.1 PROTO=UDP SPT=68 DPT=67' \
    'oct. 25 06:12:01 host kernel: w-egress IN= OUT=enp1s0 SRC=fe80::1 DST=ff02::1:2 PROTO=UDP SPT=546 DPT=547')"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "aucun flux sortant inattendu" && t_no_alert; then
    t_pass "branch.usr.egress.routine" "mDNS NTP DHCP SNMP sans courrier"
else
    t_fail "branch.usr.egress.routine" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
t_set_journal_stub "$(printf '%s\n' \
    'oct. 25 06:10:42 host kernel: w-egress IN= OUT=lo SRC=127.0.0.1 DST=224.0.0.251 PROTO=UDP SPT=5353 DPT=5353' \
    'oct. 25 06:11:54 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=91.189.91.111 PROTO=UDP SPT=50257 DPT=123' \
    'oct. 25 06:12:10 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=203.0.113.10 PROTO=UDP SPT=47406 DPT=161' \
    'oct. 25 06:12:11 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=1.2.3.4 PROTO=TCP SPT=40000 DPT=587')"
t_set_ausearch_stub 0 "$(printf '%s\n' \
    'type=SYSCALL msg=audit(1.1:1): arch=c000003e syscall=42 success=yes comm="mail" exe="/usr/bin/swaks" pid=20 uid=1000' \
    'type=SOCKADDR msg=audit(1.1:1): saddr=0200024B01020304')"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_stdout "aucun flux sortant suspect" \
    && t_no_alert && ! t_log_has "DPT=587"; then
    t_pass "branch.usr.egress.mixed" "port inhabituel sans signal, pas de courrier"
else
    t_fail "branch.usr.egress.mixed" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
printf '%s\n' 'NET_ISOLATE_SEC=45' > "${base}/cron/egress.conf"
t_set_journal_stub "oct. 25 06:20:00 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=203.0.113.50 PROTO=TCP SPT=40000 DPT=4444"
t_set_ausearch_stub 0 "$(printf '%s\n' \
    'type=SYSCALL msg=audit(1.1:2): arch=c000003e syscall=42 success=yes comm="evil" exe="/tmp/evil" pid=30 uid=1000' \
    'type=SOCKADDR msg=audit(1.1:2): saddr=0200115CCB007132')"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "flux sortant suspect bloqué" \
    && t_log_has "203.0.113.50 tcp/4444 pendant 45s" \
    && t_log_has "/tmp/evil" \
    && grep -q '203.0.113.50 . tcp . 4444 timeout 45s' "${work}/nft.log" \
    && ! grep -q 'w_isolate' "${work}/nft.log"; then
    t_pass "branch.usr.egress.suspect" "destination tenue 45 s"
else
    t_fail "branch.usr.egress.suspect" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true) $(tr '\n' ' ' < "${work}/nft.log" 2>/dev/null || true)"
fi

t_set_user scan-egress.sh
printf '%s\n' '2026-01-02 03:04:05' > "${base}/cron/egress.stamp"
printf '%s\n' 'NET_ISOLATE_SEC=10' > "${base}/cron/egress.conf"
printf '%s\n' $'20261025-010101-1-curl\t2026-10-25T01:01:01+02:00\tclamav\t/usr/bin/curl\t/var/lib/clamav/quarantine/20261025-010101-1-curl\tEicar' > "${base}/cron/quarantine.registry"
t_set_journal_stub "oct. 25 06:21:00 host kernel: w-egress IN= OUT=enp1s0 SRC=192.168.122.110 DST=198.51.100.8 PROTO=TCP SPT=41000 DPT=8443"
t_set_ausearch_stub 0 "$(printf '%s\n' \
    'type=SYSCALL msg=audit(1.1:3): arch=c000003e syscall=42 success=yes comm="curl" exe="/usr/bin/curl" pid=31 uid=1000' \
    'type=SOCKADDR msg=audit(1.1:3): saddr=020020FBC6336408')"
t_run_user "${bin}/scan-egress.sh"
if [[ "$(t_check_got_status)" == "0" ]] && t_check_alert "flux sortant suspect bloqué" \
    && t_log_has "198.51.100.8 tcp/8443 pendant 120s" \
    && grep -q '198.51.100.8 . tcp . 8443 timeout 120s' "${work}/nft.log"; then
    t_pass "branch.usr.egress.quarantine" "binaire en quarantaine, durée plancher"
else
    t_fail "branch.usr.egress.quarantine" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true) $(tr '\n' ' ' < "${work}/nft.log" 2>/dev/null || true)"
fi

t_set_user boot-scan.sh
order_names=(chain-periodic.sh arm-onaccess.sh arm-periodic-scan.sh reboot-notice.sh)
for name in "${order_names[@]}"; do
    if [[ "${name}" == "chain-periodic.sh" ]]; then
        code=1
    else
        code=0
    fi
    cat > "${bin}/${name}" << EOF
#!/bin/bash
printf '%s\n' "${name}" >> "${work}/trace"
exit ${code}
EOF
    chmod 755 "${bin}/${name}"
done
t_run_user "${bin}/boot-scan.sh"
expected="$(printf '%s\n' "${order_names[@]}")"
if [[ "$(t_check_got_status)" == "0" ]] && [[ "$(cat "${work}/trace" 2>/dev/null || true)" == "${expected}" ]]; then
    t_pass "branch.usr.boot.order" "chaîne, accès, période, avis"
else
    t_fail "branch.usr.boot.order" "$(tr '\n' ' ' < "${work}/trace" 2>/dev/null || true) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi
if grep -F -q 'chaîne' "${work}/stdout.txt" && grep -F -q 'code 1' "${work}/stdout.txt"; then
    t_pass "branch.usr.boot.continue" "échec puis suite"
else
    t_fail "branch.usr.boot.continue" "courrier absent"
fi

t_set_user boot-scan.sh
cat > "${bin}/chain-periodic.sh" << EOF
#!/bin/bash
printf '%s\n' "\${BASE:-EMPTY}" > "${work}/trace"
exit 0
EOF
chmod 755 "${bin}/chain-periodic.sh"
bash -c "BASE='${base}'; source '${bin}/boot-scan.sh'" > "${work}/stdout.txt" 2> "${work}/stderr.txt" || true
trace="$(tr -d '[:space:]' < "${work}/trace" 2>/dev/null || true)"
if [[ "${trace}" == "${base}" ]]; then
    t_pass "branch.usr.boot.base" "BASE exporté vers la chaîne"
else
    t_fail "branch.usr.boot.base" "trace=${trace:-absent} $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-event.sh
sample="${work}/samples/.clamav-quarantine-lock.1"
printf 'lock\n' > "${sample}"
t_run_user "${bin}/clamav-event.sh" "" "export CLAM_VIRUSEVENT_FILENAME=${sample}
export CLAM_VIRUSEVENT_VIRUSNAME=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_no_alert && ! t_log_has "quarantaine"; then
    t_pass "branch.usr.clamav.lock" "verrou avant la réponse"
else
    t_fail "branch.usr.clamav.lock" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
: > "${work}/holder.pid"
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "déplacé en quarantaine" \
    && [[ -n "$(find "${work}/quarantine" -type f -print)" ]] \
    && grep -q 'w_isolate' "${work}/nft.log" && grep -q 'dport 53' "${work}/nft.log" \
    && grep -q 'reject' "${work}/nft.log" && grep -q -- '--on-active=120' "${work}/systemd-run.log"; then
    t_pass "branch.usr.response.move" "fichier en quarantaine"
    t_pass "branch.usr.response.nft" "isolation 120"
else
    t_fail "branch.usr.response.move" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
    t_fail "branch.usr.response.nft" "$(tr '\n' ' ' < "${work}/nft.log" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${work}/samples/missing.txt
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "fichier déjà absent"; then
    t_pass "branch.usr.response.absent" "fichier déjà absent"
else
    t_fail "branch.usr.response.absent" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
printf '1\n' > "${work}/holder.pid"
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "pid 1"; then
    t_pass "branch.usr.response.pid1" "pid 1 conservé"
else
    t_fail "branch.usr.response.pid1" "statut $(t_check_got_status)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
printf '42424242\n' > "${work}/holder.pid"
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "uid 0"; then
    t_pass "branch.usr.response.uid" "uid 0 conservé"
else
    t_fail "branch.usr.response.uid" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
mkdir -p "${work}/fakeproc/42424242"
: > "${work}/fakeproc/42424242/comm"
printf '42424242\n' > "${work}/holder.pid"
t_run_user "${bin}/clamav-response.sh" "${work}/fakeproc" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "nom absent"; then
    t_pass "branch.usr.response.empty" "nom vide conservé"
else
    t_fail "branch.usr.response.empty" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
t_set_holder gamescope
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has ") arrêté" && ! kill -0 "${holder_pid}" 2>/dev/null; then
    t_pass "branch.usr.response.deny" "gamescope arrêté"
else
    t_fail "branch.usr.response.deny" "statut $(t_check_got_status) $(grep -R -F -h 'processus' "${base}/cron/security_logs" 2>/dev/null | tr '\n' ' ')"
fi
t_clear_holder

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
t_set_holder worker
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has ") arrêté" && ! kill -0 "${holder_pid}" 2>/dev/null; then
    t_pass "branch.usr.response.term" "TERM envoyé"
else
    t_fail "branch.usr.response.term" "statut $(t_check_got_status) $(grep -R -F -h 'processus' "${base}/cron/security_logs" 2>/dev/null | tr '\n' ' ')"
fi
t_clear_holder

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
mkdir -p "${work}/fakeproc/42424242"
printf '%s' 'worker' > "${work}/fakeproc/42424242/comm"
printf '42424242\n' > "${work}/holder.pid"
t_run_user "${bin}/clamav-response.sh" "${work}/fakeproc" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "signal refusé"; then
    t_pass "branch.usr.response.refused" "signal refusé"
else
    t_fail "branch.usr.response.refused" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_set_user clamav-response.sh
sample="${work}/samples/note.txt"
printf 'note\n' > "${sample}"
rm -f "${work}/path/nft"
t_run_user "${bin}/clamav-response.sh" "" "export CLAMAV_EVENT_FILE=${sample}
export CLAMAV_EVENT_VIRUS=Eicar"
if [[ "$(t_check_got_status)" == "0" ]] && t_log_has "nft absent" && [[ ! -e "${work}/nft.log" ]]; then
    t_pass "branch.usr.response.nft-absent" "nft absent"
else
    t_fail "branch.usr.response.nft-absent" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi
t_check_user_sec branch.usr.response.clamp-low 10 120
t_check_user_sec branch.usr.response.clamp-high 400 120
t_check_user_sec branch.usr.response.sec 45 45

t_set_user scan-egress.sh
cat > "${work}/probe.sh" << EOF
#!/usr/bin/env bash
set +e
export BASE="${base}"
export CLAMAV_QUARANTINE_DIR="${work}/quarantine"
source "${parent}/share/core/watchdog/watchdog.sh"
result="${work}/quarantine-result.txt"
: > "\${result}"
sample="${work}/samples/plain.txt"
printf 'plain\n' > "\${sample}"
log="${work}/warn.log"
printf '%s\n' "Rootkit Hunter version 1.4.6" "Warning: The file properties have changed" "\${sample}" > "\${log}"
: > "${work}/holder.pid"
record_quarantine_log rkhunter "\${log}" systemd sshd unbound fail2ban > "${work}/warn.out"
if [[ "\${CONFIRMED_COUNT}" -eq 0 ]] && [[ ! -e "${base}/cron/quarantine.registry" ]] && [[ -f "\${sample}" ]]; then
    printf '%s\n' "warn-ok" >> "\${result}"
fi
evil="${work}/samples/evil.bin"
printf 'evil\n' > "\${evil}"
printf '%s\n' "INFECTED: \${evil}" > "\${log}"
record_quarantine_log rkhunter "\${log}" systemd sshd unbound fail2ban > "${work}/move.out"
if [[ ! -e "\${evil}" ]] && grep -q "\${evil}" "${base}/cron/quarantine.registry" && grep -q 'core/quarantine/restore.sh' "${base}/cron/quarantine.pending"; then
    printf '%s\n' "move-ok" >> "\${result}"
fi
take_quarantine_note
if printf '%s\n' "\${NOTE_CMD}" | grep -q 'core/quarantine/restore.sh' && [[ ! -e "${base}/cron/quarantine.pending" ]]; then
    printf '%s\n' "take-ok" >> "\${result}"
fi
printf '%s\n' "INFECTED: /etc/passwd" > "\${log}"
record_quarantine_log rkhunter "\${log}" systemd sshd unbound fail2ban > "${work}/prot.out"
if [[ -f /etc/passwd ]] && grep -q 'non mis en quarantaine' "${work}/prot.out" && ! grep -q '/etc/passwd' "${base}/cron/quarantine.registry"; then
    printf '%s\n' "prot-ok" >> "\${result}"
fi
held="${work}/samples/held.bin"
printf 'held\n' > "\${held}"
printf '1\n' > "${work}/holder.pid"
printf '%s\n' "Rootkit \${held}" > "\${log}"
record_quarantine_log rkhunter "\${log}" systemd sshd unbound fail2ban > "${work}/pid.out"
if [[ -f "\${held}" ]] && grep -q 'non mis en quarantaine : pid 1' "${work}/pid.out"; then
    printf '%s\n' "pid-ok" >> "\${result}"
fi
printf '%s\n' 'oct. 22 06:20:42 host kernel: w-egress IN= OUT=eth0 SRC=10.0.0.1 DST=74.125.206.109 PROTO=TCP SPT=34730 DPT=587' 'oct. 22 06:20:42 host kernel: w-egress IN= OUT=eth0 SRC=10.0.0.1 DST=74.125.206.109 PROTO=TCP SPT=34730 DPT=587' 'oct. 22 06:20:43 host kernel: w-egress IN= OUT=eth0 SRC=10.0.0.1 DST=1.2.3.4 PROTO=TCP SPT=9 DPT=9' > "${work}/kern.txt"
printf '%s\n' 'type=SYSCALL msg=audit(1.1:1): arch=c000003e syscall=42 success=yes comm="curl" pid=1842 uid=1000' 'type=SOCKADDR msg=audit(1.1:1): saddr=0200024B4A7DCE6D' > "${work}/audit.txt"
render_egress_body "${work}/kern.txt" "${work}/audit.txt" > "${work}/egress.out"
if grep -q 'Processus : curl (pid 1842) uid 1000' "${work}/egress.out" && grep -q 'Processus : non associé' "${work}/egress.out" && [[ "\$(grep -c 'DPT=587' "${work}/egress.out")" -eq 1 ]]; then
    printf '%s\n' "egress-ok" >> "\${result}"
fi
render_egress_body "${work}/kern.txt" "" > "${work}/egress-plain.out"
if grep -q 'w-egress' "${work}/egress-plain.out" && ! grep -q 'Processus' "${work}/egress-plain.out"; then
    printf '%s\n' "plain-ok" >> "\${result}"
fi
restore_out="\$(bash "${parent}/share/core/quarantine/restore.sh" 20261022-010101-1-evil 2>&1)"
restore_rc=\$?
if [[ "\${restore_rc}" -eq 1 ]] && printf '%s\n' "\${restore_out}" | grep -Eq 'root requis|identifiant absent du registre'; then
    printf '%s\n' "restore-ok" >> "\${result}"
fi
exit 0
EOF
chmod 755 "${work}/probe.sh"
t_run_user "${work}/probe.sh"
if [[ "$(t_check_got_status)" == "0" ]] \
    && grep -qx 'warn-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'move-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'take-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'prot-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'pid-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'egress-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'plain-ok' "${work}/quarantine-result.txt" \
    && grep -qx 'restore-ok' "${work}/quarantine-result.txt"; then
    t_pass "branch.usr.quarantine" "registre, chemin protégé et processus du flux"
else
    t_fail "branch.usr.quarantine" "statut $(t_check_got_status) $(tr '\n' ' ' < "${work}/quarantine-result.txt" 2>/dev/null || true) $(tr '\n' ' ' < "${work}/stderr.txt" 2>/dev/null || true)"
fi

t_clear_holder

t_section "chemins AIDE dans l'alerte"
# shellcheck disable=SC1091
source "${parent}/share/core/watchdog/watchdog.sh"
work="${ARTIFACTS}/branch/aide-paths"
rm -rf "${work}"
mkdir -p "${work}"
{
    cat << 'EOF'
Start timestamp: 2026-10-29 06:43:48 +0100 (AIDE 0.19.3)
AIDE found differences between database and filesystem!!
Summary:
  Total number of entries:	43538
  Added entries:		3
  Removed entries:		1
  Changed entries:		2
Added entries:
l++++++++++++++++++: /etc/systemd/system/multi-user.target.wants/snap-gnome\x2d46\x2d2404-177.mount
f++++++++++++++++++: /etc/systemd/system/snap-gnome\x2d46\x2d2404-177.mount
l++++++++++++++++++: /etc/systemd/system/snapd.mounts.target.wants/snap-gnome\x2d46\x2d2404-177.mount
Removed entries:
d------------------: /etc/removed-directory
Changed entries:
d =.p.u : /etc/changed-directory
f >b... mc.C . .: /etc/changed file.txt
c++++++++++++++++: /dev/added-char
b----------------: /dev/removed-block
p++++++++++++++++: /tmp/added.fifo
s++++++++++++++++: /tmp/added.sock
D++++++++++++++++: /tmp/added.door
P++++++++++++++++: /tmp/added.port
!++++++++++++++++: /tmp/type-changed
?++++++++++++++++: /tmp/unknown-type
added: /etc/plain added.txt
removed: /etc/plain removed.txt
changed: /etc/plain changed.txt
Detailed information about changes:
Directory: /etc/changed-directory
 Perm      : 755 | 700
Link: /etc/link-detail
 Linkname  : old | new
File: /etc/file-detail
 Size      : 1 | 2
 SHA256    : abcdef-file-hash
Block device: /dev/sda
Character device: /dev/null
FIFO: /tmp/fifo-detail
Socket: /tmp/sock-detail
Door: /tmp/door-detail
Port: /tmp/port-detail
Unknown file type: /tmp/unknown-detail
Entry /etc/attr-set in databases has different attributes: +acl
EOF
    n=1
    while [[ "${n}" -le 45 ]]; do
        printf ' Size      : %s | %s\n' "${n}" "$((n + 1))"
        n=$((n + 1))
    done
    n=1
    while [[ "${n}" -le 130 ]]; do
        printf 'f++++++++++++++++++: /etc/bulk/file-%s\n' "${n}"
        n=$((n + 1))
    done
    cat << 'EOF'
The attributes of the (uncompressed) database(s):
/var/lib/aide/aide.db
 SHA256    : eD+Jr7xjbH8fbRgwNs1lvk2rdR69LOE0
End timestamp: 2026-10-29 06:44:08 +0100 (run time: 0m 20s)
EOF
} > "${work}/aide-sample.log"
excerpt="$(get_alert_excerpt "${work}/aide-sample.log")"
printf '%s\n' "${excerpt}" > "${work}/excerpt.txt"
aide_ok=1
for path in \
    'l++++++++++++++++++: /etc/systemd/system/multi-user.target.wants/snap-gnome\x2d46\x2d2404-177.mount' \
    'f++++++++++++++++++: /etc/systemd/system/snap-gnome\x2d46\x2d2404-177.mount' \
    'l++++++++++++++++++: /etc/systemd/system/snapd.mounts.target.wants/snap-gnome\x2d46\x2d2404-177.mount' \
    'd------------------: /etc/removed-directory' \
    'd =.p.u : /etc/changed-directory' \
    'f >b... mc.C . .: /etc/changed file.txt' \
    'c++++++++++++++++: /dev/added-char' \
    'b----------------: /dev/removed-block' \
    'p++++++++++++++++: /tmp/added.fifo' \
    's++++++++++++++++: /tmp/added.sock' \
    'D++++++++++++++++: /tmp/added.door' \
    'P++++++++++++++++: /tmp/added.port' \
    '!++++++++++++++++: /tmp/type-changed' \
    '?++++++++++++++++: /tmp/unknown-type' \
    'added: /etc/plain added.txt' \
    'removed: /etc/plain removed.txt' \
    'changed: /etc/plain changed.txt' \
    'Directory: /etc/changed-directory' \
    'Link: /etc/link-detail' \
    'File: /etc/file-detail' \
    'Block device: /dev/sda' \
    'Character device: /dev/null' \
    'FIFO: /tmp/fifo-detail' \
    'Socket: /tmp/sock-detail' \
    'Door: /tmp/door-detail' \
    'Port: /tmp/port-detail' \
    'Unknown file type: /tmp/unknown-detail' \
    'Entry /etc/attr-set in databases has different attributes: +acl' \
    'f++++++++++++++++++: /etc/bulk/file-1' \
    'f++++++++++++++++++: /etc/bulk/file-130'
do
    grep -Fxq "${path}" "${work}/excerpt.txt" || aide_ok=0
done
grep -Fq 'abcdef-file-hash' "${work}/excerpt.txt" || aide_ok=0
grep -Fq "ligne(s) d'attribut supplémentaire(s) non recopiées" "${work}/excerpt.txt" || aide_ok=0
[[ "$(grep -c '/etc/bulk/file-' "${work}/excerpt.txt")" -eq 130 ]] || aide_ok=0
grep -Fq '/var/lib/aide/aide.db' "${work}/excerpt.txt" && aide_ok=0
grep -Fq 'eD+Jr7xjbH8fbRgwNs1lvk2rdR69LOE0' "${work}/excerpt.txt" && aide_ok=0
grep -Fq 'ligne(s) supplémentaire(s) non recopiées' "${work}/excerpt.txt" && aide_ok=0
if [[ "${aide_ok}" -eq 1 ]]; then
    t_pass "branch.usr.aide.paths" "chaque chemin AIDE est dans l'alerte"
else
    t_fail "branch.usr.aide.paths" "$(tr '\n' ' ' < "${work}/excerpt.txt")"
fi

t_section "conseils de faux positif"
advice_work="${ARTIFACTS}/branch/advice"
rm -rf "${advice_work}"
mkdir -p "${advice_work}/base/cron"
hold_note="Une classe de ce journal n'est pas un faux positif à enregistrer. Ne lancez pas la commande ci-dessous tant qu'elle est présente."
MAIL_ALERTS=0
BASE="${advice_work}/base"

unset AIDE_REFRESH RKHUNTER_REFRESH CHKROOTKIT_IGNORE DEBSUMS_IGNORE NOTE NOTE_CMD ADVICE ADVICE_HOLD || true
snap_log="${advice_work}/aide-snap.log"
snap_alert="${advice_work}/aide-snap.alert"
cat > "${snap_log}" << 'EOF'
l++++++++++++++++++: /etc/systemd/system/multi-user.target.wants/snap-gnome\x2d46\x2d2404-177.mount
f++++++++++++++++++: /etc/systemd/system/snap-gnome\x2d46\x2d2404-177.mount
l++++++++++++++++++: /etc/systemd/system/snapd.mounts.target.wants/snap-gnome\x2d46\x2d2404-177.mount
EOF
LOG="${snap_log}" LOG_FILE="${snap_log}" ALERT_FILE="${snap_alert}" MODULE_NAME="Aide" \
    AIDE_REFRESH=1 BASE="${BASE}" MAIL_ALERTS=0 \
    log_alert "AIDE: changements détectés (code 1, détail ${snap_log})"
snap_ok=1
for path in \
    'l++++++++++++++++++: /etc/systemd/system/multi-user.target.wants/snap-gnome\x2d46\x2d2404-177.mount' \
    'f++++++++++++++++++: /etc/systemd/system/snap-gnome\x2d46\x2d2404-177.mount' \
    'l++++++++++++++++++: /etc/systemd/system/snapd.mounts.target.wants/snap-gnome\x2d46\x2d2404-177.mount'
do
    grep -Fq "${path}" "${snap_alert}" || snap_ok=0
done
grep -Fq "snap info gnome-46-2404" "${snap_alert}" || snap_ok=0
grep -Fq 'Unité de montage snapd' "${snap_alert}" || snap_ok=0
grep -Fq 'publisher: canonical' "${snap_alert}" || snap_ok=0
grep -Fq "sudo bash ${BASE}/service/aide/refresh-db.sh" "${snap_alert}" || snap_ok=0
grep -Fq "${hold_note}" "${snap_alert}" && snap_ok=0
snap_at="$(grep -n 'snap info gnome-46-2404' "${snap_alert}" | head -n 1 | cut -d: -f1 || true)"
refresh_at="$(grep -n 'service/aide/refresh-db.sh' "${snap_alert}" | head -n 1 | cut -d: -f1 || true)"
[[ -n "${snap_at}" && -n "${refresh_at}" && "${snap_at}" -lt "${refresh_at}" ]] || snap_ok=0
[[ "${ADVICE_HOLD:-0}" == "0" ]] || snap_ok=0
if [[ "${snap_ok}" -eq 1 ]]; then
    t_pass "branch.usr.aide.advice" "conseil snap puis commande de base"
else
    t_fail "branch.usr.aide.advice" "$(tr '\n' ' ' < "${snap_alert}" 2>/dev/null || true)"
fi

en_alert="${advice_work}/aide-snap-en.alert"
saved_lang="${LANGUAGE:-fr}"
LANGUAGE=en
TEXT_READY=0
LOG="${snap_log}" LOG_FILE="${snap_log}" ALERT_FILE="${en_alert}" MODULE_NAME="Aide" \
    AIDE_REFRESH=1 BASE="${BASE}" MAIL_ALERTS=0 \
    log_alert "AIDE: changes detected (code 1, detail ${snap_log})"
en_ok=1
grep -Fq 'snapd mount unit' "${en_alert}" || en_ok=0
grep -Fq "sudo bash ${BASE}/service/aide/refresh-db.sh" "${en_alert}" || en_ok=0
en_title="$(grep -n 'snapd mount unit' "${en_alert}" | head -n 1 | cut -d: -f1 || true)"
en_cmd="$(grep -n 'service/aide/refresh-db.sh' "${en_alert}" | head -n 1 | cut -d: -f1 || true)"
[[ -n "${en_title}" && -n "${en_cmd}" && "${en_title}" -lt "${en_cmd}" ]] || en_ok=0
LANGUAGE="${saved_lang}"
TEXT_READY=0
if [[ "${en_ok}" -eq 1 ]]; then
    t_pass "branch.usr.aide.advice.en" "titre anglais puis commande de base"
else
    t_fail "branch.usr.aide.advice.en" "$(tr '\n' ' ' < "${en_alert}" 2>/dev/null || true)"
fi

unset AIDE_REFRESH RKHUNTER_REFRESH CHKROOTKIT_IGNORE NOTE NOTE_CMD ADVICE ADVICE_HOLD || true
echo_log="${advice_work}/chk-echo.log"
echo_alert="${advice_work}/chk-echo.alert"
printf '%s\n' "Checking \`echo'... INFECTED" > "${echo_log}"
LOG="${echo_log}" LOG_FILE="${echo_log}" ALERT_FILE="${echo_alert}" MODULE_NAME="Chkrootkit" \
    CHKROOTKIT_IGNORE=1 BASE="${BASE}" MAIL_ALERTS=0 \
    log_alert "chkrootkit: ligne infectée"
echo_ok=1
grep -Fq 'debsums' "${echo_alert}" || echo_ok=0
grep -Fq 'dpkg -V' "${echo_alert}" || echo_ok=0
grep -Fq "for c in echo" "${echo_alert}" || echo_ok=0
grep -Fq "service/chkrootkit/ignore-log.sh '${echo_log}'" "${echo_alert}" || echo_ok=0
grep -Fq "${hold_note}" "${echo_alert}" && echo_ok=0
echo_at="$(grep -n 'debsums' "${echo_alert}" | head -n 1 | cut -d: -f1 || true)"
ignore_at="$(grep -n 'service/chkrootkit/ignore-log.sh' "${echo_alert}" | head -n 1 | cut -d: -f1 || true)"
[[ -n "${echo_at}" && -n "${ignore_at}" && "${echo_at}" -lt "${ignore_at}" ]] || echo_ok=0
[[ "${ADVICE_HOLD:-0}" == "0" ]] || echo_ok=0
if [[ "${echo_ok}" -eq 1 ]]; then
    t_pass "branch.usr.chk.echo" "conseil debsums puis commande d'ignore"
else
    t_fail "branch.usr.chk.echo" "$(tr '\n' ' ' < "${echo_alert}" 2>/dev/null || true)"
fi

unset AIDE_REFRESH CHKROOTKIT_IGNORE RKHUNTER_REFRESH NOTE NOTE_CMD ADVICE ADVICE_HOLD || true
unk_log="${advice_work}/aide-unknown.log"
unk_alert="${advice_work}/aide-unknown.alert"
printf '%s\n' 'f++++++++++++++++++: /var/opt/not-catalog/evil.bin' > "${unk_log}"
LOG="${unk_log}" LOG_FILE="${unk_log}" ALERT_FILE="${unk_alert}" MODULE_NAME="Aide" \
    AIDE_REFRESH=1 BASE="${BASE}" MAIL_ALERTS=0 \
    log_alert "AIDE: changements détectés (code 1, détail ${unk_log})"
unk_ok=1
grep -Fq '/var/opt/not-catalog/evil.bin' "${unk_alert}" || unk_ok=0
grep -Fq 'Ligne AIDE sans classe' "${unk_alert}" || unk_ok=0
grep -Fq "${hold_note}" "${unk_alert}" || unk_ok=0
grep -Fq "sudo bash ${BASE}/service/aide/refresh-db.sh" "${unk_alert}" || unk_ok=0
unk_at="$(grep -n 'Ligne AIDE sans classe' "${unk_alert}" | head -n 1 | cut -d: -f1 || true)"
unk_cmd="$(grep -n 'service/aide/refresh-db.sh' "${unk_alert}" | head -n 1 | cut -d: -f1 || true)"
[[ -n "${unk_at}" && -n "${unk_cmd}" && "${unk_at}" -lt "${unk_cmd}" ]] || unk_ok=0
[[ "${ADVICE_HOLD:-1}" == "1" ]] || unk_ok=0
if [[ "${unk_ok}" -eq 1 ]]; then
    t_pass "branch.usr.aide.unknown" "ligne inconnue, commande finale retenue"
else
    t_fail "branch.usr.aide.unknown" "$(tr '\n' ' ' < "${unk_alert}" 2>/dev/null || true)"
fi

unset AIDE_REFRESH CHKROOTKIT_IGNORE NOTE NOTE_CMD ADVICE ADVICE_HOLD || true
uid_log="${advice_work}/rk-uid.log"
uid_alert="${advice_work}/rk-uid.alert"
printf '%s\n' "Warning: User 'toor' has a UID of 0" > "${uid_log}"
LOG="${uid_log}" LOG_FILE="${uid_log}" ALERT_FILE="${uid_alert}" MODULE_NAME="Rkhunter" \
    RKHUNTER_REFRESH=1 BASE="${BASE}" MAIL_ALERTS=0 \
    log_alert "rkhunter warnings"
uid_ok=1
grep -Fq 'UID 0' "${uid_alert}" || uid_ok=0
grep -Fq "${hold_note}" "${uid_alert}" || uid_ok=0
grep -Fq "sudo bash ${BASE}/service/rkhunter/refresh-db.sh" "${uid_alert}" || uid_ok=0
uid_at="$(grep -n 'UID 0' "${uid_alert}" | head -n 1 | cut -d: -f1 || true)"
uid_cmd="$(grep -n 'service/rkhunter/refresh-db.sh' "${uid_alert}" | head -n 1 | cut -d: -f1 || true)"
[[ -n "${uid_at}" && -n "${uid_cmd}" && "${uid_at}" -lt "${uid_cmd}" ]] || uid_ok=0
[[ "${ADVICE_HOLD:-0}" == "1" ]] || uid_ok=0
if [[ "${uid_ok}" -eq 1 ]]; then
    t_pass "branch.usr.rk.uid" "UID 0, commande finale retenue"
else
    t_fail "branch.usr.rk.uid" "$(tr '\n' ' ' < "${uid_alert}" 2>/dev/null || true)"
fi

unset AIDE_REFRESH RKHUNTER_REFRESH CHKROOTKIT_IGNORE NOTE NOTE_CMD ADVICE ADVICE_HOLD || true
if python3 "$(locate_python_directory)/check/advice.py" "${parent}/share/core/watchdog/alert-advice.txt"
then
    t_pass "branch.usr.advice.catalog" "79 classes avec commande, retour bénin et retour malveillant"
else
    t_fail "branch.usr.advice.catalog" "catalogue incomplet"
fi

t_section "chkrootkit silencieux"
decide="${T_ROOT}/../share/python/alert/decide.py"
if python3 -c '
import importlib.util
import sys
spec = importlib.util.spec_from_file_location("alert_decide", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
silent = "2026-11-26T09:59:12+01:00 chkrootkit silencieux (OK)"
assert not mod.line_interesting(silent)
assert mod.line_interesting("Warning: PermitRootLogin has not been set.")
assert mod.line_interesting("INFECTED")
assert mod.line_interesting("eth0: PROMISC")
assert mod.line_interesting("/etc/ld.so.preload")
assert mod.line_interesting("promiscuous mode")
' "${decide}"
then
    t_pass "branch.usr.chk.silent" "une ligne silencieuse ne contient pas le jeton rootkit"
else
    t_fail "branch.usr.chk.silent" "chkrootkit silencieux est encore un constat"
fi

for id in usr.collect.install usr.base usr.integrity.bin usr.integrity.list usr.integrity.stamp usr.behavior.bin usr.behavior.stamp usr.egress.bin usr.egress.stamp usr.egress.table usr.isolate.state usr.net.ufw usr.boot.order usr.boot.timer usr.boot.scan-timer usr.periodic.timer usr.clamav.lock usr.clamav.deny usr.conf.order usr.conf.base; do
    if grep -q "${id}" "${probe}"; then
        t_pass "probe.id.${id}" "présent"
    else
        t_fail "probe.id.${id}" "absent de vm-probe.sh"
    fi
done
for unit in auditd clamav-daemon clamav-freshclam clamonacc fail2ban crowdsec; do
    if grep -q "for unit in auditd clamav-daemon clamav-freshclam clamonacc fail2ban crowdsec; do" "${probe}"; then
        t_pass "probe.id.usr.service.${unit}" "présent"
    else
        t_fail "probe.id.usr.service.${unit}" "boucle absente"
    fi
done

t_section "langue"
if grep -q 'LANGUAGE="fr"' "${T_ROOT}/config/user.conf" \
    && awk '
        /^[[:space:]]*if \[\[ "\$\{1:-\}" == "--check" \]\]; then/ { check = NR }
        /^[[:space:]]*ask_language$/ { ask = NR }
        ask && /prompt / && !prompt { prompt = NR }
        END { exit !(check && ask && prompt && check < ask && ask < prompt) }
      ' "${T_ROOT}/script/configure.sh"
then
    t_pass "text.language" "LANGUAGE=fr et la question précède les autres"
else
    t_fail "text.language" "langue absente du test ou question trop tard"
fi
if python3 "$(locate_python_directory)/check/locale.py" keys "${T_ROOT}/../share/locale"
then
    t_pass "text.parity" "mêmes clés en en, fr, de, es"
else
    t_fail "text.parity" "une clé manque dans une langue"
fi

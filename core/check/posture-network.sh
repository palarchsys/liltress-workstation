#!/usr/bin/env bash
# =============================================================================
# File       : core/check/posture-network.sh
# Updated at : 2026-12-21
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Read the installed firewall, resolver, and expose paths.
# Note       : Read-only. No service is restarted.
# Tool       : shellcheck disable=SC1091
# -----------------------------------------------------------------------------


# shellcheck disable=SC1091
# The default policy is the exposure when no later rule matches.
check_posture_ufw_incoming() {
    local status_text policy status
    status_text="$(LANG=C LC_ALL=C LANGUAGE=C ufw status verbose 2>/dev/null || true)"
    policy="unknown"
    if [[ "$status_text" =~ Default:[[:space:]]*([^[:space:],]+)[[:space:]]*\(incoming\) ]]; then
        policy="${BASH_REMATCH[1]}"
    fi
    status="fail"
    if [[ "$policy" == "deny" ]]; then
        status="pass"
    fi
    write_posture_case "ufw-incoming" "posture.why.ufw-incoming" "posture.how.ufw-incoming" "Incoming policy is ${policy}" "$status" "posture.fix.ufw-incoming"
}

# The workstation may call out. The server may not.
check_posture_ufw_outgoing() {
    local status_text policy expected_policy status
    status_text="$(LANG=C LC_ALL=C LANGUAGE=C ufw status verbose 2>/dev/null || true)"
    policy="unknown"
    expected_policy="deny"
    if check_workstation; then
        expected_policy="allow"
    fi
    if [[ "$status_text" =~ \(incoming\),[[:space:]]*([^[:space:],]+)[[:space:]]*\(outgoing\) ]]; then
        policy="${BASH_REMATCH[1]}"
    fi
    status="fail"
    if [[ "$policy" == "$expected_policy" ]]; then
        status="pass"
    fi
    write_posture_case "ufw-outgoing" "posture.why.ufw-outgoing" "posture.how.ufw-outgoing" "Outgoing policy is ${policy}" "$status" "posture.fix.ufw-outgoing"
}

# A saved Ethernet or Wi-Fi link still asking for IPv6 fails the case.
read_posture_ipv6_nm_links() {
    local uuid ctype method
    command -v nmcli >/dev/null 2>&1 || return 0
    while IFS=: read -r uuid ctype; do
        [[ -n "${uuid}" ]] || continue
        case "${ctype}" in
            802-3-ethernet | 802-11-wireless | gsm | cdma) ;;
            *) continue ;;
        esac
        method="$(nmcli -g ipv6.method connection show "${uuid}" 2>/dev/null || true)"
        [[ "${method}" == "disabled" ]] || NM_VALUE="auto"
    done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null || true)
}

# Workstation links keep ipv6.method disabled.
read_posture_ipv6_nm() {
    NM_VALUE="skip"
    check_workstation || return 0
    NM_VALUE="absent"
    if grep -qxF 'ipv6.method=disabled' /etc/NetworkManager/conf.d/91-liltress-workstation-ipv6.conf 2>/dev/null; then
        NM_VALUE="disabled"
    fi
    read_posture_ipv6_nm_links
}

# Sysctl, UFW, and NetworkManager must agree, or a reboot can bring IPv6 back.
check_posture_ipv6() {
    local all_value default_value ufw_value status
    all_value="$(sysctl -n net.ipv6.conf.all.disable_ipv6 2>/dev/null || true)"
    default_value="$(sysctl -n net.ipv6.conf.default.disable_ipv6 2>/dev/null || true)"
    ufw_value="absent"
    if [[ -r /etc/default/ufw ]] && grep -qxF 'UFW_IPV6=no' /etc/default/ufw 2>/dev/null; then
        ufw_value="no"
    fi
    read_posture_ipv6_nm
    status="fail"
    if [[ "$all_value" == "1" && "$default_value" == "1" && "$ufw_value" == "no" ]]; then
        status="pass"
    fi
    if [[ "${NM_VALUE}" != "skip" && "${NM_VALUE}" != "disabled" ]]; then
        status="fail"
    fi
    write_posture_case "ipv6" "posture.why.ipv6" "posture.how.ipv6" "IPv6 all=${all_value:-absent} default=${default_value:-absent} UFW_IPV6=${ufw_value} NM=${NM_VALUE}" "$status" "posture.fix.ipv6"
}

# A wildcard on port 53 answers every interface.
check_posture_unbound() {
    local result_text status
    result_text="$(ss -lntu 2>/dev/null | awk '
        {
            for (column = 1; column <= NF; column++) {
                if ($column !~ /:53$/) continue
                seen = 1
                address = $column
                sub(/:53$/, "", address)
                if (address == "127.0.0.1") loopback = 1
                if (address == "0.0.0.0" || address == "[::]" || address == "*" || address == "::" || address == "[*]") wildcard = 1
                break
            }
        }
        END {
            if (NR == 0) print "Port 53 status is unknown"
            else if (!seen) print "Port 53 is not listening"
            else if (wildcard) print "Port 53 listens on a wildcard"
            else if (!loopback) print "Port 53 does not listen on 127.0.0.1"
            else print "Port 53 listens on 127.0.0.1"
        }
    ' || true)"
    if [[ -z "$result_text" ]]; then
        result_text="Port 53 status is unknown"
    fi
    status="fail"
    if [[ "$result_text" == "Port 53 listens on 127.0.0.1" ]]; then
        status="pass"
    fi
    write_posture_case "unbound" "posture.why.unbound" "posture.how.unbound" "$result_text" "$status" "posture.fix.unbound"
}

# An open 22/tcp from Anywhere leaves Tailscale optional.
check_posture_ssh_tailscale() {
    local result_text status
    result_text="$(LANG=C ufw status 2>/dev/null | awk '
        /OpenSSH via Tailscale only/ { comment = 1 }
        /ALLOW/ || /LIMIT/ {
            body = $0
            sub(/#.*/, "", body)
            left = body
            sub(/ALLOW.*/, "", left)
            sub(/LIMIT.*/, "", left)
            if ((left ~ /(^|[^0-9])22([^0-9]|$)/ || left ~ /(^|[^0-9])2501([^0-9]|$)/ || left ~ /SSH/) && body ~ /tailscale0/) {
                scoped = 1
            }
            if (left ~ /22\/tcp/ && body ~ /Anywhere/ && body !~ /tailscale0/) {
                open_port = 1
            }
        }
        END {
            if (NR == 0) {
                print "SSH status is unknown"
            } else if (open_port) {
                print "22/tcp is allowed from Anywhere"
            } else if (scoped || comment) {
                print "SSH is limited to Tailscale"
            } else {
                print "SSH has no Tailscale allow"
            }
        }
    ' || true)"
    if [[ -z "$result_text" ]]; then
        result_text="SSH status is unknown"
    fi
    status="fail"
    if [[ "$result_text" == "SSH is limited to Tailscale" ]]; then
        status="pass"
    fi
    write_posture_case "ssh-tailscale" "posture.why.ssh-tailscale" "posture.how.ssh-tailscale" "$result_text" "$status" "posture.fix.ssh-tailscale"
}

# Anywhere to Anywhere would route traffic this host does not own.
check_posture_forward() {
    local result_text status
    result_text="$(LANG=C ufw status verbose 2>/dev/null | awk '
        /Status:/ { saw = 1 }
        {
            line = $0
            sub(/#.*/, "", line)
            key = ""
            if (index(line, "ALLOW FORWARD")) key = "ALLOW FORWARD"
            else if (index(line, "ALLOW FWD")) key = "ALLOW FWD"
            if (key == "") next
            pos = index(line, key)
            to_side = substr(line, 1, pos - 1)
            from_side = substr(line, pos + length(key))
            gsub(/^[ \t]+|[ \t]+$/, "", to_side)
            gsub(/^[ \t]+|[ \t]+$/, "", from_side)
            sub(/^\[[0-9 ]+\][ \t]*/, "", to_side)
            if (to_side != "Anywhere" && to_side != "Anywhere (v6)") next
            if (from_side == "Anywhere" || from_side == "Anywhere (v6)") bad = 1
        }
        END {
            if (!saw) print "UFW forward status is unknown"
            else if (bad) print "Forward allow is Anywhere to Anywhere"
            else print "No forward from Anywhere to Anywhere"
        }
    ' || true)"
    if [[ -z "$result_text" ]]; then
        result_text="UFW forward status is unknown"
    fi
    status="fail"
    if [[ "$result_text" == "No forward from Anywhere to Anywhere" ]]; then
        status="pass"
    fi
    write_posture_case "forward" "posture.why.forward" "posture.how.forward" "$result_text" "$status" "posture.fix.forward"
}

# The ban service stays active without a public socket.
check_posture_fail2ban() {
    local active_state result_text status
    active_state="$(systemctl is-active fail2ban 2>/dev/null || true)"
    status="fail"
    result_text="fail2ban is ${active_state:-absent}"
    if [[ "$active_state" == "active" ]]; then
        result_text="$(ss -lntup 2>/dev/null | awk '
            /fail2ban/ {
                found = 0
                for (column = 1; column <= NF; column++) {
                    if ($column !~ /:[0-9]+$/) continue
                    found = 1
                    address = $column
                    sub(/:[0-9]+$/, "", address)
                    if (address != "127.0.0.1" && address != "[::1]" && address != "::1" && address !~ /^127\./) public = 1
                    break
                }
                if (!found) public = 1
            }
            END {
                if (NR == 0) print "fail2ban listen status is unknown"
                else if (public) print "fail2ban listens on a public address"
                else print "fail2ban is active with no public listen"
            }
        ' || true)"
        if [[ -z "$result_text" ]]; then
            result_text="fail2ban listen status is unknown"
        fi
        if [[ "$result_text" == "fail2ban is active with no public listen" ]]; then
            status="pass"
        fi
    fi
    write_posture_case "fail2ban" "posture.why.fail2ban" "posture.how.fail2ban" "$result_text" "$status" "posture.fix.fail2ban"
}

# No crowdsec socket is still a closed expose path.
check_posture_crowdsec() {
    local result_text status
    result_text="$(ss -lntup 2>/dev/null | awk '
        /crowdsec/ {
            saw = 1
            found = 0
            for (column = 1; column <= NF; column++) {
                if ($column !~ /:[0-9]+$/) continue
                found = 1
                address = $column
                sub(/:[0-9]+$/, "", address)
                if (address == "0.0.0.0") open = 1
                if (address != "127.0.0.1" && address != "[::1]" && address != "::1") foreign = 1
                break
            }
            if (!found) foreign = 1
        }
        END {
            if (NR == 0) print "crowdsec listen status is unknown"
            else if (!saw) print "crowdsec is absent"
            else if (open) print "crowdsec listens on 0.0.0.0"
            else if (foreign) print "crowdsec listens outside loopback"
            else print "crowdsec listens on loopback"
        }
    ' || true)"
    if [[ -z "$result_text" ]]; then
        result_text="crowdsec listen status is unknown"
    fi
    status="fail"
    if [[ "$result_text" == "crowdsec is absent" || "$result_text" == "crowdsec listens on loopback" ]]; then
        status="pass"
    fi
    write_posture_case "crowdsec" "posture.why.crowdsec" "posture.how.crowdsec" "$result_text" "$status" "posture.fix.crowdsec"
}

# A loaded policy still does nothing while the firewall is stopped.
check_posture_ufw_active() {
    local state="inactive" status="fail"
    if LANG=C LC_ALL=C LANGUAGE=C ufw status 2>/dev/null | grep -qw "Status: active"; then
        state="active"
        status="pass"
    fi
    write_posture_case "ufw-active" "posture.why.ufw-active" "posture.how.ufw-active" "${state}" "${status}" "posture.fix.ufw-active"
}

# Report firewall, resolver, and expose paths in one pass.
run_posture_network() {
    check_posture_ufw_active
    check_posture_ufw_incoming
    check_posture_ufw_outgoing
    check_posture_ipv6
    check_posture_unbound
    check_posture_ssh_tailscale
    check_posture_forward
    check_posture_fail2ban
    check_posture_crowdsec
}

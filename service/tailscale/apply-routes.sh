#!/usr/bin/env bash
# =============================================================================
# File       : service/tailscale/apply-routes.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Keep ordinary traffic on the host default route.
# Note       : Only 100.64.0.0/10 consults Tailscale table 52.
# Note       : A missing router is a failure, not a silent success.
# -----------------------------------------------------------------------------


# One priority can hold several copies. Stop when the priority is empty.
clear_tailscale_rule() {
    local prio="$1" guard=0
    while ((guard < 8)); do
        ip -4 rule del priority "${prio}" >/dev/null 2>&1 || return 0
        guard=$((guard + 1))
    done
}

# A miss in table 52 would fall through to main and into the VPN.
add_tailscale_prefix() {
    local net_prio="$1" rest_prio="$2"
    ip link show tailscale0 >/dev/null 2>&1 || return 1
    ip -4 rule show | grep -q 'lookup 52' || return 1
    clear_tailscale_rule "${net_prio}"
    clear_tailscale_rule "${rest_prio}"
    ip -4 route replace 100.64.0.0/10 dev tailscale0 table 52 || return 1
    ip -4 rule add priority "${net_prio}" to 100.64.0.0/10 lookup 52 || return 1
    ip -4 rule add priority "${rest_prio}" lookup main || return 1
    ip -4 rule show priority "${net_prio}" | grep -q '100.64.0.0/10' || return 1
    ip -4 rule show priority "${rest_prio}" | grep -q 'lookup main' || return 1
    ip -4 route show table 52 | grep -q '100.64.0.0/10'
}

# tailscaled programs table 52 after the process is up, and may rewrite it once.
apply_tailscale_routes() {
    local net_prio=5260 rest_prio=5265 guard=0
    while ((guard < 60)); do
        if add_tailscale_prefix "${net_prio}" "${rest_prio}"; then
            sleep 2
            add_tailscale_prefix "${net_prio}" "${rest_prio}" && return 0
        fi
        sleep 1
        guard=$((guard + 1))
    done
    return 1
}
set -euo pipefail

apply_tailscale_routes

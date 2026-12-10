#!/usr/bin/env bash
# =============================================================================
# File       : service/panel/tailnet.sh
# Updated at : 2026-12-10
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Record the tailnet IPv4 address for the panel listener.
# Note       : A missing address stops the unit so systemd can restart it.
# -----------------------------------------------------------------------------


# A missing tailnet address must fail the unit. An empty value would publish localhost.
write_panel_tailnet() {
    local address=""
    if command -v tailscale >/dev/null 2>&1; then
        address="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
    fi
    case "${address}" in
        100.*) ;;
        *) exit 1 ;;
    esac
    install -d -m 755 /run/liltress-panel
    printf 'PANEL_TAILNET_IP=%s\n' "${address}" >/run/liltress-panel/bind.env
    chmod 644 /run/liltress-panel/bind.env
}

set -euo pipefail
write_panel_tailnet

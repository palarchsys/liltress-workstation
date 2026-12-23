#!/usr/bin/env python3
# =============================================================================
# File       : python/host/boot-duration.py
# Updated at : 2026-12-23
# Creator    : palarchsys
# =============================================================================


# -----------------------------------------------------------------------------
# Purpose    : Convert one systemd CPUQuotaPerSecUSec span into whole milliseconds.
# Note       : A 200 percent quota is 2s. systemd also prints spans such as 500ms.
# -----------------------------------------------------------------------------


import sys


def get_millisecond(span):
    # systemd writes s, ms, or us. A bare integer is already milliseconds.
    text = span.strip()
    if text == "infinity" or text == "":
        return 0
    if text.endswith("ms"):
        return int(round(float(text[:-2])))
    if text.endswith("us"):
        return int(round(float(text[:-2]) / 1000.0))
    if text.endswith("s"):
        return int(round(float(text[:-1]) * 1000.0))
    if text.isdigit():
        return int(text)
    return 0


if __name__ == "__main__":
    print(get_millisecond(sys.argv[1]))

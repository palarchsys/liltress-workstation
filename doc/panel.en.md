<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-1f6feb?style=for-the-badge)](panel.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](panel.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](panel.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](panel.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Panel

![Ubuntu 26.04 or newer](https://img.shields.io/badge/Ubuntu-26.04%2B-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)
![Unbound](https://img.shields.io/badge/DNS-Unbound-0055A4?style=for-the-badge)
![UFW](https://img.shields.io/badge/firewall-UFW-0055A4?style=for-the-badge)
![Tailscale](https://img.shields.io/badge/network-Tailscale-0055A4?style=for-the-badge)
![Crowdsec](https://img.shields.io/badge/ids-Crowdsec-0055A4?style=for-the-badge)
![Fail2Ban](https://img.shields.io/badge/ban-Fail2Ban-0055A4?style=for-the-badge)
![AIDE](https://img.shields.io/badge/integrity-AIDE-2ea44f?style=for-the-badge)
![ClamAV](https://img.shields.io/badge/antivirus-ClamAV-2ea44f?style=for-the-badge)
![Lynis](https://img.shields.io/badge/audit-Lynis-2ea44f?style=for-the-badge)
![RKHunter](https://img.shields.io/badge/rootkit-RKHunter-2ea44f?style=for-the-badge)
![AuditD](https://img.shields.io/badge/watch-AuditD-2ea44f?style=for-the-badge)
![CKRootkit](https://img.shields.io/badge/check-CKRootkit-2ea44f?style=for-the-badge)

Liltress Workstation prepares an Ubuntu 26.04 or newer workstation.<br/>
Hardening and installation of the security services.<br/>

</div>

<br/>

## ☰ Menu

- [Configuration](config.en.md)
- [Services](services.en.md)
- [System](system.en.md)
- **Panel**
- [VPN](vpn.en.md)
- [Commands](commands.en.md)

<br/>

<a id="control"></a>

## 📋 Control panel

The panel gathers the watch over the workstation in one place. Each root directory shows the services that scan it, and from there AIDE, ClamAV and Clamonacc open or close those directories, disable a base exclusion, or add a target. Rkhunter, Chkrootkit, Auditd and the fingerprint keep the targets already chosen and take new ones in the same way. Between two dates, a chosen alert can be downloaded as an archive or deleted, and the whole range can be cleared. The VPN shows its state, turns VPN mode on, reloads the network rule, and receives an OpenVPN or WireGuard profile.

- http://lil.tress

<a id="login"></a>

## 📋 Login

<img src="media/login-login.png" alt="Panel login" width="100%">

<img src="media/login-reset.png" alt="Panel reset" width="100%">

<a id="mosaic"></a>

## 📋 Mosaic

<img src="media/mosaic-mosaic.png" alt="Panel mosaic" width="100%">

<a id="files"></a>

## 📋 File checks

<img src="media/files-aide.png" alt="Panel AIDE" width="100%">

<img src="media/files-clamav.png" alt="Panel ClamAV" width="100%">

<img src="media/files-clamonacc.png" alt="Panel Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

<img src="media/rootkit-rkhunter.png" alt="Panel Rkhunter" width="100%">

<img src="media/rootkit-chkrootkit.png" alt="Panel Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Audit

<img src="media/audit-auditd.png" alt="Panel Auditd" width="100%">

<img src="media/audit-fingerprint.png" alt="Panel fingerprint" width="100%">

<a id="alerts"></a>

## 📋 Alerts

<img src="media/alerts-alerts.png" alt="Panel alerts" width="100%">

<a id="vpn"></a>

## 📋 VPN

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

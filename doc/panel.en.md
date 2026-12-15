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

<a id="login"></a>

## 📋 Login

The gate asks for a PIN of 8 digits.<br/>
The button opens the mosaic.<br/>
A link sends a new PIN.

<img src="media/login-login.png" alt="Panel login" width="100%">

The page title is Code oublié.<br/>
It sends a new PIN when the previous one is lost.

<img src="media/login-reset.png" alt="Panel reset" width="100%">

<a id="mosaic"></a>

## 📋 Mosaic

The page title is Sécurité.<br/>
Each root directory, from /bin and /boot to /dev, /etc and /home, lists the services that scan it.

<img src="media/mosaic-mosaic.png" alt="Panel mosaic" width="100%">

<a id="files"></a>

## 📋 File checks

The page lists the scanned root directories, each with a switch.<br/>
It also shows the base targets, a control to disable a base exclusion, and a control to add a target.

<img src="media/files-aide.png" alt="Panel AIDE" width="100%">

The page lists the scanned root directories, the base targets, a control to disable a base exclusion, and a control to add a target.

<img src="media/files-clamav.png" alt="Panel ClamAV" width="100%">

The page lists the scanned root directories, the base targets, a control to disable a base exclusion, and a control to add a target under those roots.

<img src="media/files-clamonacc.png" alt="Panel Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

The page lists the folders and files chosen for the scan.<br/>
A second section adds a target.

<img src="media/rootkit-rkhunter.png" alt="Panel Rkhunter" width="100%">

The page lists the base targets, then the active targets.

<img src="media/rootkit-chkrootkit.png" alt="Panel Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Audit

The page lists the scanned files.<br/>
A second section adds a target.

<img src="media/audit-auditd.png" alt="Panel Auditd" width="100%">

The page lists the scanned files.<br/>
A second section adds a target.

<img src="media/audit-fingerprint.png" alt="Panel fingerprint" width="100%">

<a id="alerts"></a>

## 📋 Alerts

A date range filters the list, with a start date and an end date.<br/>
The chosen alert can be downloaded as an archive or deleted.<br/>
One button deletes every alert in the range.

<img src="media/alerts-alerts.png" alt="Panel alerts" width="100%">

<a id="vpn"></a>

## 📋 VPN

The page shows the VPN state.<br/>
One button turns the VPN mode on.<br/>
Another button reloads the network rule.<br/>
A form adds a profile: the protocol is OpenVPN or WireGuard, then the brand.

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

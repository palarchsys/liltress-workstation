<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](panel.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](panel.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-1f6feb?style=for-the-badge)](panel.de.md)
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

Liltress Workstation bereitet einen Ubuntu-Arbeitsplatz 26.04 oder neuer vor.<br/>
Härtung und Installation der Sicherheitsdienste.<br/>

</div>

<br/>

## ☰ Menü

- [Konfiguration](config.de.md)
- [Dienste](services.de.md)
- [System](system.de.md)
- **Panel**
- [VPN](vpn.de.md)
- [Befehle](commands.de.md)

<br/>

<a id="control"></a>

## 📋 Kontrollpanel

Das Panel versammelt die Überwachung des Arbeitsplatzes an einem Ort. Jedes Wurzelverzeichnis zeigt dort die Dienste, die es durchsuchen, und von dort öffnen oder schließen AIDE, ClamAV und Clamonacc diese Verzeichnisse, schalten einen Basisausschluss ab oder fügen ein Ziel hinzu. Rkhunter, Chkrootkit, Auditd und der Fingerabdruck behalten die bereits gewählten Ziele und nehmen auf dieselbe Weise neue auf. Zwischen zwei Daten wird der gewählte Alarm als Archiv heruntergeladen oder gelöscht, und der ganze Bereich kann geleert werden. Das VPN nennt seinen Zustand, schaltet den VPN-Modus ein, lädt die Netzregel neu und nimmt ein OpenVPN- oder WireGuard-Profil auf.

- http://lil.tress

<a id="login"></a>

## 📋 Anmeldung

<img src="media/login-login.png" alt="Panel Anmeldung" width="100%">

<img src="media/login-reset.png" alt="Panel Rücksetzen" width="100%">

<a id="mosaic"></a>

## 📋 Mosaik

<img src="media/mosaic-mosaic.png" alt="Panel Mosaik" width="100%">

<a id="files"></a>

## 📋 Dateiprüfungen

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

<img src="media/audit-fingerprint.png" alt="Panel Fingerabdruck" width="100%">

<a id="alerts"></a>

## 📋 Alarme

<img src="media/alerts-alerts.png" alt="Panel Alarme" width="100%">

<a id="vpn"></a>

## 📋 VPN

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

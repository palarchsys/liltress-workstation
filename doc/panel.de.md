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

<a id="login"></a>

## 📋 Anmeldung

Der Zugang verlangt einen PIN aus 8 Ziffern.<br/>
Die Schaltfläche öffnet das Mosaik.<br/>
Ein Link sendet einen neuen PIN.

<img src="media/login-login.png" alt="Panel Anmeldung" width="100%">

Der Seitentitel ist Code oublié.<br/>
Sie sendet einen neuen PIN, wenn der vorige verloren ist.

<img src="media/login-reset.png" alt="Panel Rücksetzen" width="100%">

<a id="mosaic"></a>

## 📋 Mosaik

Der Seitentitel ist Sécurité.<br/>
Jedes Wurzelverzeichnis, von /bin und /boot bis /dev, /etc und /home, listet die Dienste, die es durchsuchen.

<img src="media/mosaic-mosaic.png" alt="Panel Mosaik" width="100%">

<a id="files"></a>

## 📋 Dateiprüfungen

Die Seite listet die gescannten Wurzelverzeichnisse, jedes mit einem Schalter.<br/>
Sie zeigt auch die Basisziele, eine Steuerung zum Abschalten eines Basisausschlusses und eine Steuerung zum Hinzufügen eines Ziels.

<img src="media/files-aide.png" alt="Panel AIDE" width="100%">

Die Seite listet die gescannten Wurzelverzeichnisse, die Basisziele, eine Steuerung zum Abschalten eines Basisausschlusses und eine Steuerung zum Hinzufügen eines Ziels.

<img src="media/files-clamav.png" alt="Panel ClamAV" width="100%">

Die Seite listet die gescannten Wurzelverzeichnisse, die Basisziele, eine Steuerung zum Abschalten eines Basisausschlusses und eine Steuerung zum Hinzufügen eines Ziels in diesen Verzeichnissen.

<img src="media/files-clamonacc.png" alt="Panel Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

Die Seite listet die für den Scan gewählten Ordner und Dateien.<br/>
Ein zweiter Abschnitt fügt ein Ziel hinzu.

<img src="media/rootkit-rkhunter.png" alt="Panel Rkhunter" width="100%">

Die Seite listet die Basisziele, dann die aktiven Ziele.

<img src="media/rootkit-chkrootkit.png" alt="Panel Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Audit

Die Seite listet die gescannten Dateien.<br/>
Ein zweiter Abschnitt fügt ein Ziel hinzu.

<img src="media/audit-auditd.png" alt="Panel Auditd" width="100%">

Die Seite listet die gescannten Dateien.<br/>
Ein zweiter Abschnitt fügt ein Ziel hinzu.

<img src="media/audit-fingerprint.png" alt="Panel Fingerabdruck" width="100%">

<a id="alerts"></a>

## 📋 Alarme

Ein Datumsbereich filtert die Liste, mit einem Anfangsdatum und einem Enddatum.<br/>
Der gewählte Alarm kann als Archiv heruntergeladen oder gelöscht werden.<br/>
Eine Schaltfläche löscht jeden Alarm des Bereichs.

<img src="media/alerts-alerts.png" alt="Panel Alarme" width="100%">

<a id="vpn"></a>

## 📋 VPN

Die Seite zeigt den VPN-Zustand.<br/>
Eine Schaltfläche schaltet den VPN-Modus ein.<br/>
Eine andere Schaltfläche lädt die Netzregel neu.<br/>
Ein Formular fügt ein Profil hinzu: das Protokoll ist OpenVPN oder WireGuard, dann die Marke.

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

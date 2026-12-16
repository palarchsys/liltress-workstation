<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](panel.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-1f6feb?style=for-the-badge)](panel.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](panel.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](panel.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Panneau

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

Liltress Workstation prépare un poste Ubuntu 26.04 ou plus récent.<br/>
Durcissement et installation des services de sécurité.<br/>

</div>

<br/>

## ☰ Menu

- [Configuration](config.fr.md)
- [Services](services.fr.md)
- [Système](system.fr.md)
- **Panneau**
- [VPN](vpn.fr.md)
- [Commandes](commands.fr.md)

<br/>

<a id="control"></a>

## 📋 Panneau de contrôle

Le panneau réunit la surveillance du poste en un seul lieu. Chaque dossier racine y montre les services qui le parcourent, et de là AIDE, ClamAV et Clamonacc ouvrent ou ferment ces dossiers, désactivent une exclusion de base ou ajoutent une cible. Rkhunter, Chkrootkit, Auditd et l'empreinte gardent les cibles déjà choisies et en prennent de nouvelles de la même façon. Entre deux dates, l'alerte retenue se télécharge en archive ou se supprime, et toute la plage peut être effacée. Le VPN indique son état, active le mode VPN, recharge la règle réseau et reçoit un profil OpenVPN ou WireGuard.

- http://lil.tress

<a id="login"></a>

## 📋 Connexion

<img src="media/login-login.png" alt="Panneau connexion" width="100%">

<img src="media/login-reset.png" alt="Panneau réinitialisation" width="100%">

<a id="mosaic"></a>

## 📋 Mosaïque

<img src="media/mosaic-mosaic.png" alt="Panneau mosaïque" width="100%">

<a id="files"></a>

## 📋 Contrôles de fichiers

<img src="media/files-aide.png" alt="Panneau AIDE" width="100%">

<img src="media/files-clamav.png" alt="Panneau ClamAV" width="100%">

<img src="media/files-clamonacc.png" alt="Panneau Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

<img src="media/rootkit-rkhunter.png" alt="Panneau Rkhunter" width="100%">

<img src="media/rootkit-chkrootkit.png" alt="Panneau Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Audit

<img src="media/audit-auditd.png" alt="Panneau Auditd" width="100%">

<img src="media/audit-fingerprint.png" alt="Panneau empreinte" width="100%">

<a id="alerts"></a>

## 📋 Alertes

<img src="media/alerts-alerts.png" alt="Panneau alertes" width="100%">

<a id="vpn"></a>

## 📋 VPN

<img src="media/vpn-vpn.png" alt="Panneau VPN" width="100%">

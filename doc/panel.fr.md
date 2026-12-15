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

<a id="login"></a>

## 📋 Connexion

L'entrée demande un code PIN de 8 chiffres.<br/>
Le bouton ouvre la mosaïque.<br/>
Un lien envoie un nouveau code PIN.

<img src="media/login-login.png" alt="Panneau connexion" width="100%">

Le titre de la page est Code oublié.<br/>
Elle envoie un nouveau code PIN lorsque le précédent est perdu.

<img src="media/login-reset.png" alt="Panneau réinitialisation" width="100%">

<a id="mosaic"></a>

## 📋 Mosaïque

Le titre de la page est Sécurité.<br/>
Chaque répertoire racine, de /bin et /boot jusqu'à /dev, /etc et /home, liste les services qui le parcourent.

<img src="media/mosaic-mosaic.png" alt="Panneau mosaïque" width="100%">

<a id="files"></a>

## 📋 Contrôles de fichiers

La page liste les dossiers racines scannés, chacun avec un interrupteur.<br/>
Elle montre aussi les cibles de base, un contrôle pour désactiver une exclusion de base, et un contrôle pour ajouter une cible.

<img src="media/files-aide.png" alt="Panneau AIDE" width="100%">

La page liste les dossiers racines scannés, les cibles de base, un contrôle pour désactiver une exclusion de base, et un contrôle pour ajouter une cible.

<img src="media/files-clamav.png" alt="Panneau ClamAV" width="100%">

La page liste les dossiers racines scannés, les cibles de base, un contrôle pour désactiver une exclusion de base, et un contrôle pour ajouter une cible dans ces dossiers.

<img src="media/files-clamonacc.png" alt="Panneau Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

La page liste les dossiers et les fichiers choisis pour le scan.<br/>
Une seconde section ajoute une cible.

<img src="media/rootkit-rkhunter.png" alt="Panneau Rkhunter" width="100%">

La page liste les cibles de base, puis les cibles actives.

<img src="media/rootkit-chkrootkit.png" alt="Panneau Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Audit

La page liste les fichiers scannés.<br/>
Une seconde section ajoute une cible.

<img src="media/audit-auditd.png" alt="Panneau Auditd" width="100%">

La page liste les fichiers scannés.<br/>
Une seconde section ajoute une cible.

<img src="media/audit-fingerprint.png" alt="Panneau empreinte" width="100%">

<a id="alerts"></a>

## 📋 Alertes

Une plage de dates filtre la liste, avec une date de début et une date de fin.<br/>
L'alerte choisie peut être téléchargée en archive ou supprimée.<br/>
Un bouton supprime toutes les alertes de la plage.

<img src="media/alerts-alerts.png" alt="Panneau alertes" width="100%">

<a id="vpn"></a>

## 📋 VPN

La page montre l'état du VPN.<br/>
Un bouton active le mode VPN.<br/>
Un autre bouton recharge la règle réseau.<br/>
Un formulaire ajoute un profil : le protocole est OpenVPN ou WireGuard, puis la marque.

<img src="media/vpn-vpn.png" alt="Panneau VPN" width="100%">

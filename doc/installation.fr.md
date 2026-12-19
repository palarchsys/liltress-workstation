<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](installation.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-1f6feb?style=for-the-badge)](installation.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](installation.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](installation.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Installation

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
- [Panneau](panel.fr.md)
- [VPN](vpn.fr.md)
- [Commandes](commands.fr.md)

<br/>

<a id="before"></a>

## 📋 Avant de commencer

Trois points précèdent l'installation : le système, l'accès et les besoins externes.

<a id="curl"></a>

## ▪️ Curl

```bash
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y ca-certificates curl git swaks
curl -fsSL https://raw.githubusercontent.com/palarchsys/liltress-workstation/main/script/install.sh | sudo bash
```

`install.sh` remplace l'arbre installé par la branche récupérée.<br/>
Il contrôle la configuration, puis lance l'installation.<br/>
Un contrôle en échec lance le configurateur.

<a id="clone"></a>

## ▪️ Clone

Les commandes suivantes se lancent depuis `/opt/liltress-workstation`.

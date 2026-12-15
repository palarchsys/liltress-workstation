<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](services.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-1f6feb?style=for-the-badge)](services.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](services.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](services.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Services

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
- **Services**
- [Système](system.fr.md)
- [Panneau](panel.fr.md)
- [VPN](vpn.fr.md)
- [Commandes](commands.fr.md)

<br/>

<a id="base"></a>

## 📋 Base

La catégorie système installe les outils du compte, SSH et l'envoi du courrier.<br/>
Postfix n'est installé que lorsque MAIL_ALERTS vaut 1.

<table>
<tr><td><strong>openssh-server</strong></td><td>serveur SSH, connexion root refusée, mot de passe conservé</td></tr>
<tr><td><strong>ubuntu-pro-client</strong></td><td>attache la clé Ubuntu Pro</td></tr>
<tr><td><strong>acct, sysstat, libpam-pwquality</strong></td><td>comptabilité, statistiques, qualité du mot de passe</td></tr>
<tr><td><strong>rng-tools-debian, haveged</strong></td><td>sources d'entropie</td></tr>
<tr><td><strong>postfix</strong></td><td>courrier d'alerte, seulement si MAIL_ALERTS vaut 1</td></tr>
<tr><td><strong>apt-listchanges, needrestart, apt-show-versions</strong></td><td>avis de paquets et contrôles de redémarrage</td></tr>
</table>


<a id="security"></a>

## 📋 Sécurité

La catégorie sécurité installe le pare-feu, les contrôles et les outils de tunnel.<br/>
Le tunnel reste coupé tant qu'aucun profil n'est valide.

<table>
<tr><td><strong>ufw</strong></td><td>pare-feu de l'hôte</td></tr>
<tr><td><strong>usbguard</strong></td><td>appareils connus, claviers, souris, concentrateurs</td></tr>
<tr><td><strong>fail2ban</strong></td><td>bannit les échecs d'authentification répétés</td></tr>
<tr><td><strong>auditd</strong></td><td>règles d'audit des chemins choisis</td></tr>
<tr><td><strong>rkhunter</strong></td><td>contrôle rootkit et propriétés de fichiers</td></tr>
<tr><td><strong>chkrootkit</strong></td><td>contrôle rootkit, binaire /usr/sbin/chkrootkit</td></tr>
<tr><td><strong>clamav</strong></td><td>analyse à l'accès et analyse au démarrage</td></tr>
<tr><td><strong>crowdsec</strong></td><td>décisions de sécurité locales</td></tr>
<tr><td><strong>debsums</strong></td><td>sommes de contrôle des fichiers des paquets</td></tr>
<tr><td><strong>unbound</strong></td><td>résolveur local sur 127.0.0.1 port 53</td></tr>
<tr><td><strong>wireguard-tools, openvpn</strong></td><td>un tunnel, coupé tant qu'aucun profil n'est valide</td></tr>
<tr><td><strong>apparmor</strong></td><td>profils de la distribution</td></tr>
<tr><td><strong>aide</strong></td><td>base d'intégrité /var/lib/aide/aide.db</td></tr>
<tr><td><strong>unattended-upgrades</strong></td><td>origines de sécurité, pas de redémarrage automatique</td></tr>
<tr><td><strong>lynis</strong></td><td>audit de durcissement</td></tr>
</table>


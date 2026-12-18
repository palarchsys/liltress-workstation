<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](config.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-1f6feb?style=for-the-badge)](config.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](config.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](config.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Configuration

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

- **Configuration**
- [Services](services.fr.md)
- [Système](system.fr.md)
- [Panneau](panel.fr.md)
- [VPN](vpn.fr.md)
- [Commandes](commands.fr.md)

<br/>

<a id="project"></a>

## 📋 Projet

Ces noms identifient l'arbre du poste.<br/>
Ils sont dans global.conf, mode 644.

<table>
<tr><td><strong>PROJECT_NAME</strong></td><td>texte</td><td>Liltress Workstation</td></tr>
<tr><td><strong>PROJECT_VERSION</strong></td><td>0.2</td><td>trois nombres au plus</td></tr>
<tr><td><strong>PROJECT_SLUG</strong></td><td>liltress-workstation</td><td>slug fixe</td></tr>
<tr><td><strong>CONFIG_BASE_DIRECTORY</strong></td><td>/opt/liltress-workstation</td><td>racine installée</td></tr>
<tr><td><strong>SECRET_DIRECTORY</strong></td><td>/opt/liltress-workstation/secrets</td><td>répertoire des secrets</td></tr>
<tr><td><strong>CONFIG_PREPARED</strong></td><td>1</td><td>fichier déjà écrit</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

Les noms SSH sont conservés dans secrets.conf.<br/>
Le fichier secrets.conf reste en mode 600.

<table>
<tr><td><strong>LANGUAGE</strong></td><td>en, fr, de ou es</td><td>secrets.conf, choisi à l'installation</td></tr>
<tr><td><strong>SSH_USER</strong></td><td>choisi à l'installation</td><td>compte de secrets.conf</td></tr>
<tr><td><strong>SSH_GROUP</strong></td><td>choisi à l'installation</td><td>groupe de secrets.conf</td></tr>
<tr><td><strong>SSH_PORT</strong></td><td>choisi à l'installation</td><td>de 1024 à 65535</td></tr>
<tr><td><strong>SSH_SERVICE_NAME</strong></td><td>ssh</td><td>nom du service</td></tr>
<tr><td><strong>SSH_BANNER_PATH</strong></td><td>/etc/ssh/sshd_banner</td><td>fichier de bannière</td></tr>
<tr><td><strong>SSH_MAX_AUTH_TRIES</strong></td><td>3</td><td>de 1 à 10</td></tr>
<tr><td><strong>SSH_LOGIN_GRACE_TIME</strong></td><td>20</td><td>de 10 à 120</td></tr>
</table>


<a id="lock"></a>

## 📋 Verrouillage

Les valeurs de verrouillage sont dans global.conf.<br/>
PAM et faillock les lisent.

<table>
<tr><td><strong>PAM_PASSWORD_MIN_LENGTH</strong></td><td>12</td><td>de 8 à 32</td></tr>
<tr><td><strong>FAILLOCK_DENY</strong></td><td>5</td><td>de 3 à 20</td></tr>
<tr><td><strong>FAILLOCK_UNLOCK</strong></td><td>900</td><td>secondes, de 60 à 86400</td></tr>
<tr><td><strong>FAILLOCK_FAIL_INTERVAL</strong></td><td>900</td><td>secondes, de 60 à 86400</td></tr>
</table>


<a id="mail"></a>

## 📋 Courrier

Le courrier reste coupé tant que MAIL_ALERTS n'est pas 1.<br/>
Le nom du modèle est contrôlé dans le répertoire des modèles.

<table>
<tr><td><strong>MAIL_ALERTS</strong></td><td>0 ou 1</td><td>1 demande SMTP</td></tr>
<tr><td><strong>MAIL_TEMPLATE</strong></td><td>mail.html</td><td>nom de fichier html</td></tr>
</table>


<a id="checks"></a>

## 📋 Contrôles

Le score et les trois limites sont dans global.conf.<br/>
LYNIS_MIN_SCORE vaut 80.

<table>
<tr><td><strong>LYNIS_MIN_SCORE</strong></td><td>80</td><td>de 0 à 100</td></tr>
<tr><td><strong>WATCHDOG_CPU_LIMIT</strong></td><td>50</td><td>de 1 à 100</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_NICE</strong></td><td>19</td><td>de 0 à 19</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_IO_NICE</strong></td><td>3</td><td>de 0 à 7</td></tr>
</table>


<a id="secrets"></a>

## 📋 Secrets

Le fichier secrets.conf est en mode 600.<br/>
Les noms ci-dessous sont les clés. Les valeurs restent sur la machine.

<table>
<tr><td><strong>UBUNTU_PRO_TOKEN</strong></td><td>lettres et chiffres, 6 à 100</td><td>obligatoire</td></tr>
<tr><td><strong>TAILSCALE_AUTH_KEY</strong></td><td>forme tskey-auth-</td><td>une clé pour le Tailnet</td></tr>
<tr><td><strong>POSTFIX_SMTP_LOGIN</strong></td><td>adresse de courrier</td><td>seulement si le courrier est actif</td></tr>
<tr><td><strong>POSTFIX_MAIL_ADDRESS</strong></td><td>adresse de courrier</td><td>même valeur que WATCHDOG_MAIL</td></tr>
<tr><td><strong>POSTFIX_MAIL_SMTP</strong></td><td>hôte:port</td><td>sans crochets</td></tr>
<tr><td><strong>WATCHDOG_MAIL</strong></td><td>adresse de courrier</td><td>vide quand le courrier est coupé</td></tr>
</table>


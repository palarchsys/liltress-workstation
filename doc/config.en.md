<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-1f6feb?style=for-the-badge)](config.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](config.fr.md)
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

Liltress Workstation prepares an Ubuntu 26.04 or newer workstation.<br/>
Hardening and installation of the security services.<br/>

</div>

<br/>

## ☰ Menu

- **Configuration**
- [Services](services.en.md)
- [System](system.en.md)
- [Panel](panel.en.md)
- [VPN](vpn.en.md)
- [Commands](commands.en.md)

<br/>

<a id="project"></a>

## 📋 Project

These names identify the workstation tree.<br/>
They live in global.conf, mode 644.

<table>
<tr><td><strong>PROJECT_NAME</strong></td><td>text</td><td>Liltress Workstation</td></tr>
<tr><td><strong>PROJECT_VERSION</strong></td><td>0.2</td><td>three numbers at most</td></tr>
<tr><td><strong>PROJECT_SLUG</strong></td><td>liltress-workstation</td><td>fixed slug</td></tr>
<tr><td><strong>CONFIG_BASE_DIRECTORY</strong></td><td>/opt/liltress-workstation</td><td>install root</td></tr>
<tr><td><strong>SECRET_DIRECTORY</strong></td><td>/opt/liltress-workstation/secrets</td><td>secret directory</td></tr>
<tr><td><strong>CONFIG_PREPARED</strong></td><td>1</td><td>file has been written</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

SSH names are kept in secrets.conf.<br/>
The file secrets.conf stays mode 600.

<table>
<tr><td><strong>LANGUAGE</strong></td><td>en, fr, de or es</td><td>secrets.conf, chosen at installation</td></tr>
<tr><td><strong>SSH_USER</strong></td><td>chosen at installation</td><td>secrets.conf account</td></tr>
<tr><td><strong>SSH_GROUP</strong></td><td>chosen at installation</td><td>secrets.conf group</td></tr>
<tr><td><strong>SSH_PORT</strong></td><td>chosen at installation</td><td>from 1024 to 65535</td></tr>
<tr><td><strong>SSH_SERVICE_NAME</strong></td><td>ssh</td><td>service name</td></tr>
<tr><td><strong>SSH_BANNER_PATH</strong></td><td>/etc/ssh/sshd_banner</td><td>banner file</td></tr>
<tr><td><strong>SSH_MAX_AUTH_TRIES</strong></td><td>3</td><td>from 1 to 10</td></tr>
<tr><td><strong>SSH_LOGIN_GRACE_TIME</strong></td><td>20</td><td>from 10 to 120</td></tr>
</table>


<a id="lock"></a>

## 📋 Lockout

The lockout values live in global.conf.<br/>
PAM and faillock read them.

<table>
<tr><td><strong>PAM_PASSWORD_MIN_LENGTH</strong></td><td>12</td><td>from 8 to 32</td></tr>
<tr><td><strong>FAILLOCK_DENY</strong></td><td>5</td><td>from 3 to 20</td></tr>
<tr><td><strong>FAILLOCK_UNLOCK</strong></td><td>900</td><td>seconds, from 60 to 86400</td></tr>
<tr><td><strong>FAILLOCK_FAIL_INTERVAL</strong></td><td>900</td><td>seconds, from 60 to 86400</td></tr>
</table>


<a id="mail"></a>

## 📋 Mail

Mail stays off unless MAIL_ALERTS is 1.<br/>
The template name is checked against the template directory.

<table>
<tr><td><strong>MAIL_ALERTS</strong></td><td>0 or 1</td><td>1 asks for SMTP</td></tr>
<tr><td><strong>MAIL_TEMPLATE</strong></td><td>mail.html</td><td>html file name</td></tr>
</table>


<a id="checks"></a>

## 📋 Checks

The score and the three limits live in global.conf.<br/>
LYNIS_MIN_SCORE is 80.

<table>
<tr><td><strong>LYNIS_MIN_SCORE</strong></td><td>80</td><td>from 0 to 100</td></tr>
<tr><td><strong>WATCHDOG_CPU_LIMIT</strong></td><td>50</td><td>from 1 to 100</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_NICE</strong></td><td>19</td><td>from 0 to 19</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_IO_NICE</strong></td><td>3</td><td>from 0 to 7</td></tr>
</table>


<a id="secrets"></a>

## 📋 Secrets

The file secrets.conf is mode 600.<br/>
The names below are the keys. The values stay on the machine.

<table>
<tr><td><strong>UBUNTU_PRO_TOKEN</strong></td><td>letters and digits, 6 to 100</td><td>required</td></tr>
<tr><td><strong>TAILSCALE_AUTH_KEY</strong></td><td>tskey-auth- form</td><td>one key for the Tailnet</td></tr>
<tr><td><strong>POSTFIX_SMTP_LOGIN</strong></td><td>mail address</td><td>only when mail is on</td></tr>
<tr><td><strong>POSTFIX_MAIL_ADDRESS</strong></td><td>mail address</td><td>same value as WATCHDOG_MAIL</td></tr>
<tr><td><strong>POSTFIX_MAIL_SMTP</strong></td><td>host:port</td><td>no brackets</td></tr>
<tr><td><strong>WATCHDOG_MAIL</strong></td><td>mail address</td><td>empty when mail is off</td></tr>
</table>


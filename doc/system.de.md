<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](system.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](system.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-1f6feb?style=for-the-badge)](system.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](system.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - System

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
- **System**
- [Panel](panel.de.md)
- [VPN](vpn.de.md)
- [Befehle](commands.de.md)

<br/>

<a id="accounts"></a>

## 📋 Konten

Der Befehl sudo behält einen Zeitstempel von fünf Minuten.<br/>
Das Werkzeug apt verwendet umask 0022.

<table>
<tr><td><strong>/etc/sudoers.d/liltress-workstation-umask</strong></td><td>Defaults umask=0022</td></tr>
<tr><td><strong>/etc/sudoers.d/liltress-workstation-timeout</strong></td><td>Defaults timestamp_timeout=5</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

Die Root-Anmeldung bleibt abgelehnt.<br/>
Die Bannerdatei ist SSH_BANNER_PATH, Modus 644.

<table>
<tr><td><strong>PermitRootLogin</strong></td><td>no</td><td>wirksamer Wert nach dem Drop-in</td></tr>
<tr><td><strong>PasswordAuthentication</strong></td><td>yes</td><td>Kennwortanmeldung bleibt</td></tr>
<tr><td><strong>AllowTcpForwarding</strong></td><td>no</td><td>veröffentlichte SSH Politik</td></tr>
<tr><td><strong>AllowAgentForwarding</strong></td><td>no</td><td>veröffentlichte SSH Politik</td></tr>
<tr><td><strong>/etc/ssh/sshd_banner</strong></td><td>BANNER_MESSAGE</td><td>Modus 644</td></tr>
</table>


<a id="pam"></a>

## 📋 PAM

Das Werkzeug faillock verwendet die Sperrwerte aus global.conf.<br/>
Der Befehl pam-auth-update aktiviert die faillock-Profile.

<table>
<tr><td><strong>/etc/security/faillock.conf</strong></td><td>deny, unlock, Fehlerintervall</td></tr>
<tr><td><strong>/usr/share/pam-configs/faillock</strong></td><td>aktiviert durch pam-auth-update</td></tr>
</table>


<a id="journal"></a>

## 📋 Journal und Kernel

Das Journal ist dauerhaft.<br/>
Die sysctl-Datei ist /etc/sysctl.d/99-zzz-liltress-workstation.conf.

<table>
<tr><td><strong>Storage</strong></td><td>persistent</td><td>/etc/systemd/journald.conf.d/persistent.conf</td></tr>
<tr><td><strong>SystemMaxUse</strong></td><td>512M</td><td>Journalgrenze</td></tr>
<tr><td><strong>RuntimeMaxUse</strong></td><td>64M</td><td>Laufzeitgrenze</td></tr>
<tr><td><strong>ForwardToSyslog</strong></td><td>no</td><td>journald leitet nicht weiter</td></tr>
<tr><td><strong>kernel.sysrq</strong></td><td>0</td><td>sysctl-Datei</td></tr>
<tr><td><strong>kernel.kptr_restrict</strong></td><td>2</td><td>sysctl-Datei</td></tr>
<tr><td><strong>net.ipv4.ip_forward</strong></td><td>1</td><td>sysctl-Datei</td></tr>
<tr><td><strong>net.ipv6.conf.all.disable_ipv6</strong></td><td>1</td><td>sysctl-Datei</td></tr>
<tr><td><strong>ipv6.method</strong></td><td>disabled</td><td>NetworkManager</td></tr>
</table>


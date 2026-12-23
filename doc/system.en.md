<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-1f6feb?style=for-the-badge)](system.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](system.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](system.de.md)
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

Liltress Workstation prepares an Ubuntu 26.04 or newer workstation.<br/>
Hardening and installation of the security services.<br/>

</div>

<br/>

## ☰ Menu

- [Configuration](config.en.md)
- [Services](services.en.md)
- **System**
- [Panel](panel.en.md)
- [VPN](vpn.en.md)
- [Commands](commands.en.md)

<br/>

<a id="accounts"></a>

## 📋 Accounts

The command sudo keeps a five-minute timestamp.<br/>
The tool apt uses umask 0022.

<table>
<tr><td><strong>/etc/sudoers.d/liltress-workstation-umask</strong></td><td>Defaults umask=0022</td></tr>
<tr><td><strong>/etc/sudoers.d/liltress-workstation-timeout</strong></td><td>Defaults timestamp_timeout=5</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

Root login stays off.<br/>
The banner file is SSH_BANNER_PATH, mode 644.

<table>
<tr><td><strong>PermitRootLogin</strong></td><td>no</td><td>effective value after the drop-in</td></tr>
<tr><td><strong>PasswordAuthentication</strong></td><td>yes</td><td>password login stays</td></tr>
<tr><td><strong>AllowTcpForwarding</strong></td><td>no</td><td>published SSH policy</td></tr>
<tr><td><strong>AllowAgentForwarding</strong></td><td>no</td><td>published SSH policy</td></tr>
<tr><td><strong>/etc/ssh/sshd_banner</strong></td><td>BANNER_MESSAGE</td><td>mode 644</td></tr>
</table>


<a id="pam"></a>

## 📋 PAM

The tool faillock uses the lockout values from global.conf.<br/>
The command pam-auth-update enables the faillock profiles.

<table>
<tr><td><strong>/etc/security/faillock.conf</strong></td><td>deny, unlock, fail interval</td></tr>
<tr><td><strong>/usr/share/pam-configs/faillock</strong></td><td>enabled by pam-auth-update</td></tr>
</table>


<a id="journal"></a>

## 📋 Journal and kernel

The journal is persistent.<br/>
The sysctl file is /etc/sysctl.d/99-zzz-liltress-workstation.conf.

<table>
<tr><td><strong>Storage</strong></td><td>persistent</td><td>/etc/systemd/journald.conf.d/persistent.conf</td></tr>
<tr><td><strong>SystemMaxUse</strong></td><td>512M</td><td>journal cap</td></tr>
<tr><td><strong>RuntimeMaxUse</strong></td><td>64M</td><td>runtime cap</td></tr>
<tr><td><strong>ForwardToSyslog</strong></td><td>no</td><td>journald does not forward</td></tr>
<tr><td><strong>kernel.sysrq</strong></td><td>0</td><td>sysctl file</td></tr>
<tr><td><strong>kernel.kptr_restrict</strong></td><td>2</td><td>sysctl file</td></tr>
<tr><td><strong>net.ipv4.ip_forward</strong></td><td>1</td><td>sysctl file</td></tr>
<tr><td><strong>net.ipv6.conf.all.disable_ipv6</strong></td><td>1</td><td>sysctl file</td></tr>
<tr><td><strong>ipv6.method</strong></td><td>disabled</td><td>NetworkManager</td></tr>
</table>


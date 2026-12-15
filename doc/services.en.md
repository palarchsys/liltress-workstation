<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-1f6feb?style=for-the-badge)](services.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](services.fr.md)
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

Liltress Workstation prepares an Ubuntu 26.04 or newer workstation.<br/>
Hardening and installation of the security services.<br/>

</div>

<br/>

## ☰ Menu

- [Configuration](config.en.md)
- **Services**
- [System](system.en.md)
- [Panel](panel.en.md)
- [VPN](vpn.en.md)
- [Commands](commands.en.md)

<br/>

<a id="base"></a>

## 📋 Base

The system category installs the account tools, SSH, and the mail sender.<br/>
Postfix is installed only when MAIL_ALERTS is 1.

<table>
<tr><td><strong>openssh-server</strong></td><td>SSH server, root login refused, password kept</td></tr>
<tr><td><strong>ubuntu-pro-client</strong></td><td>attaches the Ubuntu Pro key</td></tr>
<tr><td><strong>acct, sysstat, libpam-pwquality</strong></td><td>accounting, stats, password quality</td></tr>
<tr><td><strong>rng-tools-debian, haveged</strong></td><td>entropy sources</td></tr>
<tr><td><strong>postfix</strong></td><td>alert mail, only when MAIL_ALERTS is 1</td></tr>
<tr><td><strong>apt-listchanges, needrestart, apt-show-versions</strong></td><td>package notices and restart checks</td></tr>
</table>


<a id="security"></a>

## 📋 Security

The security category installs the firewall, the checks, and the tunnel tools.<br/>
The tunnel stays off until a profile is valid.

<table>
<tr><td><strong>ufw</strong></td><td>host firewall</td></tr>
<tr><td><strong>usbguard</strong></td><td>known devices, keyboards, mice, hubs</td></tr>
<tr><td><strong>fail2ban</strong></td><td>bans repeated authentication failures</td></tr>
<tr><td><strong>auditd</strong></td><td>audit rules for selected paths</td></tr>
<tr><td><strong>rkhunter</strong></td><td>rootkit and file-property check</td></tr>
<tr><td><strong>chkrootkit</strong></td><td>rootkit check, binary /usr/sbin/chkrootkit</td></tr>
<tr><td><strong>clamav</strong></td><td>on-access scan and boot scan</td></tr>
<tr><td><strong>crowdsec</strong></td><td>local security decisions</td></tr>
<tr><td><strong>debsums</strong></td><td>checksums of packaged files</td></tr>
<tr><td><strong>unbound</strong></td><td>local resolver on 127.0.0.1 port 53</td></tr>
<tr><td><strong>wireguard-tools, openvpn</strong></td><td>one tunnel, off until a profile is valid</td></tr>
<tr><td><strong>apparmor</strong></td><td>distribution profiles</td></tr>
<tr><td><strong>aide</strong></td><td>integrity database /var/lib/aide/aide.db</td></tr>
<tr><td><strong>unattended-upgrades</strong></td><td>security origins, no automatic reboot</td></tr>
<tr><td><strong>lynis</strong></td><td>hardening audit</td></tr>
</table>


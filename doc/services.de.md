<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](services.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](services.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-1f6feb?style=for-the-badge)](services.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](services.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Dienste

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
- **Dienste**
- [System](system.de.md)
- [Panel](panel.de.md)
- [VPN](vpn.de.md)
- [Befehle](commands.de.md)

<br/>

<a id="base"></a>

## 📋 Basis

Die Systemkategorie installiert die Kontowerkzeuge, SSH und den Postversand.<br/>
Postfix wird nur installiert, wenn MAIL_ALERTS 1 ist.

<table>
<tr><td><strong>openssh-server</strong></td><td>SSH-Server, Root-Anmeldung abgelehnt, Kennwort bleibt</td></tr>
<tr><td><strong>ubuntu-pro-client</strong></td><td>hängt den Ubuntu Pro-Schlüssel an</td></tr>
<tr><td><strong>acct, sysstat, libpam-pwquality</strong></td><td>Abrechnung, Statistik, Kennwortqualität</td></tr>
<tr><td><strong>rng-tools-debian, haveged</strong></td><td>Entropiequellen</td></tr>
<tr><td><strong>postfix</strong></td><td>Alarmpost, nur wenn MAIL_ALERTS 1 ist</td></tr>
<tr><td><strong>apt-listchanges, needrestart, apt-show-versions</strong></td><td>Pakethinweise und Neustartprüfungen</td></tr>
</table>


<a id="security"></a>

## 📋 Sicherheit

Die Sicherheitskategorie installiert die Firewall, die Prüfungen und die Tunnelwerkzeuge.<br/>
Der Tunnel bleibt aus, bis ein Profil gültig ist.

<table>
<tr><td><strong>ufw</strong></td><td>Host-Firewall</td></tr>
<tr><td><strong>usbguard</strong></td><td>bekannte Geräte, Tastaturen, Mäuse, Hubs</td></tr>
<tr><td><strong>fail2ban</strong></td><td>sperrt wiederholte Anmeldefehler</td></tr>
<tr><td><strong>auditd</strong></td><td>Auditregeln für gewählte Pfade</td></tr>
<tr><td><strong>rkhunter</strong></td><td>Rootkit- und Dateieigenschaftsprüfung</td></tr>
<tr><td><strong>chkrootkit</strong></td><td>Rootkit-Prüfung, Binärdatei /usr/sbin/chkrootkit</td></tr>
<tr><td><strong>clamav</strong></td><td>Zugriffsscan und Startscan</td></tr>
<tr><td><strong>crowdsec</strong></td><td>lokale Sicherheitsentscheidungen</td></tr>
<tr><td><strong>debsums</strong></td><td>Prüfsummen der Paketdateien</td></tr>
<tr><td><strong>unbound</strong></td><td>lokaler Resolver auf 127.0.0.1 Port 53</td></tr>
<tr><td><strong>wireguard-tools, openvpn</strong></td><td>ein Tunnel, aus bis ein Profil gültig ist</td></tr>
<tr><td><strong>apparmor</strong></td><td>Distributionsprofile</td></tr>
<tr><td><strong>aide</strong></td><td>Integritätsdatenbank /var/lib/aide/aide.db</td></tr>
<tr><td><strong>unattended-upgrades</strong></td><td>Sicherheitsquellen, kein automatischer Neustart</td></tr>
<tr><td><strong>lynis</strong></td><td>Härtungsaudit</td></tr>
</table>


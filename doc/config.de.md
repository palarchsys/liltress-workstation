<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](config.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](config.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-1f6feb?style=for-the-badge)](config.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](config.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Konfiguration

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

- **Konfiguration**
- [Dienste](services.de.md)
- [System](system.de.md)
- [Panel](panel.de.md)
- [VPN](vpn.de.md)
- [Befehle](commands.de.md)

<br/>

<a id="project"></a>

## 📋 Projekt

Diese Namen bezeichnen den Arbeitsplatzbaum.<br/>
Sie stehen in global.conf, Modus 644.

<table>
<tr><td><strong>PROJECT_NAME</strong></td><td>Text</td><td>Liltress Workstation</td></tr>
<tr><td><strong>PROJECT_VERSION</strong></td><td>0.2</td><td>höchstens drei Zahlen</td></tr>
<tr><td><strong>PROJECT_SLUG</strong></td><td>liltress-workstation</td><td>fester Slug</td></tr>
<tr><td><strong>CONFIG_BASE_DIRECTORY</strong></td><td>/opt/liltress-workstation</td><td>Installationswurzel</td></tr>
<tr><td><strong>SECRET_DIRECTORY</strong></td><td>/opt/liltress-workstation/secrets</td><td>Verzeichnis der Geheimnisse</td></tr>
<tr><td><strong>CONFIG_PREPARED</strong></td><td>1</td><td>Datei bereits geschrieben</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

Die SSH-Namen stehen in secrets.conf.<br/>
Die Datei secrets.conf bleibt Modus 600.

<table>
<tr><td><strong>LANGUAGE</strong></td><td>en, fr, de oder es</td><td>secrets.conf, bei der Installation gewählt</td></tr>
<tr><td><strong>SSH_USER</strong></td><td>bei der Installation gewählt</td><td>Konto in secrets.conf</td></tr>
<tr><td><strong>SSH_GROUP</strong></td><td>bei der Installation gewählt</td><td>Gruppe in secrets.conf</td></tr>
<tr><td><strong>SSH_PORT</strong></td><td>bei der Installation gewählt</td><td>von 1024 bis 65535</td></tr>
<tr><td><strong>SSH_SERVICE_NAME</strong></td><td>ssh</td><td>Dienstname</td></tr>
<tr><td><strong>SSH_BANNER_PATH</strong></td><td>/etc/ssh/sshd_banner</td><td>Bannerdatei</td></tr>
<tr><td><strong>SSH_MAX_AUTH_TRIES</strong></td><td>3</td><td>von 1 bis 10</td></tr>
<tr><td><strong>SSH_LOGIN_GRACE_TIME</strong></td><td>20</td><td>von 10 bis 120</td></tr>
</table>


<a id="lock"></a>

## 📋 Sperre

Die Sperrwerte stehen in global.conf.<br/>
PAM und faillock lesen sie.

<table>
<tr><td><strong>PAM_PASSWORD_MIN_LENGTH</strong></td><td>12</td><td>von 8 bis 32</td></tr>
<tr><td><strong>FAILLOCK_DENY</strong></td><td>5</td><td>von 3 bis 20</td></tr>
<tr><td><strong>FAILLOCK_UNLOCK</strong></td><td>900</td><td>Sekunden, von 60 bis 86400</td></tr>
<tr><td><strong>FAILLOCK_FAIL_INTERVAL</strong></td><td>900</td><td>Sekunden, von 60 bis 86400</td></tr>
</table>


<a id="mail"></a>

## 📋 Post

Post bleibt aus, solange MAIL_ALERTS nicht 1 ist.<br/>
Der Vorlagenname wird im Vorlagenverzeichnis geprüft.

<table>
<tr><td><strong>MAIL_ALERTS</strong></td><td>0 oder 1</td><td>1 verlangt SMTP</td></tr>
<tr><td><strong>MAIL_TEMPLATE</strong></td><td>mail.html</td><td>html-Dateiname</td></tr>
</table>


<a id="checks"></a>

## 📋 Prüfungen

Der Wert und die drei Grenzen stehen in global.conf.<br/>
LYNIS_MIN_SCORE ist 80.

<table>
<tr><td><strong>LYNIS_MIN_SCORE</strong></td><td>80</td><td>von 0 bis 100</td></tr>
<tr><td><strong>WATCHDOG_CPU_LIMIT</strong></td><td>50</td><td>von 1 bis 100</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_NICE</strong></td><td>19</td><td>von 0 bis 19</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_IO_NICE</strong></td><td>3</td><td>von 0 bis 7</td></tr>
</table>


<a id="secrets"></a>

## 📋 Geheimnisse

Die Datei secrets.conf hat den Modus 600.<br/>
Die Namen unten sind die Schlüssel. Die Werte bleiben auf der Maschine.

<table>
<tr><td><strong>UBUNTU_PRO_TOKEN</strong></td><td>Buchstaben und Ziffern, 6 bis 100</td><td>erforderlich</td></tr>
<tr><td><strong>TAILSCALE_AUTH_KEY</strong></td><td>Form tskey-auth-</td><td>ein Schlüssel für das Tailnet</td></tr>
<tr><td><strong>POSTFIX_SMTP_LOGIN</strong></td><td>E-Mail-Adresse</td><td>nur wenn Post aktiv ist</td></tr>
<tr><td><strong>POSTFIX_MAIL_ADDRESS</strong></td><td>E-Mail-Adresse</td><td>derselbe Wert wie WATCHDOG_MAIL</td></tr>
<tr><td><strong>POSTFIX_MAIL_SMTP</strong></td><td>Host:Port</td><td>ohne Klammern</td></tr>
<tr><td><strong>WATCHDOG_MAIL</strong></td><td>E-Mail-Adresse</td><td>leer wenn Post aus ist</td></tr>
</table>


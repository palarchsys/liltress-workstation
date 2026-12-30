<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-1f6feb?style=for-the-badge)](commands.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](commands.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](commands.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](commands.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Commands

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
- [System](system.en.md)
- [Panel](panel.en.md)
- [VPN](vpn.en.md)
- **Commands**

<br/>

<a id="prepare"></a>

## 📋 Prepare

```bash
sudo ./liltress configure
```

Asks the questions, writes global.conf in mode 644 and secrets.conf in mode 600, then starts the installation.

---

```bash
sudo ./liltress check
```

Checks global.conf and secrets.conf.<br/>
The installation refuses to start when this check fails.

---

```bash
sudo ./liltress run
```

Starts the installation from the prepared files.

<a id="verify"></a>

## 📋 Verify

```bash
sudo "./liltress" verify alerts <flag>
sudo "./liltress" verify alerts no-send
sudo "./liltress" verify alerts --no-send
```

Checks the boot timer, the periodic timer, on-access ClamAV, and the mail path.<br/>
Without no-send or --no-send, a probe is sent when mail alerts are on.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>flag</strong></td><td>no-send, --no-send or omitted</td></tr>
</table>


---

```bash
sudo "./liltress" verify workstation
```

Runs the workstation verification.<br/>
The closing lines count successes, warnings and failures.

---

```bash
sudo "./liltress" verify boot
```

Checks the security services of the boot and the three passes of this session.

---

```bash
sudo "./liltress" verify chkrootkit
```

Shows the quiet chkrootkit result so later exclusions can be built from the output.

<a id="maintain"></a>

## 📋 Maintain

```bash
sudo "./liltress" maintain aide
```

Rebuilds the AIDE database from the current disk.

---

```bash
sudo "./liltress" maintain rkhunter
```

Rebuilds the rkhunter property database from the current disk.

---

```bash
sudo "./liltress" maintain chkrootkit <path>
sudo "./liltress" maintain chkrootkit /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log
```

Records the lines of one chkrootkit log.<br/>
The example shows the log path form.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>path</strong></td><td>the log file, for example /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log</td></tr>
</table>


---

```bash
sudo "./liltress" maintain debsums
```

Records the debsums log lines that should stay ignored.

---

```bash
sudo "./liltress" maintain scan-skip <action> <path>
sudo "./liltress" maintain scan-skip add /home/user/.cache
```

Lists the Clamonacc exclude paths.<br/>
Adds or removes a user row in /opt/liltress-workstation/config/security_target/entries.json.<br/>
The command sudo "./liltress" maintain target reads and writes the same file.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>action</strong></td><td>list, add or del</td></tr>
<tr><td><strong>path</strong></td><td>required for add and del, for example /home/user/.cache</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Writes the SHA-256 of /var/lib/rkhunter/db/mirrors.dat into cron/rkhunter-mirrors.sha256, mode 600.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


---

```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Puts one quarantined file back in its original place.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>id</strong></td><td>the quarantine id from the alert, for example 3f2a</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mail
```

Sends one sample alert so the message width and height can be seen.

---

```bash
sudo "./liltress" maintain update
```

Updates the published clone and keeps the machine files.<br/>
The update then rebuilds the AIDE database, the rkhunter property database, and the fingerprint.<br/>
The next Auditd pass still reads events since the previous stamp.<br/>
A finding names the file.<br/>
The mail proposes the command that excludes that file from later alerts.

<a id="vpn"></a>

## 📋 VPN

```bash
sudo ./liltress vpn import <protocol> <brand> <name> <archive>
sudo ./liltress vpn import openvpn nordvpn nord-fr /path/nordvpn.zip
```

Imports one profile from an archive or a directory.<br/>
The brand is required. A file without a brand is refused.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>protocol</strong></td><td>openvpn or wireguard</td></tr>
<tr><td><strong>brand</strong></td><td>nordvpn, for example</td></tr>
<tr><td><strong>name</strong></td><td>nord-fr, for example</td></tr>
<tr><td><strong>archive</strong></td><td>path of the zip file or of the directory</td></tr>
</table>


---

```bash
sudo ./liltress vpn list
```

Prints the name, the protocol, the brand and the dates of each profile.

---

```bash
sudo ./liltress vpn status
```

Prints the current VPN state.

---

```bash
sudo ./liltress vpn test <name>
sudo ./liltress vpn test nord-fr
```

Tries one profile again.<br/>
A failed try leaves the folder in place.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>the profile name, for example nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn switch <name>
sudo ./liltress vpn switch nord-de
```

Switches to another valid profile.<br/>
The kill switch stays armed. The boot profile does not change.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>another valid profile, for example nord-de</td></tr>
</table>


---

```bash
sudo ./liltress vpn mode <mode>
sudo ./liltress vpn mode on
```

On arms the kill switch and opens a valid profile.<br/>
Off disarms the kill switch and returns the network to direct.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>mode</strong></td><td>on or off</td></tr>
</table>


---

```bash
sudo ./liltress vpn default <name>
sudo ./liltress vpn default nord-fr
```

With no name, prints the boot profile, or none.<br/>
A name selects that profile for the next boot.<br/>
Off clears that choice. The open tunnel stays.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>omitted, off, or a profile name, for example nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn rm <name>
sudo ./liltress vpn rm nord-fr
```

Removes one profile.<br/>
Removing the last profile clears the boot profile and disarms the kill switch.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>the profile name, for example nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn bypass <value>
sudo ./liltress vpn bypass reload
```

With no argument, prints the bypass prefixes.<br/>
Reload applies those prefixes again.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>value</strong></td><td>omitted or reload</td></tr>
</table>


---

```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Refreshes the endpoint of one profile.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>the profile name, for example nord-fr</td></tr>
</table>


<a id="logs"></a>

## 📋 Logs

```bash
sudo ./liltress logs
```

Saves a journal snapshot chosen by hand.

---

```bash
sudo ./liltress lynis
```

Runs lynis audit system and writes the report under log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE is 80.

---

```bash
sudo ./liltress timer <name>
sudo ./liltress timer clamav
```

Runs one watchdog script now.<br/>
The name selects the script.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums or auditd</td></tr>
</table>


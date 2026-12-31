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

<a id="list"></a>

## 📋 Commands

```bash
sudo ./liltress help
```

Shows the available commands.

```bash
sudo ./liltress configure
```

Asks the questions, writes global.conf in mode 644 and secrets.conf in mode 600, then starts the installation.

```bash
sudo ./liltress check
```

Checks global.conf and secrets.conf.<br/>
The installation refuses to start when this check fails.

```bash
sudo ./liltress run
```

Starts the installation from the prepared files.

```bash
sudo ./liltress lynis
```

Runs lynis audit system and writes the report under log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE is 80.

```bash
sudo ./liltress logs
```

Saves a journal snapshot chosen by hand.

```bash
sudo ./liltress vpn <command>
```

<table>
<tr><th>Subcommand</th><th>Role</th></tr>
<tr>
<td><strong>status</strong></td>
<td>Prints the current VPN state</td>
</tr>
<tr>
<td><strong>list</strong></td>
<td>Prints the name, the protocol, the brand and the dates of each profile</td>
</tr>
<tr>
<td><strong>dirs</strong></td>
<td>Lists the folders of a path</td>
</tr>
<tr>
<td><strong>import</strong></td>
<td>Imports one profile from an archive or a directory</td>
</tr>
<tr>
<td><strong>test</strong></td>
<td>Tries one profile again</td>
</tr>
<tr>
<td><strong>switch</strong></td>
<td>Switches to another valid profile</td>
</tr>
<tr>
<td><strong>mode</strong></td>
<td>Arms or stops VPN mode</td>
</tr>
<tr>
<td><strong>default</strong></td>
<td>Shows or chooses the boot profile</td>
</tr>
<tr>
<td><strong>rm</strong></td>
<td>Removes one profile</td>
</tr>
<tr>
<td><strong>bypass</strong></td>
<td>Shows or reloads the prefixes outside the tunnel</td>
</tr>
<tr>
<td><strong>refresh-endpoint</strong></td>
<td>Refreshes the endpoint of one profile</td>
</tr>
</table>


```bash
sudo ./liltress vpn dirs <directory>
sudo ./liltress vpn dirs
```

Lists the folders of a path.<br/>
The directory may be omitted.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>directory</strong></td><td>omitted or a path</td></tr>
</table>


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


```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Refreshes the endpoint of one profile.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>the profile name, for example nord-fr</td></tr>
</table>


```bash
sudo "./liltress" verify <command>
```

<table>
<tr><th>Subcommand</th><th>Role</th></tr>
<tr>
<td><strong>alerts</strong></td>
<td>Checks the boot timer, the periodic timer, on-access ClamAV, and the mail path</td>
</tr>
<tr>
<td><strong>workstation</strong></td>
<td>Runs the workstation verification</td>
</tr>
<tr>
<td><strong>posture</strong></td>
<td>Writes the posture report</td>
</tr>
<tr>
<td><strong>boot</strong></td>
<td>Checks the security services of the boot and the three passes of this session</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Shows the quiet chkrootkit result so later exclusions can be built from the output</td>
</tr>
</table>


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


```bash
sudo "./liltress" verify workstation
```

Runs the workstation verification.<br/>
The closing lines count successes, warnings and failures.

```bash
sudo "./liltress" maintain <command>
```

<table>
<tr><th>Subcommand</th><th>Role</th></tr>
<tr>
<td><strong>update</strong></td>
<td>Updates the published clone and keeps the machine files</td>
</tr>
<tr>
<td><strong>aide</strong></td>
<td>Rebuilds the AIDE database from the current disk</td>
</tr>
<tr>
<td><strong>rkhunter</strong></td>
<td>Rebuilds the rkhunter property database from the current disk</td>
</tr>
<tr>
<td><strong>fingerprint</strong></td>
<td>Rewrites the fingerprint seal</td>
</tr>
<tr>
<td><strong>usbguard</strong></td>
<td>Allows a USBGuard device by its hash</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Records the lines of one chkrootkit log</td>
</tr>
<tr>
<td><strong>debsums</strong></td>
<td>Records the debsums log lines that should stay ignored</td>
</tr>
<tr>
<td><strong>scan-skip</strong></td>
<td>Lists, adds or removes a path excluded from ClamAV</td>
</tr>
<tr>
<td><strong>target</strong></td>
<td>Lists, adds, removes or applies the targets</td>
</tr>
<tr>
<td><strong>alert</strong></td>
<td>Lists, shows, archives or removes the alerts</td>
</tr>
<tr>
<td><strong>mirrors</strong></td>
<td>Records the rkhunter mirror fingerprint</td>
</tr>
<tr>
<td><strong>restore</strong></td>
<td>Puts one quarantined file back in its original place</td>
</tr>
<tr>
<td><strong>mail</strong></td>
<td>Sends one sample alert so the message width and height can be seen</td>
</tr>
</table>


```bash
sudo "./liltress" maintain update
```

Updates the published clone and keeps the machine files.<br/>
The update then rebuilds the AIDE database, the rkhunter property database, and the fingerprint.<br/>
The next Auditd pass still reads events since the previous stamp.<br/>
A finding names the file.<br/>
The mail proposes the command that excludes that file from later alerts.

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


```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Writes the SHA-256 of /var/lib/rkhunter/db/mirrors.dat into cron/rkhunter-mirrors.sha256, mode 600.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Puts one quarantined file back in its original place.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>id</strong></td><td>the quarantine id from the alert, for example 3f2a</td></tr>
</table>


```bash
sudo ./liltress timer <command>
```

<table>
<tr><th>Subcommand</th><th>Role</th></tr>
<tr>
<td><strong>chain</strong></td>
<td>Starts the periodic chain</td>
</tr>
<tr>
<td><strong>aide</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
<tr>
<td><strong>rkhunter</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
<tr>
<td><strong>clamav</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
<tr>
<td><strong>debsums</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
<tr>
<td><strong>auditd</strong></td>
<td>Runs one watchdog script now. The name selects the script</td>
</tr>
</table>


```bash
sudo ./liltress timer clamav
```

Runs one watchdog script now.<br/>
The name selects the script.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums or auditd</td></tr>
</table>


```bash
sudo ./liltress install <command>
```

<table>
<tr><th>Subcommand</th><th>Role</th></tr>
<tr>
<td><strong>apt-update</strong></td>
<td>Updates the package index</td>
</tr>
<tr>
<td><strong>apt-packages</strong></td>
<td>Installs the required packages</td>
</tr>
<tr>
<td><strong>remote</strong></td>
<td>Downloads and starts the installation</td>
</tr>
<tr>
<td><strong>clone</strong></td>
<td>Clones the product sources</td>
</tr>
</table>


<a id="arguments"></a>

## 📋 Arguments

```bash
sudo ./liltress check -noquiet
sudo ./liltress check noquiet
```

The argument -noquiet shows the raw output.<br/>
The accepted word is noquiet.

<table>
<tr><th>Argument</th><th>Values</th></tr>
<tr>
<td><strong>-noquiet</strong></td>
<td>Shows the raw output</td>
</tr>
<tr>
<td><strong>noquiet</strong></td>
<td>Accepted word that shows the raw output</td>
</tr>
<tr>
<td><strong>--quiet</strong></td>
<td>Opens no frame</td>
</tr>
<tr>
<td><strong>no-send</strong></td>
<td>verify alerts: skips the trial message</td>
</tr>
<tr>
<td><strong>--no-send</strong></td>
<td>verify alerts: same effect as no-send</td>
</tr>
<tr>
<td><strong>directory</strong></td>
<td>vpn dirs: folder to list, / when omitted</td>
</tr>
<tr>
<td><strong>protocol</strong></td>
<td>vpn import: openvpn or wireguard</td>
</tr>
<tr>
<td><strong>brand</strong></td>
<td>vpn import: profile brand</td>
</tr>
<tr>
<td><strong>name</strong></td>
<td>vpn: profile name. default also accepts off</td>
</tr>
<tr>
<td><strong>archive</strong></td>
<td>vpn import: zip file or folder</td>
</tr>
<tr>
<td><strong>mode</strong></td>
<td>vpn mode: on or off</td>
</tr>
<tr>
<td><strong>reload</strong></td>
<td>vpn bypass: reloads the prefixes outside the tunnel</td>
</tr>
<tr>
<td><strong>path</strong></td>
<td>chkrootkit or debsums journal, or scan-skip path</td>
</tr>
<tr>
<td><strong>list</strong></td>
<td>scan-skip, target or alert: shows the list</td>
</tr>
<tr>
<td><strong>add</strong></td>
<td>scan-skip or target: adds one row</td>
</tr>
<tr>
<td><strong>del</strong></td>
<td>scan-skip, target or alert: removes one row</td>
</tr>
<tr>
<td><strong>apply</strong></td>
<td>target: applies the targets</td>
</tr>
<tr>
<td><strong>--path</strong></td>
<td>target add: path</td>
</tr>
<tr>
<td><strong>--tool</strong></td>
<td>target add or list: tool</td>
</tr>
<tr>
<td><strong>--action</strong></td>
<td>target add: exclude or include</td>
</tr>
<tr>
<td><strong>--spec</strong></td>
<td>target add: specification, - when omitted</td>
</tr>
<tr>
<td><strong>--reason</strong></td>
<td>target add: reason</td>
</tr>
<tr>
<td><strong>id</strong></td>
<td>target del, alert or restore: identifier</td>
</tr>
<tr>
<td><strong>show</strong></td>
<td>alert: shows one alert</td>
</tr>
<tr>
<td><strong>archive</strong></td>
<td>alert: writes the archive</td>
</tr>
<tr>
<td><strong>clear</strong></td>
<td>alert: removes the alerts</td>
</tr>
<tr>
<td><strong>save</strong></td>
<td>mirrors: records the fingerprint</td>
</tr>
<tr>
<td><strong>check</strong></td>
<td>mirrors: compares the fingerprint</td>
</tr>
<tr>
<td><strong>hash</strong></td>
<td>usbguard: device hash</td>
</tr>
</table>


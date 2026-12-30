<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](commands.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](commands.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-1f6feb?style=for-the-badge)](commands.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](commands.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Befehle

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
- [System](system.de.md)
- [Panel](panel.de.md)
- [VPN](vpn.de.md)
- **Befehle**

<br/>

<a id="prepare"></a>

## 📋 Vorbereitung

```bash
sudo ./liltress configure
```

Stellt die Fragen, schreibt global.conf im Modus 644 und secrets.conf im Modus 600, und startet dann die Installation.

---

```bash
sudo ./liltress check
```

Prüft global.conf und secrets.conf.<br/>
Die Installation startet nicht, wenn diese Prüfung scheitert.

---

```bash
sudo ./liltress run
```

Startet die Installation aus den vorbereiteten Dateien.

<a id="verify"></a>

## 📋 Prüfung

```bash
sudo "./liltress" verify alerts <flag>
sudo "./liltress" verify alerts no-send
sudo "./liltress" verify alerts --no-send
```

Prüft den Start-Timer, den periodischen Timer, ClamAV beim Zugriff und den Postweg.<br/>
Ohne no-send oder --no-send geht eine Probe hinaus, wenn Alarme aktiv sind.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>flag</strong></td><td>no-send, --no-send oder weggelassen</td></tr>
</table>


---

```bash
sudo "./liltress" verify workstation
```

Startet die Prüfung des Arbeitsplatzes.<br/>
Die Schlusszeilen zählen Erfolge, Warnungen und Fehler.

---

```bash
sudo "./liltress" verify boot
```

Prüft die Sicherheitsdienste des Starts und die drei Durchläufe dieser Sitzung.

---

```bash
sudo "./liltress" verify chkrootkit
```

Zeigt das stille chkrootkit-Ergebnis, damit spätere Ausschlüsse daraus gebaut werden können.

<a id="maintain"></a>

## 📋 Pflege

```bash
sudo "./liltress" maintain aide
```

Baut die AIDE-Datenbank aus der aktuellen Platte neu.

---

```bash
sudo "./liltress" maintain rkhunter
```

Berechnet die rkhunter-Eigenschaftsdatenbank aus der aktuellen Platte neu.

---

```bash
sudo "./liltress" maintain chkrootkit <path>
sudo "./liltress" maintain chkrootkit /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log
```

Speichert die Zeilen eines chkrootkit-Journals.<br/>
Das Beispiel zeigt die Form des Journalpfads.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>path</strong></td><td>das Journal, zum Beispiel /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log</td></tr>
</table>


---

```bash
sudo "./liltress" maintain debsums
```

Speichert die debsums-Journalzeilen, die ignoriert bleiben sollen.

---

```bash
sudo "./liltress" maintain scan-skip <action> <path>
sudo "./liltress" maintain scan-skip add /home/user/.cache
```

Listet die von Clamonacc ausgeschlossenen Pfade.<br/>
Fügt eine Benutzerzeile in /opt/liltress-workstation/config/security_target/entries.json hinzu oder entfernt sie.<br/>
Der Befehl sudo "./liltress" maintain target liest und schreibt dieselbe Datei.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>action</strong></td><td>list, add oder del</td></tr>
<tr><td><strong>path</strong></td><td>erforderlich für add und del, zum Beispiel /home/user/.cache</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Schreibt den SHA-256 von /var/lib/rkhunter/db/mirrors.dat nach cron/rkhunter-mirrors.sha256, Modus 600.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


---

```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Legt eine quarantänisierte Datei an ihren ursprünglichen Ort zurück.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>id</strong></td><td>die Quarantäne-ID aus dem Alarm, zum Beispiel 3f2a</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mail
```

Sendet einen Probealarm, damit Breite und Höhe der Nachricht sichtbar werden.

---

```bash
sudo "./liltress" maintain update
```

Aktualisiert den veröffentlichten Klon und behält die Dateien der Maschine.<br/>
Die Aktualisierung baut danach die AIDE-Datenbank, die rkhunter-Eigenschaftsdatenbank und den Fingerabdruck neu auf.<br/>
Der nächste Auditd-Lauf liest weiter die Ereignisse seit der vorherigen Marke.<br/>
Ein Befund nennt die Datei.<br/>
Die Nachricht schlägt den Befehl vor, der diese Datei von späteren Alarmen ausschließt.

<a id="vpn"></a>

## 📋 VPN

```bash
sudo ./liltress vpn import <protocol> <brand> <name> <archive>
sudo ./liltress vpn import openvpn nordvpn nord-fr /path/nordvpn.zip
```

Importiert ein Profil aus einem Archiv oder einem Ordner.<br/>
Die Marke ist erforderlich. Eine Datei ohne Marke wird abgelehnt.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>protocol</strong></td><td>openvpn oder wireguard</td></tr>
<tr><td><strong>brand</strong></td><td>nordvpn, zum Beispiel</td></tr>
<tr><td><strong>name</strong></td><td>nord-fr, zum Beispiel</td></tr>
<tr><td><strong>archive</strong></td><td>Pfad der zip-Datei oder des Ordners</td></tr>
</table>


---

```bash
sudo ./liltress vpn list
```

Zeigt den Namen, das Protokoll, die Marke und die Daten jedes Profils.

---

```bash
sudo ./liltress vpn status
```

Zeigt den aktuellen VPN-Zustand.

---

```bash
sudo ./liltress vpn test <name>
sudo ./liltress vpn test nord-fr
```

Prüft ein Profil erneut.<br/>
Ein Fehlversuch lässt den Ordner stehen.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>der Profilname, zum Beispiel nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn switch <name>
sudo ./liltress vpn switch nord-de
```

Wechselt zu einem anderen gültigen Profil.<br/>
Der Killswitch bleibt scharf. Das Startprofil ändert sich nicht.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>ein anderes gültiges Profil, zum Beispiel nord-de</td></tr>
</table>


---

```bash
sudo ./liltress vpn mode <mode>
sudo ./liltress vpn mode on
```

On schärft den Killswitch und öffnet ein gültiges Profil.<br/>
Off entschärft den Killswitch und macht das Netz direkt.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>mode</strong></td><td>on oder off</td></tr>
</table>


---

```bash
sudo ./liltress vpn default <name>
sudo ./liltress vpn default nord-fr
```

Ohne Namen zeigt es das Startprofil, oder keines.<br/>
Ein Name wählt dieses Profil für den nächsten Start.<br/>
Off löscht diese Wahl. Der offene Tunnel bleibt.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>weggelassen, off, oder ein Profilname, zum Beispiel nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn rm <name>
sudo ./liltress vpn rm nord-fr
```

Entfernt ein Profil.<br/>
Das Entfernen des letzten Profils löscht das Startprofil und entschärft den Killswitch.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>der Profilname, zum Beispiel nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn bypass <value>
sudo ./liltress vpn bypass reload
```

Ohne Argument zeigt es die Umgehungspräfixe.<br/>
Reload wendet diese Präfixe erneut an.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>value</strong></td><td>weggelassen oder reload</td></tr>
</table>


---

```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Aktualisiert den Endpunkt eines Profils.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>der Profilname, zum Beispiel nord-fr</td></tr>
</table>


<a id="logs"></a>

## 📋 Journale

```bash
sudo ./liltress logs
```

Speichert einen von Hand gewählten Journalausschnitt.

---

```bash
sudo ./liltress lynis
```

Startet lynis audit system und schreibt den Bericht unter log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE ist 80.

---

```bash
sudo ./liltress timer <name>
sudo ./liltress timer clamav
```

Startet jetzt ein Überwachungsskript.<br/>
Der Name wählt das Skript.

<table>
<tr><th>Argument</th><th>Werte</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums oder auditd</td></tr>
</table>


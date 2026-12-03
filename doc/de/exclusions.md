# Ausschlüsse

Zwei Dateien haben dieselbe Form. `config/security_target/forced.json` wird mit dem Arbeitsplatz geliefert und nicht geändert. `config/security_target/entries.json` nimmt die Ergänzungen auf. Die Ausgabe legt diese Zeilen über die erzwungene Datei.

Eine Zeile nennt ein Werkzeug. `clamav` ist der volle Lauf. `clamonacc` ist der Zugriff. Die anderen Werkzeuge sind `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` und `alert`. `exclude` nimmt ein Ziel heraus. `include` fügt ein AIDE-Wurzelverzeichnis, ein ClamAV-Laufverzeichnis, einen Clamonacc-Einhängepunkt oder ein Ziel für Auditd, den Fingerabdruck und rkhunter hinzu. Jeder Dienst ist ein Abschnitt. Ein Eintrag behält die Kennung, den Pfad, die Aktion und das Datum.

`scan-skip` behält die Zugriffsliste des Kontos in `config/service/clamav/scan-skip.paths`. Einstellungen, die keine Ziele sind, bleiben im Dienstordner.

```bash
sudo "./liltress" maintain exclude list [--tool TOOL]
sudo "./liltress" maintain exclude add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain exclude del ID
sudo "./liltress" maintain exclude apply
sudo "./liltress" maintain exclude review [--older-than 90d]
```

`del` lehnt eine Id aus der erzwungenen Datei ab. `apply` schreibt das Fragment in den Dienstordner, unter `config/service/`. Eine entfernte Id fehlt in den Fragmenten beim nächsten apply.

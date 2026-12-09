# Ziele

Drei Dateien haben dieselbe Form. `config/security_target/base.json` ist die Ausgangskonfiguration. `config/security_target/entries.json` ändert sie: ein `include` nimmt das `exclude` der Basis desselben Ordners heraus. `config/security_target/forced.json` wird zuletzt gelesen und ersetzt diese Pfade. Weder die Basis noch die erzwungene Datei wird geändert.

Eine Zeile nennt ein Werkzeug. `clamav` ist der volle Lauf. `clamonacc` ist der Zugriff. Die anderen Werkzeuge sind `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` und `alert`. `exclude` nimmt ein Ziel heraus. `include` fügt ein AIDE-Wurzelverzeichnis, ein ClamAV-Laufverzeichnis, einen Clamonacc-Einhängepunkt oder ein Ziel für Auditd, den Fingerabdruck und rkhunter hinzu. Jeder Dienst ist ein Abschnitt. Ein Eintrag behält die Kennung, den Pfad, die Aktion und das Datum.

Bei `aide`, `clamav` und `clamonacc` nimmt ein `include`, dessen Pfad derselbe Ordner ist wie ein `exclude` der Basis, dieses `exclude` bei der Ausgabe heraus. Ein abschließender Schrägstrich ändert den Ordner nicht. Dieses `include` fügt kein Wurzelverzeichnis hinzu. Der Ordner kehrt in den schon gedeckten Lauf zurück.

Ein Ordner, der in `entries.json` schon ausgeschlossen oder eingeschlossen ist, wird nicht ein zweites Mal hinzugefügt. Ein `exclude` oder `include`, das schon in `base.json` steht, wird nicht kopiert. Hebt ein `include` ein `exclude` der Basis auf, entfernt das Hinzufügen desselben `exclude` nur dieses `include`. Eine Zeile von `entries.json` ersetzt die Basiszeile desselben Ordners.

`scan-skip` behält die Zugriffsliste des Kontos in `config/service/clamav/scan-skip.paths`. Einstellungen, die keine Ziele sind, bleiben im Dienstordner.

```bash
sudo "./liltress" maintain target list [--tool TOOL]
sudo "./liltress" maintain target add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain target del ID
sudo "./liltress" maintain target apply
```

`del` lehnt eine Id aus der erzwungenen Datei ab. `apply` schreibt das Fragment in den Dienstordner, unter `config/service/`. Eine entfernte Id fehlt in den Fragmenten beim nächsten apply.

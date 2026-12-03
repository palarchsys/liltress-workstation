# Exclusions

Deux fichiers ont la même forme. `config/security_target/forced.json` est livré avec le poste et n'est pas modifié. `config/security_target/entries.json` reçoit les ajouts. Le rendu ajoute les ajouts par-dessus le fichier forcé.

Une entrée vise un seul outil. `clamav` est le parcours complet. `clamonacc` est l'accès. `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` et `alert` sont les autres outils. `exclude` retire une cible. `include` ajoute un dossier racine AIDE, un dossier parcouru par ClamAV, un montage Clamonacc, ou une cible d'Auditd, d'empreinte et de rkhunter. Chaque service est une section. Une entrée garde l'identifiant, le chemin, l'action et la date.

`scan-skip` garde la liste d'accès du compte dans `config/service/clamav/scan-skip.paths`. Les réglages qui ne sont pas des cibles restent dans le dossier du service.

```bash
sudo "./liltress" maintain exclude list [--tool TOOL]
sudo "./liltress" maintain exclude add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain exclude del ID
sudo "./liltress" maintain exclude apply
sudo "./liltress" maintain exclude review [--older-than 90d]
```

`del` refuse un id du fichier forcé. `apply` écrit le fragment dans le dossier du service, sous `config/service/`. Un id retiré sort des fragments au prochain apply.

# Cibles

Trois fichiers ont la même forme. `config/security_target/base.json` est la configuration de départ. `config/security_target/entries.json` la modifie : une inclusion retire l'exclusion de base du même dossier. `config/security_target/forced.json` est lu en dernier et écrase ces chemins. Ni la base ni le fichier forcé ne sont modifiés.

Une entrée vise un seul outil. `clamav` est le parcours complet. `clamonacc` est l'accès. `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` et `alert` sont les autres outils. `exclude` retire une cible. `include` ajoute un dossier racine AIDE, un dossier parcouru par ClamAV, un montage Clamonacc, ou une cible d'Auditd, d'empreinte et de rkhunter. Chaque service est une section. Une entrée garde l'identifiant, le chemin, l'action et la date.

Pour `aide`, `clamav` et `clamonacc`, une inclusion dont le chemin est le même dossier qu'une exclusion de base retire cette exclusion au rendu. Le slash final ne change pas le dossier. Cette inclusion n'ajoute pas de racine. Le dossier reprend le scan déjà couvert.

Un dossier déjà exclu ou inclus dans `entries.json` n'est pas ajouté une seconde fois. Une exclusion ou une inclusion déjà présente dans `base.json` n'est pas recopiée. Si une inclusion annule une exclusion de base, l'ajout de cette même exclusion retire seulement cette inclusion. Une ligne d'`entries.json` remplace la ligne de base du même dossier.

`scan-skip` garde la liste d'accès du compte dans `config/service/clamav/scan-skip.paths`. Les réglages qui ne sont pas des cibles restent dans le dossier du service.

```bash
sudo "./liltress" maintain target list [--tool TOOL]
sudo "./liltress" maintain target add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain target del ID
sudo "./liltress" maintain target apply
```

`del` refuse un id du fichier forcé. `apply` écrit le fragment dans le dossier du service, sous `config/service/`. Un id retiré sort des fragments au prochain apply.

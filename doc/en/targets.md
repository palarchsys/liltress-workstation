# Targets

Three files share one form. `config/security_target/base.json` is the starting configuration. `config/security_target/entries.json` changes it: an include drops the base exclude of the same folder. `config/security_target/forced.json` is read last and replaces those paths. Neither the base file nor the forced file is edited.

One row names one tool. `clamav` is the full walk. `clamonacc` is on-access. The other tools are `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit`, and `alert`. `exclude` drops a target. `include` adds an AIDE root, a ClamAV walk directory, a Clamonacc mount, or a target for Auditd, the fingerprint, and rkhunter. Each service is one section. An entry keeps the identifier, the path, the action, and the date.

For `aide`, `clamav`, and `clamonacc`, an include whose path is the same folder as a base exclude drops that exclude when rendering. A final slash does not change the folder. That include does not add a root. The folder returns to the scan already covered.

A folder already excluded or included in `entries.json` is not added again. An exclude or an include already present in `base.json` is not copied. When an include cancels a base exclude, adding that same exclude only removes the include. An `entries.json` row replaces the base row for the same folder.

`scan-skip` still owns the account on-access list in `config/service/clamav/scan-skip.paths`. Settings that are not targets stay in the service directory.

```bash
sudo "./liltress" maintain target list [--tool TOOL]
sudo "./liltress" maintain target add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain target del ID
sudo "./liltress" maintain target apply
```

`del` refuses an id from the forced file. `apply` writes the fragment into the service directory, under `config/service/`. A removed id leaves the fragments on the next apply.

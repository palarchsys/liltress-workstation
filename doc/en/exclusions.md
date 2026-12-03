# Exclusions

Two files share one form. `config/security_target/forced.json` ships with the workstation and is not edited. `config/security_target/entries.json` receives additions. Rendering adds those rows on top of the forced file.

One row names one tool. `clamav` is the full walk. `clamonacc` is on-access. The other tools are `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit`, and `alert`. `exclude` drops a target. `include` adds an AIDE root, a ClamAV walk directory, a Clamonacc mount, or a target for Auditd, the fingerprint, and rkhunter. Each service is one section. An entry keeps the identifier, the path, the action, and the date.

`scan-skip` still owns the account on-access list in `config/service/clamav/scan-skip.paths`. Settings that are not targets stay in the service directory.

```bash
sudo "./liltress" maintain exclude list [--tool TOOL]
sudo "./liltress" maintain exclude add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain exclude del ID
sudo "./liltress" maintain exclude apply
sudo "./liltress" maintain exclude review [--older-than 90d]
```

`del` refuses an id from the forced file. `apply` writes the fragment into the service directory, under `config/service/`. A removed id leaves the fragments on the next apply.

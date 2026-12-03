# Exclusiones

Dos archivos tienen la misma forma. `config/security_target/forced.json` se entrega con el puesto y no se modifica. `config/security_target/entries.json` recibe los añadidos. El resultado pone esas filas encima del archivo forzado.

Una fila nombra una herramienta. `clamav` es el recorrido completo. `clamonacc` es el acceso. Las otras herramientas son `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` y `alert`. `exclude` quita un objetivo. `include` añade una raíz de AIDE, un directorio recorrido por ClamAV, un montaje de Clamonacc, o un objetivo de Auditd, de la huella y de rkhunter. Cada servicio es una sección. Una entrada guarda el identificador, la ruta, la acción y la fecha.

`scan-skip` conserva la lista de acceso de la cuenta en `config/service/clamav/scan-skip.paths`. Los ajustes que no son objetivos siguen en la carpeta del servicio.

```bash
sudo "./liltress" maintain exclude list [--tool TOOL]
sudo "./liltress" maintain exclude add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain exclude del ID
sudo "./liltress" maintain exclude apply
sudo "./liltress" maintain exclude review [--older-than 90d]
```

`del` rechaza un id del archivo forzado. `apply` escribe el fragmento en la carpeta del servicio, bajo `config/service/`. Un id retirado sale de los fragmentos en el siguiente apply.

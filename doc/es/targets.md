# Objetivos

Tres archivos tienen la misma forma. `config/security_target/base.json` es la configuración de partida. `config/security_target/entries.json` la cambia: un `include` quita el `exclude` de la base de la misma carpeta. `config/security_target/forced.json` se lee al final y sustituye esos caminos. Ni la base ni el archivo forzado se modifican.

Una fila nombra una herramienta. `clamav` es el recorrido completo. `clamonacc` es el acceso. Las otras herramientas son `aide`, `auditd`, `fingerprint`, `rkhunter`, `chkrootkit` y `alert`. `exclude` quita un objetivo. `include` añade una raíz de AIDE, un directorio recorrido por ClamAV, un montaje de Clamonacc, o un objetivo de Auditd, de la huella y de rkhunter. Cada servicio es una sección. Una entrada guarda el identificador, la ruta, la acción y la fecha.

Para `aide`, `clamav` y `clamonacc`, un `include` cuyo camino es la misma carpeta que un `exclude` de la base quita ese `exclude` al generar. La barra final no cambia la carpeta. Ese `include` no añade una raíz. La carpeta vuelve al recorrido ya cubierto.

Una carpeta ya excluida o incluida en `entries.json` no se añade otra vez. Un `exclude` o un `include` que ya está en `base.json` no se copia. Si un `include` anula un `exclude` de la base, añadir ese mismo `exclude` solo retira ese `include`. Una fila de `entries.json` sustituye la fila de base de la misma carpeta.

`scan-skip` conserva la lista de acceso de la cuenta en `config/service/clamav/scan-skip.paths`. Los ajustes que no son objetivos siguen en la carpeta del servicio.

```bash
sudo "./liltress" maintain target list [--tool TOOL]
sudo "./liltress" maintain target add --path PATH --tool TOOL --action exclude|include [--spec SPEC] --reason TEXT
sudo "./liltress" maintain target del ID
sudo "./liltress" maintain target apply
```

`del` rechaza un id del archivo forzado. `apply` escribe el fragmento en la carpeta del servicio, bajo `config/service/`. Un id retirado sale de los fragmentos en el siguiente apply.

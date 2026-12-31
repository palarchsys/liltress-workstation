<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](commands.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](commands.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](commands.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-1f6feb?style=for-the-badge)](commands.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Comandos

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

Liltress Workstation prepara un puesto Ubuntu 26.04 o más reciente.<br/>
Refuerzo e instalación de los servicios de seguridad.<br/>

</div>

<br/>

## ☰ Menú

- [Configuración](config.es.md)
- [Servicios](services.es.md)
- [Sistema](system.es.md)
- [Panel](panel.es.md)
- [VPN](vpn.es.md)
- **Comandos**

<br/>

<a id="list"></a>

## 📋 Comandos

```bash
sudo ./liltress help
```

Muestra los comandos disponibles.

```bash
sudo ./liltress configure
```

Hace las preguntas, escribe global.conf en modo 644 y secrets.conf en modo 600, y luego inicia la instalación.

```bash
sudo ./liltress check
```

Comprueba global.conf y secrets.conf.<br/>
La instalación no arranca cuando esta comprobación falla.

```bash
sudo ./liltress run
```

Inicia la instalación a partir de los archivos preparados.

```bash
sudo ./liltress lynis
```

Lanza lynis audit system y escribe el informe bajo log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE vale 80.

```bash
sudo ./liltress logs
```

Guarda un instante del diario elegido a mano.

```bash
sudo ./liltress vpn <orden>
```

<table>
<tr><th>Subcomando</th><th>Rol</th></tr>
<tr>
<td><strong>status</strong></td>
<td>Muestra el estado actual del VPN</td>
</tr>
<tr>
<td><strong>list</strong></td>
<td>Muestra el nombre, el protocolo, la marca y las fechas de cada perfil</td>
</tr>
<tr>
<td><strong>dirs</strong></td>
<td>Lista las carpetas de una ruta</td>
</tr>
<tr>
<td><strong>import</strong></td>
<td>Importa un perfil desde un archivo o un directorio</td>
</tr>
<tr>
<td><strong>test</strong></td>
<td>Repite la prueba de un perfil</td>
</tr>
<tr>
<td><strong>switch</strong></td>
<td>Cambia a otro perfil válido</td>
</tr>
<tr>
<td><strong>mode</strong></td>
<td>Activa o detiene el modo VPN</td>
</tr>
<tr>
<td><strong>default</strong></td>
<td>Muestra o elige el perfil de arranque</td>
</tr>
<tr>
<td><strong>rm</strong></td>
<td>Quita un perfil</td>
</tr>
<tr>
<td><strong>bypass</strong></td>
<td>Muestra o recarga los prefijos fuera del túnel</td>
</tr>
<tr>
<td><strong>refresh-endpoint</strong></td>
<td>Actualiza el extremo de un perfil</td>
</tr>
</table>


```bash
sudo ./liltress vpn dirs <directory>
sudo ./liltress vpn dirs
```

Lista las carpetas de una ruta.<br/>
La carpeta puede omitirse.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>directory</strong></td><td>omitido o una ruta</td></tr>
</table>


```bash
sudo ./liltress vpn import <protocol> <brand> <name> <archive>
sudo ./liltress vpn import openvpn nordvpn nord-fr /path/nordvpn.zip
```

Importa un perfil desde un archivo o un directorio.<br/>
La marca es obligatoria. Un archivo sin marca se rechaza.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>protocol</strong></td><td>openvpn o wireguard</td></tr>
<tr><td><strong>brand</strong></td><td>nordvpn, por ejemplo</td></tr>
<tr><td><strong>name</strong></td><td>nord-fr, por ejemplo</td></tr>
<tr><td><strong>archive</strong></td><td>ruta del archivo zip o del directorio</td></tr>
</table>


```bash
sudo ./liltress vpn test <name>
sudo ./liltress vpn test nord-fr
```

Repite la prueba de un perfil.<br/>
Un fallo deja el directorio en su sitio.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>el nombre del perfil, por ejemplo nord-fr</td></tr>
</table>


```bash
sudo ./liltress vpn switch <name>
sudo ./liltress vpn switch nord-de
```

Cambia a otro perfil válido.<br/>
El killswitch permanece armado. El perfil de arranque no cambia.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>otro perfil válido, por ejemplo nord-de</td></tr>
</table>


```bash
sudo ./liltress vpn mode <mode>
sudo ./liltress vpn mode on
```

On arma el killswitch y abre un perfil válido.<br/>
Off desarma el killswitch y deja la red directa.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>mode</strong></td><td>on u off</td></tr>
</table>


```bash
sudo ./liltress vpn default <name>
sudo ./liltress vpn default nord-fr
```

Sin nombre, muestra el perfil de arranque, o ninguno.<br/>
Un nombre elige ese perfil para el próximo arranque.<br/>
Off quita esa elección. El túnel abierto permanece.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>omitido, off, o un nombre de perfil, por ejemplo nord-fr</td></tr>
</table>


```bash
sudo ./liltress vpn rm <name>
sudo ./liltress vpn rm nord-fr
```

Quita un perfil.<br/>
Quitar el último perfil quita el perfil de arranque y desarma el killswitch.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>el nombre del perfil, por ejemplo nord-fr</td></tr>
</table>


```bash
sudo ./liltress vpn bypass <value>
sudo ./liltress vpn bypass reload
```

Sin argumento, muestra los prefijos de desvío.<br/>
Reload aplica de nuevo esos prefijos.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>value</strong></td><td>omitido o reload</td></tr>
</table>


```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Actualiza el extremo de un perfil.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>el nombre del perfil, por ejemplo nord-fr</td></tr>
</table>


```bash
sudo "./liltress" verify <orden>
```

<table>
<tr><th>Subcomando</th><th>Rol</th></tr>
<tr>
<td><strong>alerts</strong></td>
<td>Comprueba el temporizador de arranque, el temporizador periódico, ClamAV en acceso y la ruta del correo</td>
</tr>
<tr>
<td><strong>workstation</strong></td>
<td>Lanza la verificación del puesto</td>
</tr>
<tr>
<td><strong>posture</strong></td>
<td>Escribe el informe de postura</td>
</tr>
<tr>
<td><strong>boot</strong></td>
<td>Comprueba los servicios de seguridad del arranque y las tres pasadas de esta sesión</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Muestra el resultado silencioso de chkrootkit para construir después las exclusiones</td>
</tr>
</table>


```bash
sudo "./liltress" verify alerts <flag>
sudo "./liltress" verify alerts no-send
sudo "./liltress" verify alerts --no-send
```

Comprueba el temporizador de arranque, el temporizador periódico, ClamAV en acceso y la ruta del correo.<br/>
Sin no-send ni --no-send, sale una sonda cuando las alertas están activas.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>flag</strong></td><td>no-send, --no-send u omitido</td></tr>
</table>


```bash
sudo "./liltress" verify workstation
```

Lanza la verificación del puesto.<br/>
Las líneas finales cuentan los éxitos, los avisos y los fallos.

```bash
sudo "./liltress" maintain <orden>
```

<table>
<tr><th>Subcomando</th><th>Rol</th></tr>
<tr>
<td><strong>update</strong></td>
<td>Actualiza el clon publicado y conserva los archivos de la máquina</td>
</tr>
<tr>
<td><strong>aide</strong></td>
<td>Reconstruye la base AIDE a partir del disco actual</td>
</tr>
<tr>
<td><strong>rkhunter</strong></td>
<td>Recalcula la base de propiedades rkhunter a partir del disco actual</td>
</tr>
<tr>
<td><strong>fingerprint</strong></td>
<td>Reescribe el sello de huella</td>
</tr>
<tr>
<td><strong>usbguard</strong></td>
<td>Autoriza un dispositivo USBGuard por su hash</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Registra las líneas de un diario chkrootkit</td>
</tr>
<tr>
<td><strong>debsums</strong></td>
<td>Registra las líneas del diario debsums que deben seguir ignoradas</td>
</tr>
<tr>
<td><strong>scan-skip</strong></td>
<td>Lista, añade o retira una ruta excluida de ClamAV</td>
</tr>
<tr>
<td><strong>target</strong></td>
<td>Lista, añade, retira o aplica los objetivos</td>
</tr>
<tr>
<td><strong>alert</strong></td>
<td>Lista, muestra, archiva o retira las alertas</td>
</tr>
<tr>
<td><strong>mirrors</strong></td>
<td>Registra la huella de los espejos rkhunter</td>
</tr>
<tr>
<td><strong>restore</strong></td>
<td>Devuelve un archivo en cuarentena a su lugar de origen</td>
</tr>
<tr>
<td><strong>mail</strong></td>
<td>Envía un correo de prueba para ver la anchura y la altura del mensaje</td>
</tr>
</table>


```bash
sudo "./liltress" maintain update
```

Actualiza el clon publicado y conserva los archivos de la máquina.<br/>
La actualización reconstruye después la base AIDE, la base de propiedades de rkhunter y la huella.<br/>
El siguiente paso Auditd sigue leyendo los eventos desde la marca anterior.<br/>
Un hallazgo nombra el archivo.<br/>
El correo propone el comando que excluye ese archivo de las alertas siguientes.

```bash
sudo "./liltress" maintain chkrootkit <path>
sudo "./liltress" maintain chkrootkit /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log
```

Registra las líneas de un diario chkrootkit.<br/>
El ejemplo muestra la forma de la ruta del diario.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>path</strong></td><td>el diario, por ejemplo /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log</td></tr>
</table>


```bash
sudo "./liltress" maintain scan-skip <action> <path>
sudo "./liltress" maintain scan-skip add /home/user/.cache
```

Lista las rutas excluidas de Clamonacc.<br/>
Añade o quita una fila de usuario en /opt/liltress-workstation/config/security_target/entries.json.<br/>
La orden sudo "./liltress" maintain target lee y escribe el mismo archivo.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>action</strong></td><td>list, add o del</td></tr>
<tr><td><strong>path</strong></td><td>exigido para add y del, por ejemplo /home/user/.cache</td></tr>
</table>


```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Escribe el SHA-256 de /var/lib/rkhunter/db/mirrors.dat en cron/rkhunter-mirrors.sha256, modo 600.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Devuelve un archivo en cuarentena a su lugar de origen.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>id</strong></td><td>el identificador de cuarentena de la alerta, por ejemplo 3f2a</td></tr>
</table>


```bash
sudo ./liltress timer <orden>
```

<table>
<tr><th>Subcomando</th><th>Rol</th></tr>
<tr>
<td><strong>chain</strong></td>
<td>Lanza la cadena periódica</td>
</tr>
<tr>
<td><strong>aide</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
<tr>
<td><strong>rkhunter</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
<tr>
<td><strong>chkrootkit</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
<tr>
<td><strong>clamav</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
<tr>
<td><strong>debsums</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
<tr>
<td><strong>auditd</strong></td>
<td>Lanza ahora un script de vigilancia. El nombre elige el script</td>
</tr>
</table>


```bash
sudo ./liltress timer clamav
```

Lanza ahora un script de vigilancia.<br/>
El nombre elige el script.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums o auditd</td></tr>
</table>


```bash
sudo ./liltress install <orden>
```

<table>
<tr><th>Subcomando</th><th>Rol</th></tr>
<tr>
<td><strong>apt-update</strong></td>
<td>Actualiza el índice de paquetes</td>
</tr>
<tr>
<td><strong>apt-packages</strong></td>
<td>Instala los paquetes necesarios</td>
</tr>
<tr>
<td><strong>remote</strong></td>
<td>Descarga e inicia la instalación</td>
</tr>
<tr>
<td><strong>clone</strong></td>
<td>Clona las fuentes del producto</td>
</tr>
</table>


<a id="arguments"></a>

## 📋 Argumentos

```bash
sudo ./liltress check -noquiet
sudo ./liltress check noquiet
```

El argumento -noquiet muestra las salidas en bruto.<br/>
La palabra aceptada es noquiet.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr>
<td><strong>-noquiet</strong></td>
<td>Muestra las salidas en bruto</td>
</tr>
<tr>
<td><strong>noquiet</strong></td>
<td>Palabra aceptada para mostrar las salidas en bruto</td>
</tr>
<tr>
<td><strong>--quiet</strong></td>
<td>No abre el marco</td>
</tr>
<tr>
<td><strong>no-send</strong></td>
<td>verify alerts: evita el mensaje de prueba</td>
</tr>
<tr>
<td><strong>--no-send</strong></td>
<td>verify alerts: mismo efecto que no-send</td>
</tr>
<tr>
<td><strong>directory</strong></td>
<td>vpn dirs: carpeta a listar, / si se omite</td>
</tr>
<tr>
<td><strong>protocol</strong></td>
<td>vpn import: openvpn o wireguard</td>
</tr>
<tr>
<td><strong>brand</strong></td>
<td>vpn import: marca del perfil</td>
</tr>
<tr>
<td><strong>name</strong></td>
<td>vpn: nombre del perfil. default acepta también off</td>
</tr>
<tr>
<td><strong>archive</strong></td>
<td>vpn import: archivo zip o carpeta</td>
</tr>
<tr>
<td><strong>mode</strong></td>
<td>vpn mode: on u off</td>
</tr>
<tr>
<td><strong>reload</strong></td>
<td>vpn bypass: recarga los prefijos fuera del túnel</td>
</tr>
<tr>
<td><strong>path</strong></td>
<td>Diario chkrootkit o debsums, o ruta scan-skip</td>
</tr>
<tr>
<td><strong>list</strong></td>
<td>scan-skip, target o alert: muestra la lista</td>
</tr>
<tr>
<td><strong>add</strong></td>
<td>scan-skip o target: añade una línea</td>
</tr>
<tr>
<td><strong>del</strong></td>
<td>scan-skip, target o alert: retira una línea</td>
</tr>
<tr>
<td><strong>apply</strong></td>
<td>target: aplica los objetivos</td>
</tr>
<tr>
<td><strong>--path</strong></td>
<td>target add: ruta</td>
</tr>
<tr>
<td><strong>--tool</strong></td>
<td>target add o list: herramienta</td>
</tr>
<tr>
<td><strong>--action</strong></td>
<td>target add: exclude o include</td>
</tr>
<tr>
<td><strong>--spec</strong></td>
<td>target add: especificación, - si se omite</td>
</tr>
<tr>
<td><strong>--reason</strong></td>
<td>target add: motivo</td>
</tr>
<tr>
<td><strong>id</strong></td>
<td>target del, alert o restore: identificador</td>
</tr>
<tr>
<td><strong>show</strong></td>
<td>alert: muestra una alerta</td>
</tr>
<tr>
<td><strong>archive</strong></td>
<td>alert: escribe el archivo</td>
</tr>
<tr>
<td><strong>clear</strong></td>
<td>alert: retira las alertas</td>
</tr>
<tr>
<td><strong>save</strong></td>
<td>mirrors: guarda la huella</td>
</tr>
<tr>
<td><strong>check</strong></td>
<td>mirrors: compara la huella</td>
</tr>
<tr>
<td><strong>hash</strong></td>
<td>usbguard: hash del dispositivo</td>
</tr>
</table>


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

<a id="prepare"></a>

## 📋 Preparación

```bash
sudo ./liltress configure
```

Hace las preguntas, escribe global.conf en modo 644 y secrets.conf en modo 600, y luego inicia la instalación.

---

```bash
sudo ./liltress check
```

Comprueba global.conf y secrets.conf.<br/>
La instalación no arranca cuando esta comprobación falla.

---

```bash
sudo ./liltress run
```

Inicia la instalación a partir de los archivos preparados.

<a id="verify"></a>

## 📋 Verificación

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


---

```bash
sudo "./liltress" verify workstation
```

Lanza la verificación del puesto.<br/>
Las líneas finales cuentan los éxitos, los avisos y los fallos.

---

```bash
sudo "./liltress" verify boot
```

Comprueba los servicios de seguridad del arranque y las tres pasadas de esta sesión.

---

```bash
sudo "./liltress" verify chkrootkit
```

Muestra el resultado silencioso de chkrootkit para construir después las exclusiones.

<a id="maintain"></a>

## 📋 Mantenimiento

```bash
sudo "./liltress" maintain aide
```

Reconstruye la base AIDE a partir del disco actual.

---

```bash
sudo "./liltress" maintain rkhunter
```

Recalcula la base de propiedades rkhunter a partir del disco actual.

---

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


---

```bash
sudo "./liltress" maintain debsums
```

Registra las líneas del diario debsums que deben seguir ignoradas.

---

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


---

```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Escribe el SHA-256 de /var/lib/rkhunter/db/mirrors.dat en cron/rkhunter-mirrors.sha256, modo 600.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


---

```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Devuelve un archivo en cuarentena a su lugar de origen.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>id</strong></td><td>el identificador de cuarentena de la alerta, por ejemplo 3f2a</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mail
```

Envía un correo de prueba para ver la anchura y la altura del mensaje.

---

```bash
sudo "./liltress" maintain update
```

Actualiza el clon publicado y conserva los archivos de la máquina.<br/>
La actualización reconstruye después la base AIDE, la base de propiedades de rkhunter y la huella.<br/>
El siguiente paso Auditd sigue leyendo los eventos desde la marca anterior.<br/>
Un hallazgo nombra el archivo.<br/>
El correo propone el comando que excluye ese archivo de las alertas siguientes.

<a id="vpn"></a>

## 📋 VPN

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


---

```bash
sudo ./liltress vpn list
```

Muestra el nombre, el protocolo, la marca y las fechas de cada perfil.

---

```bash
sudo ./liltress vpn status
```

Muestra el estado actual del VPN.

---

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


---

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


---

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


---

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


---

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


---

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


---

```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Actualiza el extremo de un perfil.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>el nombre del perfil, por ejemplo nord-fr</td></tr>
</table>


<a id="logs"></a>

## 📋 Diarios

```bash
sudo ./liltress logs
```

Guarda un instante del diario elegido a mano.

---

```bash
sudo ./liltress lynis
```

Lanza lynis audit system y escribe el informe bajo log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE vale 80.

---

```bash
sudo ./liltress timer <name>
sudo ./liltress timer clamav
```

Lanza ahora un script de vigilancia.<br/>
El nombre elige el script.

<table>
<tr><th>Argumento</th><th>Valores</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums o auditd</td></tr>
</table>


<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](services.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](services.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](services.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-1f6feb?style=for-the-badge)](services.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Servicios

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
- **Servicios**
- [Sistema](system.es.md)
- [Panel](panel.es.md)
- [VPN](vpn.es.md)
- [Comandos](commands.es.md)

<br/>

<a id="base"></a>

## 📋 Base

La categoría de sistema instala las herramientas de la cuenta, SSH y el envío de correo.<br/>
Postfix solo se instala cuando MAIL_ALERTS vale 1.

<table>
<tr><td><strong>openssh-server</strong></td><td>servidor SSH, acceso root rechazado, contraseña conservada</td></tr>
<tr><td><strong>ubuntu-pro-client</strong></td><td>adjunta la clave Ubuntu Pro</td></tr>
<tr><td><strong>acct, sysstat, libpam-pwquality</strong></td><td>contabilidad, estadísticas, calidad de la contraseña</td></tr>
<tr><td><strong>rng-tools-debian, haveged</strong></td><td>fuentes de entropía</td></tr>
<tr><td><strong>postfix</strong></td><td>correo de alerta, solo si MAIL_ALERTS vale 1</td></tr>
<tr><td><strong>apt-listchanges, needrestart, apt-show-versions</strong></td><td>avisos de paquetes y controles de reinicio</td></tr>
</table>


<a id="security"></a>

## 📋 Seguridad

La categoría de seguridad instala el cortafuegos, los controles y las herramientas de túnel.<br/>
El túnel permanece apagado hasta que un perfil sea válido.

<table>
<tr><td><strong>ufw</strong></td><td>cortafuegos del host</td></tr>
<tr><td><strong>usbguard</strong></td><td>dispositivos conocidos, teclados, ratones, concentradores</td></tr>
<tr><td><strong>fail2ban</strong></td><td>bloquea los fallos de autenticación repetidos</td></tr>
<tr><td><strong>auditd</strong></td><td>reglas de auditoría de las rutas elegidas</td></tr>
<tr><td><strong>rkhunter</strong></td><td>control de rootkit y propiedades de archivos</td></tr>
<tr><td><strong>chkrootkit</strong></td><td>control de rootkit, binario /usr/sbin/chkrootkit</td></tr>
<tr><td><strong>clamav</strong></td><td>análisis en acceso y análisis al arranque</td></tr>
<tr><td><strong>crowdsec</strong></td><td>decisiones de seguridad locales</td></tr>
<tr><td><strong>debsums</strong></td><td>sumas de control de los archivos de los paquetes</td></tr>
<tr><td><strong>unbound</strong></td><td>resolver local en 127.0.0.1 puerto 53</td></tr>
<tr><td><strong>wireguard-tools, openvpn</strong></td><td>un túnel, apagado hasta que un perfil sea válido</td></tr>
<tr><td><strong>apparmor</strong></td><td>perfiles de la distribución</td></tr>
<tr><td><strong>aide</strong></td><td>base de integridad /var/lib/aide/aide.db</td></tr>
<tr><td><strong>unattended-upgrades</strong></td><td>orígenes de seguridad, sin reinicio automático</td></tr>
<tr><td><strong>lynis</strong></td><td>auditoría de refuerzo</td></tr>
</table>


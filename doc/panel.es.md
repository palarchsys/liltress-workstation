<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](panel.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](panel.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](panel.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-1f6feb?style=for-the-badge)](panel.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Panel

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
- **Panel**
- [VPN](vpn.es.md)
- [Comandos](commands.es.md)

<br/>

<a id="login"></a>

## 📋 Acceso

El acceso pide un código PIN de 8 dígitos.<br/>
El botón abre el mosaico.<br/>
Un enlace envía un nuevo código PIN.

<img src="media/login-login.png" alt="Panel acceso" width="100%">

El título de la página es Code oublié.<br/>
Envía un nuevo código PIN cuando el anterior se ha perdido.

<img src="media/login-reset.png" alt="Panel reinicio" width="100%">

<a id="mosaic"></a>

## 📋 Mosaico

El título de la página es Sécurité.<br/>
Cada directorio raíz, de /bin y /boot hasta /dev, /etc y /home, lista los servicios que lo recorren.

<img src="media/mosaic-mosaic.png" alt="Panel mosaico" width="100%">

<a id="files"></a>

## 📋 Controles de archivos

La página lista los directorios raíz analizados, cada uno con un interruptor.<br/>
También muestra los objetivos de base, un control para desactivar una exclusión de base y un control para añadir un objetivo.

<img src="media/files-aide.png" alt="Panel AIDE" width="100%">

La página lista los directorios raíz analizados, los objetivos de base, un control para desactivar una exclusión de base y un control para añadir un objetivo.

<img src="media/files-clamav.png" alt="Panel ClamAV" width="100%">

La página lista los directorios raíz analizados, los objetivos de base, un control para desactivar una exclusión de base y un control para añadir un objetivo en esos directorios.

<img src="media/files-clamonacc.png" alt="Panel Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

La página lista las carpetas y los archivos elegidos para el análisis.<br/>
Una segunda sección añade un objetivo.

<img src="media/rootkit-rkhunter.png" alt="Panel Rkhunter" width="100%">

La página lista los objetivos de base y luego los objetivos activos.

<img src="media/rootkit-chkrootkit.png" alt="Panel Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Auditoría

La página lista los archivos analizados.<br/>
Una segunda sección añade un objetivo.

<img src="media/audit-auditd.png" alt="Panel Auditd" width="100%">

La página lista los archivos analizados.<br/>
Una segunda sección añade un objetivo.

<img src="media/audit-fingerprint.png" alt="Panel huella" width="100%">

<a id="alerts"></a>

## 📋 Alertas

Un intervalo de fechas filtra la lista, con una fecha de inicio y una fecha de fin.<br/>
La alerta elegida puede descargarse como archivo o eliminarse.<br/>
Un botón elimina todas las alertas del intervalo.

<img src="media/alerts-alerts.png" alt="Panel alertas" width="100%">

<a id="vpn"></a>

## 📋 VPN

La página muestra el estado del VPN.<br/>
Un botón activa el modo VPN.<br/>
Otro botón recarga la regla de red.<br/>
Un formulario añade un perfil: el protocolo es OpenVPN o WireGuard, y luego la marca.

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

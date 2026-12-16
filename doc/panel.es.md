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

<a id="control"></a>

## 📋 Panel de control

El panel reúne la vigilancia del puesto en un solo lugar. Cada directorio raíz muestra allí los servicios que lo recorren, y desde ahí AIDE, ClamAV y Clamonacc abren o cierran esos directorios, desactivan una exclusión de base o añaden un objetivo. Rkhunter, Chkrootkit, Auditd y la huella conservan los objetivos ya elegidos y aceptan otros del mismo modo. Entre dos fechas, la alerta elegida se descarga como archivo o se elimina, y todo el intervalo puede vaciarse. El VPN indica su estado, activa el modo VPN, recarga la regla de red y recibe un perfil OpenVPN o WireGuard.

- http://lil.tress

<a id="login"></a>

## 📋 Acceso

<img src="media/login-login.png" alt="Panel acceso" width="100%">

<img src="media/login-reset.png" alt="Panel reinicio" width="100%">

<a id="mosaic"></a>

## 📋 Mosaico

<img src="media/mosaic-mosaic.png" alt="Panel mosaico" width="100%">

<a id="files"></a>

## 📋 Controles de archivos

<img src="media/files-aide.png" alt="Panel AIDE" width="100%">

<img src="media/files-clamav.png" alt="Panel ClamAV" width="100%">

<img src="media/files-clamonacc.png" alt="Panel Clamonacc" width="100%">

<a id="rootkit"></a>

## 📋 Rootkit

<img src="media/rootkit-rkhunter.png" alt="Panel Rkhunter" width="100%">

<img src="media/rootkit-chkrootkit.png" alt="Panel Chkrootkit" width="100%">

<a id="audit"></a>

## 📋 Auditoría

<img src="media/audit-auditd.png" alt="Panel Auditd" width="100%">

<img src="media/audit-fingerprint.png" alt="Panel huella" width="100%">

<a id="alerts"></a>

## 📋 Alertas

<img src="media/alerts-alerts.png" alt="Panel alertas" width="100%">

<a id="vpn"></a>

## 📋 VPN

<img src="media/vpn-vpn.png" alt="Panel VPN" width="100%">

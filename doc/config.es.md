<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](config.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](config.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](config.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-1f6feb?style=for-the-badge)](config.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Configuración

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

- **Configuración**
- [Servicios](services.es.md)
- [Sistema](system.es.md)
- [Panel](panel.es.md)
- [VPN](vpn.es.md)
- [Comandos](commands.es.md)

<br/>

<a id="project"></a>

## 📋 Proyecto

Estos nombres identifican el árbol del puesto.<br/>
Están en global.conf, modo 644.

<table>
<tr><td><strong>PROJECT_NAME</strong></td><td>texto</td><td>Liltress Workstation</td></tr>
<tr><td><strong>PROJECT_VERSION</strong></td><td>0.2</td><td>tres números como máximo</td></tr>
<tr><td><strong>PROJECT_SLUG</strong></td><td>liltress-workstation</td><td>slug fijo</td></tr>
<tr><td><strong>CONFIG_BASE_DIRECTORY</strong></td><td>/opt/liltress-workstation</td><td>raíz instalada</td></tr>
<tr><td><strong>SECRET_DIRECTORY</strong></td><td>/opt/liltress-workstation/secrets</td><td>directorio de secretos</td></tr>
<tr><td><strong>CONFIG_PREPARED</strong></td><td>1</td><td>archivo ya escrito</td></tr>
</table>


<a id="ssh"></a>

## 📋 SSH

Los nombres SSH se conservan en secrets.conf.<br/>
El archivo secrets.conf permanece en modo 600.

<table>
<tr><td><strong>LANGUAGE</strong></td><td>en, fr, de o es</td><td>secrets.conf, elegido en la instalación</td></tr>
<tr><td><strong>SSH_USER</strong></td><td>elegido en la instalación</td><td>cuenta de secrets.conf</td></tr>
<tr><td><strong>SSH_GROUP</strong></td><td>elegido en la instalación</td><td>grupo de secrets.conf</td></tr>
<tr><td><strong>SSH_PORT</strong></td><td>elegido en la instalación</td><td>de 1024 a 65535</td></tr>
<tr><td><strong>SSH_SERVICE_NAME</strong></td><td>ssh</td><td>nombre del servicio</td></tr>
<tr><td><strong>SSH_BANNER_PATH</strong></td><td>/etc/ssh/sshd_banner</td><td>archivo de aviso</td></tr>
<tr><td><strong>SSH_MAX_AUTH_TRIES</strong></td><td>3</td><td>de 1 a 10</td></tr>
<tr><td><strong>SSH_LOGIN_GRACE_TIME</strong></td><td>20</td><td>de 10 a 120</td></tr>
</table>


<a id="lock"></a>

## 📋 Bloqueo

Los valores de bloqueo están en global.conf.<br/>
PAM y faillock los leen.

<table>
<tr><td><strong>PAM_PASSWORD_MIN_LENGTH</strong></td><td>12</td><td>de 8 a 32</td></tr>
<tr><td><strong>FAILLOCK_DENY</strong></td><td>5</td><td>de 3 a 20</td></tr>
<tr><td><strong>FAILLOCK_UNLOCK</strong></td><td>900</td><td>segundos, de 60 a 86400</td></tr>
<tr><td><strong>FAILLOCK_FAIL_INTERVAL</strong></td><td>900</td><td>segundos, de 60 a 86400</td></tr>
</table>


<a id="mail"></a>

## 📋 Correo

El correo permanece apagado mientras MAIL_ALERTS no sea 1.<br/>
El nombre de la plantilla se comprueba en el directorio de plantillas.

<table>
<tr><td><strong>MAIL_ALERTS</strong></td><td>0 o 1</td><td>1 pide SMTP</td></tr>
<tr><td><strong>MAIL_TEMPLATE</strong></td><td>mail.html</td><td>nombre de archivo html</td></tr>
</table>


<a id="checks"></a>

## 📋 Controles

La puntuación y los tres límites están en global.conf.<br/>
LYNIS_MIN_SCORE vale 80.

<table>
<tr><td><strong>LYNIS_MIN_SCORE</strong></td><td>80</td><td>de 0 a 100</td></tr>
<tr><td><strong>WATCHDOG_CPU_LIMIT</strong></td><td>50</td><td>de 1 a 100</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_NICE</strong></td><td>19</td><td>de 0 a 19</td></tr>
<tr><td><strong>WATCHDOG_LIMIT_IO_NICE</strong></td><td>3</td><td>de 0 a 7</td></tr>
</table>


<a id="secrets"></a>

## 📋 Secretos

El archivo secrets.conf está en modo 600.<br/>
Los nombres de abajo son las claves. Los valores permanecen en la máquina.

<table>
<tr><td><strong>UBUNTU_PRO_TOKEN</strong></td><td>letras y dígitos, 6 a 100</td><td>obligatorio</td></tr>
<tr><td><strong>TAILSCALE_AUTH_KEY</strong></td><td>forma tskey-auth-</td><td>una clave para el Tailnet</td></tr>
<tr><td><strong>POSTFIX_SMTP_LOGIN</strong></td><td>dirección de correo</td><td>solo si el correo está activo</td></tr>
<tr><td><strong>POSTFIX_MAIL_ADDRESS</strong></td><td>dirección de correo</td><td>el mismo valor que WATCHDOG_MAIL</td></tr>
<tr><td><strong>POSTFIX_MAIL_SMTP</strong></td><td>host:puerto</td><td>sin corchetes</td></tr>
<tr><td><strong>WATCHDOG_MAIL</strong></td><td>dirección de correo</td><td>vacío cuando el correo está apagado</td></tr>
</table>


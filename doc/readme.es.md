<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](../README.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-555555?style=for-the-badge)](readme.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](readme.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-1f6feb?style=for-the-badge)](readme.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation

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

## 📋 Requisitos mínimos

Antes de empezar, asegúrese de tener los elementos siguientes.

<table>
<tr><td><strong>Ubuntu</strong></td><td>26.04+</td><td>Solo en esta distribución</td></tr>
<tr><td><strong>Ubuntu Pro</strong></td><td>Un token</td><td>Para Livepatch</td></tr>
<tr><td><strong>Tailscale</strong></td><td>Un token</td><td>Para la Tailnet</td></tr>
<tr><td><strong>Email</strong></td><td>Acceso SMTP</td><td>Para el envío de las alertas</td></tr>
</table>


## 📋 Instalación

```bash
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y ca-certificates curl git swaks
curl -fsSL https://raw.githubusercontent.com/palarchsys/liltress-workstation/main/script/install.sh | sudo bash
```

<br/>

---

<br/>
<br/>

<div align="right">

[![Ver la documentación completa](https://img.shields.io/badge/%F0%9F%93%9A-Ver_la_documentaci%C3%B3n_completa-1f6feb?style=for-the-badge)](config.es.md)

</div>

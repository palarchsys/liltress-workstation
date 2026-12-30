<div align="right">

[![English](https://img.shields.io/badge/🇬🇧_English-555555?style=for-the-badge)](commands.en.md)
[![Français](https://img.shields.io/badge/🇫🇷_Français-1f6feb?style=for-the-badge)](commands.fr.md)
[![Deutsch](https://img.shields.io/badge/🇩🇪_Deutsch-555555?style=for-the-badge)](commands.de.md)
[![Español](https://img.shields.io/badge/🇪🇸_Español-555555?style=for-the-badge)](commands.es.md)

</div>

<br/>
<br/>

<div align="center">

# Liltress Workstation - Commandes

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

Liltress Workstation prépare un poste Ubuntu 26.04 ou plus récent.<br/>
Durcissement et installation des services de sécurité.<br/>

</div>

<br/>

## ☰ Menu

- [Configuration](config.fr.md)
- [Services](services.fr.md)
- [Système](system.fr.md)
- [Panneau](panel.fr.md)
- [VPN](vpn.fr.md)
- **Commandes**

<br/>

<a id="prepare"></a>

## 📋 Préparation

```bash
sudo ./liltress configure
```

Pose les questions, écrit global.conf en mode 644 et secrets.conf en mode 600, puis lance l'installation.

---

```bash
sudo ./liltress check
```

Contrôle global.conf et secrets.conf.<br/>
L'installation refuse de démarrer lorsque ce contrôle échoue.

---

```bash
sudo ./liltress run
```

Lance l'installation à partir des fichiers préparés.

<a id="verify"></a>

## 📋 Vérification

```bash
sudo "./liltress" verify alerts <flag>
sudo "./liltress" verify alerts no-send
sudo "./liltress" verify alerts --no-send
```

Contrôle le timer de démarrage, le timer périodique, ClamAV à l'accès, et le chemin du courrier.<br/>
Sans no-send ni --no-send, une sonde part lorsque les alertes sont activées.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>flag</strong></td><td>no-send, --no-send ou omis</td></tr>
</table>


---

```bash
sudo "./liltress" verify workstation
```

Lance la vérification du poste.<br/>
Les lignes de clôture comptent les succès, les avertissements et les échecs.

---

```bash
sudo "./liltress" verify boot
```

Vérifie les services de sécurité du démarrage et les trois passes de cette session.

---

```bash
sudo "./liltress" verify chkrootkit
```

Montre le résultat chkrootkit silencieux afin de construire ensuite les exclusions.

<a id="maintain"></a>

## 📋 Entretien

```bash
sudo "./liltress" maintain aide
```

Reconstruit la base AIDE à partir du disque actuel.

---

```bash
sudo "./liltress" maintain rkhunter
```

Recalcule la base de propriétés rkhunter à partir du disque actuel.

---

```bash
sudo "./liltress" maintain chkrootkit <path>
sudo "./liltress" maintain chkrootkit /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log
```

Enregistre les lignes d'un journal chkrootkit.<br/>
L'exemple montre la forme du chemin de journal.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>path</strong></td><td>le journal, par exemple /opt/liltress-workstation/log/watch/YYYYMMDD-HHMMSS-chkrootkit.log</td></tr>
</table>


---

```bash
sudo "./liltress" maintain debsums
```

Enregistre les lignes du journal debsums qui doivent rester ignorées.

---

```bash
sudo "./liltress" maintain scan-skip <action> <path>
sudo "./liltress" maintain scan-skip add /home/user/.cache
```

Liste les chemins exclus de Clamonacc.<br/>
Ajoute ou retire une ligne utilisateur dans /opt/liltress-workstation/config/security_target/entries.json.<br/>
La commande sudo "./liltress" maintain target lit et écrit le même fichier.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>action</strong></td><td>list, add ou del</td></tr>
<tr><td><strong>path</strong></td><td>exigé pour add et del, par exemple /home/user/.cache</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mirrors <action>
sudo "./liltress" maintain mirrors save
```

Écrit le SHA-256 de /var/lib/rkhunter/db/mirrors.dat dans cron/rkhunter-mirrors.sha256, mode 600.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>action</strong></td><td>save</td></tr>
</table>


---

```bash
sudo "./liltress" maintain restore <id>
sudo "./liltress" maintain restore 3f2a
```

Remet un fichier de quarantaine à son emplacement d'origine.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>id</strong></td><td>l'identifiant de quarantaine de l'alerte, par exemple 3f2a</td></tr>
</table>


---

```bash
sudo "./liltress" maintain mail
```

Envoie un courrier d'essai afin de voir la largeur et la hauteur du message.

---

```bash
sudo "./liltress" maintain update
```

Met à jour le clone publié et conserve les fichiers de la machine.<br/>
La mise à jour reconstruit ensuite la base AIDE, la base de propriétés rkhunter et l'empreinte.<br/>
Le passage Auditd suivant relit encore les événements depuis le repère précédent.<br/>
Un constat nomme le fichier.<br/>
Le courrier propose la commande qui exclut ce fichier des alertes suivantes.

<a id="vpn"></a>

## 📋 VPN

```bash
sudo ./liltress vpn import <protocol> <brand> <name> <archive>
sudo ./liltress vpn import openvpn nordvpn nord-fr /path/nordvpn.zip
```

Importe un profil depuis une archive ou un dossier.<br/>
La marque est obligatoire. Un fichier sans marque est refusé.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>protocol</strong></td><td>openvpn ou wireguard</td></tr>
<tr><td><strong>brand</strong></td><td>nordvpn, par exemple</td></tr>
<tr><td><strong>name</strong></td><td>nord-fr, par exemple</td></tr>
<tr><td><strong>archive</strong></td><td>chemin du fichier zip ou du dossier</td></tr>
</table>


---

```bash
sudo ./liltress vpn list
```

Affiche le nom, le protocole, la marque et les dates de chaque profil.

---

```bash
sudo ./liltress vpn status
```

Affiche l'état actuel du VPN.

---

```bash
sudo ./liltress vpn test <name>
sudo ./liltress vpn test nord-fr
```

Refait l'essai d'un profil.<br/>
Un échec laisse le dossier en place.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>le nom du profil, par exemple nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn switch <name>
sudo ./liltress vpn switch nord-de
```

Passe à un autre profil valide.<br/>
Le killswitch reste armé. Le profil de démarrage ne change pas.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>un autre profil valide, par exemple nord-de</td></tr>
</table>


---

```bash
sudo ./liltress vpn mode <mode>
sudo ./liltress vpn mode on
```

On arme le killswitch et ouvre un profil valide.<br/>
Off désarme le killswitch et rend le réseau direct.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>mode</strong></td><td>on ou off</td></tr>
</table>


---

```bash
sudo ./liltress vpn default <name>
sudo ./liltress vpn default nord-fr
```

Sans nom, affiche le profil de démarrage, ou aucun.<br/>
Un nom choisit ce profil pour le prochain démarrage.<br/>
Off retire ce choix. Le tunnel ouvert reste.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>omis, off, ou un nom de profil, par exemple nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn rm <name>
sudo ./liltress vpn rm nord-fr
```

Retire un profil.<br/>
Le retrait du dernier profil retire le profil de démarrage et désarme le killswitch.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>le nom du profil, par exemple nord-fr</td></tr>
</table>


---

```bash
sudo ./liltress vpn bypass <value>
sudo ./liltress vpn bypass reload
```

Sans argument, affiche les préfixes de contournement.<br/>
Reload applique de nouveau ces préfixes.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>value</strong></td><td>omis ou reload</td></tr>
</table>


---

```bash
sudo ./liltress vpn refresh-endpoint <name>
sudo ./liltress vpn refresh-endpoint nord-fr
```

Rafraîchit l'extrémité d'un profil.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>le nom du profil, par exemple nord-fr</td></tr>
</table>


<a id="logs"></a>

## 📋 Journaux

```bash
sudo ./liltress logs
```

Enregistre un instantané du journal choisi à la main.

---

```bash
sudo ./liltress lynis
```

Lance lynis audit system et écrit le rapport sous log/lynis-<stamp>/.<br/>
LYNIS_MIN_SCORE vaut 80.

---

```bash
sudo ./liltress timer <name>
sudo ./liltress timer clamav
```

Lance maintenant un script de surveillance.<br/>
Le nom choisit le script.

<table>
<tr><th>Argument</th><th>Valeurs</th></tr>
<tr><td><strong>name</strong></td><td>chain, aide, rkhunter, chkrootkit, clamav, debsums ou auditd</td></tr>
</table>


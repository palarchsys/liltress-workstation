const COOKIE = "liltress-locale";
const LOCALES = [
  ["en", "English"],
  ["fr", "Français"],
  ["de", "Deutsch"],
  ["es", "Español"],
];

const PHRASES = {
  Alertes: { en: "Alerts", de: "Hinweise", es: "Alertas" },
  Détections: { en: "Detections", de: "Erkennungen", es: "Detecciones" },
  "Alerte chaîne": { en: "Chain alert", de: "Kettenhinweis", es: "Alerta de cadena" },
  "Actions menées": { en: "Actions taken", de: "Ausgeführte Aktionen", es: "Acciones realizadas" },
  "Actions automatiques exécutées": {
    en: "Automatic actions executed",
    de: "Automatisch ausgeführte Aktionen",
    es: "Acciones automáticas ejecutadas",
  },
  "Actions proposées": { en: "Proposed actions", de: "Vorgeschlagene Aktionen", es: "Acciones propuestas" },
  Journal: { en: "Log", de: "Protokoll", es: "Registro" },
  Empreinte: { en: "Fingerprint", de: "Fingerabdruck", es: "Huella" },
  "Mosaïque des services": { en: "Service overview", de: "Dienstübersicht", es: "Mosaico de servicios" },
  Sécurité: { en: "Security", de: "Sicherheit", es: "Seguridad" },
  "Liltress - Alertes": { en: "Liltress - Alerts", de: "Liltress - Hinweise", es: "Liltress - Alertas" },
  "Liltress - Empreinte": { en: "Liltress - Fingerprint", de: "Liltress - Fingerabdruck", es: "Liltress - Huella" },
  "Liltress - Sécurité": { en: "Liltress - Security", de: "Liltress - Sicherheit", es: "Liltress - Seguridad" },
  "Liltress - Entrée": { en: "Liltress - Sign in", de: "Liltress - Anmeldung", es: "Liltress - Entrada" },
  "Liltress - Code oublié": { en: "Liltress - Forgotten code", de: "Liltress - Code vergessen", es: "Liltress - Código olvidado" },
  "Supprimer toutes les alertes": { en: "Delete all alerts", de: "Alle Hinweise löschen", es: "Eliminar todas las alertas" },
  "Télécharger l'archive": { en: "Download the archive", de: "Archiv herunterladen", es: "Descargar el archivo" },
  "Supprimer l'alerte": { en: "Delete the alert", de: "Hinweis löschen", es: "Eliminar la alerta" },
  "Aucune alerte enregistrée.": { en: "No alert is stored.", de: "Kein Hinweis ist gespeichert.", es: "No hay ninguna alerta registrada." },
  "Aucune alerte sur cette période.": { en: "No alert in this period.", de: "Kein Hinweis in diesem Zeitraum.", es: "Ninguna alerta en este periodo." },
  Chaîne: { en: "Chain", de: "Kette", es: "Cadena" },
  De: { en: "From", de: "Von", es: "Desde" },
  à: { en: "to", de: "bis", es: "a" },
  "Lecture indisponible.": { en: "Reading is unavailable.", de: "Lesen ist nicht verfügbar.", es: "La lectura no está disponible." },
  "Enregistrement indisponible.": { en: "Saving is unavailable.", de: "Speichern ist nicht verfügbar.", es: "El registro no está disponible." },
  "Page indisponible.": { en: "Page unavailable.", de: "Seite nicht verfügbar.", es: "Página no disponible." },
  Fermer: { en: "Close", de: "Schließen", es: "Cerrar" },
  Action: { en: "Action", de: "Aktion", es: "Acción" },
  Notifications: { en: "Notifications", de: "Hinweise", es: "Avisos" },
  "L'état de base est conservé.": { en: "The base state is kept.", de: "Der Basiszustand bleibt erhalten.", es: "Se conserva el estado base." },
  "Cette cible est déjà enregistrée.": { en: "This target is already stored.", de: "Dieses Ziel ist bereits gespeichert.", es: "Este objetivo ya está registrado." },
  "Ce chemin n'est pas dans un dossier racine actif.": {
    en: "This path is not inside an active root folder.",
    de: "Dieser Pfad liegt in keinem aktiven Stammordner.",
    es: "Esta ruta no está en una carpeta raíz activa.",
  },
  "Ce chemin n'est pas une exclusion de base.": {
    en: "This path is not a base exclusion.",
    de: "Dieser Pfad ist kein Basisausschluss.",
    es: "Esta ruta no es una exclusión base.",
  },
  "Dossiers racines scannés": { en: "Scanned root folders", de: "Durchsuchte Stammordner", es: "Carpetas raíz analizadas" },
  "Exclusions de base": { en: "Base exclusions", de: "Basisausschlüsse", es: "Exclusiones base" },
  "Cibles de base": { en: "Base targets", de: "Basisziele", es: "Objetivos base" },
  "Cibles actives": { en: "Active targets", de: "Aktive Ziele", es: "Objetivos activos" },
  "Exclusions du dossier": { en: "Folder exclusions", de: "Ausschlüsse des Ordners", es: "Exclusiones de la carpeta" },
  "Cibles du dossier": { en: "Folder targets", de: "Ziele des Ordners", es: "Objetivos de la carpeta" },
  "Ajout d'une exclusion dans les dossiers racines scannés": {
    en: "Add an exclusion inside the scanned root folders",
    de: "Einen Ausschluss in den durchsuchten Stammordnern hinzufügen",
    es: "Añadir una exclusión en las carpetas raíz analizadas",
  },
  "Ajout d'une cible dans les dossiers racines scannés": {
    en: "Add a target inside the scanned root folders",
    de: "Ein Ziel in den durchsuchten Stammordnern hinzufügen",
    es: "Añadir un objetivo en las carpetas raíz analizadas",
  },
  "Ajout d'une désactivation d'une exclusion de base": {
    en: "Add a disabling of a base exclusion",
    de: "Eine Aufhebung eines Basisausschlusses hinzufügen",
    es: "Añadir una desactivación de una exclusión base",
  },
  "Ajout d'une cible": { en: "Add a target", de: "Ein Ziel hinzufügen", es: "Añadir un objetivo" },
  "Chemin à exclure": { en: "Path to exclude", de: "Auszuschließender Pfad", es: "Ruta a excluir" },
  "Chemin de l'exclusion de base": { en: "Base exclusion path", de: "Pfad des Basisausschlusses", es: "Ruta de la exclusión base" },
  Désactiver: { en: "Disable", de: "Deaktivieren", es: "Desactivar" },
  Exclure: { en: "Exclude", de: "Ausschließen", es: "Excluir" },
  Cibler: { en: "Target", de: "Anvisieren", es: "Marcar" },
  "Ajout d'un VPN": { en: "Add a VPN", de: "Ein VPN hinzufügen", es: "Añadir un VPN" },
  Profils: { en: "Profiles", de: "Profile", es: "Perfiles" },
  Protocole: { en: "Protocol", de: "Protokoll", es: "Protocolo" },
  Marque: { en: "Brand", de: "Marke", es: "Marca" },
  Nom: { en: "Name", de: "Name", es: "Nombre" },
  Chemin: { en: "Path", de: "Pfad", es: "Ruta" },
  Résultat: { en: "Result", de: "Ergebnis", es: "Resultado" },
  Commande: { en: "Command", de: "Befehl", es: "Comando" },
  Dossier: { en: "Folder", de: "Ordner", es: "Carpeta" },
  "nom du profil": { en: "profile name", de: "Profilname", es: "nombre del perfil" },
  "dossier sur le disque": { en: "folder on disk", de: "Ordner auf der Festplatte", es: "carpeta en el disco" },
  "choisir un dossier": { en: "choose a folder", de: "Ordner auswählen", es: "elegir una carpeta" },
  Dossiers: { en: "Folders", de: "Ordner", es: "Carpetas" },
  "Dossier parent": { en: "Parent folder", de: "Übergeordneter Ordner", es: "Carpeta superior" },
  "Choisir ce dossier": { en: "Choose this folder", de: "Diesen Ordner wählen", es: "Elegir esta carpeta" },
  Ajouter: { en: "Add", de: "Hinzufügen", es: "Añadir" },
  Importer: { en: "Import", de: "Importieren", es: "Importar" },
  "Commande VPN": { en: "VPN command", de: "VPN-Befehl", es: "Comando VPN" },
  Parcourir: { en: "Browse", de: "Durchsuchen", es: "Explorar" },
  "Activer Mode VPN": { en: "Enable VPN mode", de: "VPN-Modus aktivieren", es: "Activar modo VPN" },
  "Aucun profil testé.": { en: "No profile has been tested.", de: "Kein Profil wurde geprüft.", es: "Ningún perfil ha sido probado." },
  "Désactiver Mode VPN": { en: "Disable VPN mode", de: "VPN-Modus deaktivieren", es: "Desactivar modo VPN" },
  "Recharger la règle réseau": { en: "Reload the network rule", de: "Netzregel neu laden", es: "Recargar la regla de red" },
  "Se connecter": { en: "Connect", de: "Verbinden", es: "Conectar" },
  "Tester la configuration": { en: "Test the configuration", de: "Konfiguration prüfen", es: "Probar la configuración" },
  "Définir par défaut": { en: "Set as default", de: "Als Standard festlegen", es: "Definir por defecto" },
  Supprimer: { en: "Delete", de: "Löschen", es: "Eliminar" },
  Réseau: { en: "Network", de: "Netz", es: "Red" },
  Tunnel: { en: "Tunnel", de: "Tunnel", es: "Túnel" },
  "Réseau direct": { en: "Direct network", de: "Direktes Netz", es: "Red directa" },
  Killswitch: { en: "Killswitch", de: "Killswitch", es: "Killswitch" },
  Armé: { en: "Armed", de: "Scharf", es: "Armado" },
  Désarmé: { en: "Disarmed", de: "Aus", es: "Desarmado" },
  "Profil actif": { en: "Active profile", de: "Aktives Profil", es: "Perfil activo" },
  "Profil de démarrage": { en: "Startup profile", de: "Startprofil", es: "Perfil de arranque" },
  Aucun: { en: "None", de: "Keins", es: "Ninguno" },
  "Commande exécutée.": { en: "Command completed.", de: "Befehl ausgeführt.", es: "Comando ejecutado." },
  "Le dossier entre dans le scan.": {
    en: "The folder joins the scan.",
    de: "Der Ordner kommt in den Scan.",
    es: "La carpeta entra en el análisis.",
  },
  "Le dossier sort du scan.": {
    en: "The folder leaves the scan.",
    de: "Der Ordner verlässt den Scan.",
    es: "La carpeta sale del análisis.",
  },
  "Aucune commande n'a été lancée.": {
    en: "No command was run.",
    de: "Es wurde kein Befehl gestartet.",
    es: "No se lanzó ningún comando.",
  },
  "La cible est enregistrée.": {
    en: "The target is stored.",
    de: "Das Ziel ist gespeichert.",
    es: "El objetivo queda registrado.",
  },
  "La cible est retirée.": { en: "The target is removed.", de: "Das Ziel ist entfernt.", es: "El objetivo queda retirado." },
  "Le fichier est suivi.": { en: "The file is watched.", de: "Die Datei wird verfolgt.", es: "El archivo queda seguido." },
  "Le fichier n'est plus suivi.": {
    en: "The file is no longer watched.",
    de: "Die Datei wird nicht mehr verfolgt.",
    es: "El archivo ya no se sigue.",
  },
  "L'alerte est supprimée.": {
    en: "The alert is deleted.",
    de: "Der Hinweis ist gelöscht.",
    es: "La alerta queda eliminada.",
  },
  "Toutes les alertes sont supprimées.": {
    en: "All alerts are deleted.",
    de: "Alle Hinweise sind gelöscht.",
    es: "Todas las alertas quedan eliminadas.",
  },
  "Le profil est supprimé.": { en: "The profile is deleted.", de: "Das Profil ist gelöscht.", es: "El perfil queda eliminado." },
  "L'archive est importée.": {
    en: "The archive is imported.",
    de: "Das Archiv ist importiert.",
    es: "El archivo queda importado.",
  },
  "Le délai de trois minutes est dépassé.": {
    en: "The three-minute wait is over.",
    de: "Die Wartezeit von drei Minuten ist vorbei.",
    es: "El plazo de tres minutos se ha agotado.",
  },
  "Règle réseau.": { en: "Network rule.", de: "Netzregel.", es: "Regla de red." },
  "Règle réseau rechargée.": { en: "Network rule reloaded.", de: "Netzregel neu geladen.", es: "Regla de red recargada." },
  "Cela peut prendre une minute, le temps de refaire et de vérifier les règles réseau.": {
    en: "This can take a minute, while the network rules are rebuilt and checked.",
    de: "Das kann eine Minute dauern, während die Netzregeln neu aufgebaut und geprüft werden.",
    es: "Esto puede tardar un minuto, mientras se rehacen y se comprueban las reglas de red.",
  },
  "Connecté à {1}.": { en: "Connected to {1}.", de: "Verbunden mit {1}.", es: "Conectado a {1}." },
  "Adresse de {1} actualisée.": { en: "Address of {1} refreshed.", de: "Adresse von {1} aktualisiert.", es: "Dirección de {1} actualizada." },
  "Adresse active mise à jour.": { en: "Active address updated.", de: "Aktive Adresse aktualisiert.", es: "Dirección activa actualizada." },
  "Le profil actif ne peut pas être supprimé.": {
    en: "The active profile cannot be deleted.",
    de: "Das aktive Profil kann nicht gelöscht werden.",
    es: "El perfil activo no se puede eliminar.",
  },
  "Profil {1} supprimé.": { en: "Profile {1} deleted.", de: "Profil {1} gelöscht.", es: "Perfil {1} eliminado." },
  "Supprimer le VPN": { en: "Delete the VPN", de: "VPN löschen", es: "Eliminar el VPN" },
  "Aucun profil.": { en: "No profile.", de: "Kein Profil.", es: "Ningún perfil." },
  "Aucun dossier.": { en: "No folder.", de: "Kein Ordner.", es: "Ninguna carpeta." },
  "Ce nom est refusé.": { en: "This name is refused.", de: "Dieser Name wird abgelehnt.", es: "Este nombre se rechaza." },
  "Le dossier est introuvable.": { en: "The folder cannot be found.", de: "Der Ordner ist nicht auffindbar.", es: "La carpeta no se encuentra." },
  "L'archive est refusée.": { en: "The archive is refused.", de: "Das Archiv wird abgelehnt.", es: "El archivo se rechaza." },
  "Ce profil existe déjà.": { en: "This profile already exists.", de: "Dieses Profil existiert bereits.", es: "Este perfil ya existe." },
  "Fichiers scannés": { en: "Scanned files", de: "Durchsuchte Dateien", es: "Archivos analizados" },
  "Fichier à suivre": { en: "File to scan", de: "Zu verfolgende Datei", es: "Archivo a seguir" },
  "Dossier racine": { en: "Root folder", de: "Stammordner", es: "Carpeta raíz" },
  "Adresse publique": { en: "Public address", de: "Öffentliche Adresse", es: "Dirección pública" },
  Géolocalisation: { en: "Geolocation", de: "Geolokalisierung", es: "Geolocalización" },
  "Adresse tailnet": { en: "Tailnet address", de: "Tailnet-Adresse", es: "Dirección tailnet" },
  "Indisponible.": { en: "Unavailable.", de: "Nicht verfügbar.", es: "No disponible." },
  Actif: { en: "Active", de: "Aktiv", es: "Activo" },
  Arrêté: { en: "Stopped", de: "Angehalten", es: "Detenido" },
  motif: { en: "pattern", de: "Muster", es: "patrón" },
  processus: { en: "process", de: "Prozess", es: "proceso" },
  "fichier caché": { en: "hidden file", de: "versteckte Datei", es: "archivo oculto" },
  "dossier caché": { en: "hidden folder", de: "versteckter Ordner", es: "carpeta oculta" },
  activé: { en: "enabled", de: "aktiviert", es: "activado" },
  désactivé: { en: "disabled", de: "deaktiviert", es: "desactivado" },
  "Dossiers/fichiers ciblés pour le scan": { en: "Folders and files targeted for the scan", de: "Für den Scan anvisierte Ordner und Dateien", es: "Carpetas y archivos marcados para el análisis" },
  "Retour à l'entrée": { en: "Back to sign in", de: "Zurück zur Anmeldung", es: "Volver a la entrada" },
  "Code oublié": { en: "Forgotten code", de: "Code vergessen", es: "Código olvidado" },
  "Code PIN": { en: "PIN code", de: "PIN-Code", es: "Código PIN" },
  Entrer: { en: "Enter", de: "Eintreten", es: "Entrar" },
  "Envoyer un nouveau code PIN": { en: "Send a new PIN code", de: "Neuen PIN-Code senden", es: "Enviar un nuevo código PIN" },
  Archive: { en: "Archive", de: "Archiv", es: "Archivo" },
  Retirer: { en: "Remove", de: "Entfernen", es: "Quitar" },
  "Cible de base": { en: "Base target", de: "Basisziel", es: "Objetivo base" },
  Chargement: { en: "Loading", de: "Laden", es: "Carga" },
  Menu: { en: "Menu", de: "Menü", es: "Menú" },
  Identifiant: { en: "Identifier", de: "Kennung", es: "Identificador" },
  Catégorie: { en: "Category", de: "Kategorie", es: "Categoría" },
  Moment: { en: "When", de: "Zeitpunkt", es: "Momento" },
  Réponse: { en: "Response", de: "Reaktion", es: "Respuesta" },
  "Indiquez un chemin.": { en: "Enter a path.", de: "Geben Sie einen Pfad ein.", es: "Indique una ruta." },
  "8 chiffres": { en: "8 digits", de: "8 Ziffern", es: "8 dígitos" },
  "en cours": { en: "running", de: "läuft", es: "en curso" },
  arrêté: { en: "stopped", de: "gestoppt", es: "detenido" },
  Redémarrer: { en: "Restart", de: "Neu starten", es: "Reiniciar" },
  "Piles du profil installé": {
    en: "Stacks of the installed profile",
    de: "Stapel des installierten Profils",
    es: "Pilas del perfil instalado",
  },
  "Profil affiché :": { en: "Shown profile:", de: "Angezeigtes Profil:", es: "Perfil mostrado:" },
  "Les autres profils restent affichés pour la maquette.": {
    en: "The other profiles stay on screen for the mockup.",
    de: "Die anderen Profile bleiben für die Attrappe sichtbar.",
    es: "Los demás perfiles siguen visibles para la maqueta.",
  },
  "Le formulaire ne demande pas d'adresse. Un envoi réussi bloque le suivant pendant 5 minutes.": {
    en: "The form does not ask for an address. A successful send blocks the next one for 5 minutes.",
    de: "Das Formular fragt keine Adresse ab. Ein erfolgreicher Versand sperrt den nächsten für 5 Minuten.",
    es: "El formulario no pide una dirección. Un envío correcto bloquea el siguiente durante 5 minutos.",
  },
};

const SOURCE = new WeakMap();
// textContent replaces the text node. The element keeps the French source.
const MARK = new WeakMap();
const LANGS = ["en", "de", "es"];
const TEMPLATES = Object.keys(PHRASES)
  .filter((key) => key.includes("{1}"))
  .sort((left, right) => right.length - left.length);
const REVERSE = new Map();

for (const [key, row] of Object.entries(PHRASES)) {
  for (const lang of LANGS) {
    const value = row[lang];
    if (!value || value === key || value.includes("{1}")) {
      continue;
    }
    if (!REVERSE.has(value)) {
      REVERSE.set(value, key);
    } else if (REVERSE.get(value) !== key) {
      REVERSE.set(value, "");
    }
  }
}

export function readLocale() {
  const match = document.cookie.match(/(?:^|; )liltress-locale=(en|fr|de|es)(?:;|$)/);
  return match ? match[1] : "en";
}

export function writeLocale(lang) {
  document.cookie = `${COOKIE}=${lang}; Path=/; Max-Age=31536000; SameSite=Lax`;
}

export function sourceOf(element) {
  if (MARK.has(element)) {
    return MARK.get(element);
  }
  const node = [...element.childNodes].find((item) => item.nodeType === Node.TEXT_NODE);
  const saved = node && SOURCE.get(node);
  if (saved?.key) {
    return saved.key;
  }
  return element.textContent.trim();
}

function variantParts(variant) {
  const parts = String(variant || "").split("{1}");
  if (parts.length !== 2 || !parts[0]) {
    return null;
  }
  return parts;
}

function matchTemplate(source) {
  let found = null;
  let score = -1;
  for (const key of TEMPLATES) {
    const row = PHRASES[key];
    for (const variant of [key, row.en, row.de, row.es]) {
      const parts = variantParts(variant);
      if (!parts || !source.startsWith(parts[0]) || !source.endsWith(parts[1])) {
        continue;
      }
      if (source.length <= parts[0].length + parts[1].length || parts[0].length + parts[1].length <= score) {
        continue;
      }
      found = { key, arg: source.slice(parts[0].length, source.length - parts[1].length) };
      score = parts[0].length + parts[1].length;
    }
  }
  return found;
}

function canonical(source) {
  if (PHRASES[source]) {
    return source;
  }
  const hit = matchTemplate(source);
  if (hit) {
    return hit.key.replace("{1}", hit.arg);
  }
  return REVERSE.get(source) || source;
}

function renderPhrase(source, lang) {
  const hit = matchTemplate(source);
  if (hit) {
    const template = lang === "fr" ? hit.key : PHRASES[hit.key][lang] || hit.key;
    return template.replace("{1}", hit.arg);
  }
  if (lang === "fr" || !PHRASES[source]) {
    return source;
  }
  return PHRASES[source][lang] || source;
}

export function writePhrase(element, source) {
  const french = canonical(String(source ?? "").trim());
  MARK.set(element, french);
  element.textContent = renderPhrase(french, readLocale());
}

export function phraseLine(source) {
  const french = canonical(String(source ?? "").trim());
  return renderPhrase(french, readLocale());
}

export function forgetPhrase(element) {
  MARK.delete(element);
}

function paintMarked(element, lang) {
  const next = renderPhrase(MARK.get(element), lang);
  if (element.textContent !== next) {
    element.textContent = next;
  }
}

function applyMarked(root, lang) {
  if (root.nodeType === Node.ELEMENT_NODE && MARK.has(root)) {
    paintMarked(root, lang);
  }
  root.querySelectorAll?.("*").forEach((element) => {
    if (MARK.has(element)) {
      paintMarked(element, lang);
    }
  });
}

export function phrase(source) {
  const lang = readLocale();
  if (lang === "fr") {
    return source;
  }
  const row = PHRASES[source];
  if (!row || !row[lang]) {
    return source;
  }
  return row[lang];
}

function savedText(node) {
  if (SOURCE.has(node)) {
    return SOURCE.get(node);
  }
  const raw = node.nodeValue;
  const key = raw.trim();
  if (!PHRASES[key]) {
    return null;
  }
  const at = raw.indexOf(key);
  const saved = { key, lead: raw.slice(0, at), tail: raw.slice(at + key.length) };
  SOURCE.set(node, saved);
  return saved;
}

function applyText(node, lang) {
  const saved = savedText(node);
  if (!saved) {
    return;
  }
  const row = PHRASES[saved.key];
  const next = lang === "fr" ? saved.key : row[lang] || saved.key;
  node.nodeValue = `${saved.lead}${next}${saved.tail}`;
}

function applyTitle(lang) {
  const title = document.title.trim();
  if (PHRASES[title]) {
    document.documentElement.dataset.localeTitle = title;
  }
  const source = document.documentElement.dataset.localeTitle || "";
  if (!PHRASES[source]) {
    return;
  }
  document.title = lang === "fr" ? source : PHRASES[source][lang] || source;
}

const ATTR_SOURCE = new WeakMap();
const LOCALE_ATTRS = ["placeholder", "aria-label", "title", "alt"];

function fold(value) {
  return value.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}

// Placeholders repeat a dictionary key with different case or accents.
const FOLDED = new Map(Object.keys(PHRASES).map((key) => [fold(key), key]));

function phraseKey(source) {
  if (PHRASES[source]) {
    return source;
  }
  return FOLDED.get(fold(source)) || "";
}

// The one-letter key à would rewrite unrelated labels.
function partKeys(source) {
  return Object.keys(PHRASES).filter((key) => key.length > 2 && source.includes(key));
}

function phraseParts(source, lang) {
  let text = source;
  // désactivé also contains the shorter key activé.
  const keys = partKeys(source).sort((left, right) => right.length - left.length);
  for (const key of keys) {
    text = text.split(key).join(PHRASES[key][lang] || key);
  }
  return text;
}

function phraseOf(source, lang) {
  if (lang === "fr") {
    return source;
  }
  const key = phraseKey(source);
  if (key) {
    return PHRASES[key][lang] || source;
  }
  return phraseParts(source, lang);
}

function translatable(value) {
  return Boolean(phraseKey(value) || partKeys(value).length);
}

function attrSource(element, name) {
  const saved = ATTR_SOURCE.get(element) || {};
  if (Object.hasOwn(saved, name)) {
    return saved[name];
  }
  const value = element.getAttribute(name);
  // An already translated value is left to phrase(), which owns the VPN placeholders.
  if (value === null || !translatable(value)) {
    return "";
  }
  saved[name] = value;
  ATTR_SOURCE.set(element, saved);
  return value;
}

function applyAttr(element, name, lang) {
  const source = attrSource(element, name);
  if (!source) {
    return;
  }
  element.setAttribute(name, phraseOf(source, lang));
}

function applyAttrs(root, lang) {
  const selector = LOCALE_ATTRS.map((name) => `[${name}]`).join(",");
  root.querySelectorAll(selector).forEach((element) => {
    if (element.closest("script, style, .nav-locales")) {
      return;
    }
    LOCALE_ATTRS.forEach((name) => applyAttr(element, name, lang));
  });
}

export function applyLocale(root) {
  const lang = readLocale();
  document.documentElement.lang = lang;
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  const nodes = [];
  while (walker.nextNode()) {
    const node = walker.currentNode;
    if (node.parentElement?.closest("script, style, .nav-locales, #panel-live")) {
      continue;
    }
    if (node.parentElement && MARK.has(node.parentElement)) {
      continue;
    }
    nodes.push(node);
  }
  nodes.forEach((node) => applyText(node, lang));
  applyAttrs(root, lang);
  applyTitle(lang);
  applyMarked(root, lang);
  root.querySelectorAll(".nav-locales button").forEach((button) => {
    button.setAttribute("aria-pressed", button.dataset.locale === lang ? "true" : "false");
  });
}

function flagButton(doc, code, label) {
  const button = doc.createElement("button");
  button.type = "button";
  button.dataset.locale = code;
  button.setAttribute("aria-label", label);
  button.setAttribute("aria-pressed", "false");
  const image = doc.createElement("img");
  image.src = `/flags/${code}.svg`;
  image.alt = "";
  image.width = 22;
  image.height = 15;
  button.append(image);
  return button;
}

function placeFlags(host) {
  let bar = host.querySelector(":scope > .nav-locales");
  if (!bar) {
    bar = document.createElement("div");
    bar.className = "nav-locales";
    host.append(bar);
  }
  if (!bar.childElementCount) {
    LOCALES.forEach(([code, label]) => bar.append(flagButton(document, code, label)));
  }
}

export function mountLocales(root) {
  const navs = root.querySelectorAll(".nav");
  navs.forEach((nav) => {
    if (!nav.querySelector(".nav-scroll")) {
      const scroll = document.createElement("div");
      scroll.className = "nav-scroll";
      while (nav.firstChild) {
        scroll.append(nav.firstChild);
      }
      nav.append(scroll);
    }
    placeFlags(nav);
  });
  if (!navs.length) {
    const gate = root.querySelector(".gate-card");
    if (gate) {
      placeFlags(gate);
    }
  }
  if (!root.documentElement?.dataset.localeBound) {
    document.addEventListener("click", onLocaleClick);
    if (root.documentElement) {
      root.documentElement.dataset.localeBound = "1";
    }
  }
  applyLocale(root);
}

function onLocaleClick(event) {
  const button = event.target.closest?.(".nav-locales button");
  if (!button) {
    return;
  }
  const lang = button.dataset.locale || "";
  if (!LOCALES.some(([code]) => code === lang) || lang === readLocale()) {
    return;
  }
  writeLocale(lang);
  document.dispatchEvent(new Event("liltress-locale"));
  applyLocale(document);
}

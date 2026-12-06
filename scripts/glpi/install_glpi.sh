#!/bin/bash
# ============================================================
#  Script d'installation automatisée de GLPI
#  Système cible : Debian 13 (Apache + PHP-FPM + MariaDB)
#  Auteur        : Stéphane Metche
#  Usage         : sudo ./install_glpi.sh
#                  (ou DB_PASS='MonMotDePasse' sudo -E ./install_glpi.sh)
# ============================================================

set -euo pipefail

# ---------- Couleurs ----------
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

log()     { echo -e "${GREEN}[OK]${NC} $*"; }
info()    { echo -e "${CYAN}[INFO]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERREUR]${NC} $*" >&2; exit 1; }
section() { echo -e "\n${BOLD}${CYAN}>>> $* ${NC}\n"; }

# ---------- Vérification root ----------
[[ $EUID -ne 0 ]] && error "Ce script doit être exécuté en tant que root (sudo)."

# ============================================================
#  PARAMÈTRES — à adapter si besoin
# ============================================================
GLPI_VERSION="12.0.2"
DB_NAME="glpi"
DB_USER="glpi_user"
DB_PASS="${DB_PASS:-}"            # Demandé au lancement si vide
SERVER_NAME="glpi"                # Nom DNS du site (ex : glpi.aisstephane.lan)
SERVER_IP=""                      # Détectée automatiquement si vide
WEB_ROOT="/var/www/html"
GLPI_DIR="${WEB_ROOT}/glpi"
GLPI_URL="https://github.com/glpi-project/glpi/releases/download/${GLPI_VERSION}/glpi-${GLPI_VERSION}.tgz"
GLPI_ARCHIVE="/tmp/glpi-${GLPI_VERSION}.tgz"
VHOST_CONF="/etc/apache2/sites-available/glpi.conf"
PHP_VER=""                        # Détectée automatiquement après installation

# ============================================================
#  FONCTIONS UTILITAIRES
# ============================================================
detect_ip() {
    if [[ -z "$SERVER_IP" ]]; then
        SERVER_IP=$(hostname -I | awk '{print $1}')
        info "IP détectée automatiquement : $SERVER_IP"
    fi
}

detect_php() {
    PHP_VER=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
    info "Version de PHP détectée : $PHP_VER"
}

ask_password() {
    if [[ -n "$DB_PASS" ]]; then
        info "Mot de passe de la base fourni par variable d'environnement."
    else
        local confirm
        while true; do
            read -rsp "Mot de passe pour l'utilisateur MariaDB '${DB_USER}' : " DB_PASS; echo
            read -rsp "Confirmez le mot de passe : " confirm; echo
            [[ "$DB_PASS" == "$confirm" ]] || { warn "Les mots de passe ne correspondent pas."; continue; }
            [[ ${#DB_PASS} -ge 12 ]]       || { warn "12 caractères minimum."; continue; }
            break
        done
    fi
    # Les apostrophes casseraient la requête SQL
    [[ "$DB_PASS" != *"'"* ]] || error "Le mot de passe ne doit pas contenir d'apostrophe (')."
}

# ============================================================
#  ÉTAPE 0 — Vérifications préalables
# ============================================================
step0_checks() {
    section "ÉTAPE 0 — Vérifications préalables"
    [[ -f /etc/debian_version ]] || error "Ce script est prévu pour Debian."
    info "Debian $(cat /etc/debian_version) détectée."
    [[ -d "$GLPI_DIR" ]] && error "$GLPI_DIR existe déjà. Supprimez-le ou sauvegardez-le avant de relancer."
    ask_password
    log "Vérifications terminées."
}

# ============================================================
#  ÉTAPE 1 — Mise à jour du système
# ============================================================
step1_update() {
    section "ÉTAPE 1 — Mise à jour du système"
    apt-get update -qq
    apt-get upgrade -y -qq
    log "Système mis à jour."
}

# ============================================================
#  ÉTAPE 2 — Apache + PHP-FPM + MariaDB
#  (on n'installe PAS le paquet "php" pour éviter mod_php)
# ============================================================
step2_lamp() {
    section "ÉTAPE 2 — Installation Apache, PHP-FPM, MariaDB"
    apt-get install -y wget ca-certificates apache2 mariadb-server
    apt-get install -y \
        php-fpm php-cli \
        php-xml php-mysql php-mbstring php-curl php-gd php-intl \
        php-zip php-bz2 php-apcu php-ldap php-bcmath
    detect_php
    log "Apache, PHP-FPM ${PHP_VER} et MariaDB installés."
}

# ============================================================
#  ÉTAPE 3 — Sécurisation et configuration de MariaDB
# ============================================================
step3_mariadb() {
    section "ÉTAPE 3 — Configuration de MariaDB"

    # Équivalent non interactif de mariadb-secure-installation
    mariadb -u root <<EOF
DELETE FROM mysql.user WHERE User='';
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';
FLUSH PRIVILEGES;
EOF
    log "MariaDB sécurisé."

    # Fuseaux horaires (évite un avertissement de GLPI)
    mariadb-tzinfo-to-sql /usr/share/zoneinfo 2>/dev/null | mariadb -u root mysql
    log "Fuseaux horaires chargés dans MariaDB."

    # Base et utilisateur dédiés à GLPI
    mariadb -u root <<EOF
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
GRANT SELECT ON mysql.time_zone_name TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF
    log "Base '${DB_NAME}' et utilisateur '${DB_USER}' créés."
}

# ============================================================
#  ÉTAPE 4 — Téléchargement et extraction de GLPI
# ============================================================
step4_download() {
    section "ÉTAPE 4 — Téléchargement de GLPI ${GLPI_VERSION}"

    if [[ -f "$GLPI_ARCHIVE" ]]; then
        warn "Archive déjà présente, téléchargement ignoré."
    else
        wget -q --show-progress -O "$GLPI_ARCHIVE" "$GLPI_URL" \
            || { rm -f "$GLPI_ARCHIVE"; error "Échec du téléchargement : $GLPI_URL (version correcte ?)"; }
    fi

    tar -xzf "$GLPI_ARCHIVE" -C "$WEB_ROOT"
    log "GLPI extrait dans $GLPI_DIR"

    # Droits limités au dossier GLPI : dossiers 755, fichiers 644
    chown -R www-data:www-data "$GLPI_DIR"
    find "$GLPI_DIR" -type d -exec chmod 755 {} +
    find "$GLPI_DIR" -type f -exec chmod 644 {} +
    log "Propriétaire et permissions appliqués sur $GLPI_DIR"
}

# ============================================================
#  ÉTAPE 5 — Configuration PHP (php.ini de PHP-FPM)
# ============================================================
step5_php() {
    section "ÉTAPE 5 — Configuration de PHP-FPM"
    local php_ini="/etc/php/${PHP_VER}/fpm/php.ini"
    [[ -f "$php_ini" ]] || error "Fichier introuvable : $php_ini"

    # Cookie de session inaccessible au JavaScript (protection contre le vol de session)
    sed -i 's/^;\?\s*session.cookie_httponly\s*=.*/session.cookie_httponly = On/' "$php_ini"
    grep -q '^session.cookie_httponly = On' "$php_ini" \
        || echo 'session.cookie_httponly = On' >> "$php_ini"
    log "session.cookie_httponly activé dans $php_ini"
}

# ============================================================
#  ÉTAPE 6 — Configuration Apache (VirtualHost + PHP-FPM)
# ============================================================
step6_apache() {
    section "ÉTAPE 6 — Configuration Apache"
    detect_ip

    cat > "$VHOST_CONF" <<VHOST
<VirtualHost *:80>
    ServerName ${SERVER_NAME}
    ServerAlias ${SERVER_IP}
    DocumentRoot ${WEB_ROOT}

    # Seul le dossier public/ de GLPI est exposé sur le web
    Alias /glpi ${GLPI_DIR}/public

    <Directory ${GLPI_DIR}/public>
        Options -Indexes +FollowSymLinks
        Require all granted
        RewriteEngine On
        RewriteBase /glpi/
        RewriteCond %{REQUEST_FILENAME} !-f
        RewriteCond %{REQUEST_FILENAME} !-d
        RewriteRule ^ index.php [QSA,L]
    </Directory>

    <FilesMatch \.php$>
        SetHandler "proxy:unix:/run/php/php${PHP_VER}-fpm.sock|fcgi://localhost"
    </FilesMatch>

    ErrorLog \${APACHE_LOG_DIR}/glpi_error.log
    CustomLog \${APACHE_LOG_DIR}/glpi_access.log combined
</VirtualHost>
VHOST
    log "VirtualHost créé : $VHOST_CONF"

    # Un seul moteur PHP : PHP-FPM avec le MPM event (plus performant)
    a2dismod -q "php${PHP_VER}" 2>/dev/null || true
    a2dismod -q mpm_prefork 2>/dev/null || true
    a2enmod -q mpm_event proxy_fcgi setenvif rewrite
    a2enconf -q "php${PHP_VER}-fpm"
    log "Modules Apache configurés (mpm_event + PHP-FPM)."

    a2dissite -q 000-default.conf 2>/dev/null || true
    a2ensite -q glpi.conf
    log "Site GLPI activé, site par défaut désactivé."

    apache2ctl configtest || error "Configuration Apache invalide."
}

# ============================================================
#  ÉTAPE 7 — Redémarrage des services
# ============================================================
step7_restart() {
    section "ÉTAPE 7 — Redémarrage des services"
    systemctl restart "php${PHP_VER}-fpm" mariadb apache2
    systemctl enable -q "php${PHP_VER}-fpm" mariadb apache2
    log "PHP-FPM, MariaDB et Apache redémarrés et activés au démarrage."
}

# ============================================================
#  RÉCAPITULATIF FINAL
# ============================================================
summary() {
    echo ""
    echo -e "${BOLD}${GREEN}╔══════════════════════════════════════════════════╗"
    echo -e "║          Installation GLPI terminée              ║"
    echo -e "╚══════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  URL d'accès      : ${CYAN}http://${SERVER_IP}/glpi${NC}"
    echo -e "  Base de données  : ${YELLOW}${DB_NAME}${NC}"
    echo -e "  Utilisateur DB   : ${YELLOW}${DB_USER}${NC}"
    echo -e "  Mot de passe DB  : celui saisi au lancement (non affiché)"
    echo ""
    echo -e "  1. Finalisez l'installation via l'interface web."
    echo -e "  2. Changez les mots de passe des comptes par défaut :"
    echo -e "     glpi, tech, normal, post-only"
    echo -e "  3. Supprimez le fichier d'installation :"
    echo -e "     ${CYAN}rm -f ${GLPI_DIR}/install/install.php${NC}"
    echo ""
}

# ============================================================
#  POINT D'ENTRÉE
# ============================================================
main() {
    echo -e "${BOLD}${CYAN}"
    echo "  ╔═══════════════════════════════════════════╗"
    echo "  ║    Installation GLPI ${GLPI_VERSION} — Debian 13     ║"
    echo "  ╚═══════════════════════════════════════════╝"
    echo -e "${NC}"

    step0_checks
    step1_update
    step2_lamp
    step3_mariadb
    step4_download
    step5_php
    step6_apache
    step7_restart
    summary
}

main "$@"

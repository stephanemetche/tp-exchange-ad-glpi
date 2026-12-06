# Durcissement prévu

Ce lab privilégie d'abord le fonctionnement de bout en bout. Les points suivants sont identifiés pour le passage à une configuration « production » :

| Sujet | Situation dans le lab | Cible |
|---|---|---|
| Liaison GLPI → AD | LDAP 389, signature LDAP assouplie sur le DC (GPO) | **LDAPS (636)** avec certificat (AD CS), signature LDAP rétablie |
| Compte de liaison LDAP | compte administrateur | **compte de service dédié en lecture seule** |
| Comptes GLPI par défaut | glpi, tech, normal, post-only | mots de passe changés, comptes inutilisés désactivés |
| Fichier d'installation GLPI | présent | `install/install.php` supprimé |
| Groupes Admins du schéma / de l'entreprise | compte d'installation encore membre | groupes vidés après l'installation d'Exchange |
| Certificat Exchange | auto-signé | certificat émis par une autorité interne |

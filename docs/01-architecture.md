# Architecture

## Contexte

Une petite entreprise (une vingtaine de salariés) veut :

- un **annuaire unique** des utilisateurs (Active Directory) ;
- une **messagerie interne** avec agendas et salles de réunion (Exchange) ;
- un **support informatique** où chaque mail envoyé au support devient un ticket suivi (GLPI).

## Machines virtuelles

| VM (VMware) | Nom d'hôte | Système | IP | vCPU | RAM | Disque |
|---|---|---|---|---|---|---|
| TP-EXCH-DC01 | DC01 | Windows Server 2025 Standard (Expérience de bureau) | 192.168.60.101 | 2 | 4 Go | 60 Go |
| TP-EXCH-EXCHANGE | EXCHANGE | Windows Server 2025 Standard (Expérience de bureau) | 192.168.60.102 | 4 | 12 Go | 120 Go |
| TP-EXCH-GLPI01 | GLPI01 | Debian 13 (clone lié d'un modèle propre) | 192.168.60.103 | 2 | 2 Go | 8 Go |

## Réseau

| Élément | Valeur |
|---|---|
| Réseau VMware | VMnet8 (NAT) |
| Sous-réseau | 192.168.60.0/24 |
| Passerelle | 192.168.60.2 |
| Plage DHCP VMware | 192.168.60.128 → .254 |
| Plage réservée au TP | 192.168.60.101 → .109 (en dehors du DHCP et des autres labs) |
| DNS de toutes les machines | 192.168.60.101 (DC01) |

## Active Directory

| Élément | Valeur |
|---|---|
| Domaine | aisstephane.lan |
| NetBIOS | AISSTEPHANE |
| Niveau fonctionnel forêt / domaine | Windows Server 2016 (compatibilité Exchange) |
| Zone inversée | 60.168.192.in-addr.arpa |
| Redirecteur DNS | 192.168.60.2 |
| Organisation Exchange | AISMetche |

## Flux

| De | Vers | Usage |
|---|---|---|
| EXCHANGE | DC01 | authentification, lecture/écriture des comptes et de la configuration Exchange |
| GLPI01 | DC01 | LDAP : import et authentification des utilisateurs |
| GLPI01 | EXCHANGE | IMAP/POP3 : relève de la boîte support (collecteur) |
| GLPI01 | EXCHANGE | SMTP : envoi des notifications |
| Postes / navigateur | EXCHANGE | HTTPS : OWA (messagerie web) et ECP (administration) |

## Dépendances

Le DC est la fondation : sans lui, plus d'authentification ni de DNS, donc plus de messagerie ni de GLPI.
Ordre de démarrage : **DC01 → EXCHANGE → GLPI01**.

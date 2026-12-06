# Messagerie Exchange + Active Directory + support GLPI

> **Série en 2 parties — Partie 1/2 (v1)** : annuaire, messagerie et GLPI relié à l'AD.
> Partie 2 à venir : collecteur GLPI (un mail au support devient un ticket) et notifications.

Infrastructure de messagerie et de support d'une petite entreprise, montée de zéro dans un lab VMware :

- **DC01** — contrôleur de domaine Active Directory + DNS (Windows Server 2025)
- **EXCHANGE** — Exchange Server SE : boîtes aux lettres, OWA, agendas, salle de réunion
- **GLPI01** — GLPI 12 sur Debian 13, authentification des utilisateurs sur l'AD (LDAP)

Projet réalisé dans le cadre du titre professionnel **Administrateur d'Infrastructures Sécurisées (AIS)**.

## Architecture

```mermaid
flowchart LR
    U["Postes / navigateur"] -->|HTTPS OWA / ECP| EX
    U -->|HTTP| GL
    subgraph LAB["Réseau 192.168.60.0/24 — domaine aisstephane.lan"]
        DC["DC01 · 192.168.60.101<br/>AD DS + DNS<br/>Windows Server 2025"]
        EX["EXCHANGE · 192.168.60.102<br/>Exchange Server SE"]
        GL["GLPI01 · 192.168.60.103<br/>GLPI 12 · Debian 13"]
    end
    EX -->|annuaire, authentification| DC
    GL -->|LDAP : import et connexion des comptes| DC
    GL -. "Partie 2 : IMAP + SMTP" .-> EX
```

Détails (adressage, flux, dépendances) : [docs/01-architecture.md](docs/01-architecture.md)

## Ce qui fonctionne (v1)

| Test | Résultat |
|---|---|
| Contrôleur de domaine, DNS direct et inverse, redirecteur | ✅ |
| Préparation du schéma AD et installation d'Exchange | ✅ |
| Utilisateur créé dans Exchange → présent dans l'AD | ✅ |
| Utilisateur créé dans l'AD → boîte aux lettres dans Exchange | ✅ |
| Échange de mails Bob ⇄ Alice dans OWA | ✅ |
| Salle de réunion avec acceptation automatique + invitation | ✅ |
| Installation automatisée de GLPI sur Debian 13 | ✅ |
| Liaison LDAP GLPI ↔ AD et import des utilisateurs | ✅ |
| Collecteur mail → ticket, notifications | ⏳ Partie 2 |

## Aperçu

| Messagerie (OWA) | Liaison GLPI ↔ Active Directory |
|---|---|
| ![Échange Bob et Alice](captures/14-owa-alice-repond-a-bob.jpg) | ![Test LDAP réussi](captures/28-glpi-ldap-test-reussi.jpg) |
| **Salle de réunion** | **Installation automatisée de GLPI** |
| ![Invitation salle](captures/17-owa-alice-recoit-invitation-salle.jpg) | ![Script GLPI](captures/22-glpi-script-installation-terminee.jpg) |

Toutes les preuves : [captures/](captures/)

## Automatisation

| Script | Rôle |
|---|---|
| `scripts/dc/01-DC-Config.ps1` | IP fixe, fuseau, blocage des mises à jour, renommage |
| `scripts/dc/02-DC-Promote.ps1` | rôles AD DS + DNS, création de la forêt |
| `scripts/dc/03-DC-PostConfig.ps1` | zone inverse, PTR, redirecteur DNS, tests |
| `scripts/dc/04-DC-PrepareExchange.ps1` | `/PrepareSchema`, `/PrepareAD`, `/PrepareAllDomains` avec contrôles de sécurité |
| `scripts/exchange/01-EXCH-Config.ps1` | IP fixe, DNS vers le DC, jonction au domaine |
| `scripts/exchange/02-EXCH-Prereqs.ps1` | IIS, Media Foundation, Visual C++, UCMA, URL Rewrite (dans le bon ordre) |
| `scripts/exchange/03-EXCH-Install.ps1` | installation d'Exchange (rôle Mailbox) |
| `scripts/glpi/install_glpi.sh` | Apache + PHP-FPM + MariaDB + GLPI, mot de passe demandé au lancement |

## Incidents résolus

11 incidents documentés au format **symptôme / cause / solution / leçon** : [docs/03-incidents.md](docs/03-incidents.md)

Quelques exemples :
- **Windows Server 2025** exige la signature LDAP par défaut → liaison GLPI refusée (« Strong(er) authentication required »)
- **Disque hôte saturé** pendant une installation, à cause de snapshots à chaud
- **Serveur Linux sans DNS** après le passage en IP fixe (deux outils réseau en conflit)
- **Compte local vs compte du domaine** portant le même nom

## Documentation

| Fichier | Contenu |
|---|---|
| [01-architecture](docs/01-architecture.md) | machines, adressage, flux, dépendances |
| [02-deroule](docs/02-deroule.md) | déroulé phase par phase |
| [03-incidents](docs/03-incidents.md) | problèmes rencontrés et solutions |
| [04-notions](docs/04-notions.md) | Exchange, préparation de l'AD, gestion des identités, ITSM |
| [05-durcissement-prevu](docs/05-durcissement-prevu.md) | écarts lab / production et cible de sécurité |

## Compétences mises en œuvre

Active Directory · DNS · GPO · Exchange Server · GLPI · LDAP · Debian · Apache / PHP-FPM / MariaDB · PowerShell · Bash · SSH · VMware Workstation · gestion des changements · moindre privilège

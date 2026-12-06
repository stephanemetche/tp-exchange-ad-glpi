# Déroulé du TP

## Phase 0 — Préparation

- Relevé du réseau VMnet8 : 192.168.60.0/24, passerelle .2, DHCP .128–.254.
- Choix d'une plage dédiée (.101–.103) pour ne pas entrer en conflit avec les autres labs du même réseau.
- Fichiers nécessaires : ISO Windows Server 2025, ISO Exchange Server SE, `vcredist_x64`, `UcmaRuntimeSetup.exe`, `rewrite_amd64_fr-FR.msi`.

## Phase 1 — Contrôleur de domaine (DC01)

| Script | Action |
|---|---|
| `scripts/dc/01-DC-Config.ps1` | fuseau horaire, IP fixe, DNS = lui-même, blocage des mises à jour, renommage en DC01 |
| `scripts/dc/02-DC-Promote.ps1` | rôles AD DS + DNS, création de la forêt `aisstephane.lan` |
| `scripts/dc/03-DC-PostConfig.ps1` | zone inversée, PTR du DC, redirecteur DNS, tests |

Vérifications :
- `nslookup dc01.aisstephane.lan` et résolution inverse de 192.168.60.101 ✅
- résolution des noms Internet via le redirecteur ✅
- `sconfig` option 5 : mises à jour en mode manuel

Snapshot à froid : **01 - DC OK**

## Phase 2 — Préparation de l'AD pour Exchange (sur DC01)

Prérequis : RSAT-ADDS, Visual C++ x64, ISO Exchange montée.

| Commande | Rôle |
|---|---|
| `Setup.exe /PrepareSchema` | ajoute au schéma AD les attributs nécessaires à Exchange (**irréversible**) |
| `Setup.exe /PrepareAD /OrganizationName:"AISMetche"` | crée l'organisation Exchange et ses groupes (Organization Management…) |
| `Setup.exe /PrepareAllDomains` | donne à Exchange les droits nécessaires dans le domaine |

Script : `scripts/dc/04-DC-PrepareExchange.ps1` (vérifie les droits et demande la confirmation du snapshot avant de toucher au schéma).

Vérification : `Get-ADGroup "Organization Management"`

Snapshot à froid : **02 - AD pret Exchange**

## Phase 3 — Serveur Exchange (en cours)

| Script | Action |
|---|---|
| `scripts/exchange/01-EXCH-Config.ps1` | IP 192.168.60.102, DNS = DC, blocage des mises à jour, renommage en EXCHANGE + jonction au domaine ✅ (renommage refait à la main, voir incident 7) |
| `scripts/exchange/02-EXCH-Prereqs.ps1` | IIS + Media Foundation, puis Visual C++, UCMA 4.0, IIS URL Rewrite |
| `scripts/exchange/03-EXCH-Install.ps1` | `Setup.exe /Mode:Install /Roles:Mailbox /InstallWindowsComponents` |

Snapshot à froid avant installation : **01 - Exchange avant install**.
Installation lancée le 02/12/2026 avec le compte `AISSTEPHANE\steph`.

Choix : l'ISO Exchange est branchée comme lecteur DVD virtuel (paramètres de la VM) au lieu d'être copiée dans la VM, pour économiser 6 Go.

## Phase 3 — Résultat

Exchange installé le 02/12/2026, redémarrage, puis accès au Centre d'administration :
`https://exchange.aisstephane.lan/ecp` (certificat auto-signé accepté).
La boîte aux lettres de `steph` (steph@aisstephane.lan) est visible : le compte qui a installé Exchange reçoit automatiquement une boîte.

Preuves : `captures/05-ecp-page-connexion.jpg`, `captures/06-ecp-tableau-de-bord-boites.jpg`

## Phase 4 — Tests Exchange

- [x] Connexion à ECP
- [x] Connexion à OWA
- [x] Utilisateur créé dans Exchange (Bob Martin, bob@aisstephane.lan) → visible dans l'AD, conteneur Users
  Preuves : `captures/07-ecp-creation-bob-formulaire.jpg`, `08-ecp-bob-cree.jpg`, `09-ad-bob-visible-dans-users.jpg`
- [x] Utilisateur créé dans l'AD (Alice Durand) → boîte aux lettres ajoutée dans Exchange (« Utilisateur existant », alice@aisstephane.lan)
  Preuves : `captures/10-ad-alice-creee.jpg`, `11-ecp-alice-boite-creee.jpg`
- [x] Mail Bob ⇄ Alice (envoi puis réponse)
  Preuves : `captures/13-owa-bob-envoie-a-alice.jpg`, `14-owa-alice-repond-a-bob.jpg`
- [x] Salle de réunion (« Salle de réunion 1 », salle1@aisstephane.lan, capacité 10, acceptation automatique) + réunion organisée par Bob avec invitation d'Alice
  Preuves : `captures/15-ecp-salle-reunion-creee.jpg`, `16-owa-bob-reunion-planifiee.jpg`, `17-owa-alice-recoit-invitation-salle.jpg`

## Phase 5 — GLPI

- [x] Clone lié Debian 13 (`TP-EXCH-GLPI01`), nom `glpi01`, IP fixe 192.168.60.103, DNS = DC (voir incident 10)
- [x] Administration en SSH depuis le poste, script copié avec `scp`
- [x] Installation de GLPI 12.0.2 avec `scripts/glpi/install_glpi.sh` (Apache + PHP-FPM + MariaDB), premier lancement sans erreur
  Preuves : `captures/18` à `22`
- [x] Installation web de GLPI terminée (télémétrie désactivée)
- [x] Annuaire LDAP « AD aisstephane » vers DC01 (192.168.60.101:389, BaseDN `DC=aisstephane,DC=lan`) — test réussi après ajustement de la GPO de signature LDAP (incident 11)
- [x] Import des utilisateurs de l'AD (Bob Martin, Alice Durand) via `front/ldap.php` → Importation de nouveaux utilisateurs
  Preuves : `captures/23` à `29`

## Phase 6 — GLPI ↔ Exchange

- [ ] Boîte `support@aisstephane.lan`
- [ ] Notifications (SMTP) à la création d'un ticket
- [ ] Collecteur (IMAP) : mail → ticket

# Notions clés

## Exchange Server

Serveur de messagerie et de collaboration de Microsoft : boîtes aux lettres, transport des mails (SMTP), agendas, contacts, salles de réunion.
Accès : OWA (navigateur), Outlook, mobiles. Administration : ECP.
Exchange **s'appuie sur l'Active Directory** : il ne gère pas ses propres comptes, il ajoute une boîte aux lettres à un compte AD existant.

## Pourquoi préparer l'AD sur le DC

L'annuaire vit sur le DC. `/PrepareSchema` modifie le **modèle** des objets de l'AD (ajout des attributs de messagerie) ; c'est irréversible, d'où le snapshot préalable. En entreprise, l'équipe AD et l'équipe messagerie sont souvent distinctes : la préparation est donc faite à part, de façon contrôlée.

## Prérequis d'Exchange

| Composant | Rôle |
|---|---|
| Visual C++ Redistributable | bibliothèques d'exécution utilisées par Exchange |
| UCMA 4.0 | composant de communications unifiées exigé par l'installation |
| IIS URL Rewrite | réécriture des adresses pour les sites OWA/ECP (nécessite IIS) |

## Ce que le TP met en lumière en gestion

| Notion | Illustration |
|---|---|
| Gestion centralisée des identités | un seul compte AD pour la session, la messagerie et GLPI |
| Gestion des incidents (ITSM) | mail → ticket, notifications, traçabilité |
| Moindre privilège | groupes Admins du schéma / de l'entreprise réservés aux opérations ponctuelles |
| Dépendances entre services | AD + DNS comme fondation |
| Gestion des changements | snapshot avant une modification irréversible |

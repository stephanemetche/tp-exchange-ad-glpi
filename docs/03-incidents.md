# Incidents rencontrés et solutions

Chaque incident est décrit comme en entreprise : symptôme, cause, solution, leçon retenue.

## 1. Conflit d'adresses avec les autres labs

- **Symptôme** : le plan d'adressage initial (.10, .20, .30) reprenait des adresses déjà utilisées par d'autres labs sur le même réseau NAT (bastion en .10, serveur Linux en .20).
- **Cause** : plusieurs labs partagent le même réseau VMnet8.
- **Solution** : plage dédiée à ce TP (.101–.109), hors DHCP, et préfixe `TP-EXCH-` pour les VM.
- **Leçon** : tenir un **inventaire des adresses** (IPAM), même dans un lab.

## 2. Promotion du DC refusée : mot de passe Administrateur vide

- **Symptôme** : `Install-ADDSForest` échoue — « le mot de passe du compte d'administrateur local ne répond pas aux exigences ».
- **Cause** : l'installation simplifiée de VMware a créé un compte à part et laissé le compte Administrateur **sans mot de passe**. Or ce compte devient l'administrateur du domaine.
- **Solution** : `net user Administrateur *`, puis relance du script (les rôles déjà installés sont conservés).
- **Leçon** : vérifier les comptes intégrés après une installation automatisée.

## 3. Préparation de l'AD refusée : compte non membre des Administrateurs du schéma

- **Symptôme** : le script s'arrête — « le compte n'est pas membre des Administrateurs du schéma ».
- **Cause** : session ouverte avec le compte créé par VMware (`steph`), devenu administrateur du domaine… mais pas du schéma ni de l'entreprise.
- **Solution** : ajout de `steph` aux groupes Admins du domaine (RID 512), Administrateurs du schéma (518) et Administrateurs de l'entreprise (519), puis **déconnexion / reconnexion**.
- **Pourquoi la reconnexion** : les groupes sont inscrits dans le jeton de sécurité à l'ouverture de session.
- **Leçon (sécurité)** : ces groupes doivent rester vides en temps normal ; on y ajoute un compte pour une opération précise, puis on le retire.

## 4. Disque hôte saturé pendant l'installation de Windows

- **Symptôme** : VMware met la VM Exchange en pause — « espace insuffisant sur le disque ».
- **Cause** : snapshots pris **à chaud** sur d'anciens labs (chacun enregistre toute la RAM : 8,6 Go par snapshot) et VM laissées **en pause** (RAM enregistrée sur le disque).
- **Solution** : sortie de pause et arrêt propre des anciennes VM, suppression des snapshots intermédiaires et des doublons → ≈ 51 Go libérés. VM Exchange recréée.
- **Leçons** :
  - privilégier les snapshots **à froid** ;
  - éteindre les VM au lieu de les mettre en pause ;
  - utiliser des **clones liés** quand c'est possible ;
  - brancher les ISO comme lecteurs virtuels au lieu de les copier dans les VM.

## 5. Ordre d'installation des prérequis d'Exchange

- **Constat** : la procédure prévoit un premier échec de l'installation, puis l'ajout d'IIS URL Rewrite.
- **Cause** : URL Rewrite ne s'installe que si IIS est déjà présent ; c'est le premier lancement de Setup qui installe IIS.
- **Solution retenue** : installer IIS (et Media Foundation, requis par UCMA) **avant** les prérequis, dans le script `02-EXCH-Prereqs.ps1`.

## 6. Jonction au domaine : « impossible de trouver aisstephane.lan » alors que le DNS fonctionne

- **Symptôme** : le script de configuration du serveur Exchange s'arrête sur la vérification du domaine, alors que `nslookup aisstephane.lan 192.168.60.101` répond correctement.
- **Cause** : le script reposait l'adresse IP à chaque lancement, puis interrogeait le DNS 3 secondes plus tard. Une adresse IP fraîchement posée reste quelques secondes « en cours de validation » (détection d'adresse en double) : la requête partait trop tôt.
- **Solution** : le script ne modifie plus l'IP si elle est déjà en place, attend que l'adresse soit prête, puis retente la résolution DNS jusqu'à 10 fois.
- **Leçon** : un script doit pouvoir être relancé sans effet de bord (idempotence) et tenir compte des délais du réseau.

## 7. Jonction réussie mais renommage refusé : « le service d'annuaire est occupé »

- **Symptôme** : `Add-Computer -DomainName aisstephane.lan -NewName EXCHANGE …` joint bien le serveur au domaine, mais le renommage échoue (`FailToRenameAfterJoinDomain`).
- **Cause** : jonction et renommage enchaînés immédiatement ; l'AD n'avait pas fini d'enregistrer le nouvel objet ordinateur.
- **Solution** : redémarrage pour finaliser la jonction, puis `Rename-Computer -NewName EXCHANGE -DomainCredential AISSTEPHANE\steph -Restart`.
- **Leçon** : séparer les deux opérations (renommer avant de joindre, ou après un redémarrage).

## 8. Installation d'Exchange refusée : session ouverte avec le compte LOCAL

- **Symptôme** : le script d'installation s'arrête — « vous êtes connecté avec un compte LOCAL ».
- **Cause** : deux comptes portent le même nom : `steph` local (créé par l'installation simplifiée de VMware sur la VM) et `AISSTEPHANE\steph` (compte du domaine). Windows avait ouvert la session locale.
- **Solution** : déconnexion, puis « Autre utilisateur » → `AISSTEPHANE\steph`.
- **Point d'attention** : le champ utilisateur doit contenir `DOMAINE\utilisateur` complet ; « AISSTEPHANE » seul est refusé.
- **Leçon** : vérifier systématiquement le compte avec `whoami` avant une opération d'administration.

## 9. Mot de passe du compte d'administration oublié

- **Solution** : depuis une session ouverte sur le DC, réinitialisation :
  `Set-ADAccountPassword -Identity steph -Reset -NewPassword (Read-Host -AsSecureString "Nouveau mot de passe")`
  et `net user Administrateur *` pour le compte Administrateur.
- **Effet immédiat** : un seul DC, donc pas de délai de réplication.
- **Leçon** : consigner les comptes du lab dans un coffre ou une fiche sécurisée.

## 10. Serveur GLPI sans DNS après le passage en IP fixe

- **Symptôme** : le ping du DC fonctionne, mais `getent hosts dc01.aisstephane.lan` ne renvoie rien.
- **Cause** : `/etc/resolv.conf` avait été réécrit par **dhcpcd** (client DHCP du modèle Debian) et ne contenait plus aucun `nameserver`. À l'arrêt, l'ancienne configuration DHCP de l'interface a relancé dhcpcd, qui a écrasé le fichier préparé.
- **Solution** : réécriture de `/etc/resolv.conf` (`search aisstephane.lan`, `nameserver 192.168.60.101`) ; l'interface étant désormais en `static`, dhcpcd n'est plus appelé.
- **Vérification** : `getent hosts dc01.aisstephane.lan` → 192.168.60.101 ; `getent hosts deb.debian.org` → résolu via le redirecteur du DC.
- **Leçon** : un seul mécanisme doit gérer la configuration réseau d'un serveur ; vérifier `resolv.conf` après chaque changement de mode (DHCP → statique).

## 11. Liaison LDAP GLPI → AD refusée : « Strong(er) authentication required »

- **Symptôme** : dans GLPI, le test de l'annuaire échoue à l'étape « Connexion Bind » ; le BaseDN affiché était aussi erroné (valeur pré-remplie par le navigateur).
- **Cause** : sur un contrôleur de domaine **Windows Server 2025**, la signature LDAP est exigée par défaut ; un *simple bind* en clair sur le port 389 est refusé. Le paramètre d'application de cette exigence est « Non défini », ce qui vaut « exigé » sous 2025.
- **Solution (lab)** : GPO *Default Domain Controllers Policy* → Options de sécurité :
  - « Contrôleur de domaine : conditions requises pour la signature de serveur LDAP » = **Aucun** ;
  - « Contrôleur de domaine : application des conditions requises pour la signature de serveur LDAP » = **Désactivé** ;
  puis `gpupdate /force`. BaseDN corrigé en `DC=aisstephane,DC=lan`.
- **Résultat** : test LDAP entièrement vert, 15 entrées trouvées.
- **En production** : ne pas abaisser cette sécurité ; utiliser **LDAPS (port 636)** avec un certificat sur le DC (AD CS), et un **compte de service dédié en lecture seule** pour le bind au lieu d'un compte administrateur.

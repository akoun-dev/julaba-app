# AUDIT DES INTERFACES PAR RÔLE D'ACTEUR

> **Projet** : Julaba — plateforme agri-fintech pour acteurs du marché agricole (Côte d'Ivoire)
> **Date** : 2026-07-22
> **Portée** : Analyse de la couverture frontend/backend pour chaque rôle utilisateur
> **Source de vérité** : `JULABA_DECISIONS.md`, entités TypeORM, contrôleurs NestJS, composants React

---

## TABLE DES MATIÈRES

1. [Synthèse globale](#1-synthèse-globale)
2. [Rôles acteur (terrain / mobile)](#2-rôles-acteur)
   - [2.1 MARCHAND](#21-marchand)
   - [2.2 PRODUCTEUR](#22-producteur)
   - [2.3 COOPÉRATEUR](#23-coopérateur)
   - [2.4 IDENTIFICATEUR](#24-identificateur)
   - [2.5 INSTITUTION](#25-institution)
3. [Rôles back-office (web)](#3-rôles-back-office)
   - [3.1 SUPER_ADMIN](#31-super_admin)
   - [3.2 ADMIN_GENERAL](#32-admin_general)
   - [3.3 ADMIN_NATIONAL](#33-admin_national)
   - [3.4 GESTIONNAIRE_ZONE](#34-gestionnaire_zone)
   - [3.5 OPÉRATEUR_TERRAIN](#35-opérateur_terrain)
4. [Matrice des fonctionnalités par rôle](#4-matrice-des-fonctionnalités-par-rôle)
5. [Alertes et recommandations critiques](#5-alertes-et-recommandations-critiques)

---

## 1. Synthèse globale

| Critère | Constat |
|---|---|
| **Rôles définis** | 10 (UserRole enum dans `user.entity.ts`) |
| **Endpoints backend** | ~180+ across 51 contrôleurs |
| **Contrôleurs sans restriction rôle** | ~25 ( JwtAuthGuard uniquement, accès à tout utilisateur connecté) |
| **Frontend existant** | 10 fichiers dans `frontend_src/` (9 code + 1 image), **5** composants marchand + 3 support + 1 auth |
| **Frontend pour autres rôles** | **Aucun composant frontend** pour producteur, coopérateur, identificateur, institution, ou back-office |
| **Routes login → dashboard** | Gérées par `ROLE_ROUTES` (importé depuis `types/constants` — **fichier absent du repo**) |
| **Portail back-office** | Séparé (`/backoffice/login`) pour rôles admin, mais **aucun composant frontend** trouvé |

### Routing post-login (extrait de LoginPassword.tsx)

```typescript
const roleRoutes = {
  ...ROLE_ROUTES,                     // ← fichier types/constants.ts ABSENT
  'super_admin': '/backoffice/dashboard',
  'admin_national': '/backoffice/dashboard',
  'gestionnaire_zone': '/backoffice/dashboard',
  'operateur_terrain': '/backoffice/dashboard',
};
navigate(roleRoutes[normalizeRole(user.role)] || '/marchand');
```

**Constat** : Tous les rôles non-admin sans mapping explicite tombent sur `/marchand`. Le fichier `types/constants.ts` qui contient `ROLE_ROUTES` et `normalizeRole` est **manquant** du repo.

---

## 2. Rôles acteur (terrain / mobile)

### 2.1 MARCHAND

**Connexion** : `/login` → PIN 4 chiffres → dashboard mobile

#### Frontend existant ✅

| Fichier | Description | Lignes |
|---|---|---|
| `MarchandHome.tsx` | Dashboard principal : solde wallet, opérations rapides | ~200 |
| `MarchandAccueilVoice.tsx` | Accueil voice-first (intent detection) | ~150 |
| `GestionStock.tsx` | Gestion du stock marchand (produits, quantités) | ~250 |
| `MarchandAlertes.tsx` | Alertes (stock bas, prix, commandes) | ~100 |
| `VentesPassees.tsx` | Historique des ventes | ~150 |
| `CaisseContext.tsx` | Contexte caisse (state management) | 486 |
| `StockContext.tsx` | Contexte stock | ~200 |
| `recu.utils.ts` | Génération de reçus | ~100 |

#### Backend — Endpoints accessibles

| Module | Endpoint | Méthode | Description |
|---|---|---|---|
| **Wallets** | `GET /wallets/me` | GET | Mon wallet / solde |
| | `GET /wallets/me/transactions` | GET | Historique transactions |
| | `POST /wallets/me/recharge-mobile` | POST | Recharge Wave/MTN/Moov |
| | `POST /wallets/me/retrait-mobile` | POST | Retrait mobile money |
| | `GET /wallets/me/pending` | GET | Transactions en cours |
| | `POST /wallets/me/statut-paiement` | POST | Vérifier statut paiement |
| **Caisse** | `GET /caisse/transactions` | GET | Liste transactions caisse |
| | `POST /caisse/transactions` | POST | Créer une transaction |
| | `GET /caisse/session/:date` | GET | Session d'une date |
| | `POST /caisse/session/ouvrir` | POST | Ouvrir une session |
| | `POST /caisse/session/fermer` | POST | Fermer la session |
| | `POST /caisse/vente` | POST | Enregistrer une vente (idempotent) |
| | `POST /caisse/depense` | POST | Enregistrer une dépense (idempotent) |
| | `GET /caisse/produits` | GET | Lister mes produits |
| | `POST /caisse/produits` | POST | Créer un produit |
| | `PUT /caisse/produits/:id` | PUT | Modifier un produit |
| | `DELETE /caisse/produits/:id` | DELETE | Supprimer un produit |
| **Crédits** | `GET /caisse/credits` | GET | Liste crédits marchand |
| | `POST /caisse/credits` | POST | Créer un crédit client |
| | `PATCH /caisse/credits/:id/payer` | PATCH | Marquer crédit payé |
| | `PATCH /caisse/credits/:id/acompte` | PATCH | Ajouter un acompte |
| | `GET /caisse/credits/clients` | GET | Clients récents |
| | `GET /caisse/credits/clients/:nom` | GET | Crédits d'un client |
| **Stock** | `GET /stocks` | GET | Lister mes stocks (marchand, cooperateur, producteur) |
| | `POST /stocks` | POST | Ajouter un produit (marchand → table `produits`, coop/prod → table `stocks`) |
| | `PATCH /stocks/:id` | PATCH | Modifier un stock |
| | `DELETE /stocks/:id` | DELETE | Supprimer un stock |
| **Objectifs** | `GET /objectifs/today` | GET | Objectif du jour |
| | `POST /objectifs/today` | POST | Définir objectif du jour |
| | `PATCH /objectifs/alerte` | PATCH | Mettre à jour alertes objectif |
| **Rapport** | `GET /rapport/hebdo` | GET | Rapport hebdomadaire (texte + audio TTS) |
| **Raccourcis** | `GET /raccourcis` | GET | Raccourcis vocaux |
| | `POST /raccourcis` | POST | Créer un raccourci |
| | `PATCH /raccourcis/:id` | PATCH | Modifier un raccourci |
| | `DELETE /raccourcis/:id` | DELETE | Supprimer un raccourci |
| | `GET /raccourcis/match/:texte` | GET | Tester un raccourci |
| **Catalogue** | `GET /catalogue` | GET | Catalogue produits globaux |
| | `GET /catalogue/categories` | GET | Liste des catégories |
| **Commandes** | `GET /commandes` | GET | Lister mes commandes |
| | `POST /commandes` | POST | Créer une commande |
| | `GET /commandes/:id` | GET | Détail commande |
| **Transactions** | `GET /transactions` | GET | Mes transactions (JWT seul) |
| **Notifications** | `GET /notifications` | GET | Mes notifications |
| | `POST /notifications/:id/read` | POST | Marquer lue |
| **Academy** | `GET /academy/modules` | GET | Modules de formation |
| | `POST /academy/modules/:id/enroll` | POST | S'inscrire à un module |
| | `GET /academy/my-progress` | GET | Mon progression |
| **Voice** | `POST /voice/intent` | POST | Analyse intent vocal |

#### Sous-profil marchand

L'entité `User` possède un champ `sous_profil_marchand` (enum `SousProfilMarchand`) qui permet de différencier :
- `detaillant` (détail)
- `grossiste` (grossiste — accès à `/producteurs/recoltes-prevues`)
- `detail_grossiste` (les deux)

Le endpoint `GET /producteurs/recoltes-prevues` est **réservé aux grossistes** (vérifié dans le contrôleur).

#### Alertes

| Source | Description |
|---|---|
| Stock bas | Seuil minimal configurable dans `GestionStock.tsx` |
| Commandes en attente | Push via WebSocket |
| Objectifs | Progression mensuelle via `GET /objectifs/today` |
| Prix | Notifications push si variation significative |

#### Lacunes détectées

| # | Problème | Sévérité |
|---|---|---|
| M1 | `types/constants.ts` absent → `ROLE_ROUTES` introuvable → **compilation frontend impossible** | P0 |
| M2 | Pas de page « profil marchand » dans les fichiers existants | P2 |
| M3 | Pas de page « mes commandes groupées » (cooperative) dans le frontend | P2 |
| M4 | `CaisseContext.tsx` appelle `/api/caisse/...` mais le proxy backend utilise `/caisse` — **vérifier le préfixe API** | P1 |

---

### 2.2 PRODUCTEUR

**Connexion** : `/login` → PIN 4 chiffres

#### Frontend existant ❌

Aucun fichier frontend trouvé pour le producteur.

#### Backend — Endpoints accessibles

| Module | Endpoint | Méthode | Description |
|---|---|---|---|
| **Cycles** | `GET /cycles` | GET | Mes cycles de culture |
| | `POST /cycles` | POST | Créer un cycle |
| | `PATCH /cycles/:id` | PATCH | Modifier un cycle |
| | `DELETE /cycles/:id` | DELETE | Supprimer un cycle |
| **Récoltes** | `GET /recoltes` | GET | Mes récoltes |
| | `POST /recoltes` | POST | Enregistrer une récolte |
| | `PATCH /recoltes/:id` | PATCH | Modifier une récolte |
| | `DELETE /recoltes/:id` | DELETE | Supprimer une récolte |
| **Publications** | `GET /publications` | GET | Publications marché |
| | `POST /publications` | POST | Publier une annonce |
| **Wallets** | `GET /wallets/me` | GET | Mon wallet |
| | `GET /wallets/me/transactions` | GET | Transactions |
| **Marchés** | `GET /marches` | GET | Liste des marchés |
| | `GET /marches/:id` | GET | Détail marché |
| **Notifications** | `GET /notifications` | GET | Notifications |
| **Academy** | `GET /academy/modules` | GET | Formations |
| | `POST /academy/modules/:id/enroll` | POST | S'inscrire |

#### Lacunes détectées

| # | Problème | Sévérité |
|---|---|---|
| P1 | **Aucun composant frontend** pour le producteur | P0 |
| P2 | Pas d'interface « mes cultures » (visualisation cycles) | P1 |
| P3 | Pas d'interface « enregistrer récolte » | P1 |
| P4 | Pas d'interface « publier sur le marché » | P2 |

---

### 2.3 COOPÉRATEUR

**Connexion** : `/login` → PIN 4 chiffres

#### Frontend existant ❌

Aucun fichier frontend trouvé pour le coopérateur.

#### Backend — Endpoints accessibles

| Module | Endpoint | Méthode | Description | Rôles |
|---|---|---|---|---|
| **Coopératives** | `GET /cooperatives` | GET | Liste coopératives | tous JWT |
| | `GET /cooperatives/ma-cooperative` | GET | Ma coopérative | tous JWT |
| | `GET /cooperatives/membres` | GET | Membres | tous JWT |
| | `POST /cooperatives/membres` | POST | Ajouter un membre | tous JWT ⚠️ |
| | `PATCH /cooperatives/membres/:id/statut` | PATCH | Valider/réfuser membre | tous JWT ⚠️ |
| | `DELETE /cooperatives/membres/:id` | DELETE | Retirer un membre | tous JWT ⚠️ |
| | `PATCH /cooperatives/membres/:id/role` | PATCH | Modifier rôle membre | tous JWT ⚠️ |
| | `GET /cooperatives/tresorerie` | GET | Trésorerie | tous JWT |
| | `POST /cooperatives/tresorerie` | POST | Enregistrer dépense | tous JWT ⚠️ |
| | `GET /cooperatives/besoins` | GET | Besoins coopérative | tous JWT |
| | `POST /cooperatives/besoins` | POST | Déclarer un besoin | tous JWT ⚠️ |
| | `POST /cooperatives/besoins/consolider` | POST | Consolider les besoins | tous JWT ⚠️ |
| | `GET /cooperatives/commandes-groupees` | GET | Commandes groupées | tous JWT |
| | `POST /cooperatives/commandes-groupees` | POST | Créer commande groupée | tous JWT ⚠️ |
| | `POST /cooperatives/distribution` | POST | Distribution | tous JWT ⚠️ |
| | `POST /cooperatives/cotisation` | POST | Enregistrer cotisation | tous JWT ⚠️ |
| | `POST /cooperatives/rejoindre/:id` | POST | Rejoindre une coop | tous JWT ⚠️ |
| | `GET /cooperatives/liste` | GET | Liste toutes les coops | tous JWT |
| | `GET /cooperatives/search-marchand` | GET | Rechercher un marchand | tous JWT |
| | `POST /cooperatives` | POST | Créer une coop | `super_admin`, `admin_general`, `cooperateur` |
| | `PATCH /cooperatives/:id` | PATCH | Modifier une coop | `super_admin`, `admin_general`, `cooperateur` |

> ⚠️ **Sécurité** : Les routes marquées ⚠️ n'ont **aucune restriction `@Roles()`** — tout utilisateur connecté (marchand, producteur, etc.) peut effectuer ces opérations sur n'importe quelle coopérative.

#### Lacunes détectées

| # | Problème | Sévérité |
|---|---|---|
| C1 | **Aucun composant frontend** pour le coopérateur | P0 |
| C2 | Pas d'interface « gestion membres » | P1 |
| C3 | Pas d'interface « trésorerie coopérative » | P1 |
| C4 | Pas d'interface « commandes groupées » | P1 |
| C5 | Pas d'interface « cotisations » | P2 |

---

### 2.4 IDENTIFICATEUR

**Connexion** : `/login` → PIN 4 chiffres

#### Frontend existant ❌

Aucun fichier frontend trouvé pour l'identificateur.

#### Backend — Endpoints accessibles

| Module | Endpoint | Méthode | Description | Rôles |
|---|---|---|---|---|
| **Identifications** | `GET /identifications` | GET | Liste des identifications | tous JWT |
| | `POST /identifications` | POST | Créer une identification | tous JWT |
| | `PATCH /identifications/:id` | PATCH | Modifier identification | tous JWT |
| | `DELETE /identifications/:id` | DELETE | Supprimer identification | tous JWT |
| | `GET /identifications/geo` | GET | Points géo (sauf admin = filtre par identificateur_id) | tous JWT |
| **Dossiers** | `GET /dossiers` | GET | Liste dossiers | `identificateur`, `admin` ⚠️, `super_admin` |
| | `POST /dossiers` | POST | Créer un dossier | `identificateur`, `admin` ⚠️, `super_admin` |
| | `GET /dossiers/:id` | GET | Détail dossier | `identificateur`, `admin` ⚠️, `super_admin` |
| | `PATCH /dossiers/:id` | PATCH | Modifier dossier | `identificateur`, `admin` ⚠️, `super_admin` |
| **Utilisateurs** | `GET /users` | GET | Liste utilisateurs | `super_admin`, `admin_general`, `admin_national`, `gestionnaire_zone`, `identificateur` |
| | `POST /users` | POST | Créer un utilisateur | `super_admin`, `admin_general`, `admin_national`, `gestionnaire_zone`, `identificateur`, `institution` |
| | `PATCH /users/:id` | PATCH | Modifier un utilisateur | `super_admin`, `admin_general`, `admin_national`, `identificateur` |
| **Auth** | `POST /auth/register` | POST | Inscription acteur | `identificateur` |
| | `POST /auth/validate` | POST | Valider un compte | `identificateur` |
| **Zones** | `GET /zones` | GET | Liste zones | `ADMIN`, `super_admin`, `identificateur` |
| **Notifications** | `GET /notifications` | GET | Notifications | tous JWT |
| **User Flags** | `POST /users/flags` | POST | Signaler un problème | `super_admin`, `admin_general`, `admin_national`, `gestionnaire_zone`, `operateur_terrain` |

#### Lacunes détectées

| # | Problème | Sévérité |
|---|---|---|
| I1 | **Aucun composant frontend** pour l'identificateur | P0 |
| I2 | Pas d'interface « enrôlement acteur » (register + validate) | P0 |
| I3 | Pas d'interface « carte géo identifications » | P1 |
| I4 | Pas d'interface « gestion dossiers » | P1 |

---

### 2.5 INSTITUTION

**Connexion** : `/login` → PIN 4 chiffres

#### Frontend existant ❌

Aucun fichier frontend trouvé pour l'institution.

#### Backend — Endpoints accessibles

| Module | Endpoint | Méthode | Description | Rôles |
|---|---|---|---|---|
| **Dashboard** | `GET /institution/dashboard` | GET | Dashboard institution | `institution`, `super_admin`, `admin` ⚠️ |
| **Institutions** | `GET /institutions` | GET | Liste institutions | `super_admin`, `admin`, `institution` ⚠️ |
| | `POST /institutions` | POST | Créer institution | `super_admin`, `admin` ⚠️ |
| | `GET /institutions/:id` | GET | Détail institution | `super_admin`, `admin`, `institution` ⚠️ |
| | `PATCH /institutions/:id` | PATCH | Modifier institution | `super_admin`, `admin` ⚠️ |
| | `DELETE /institutions/:id` | DELETE | Supprimer institution | `super_admin` |
| **Missions** | `GET /missions` | GET | Missions | `super_admin`, `admin`, `institution` |
| | `GET /missions/:id` | GET | Détail mission | `super_admin`, `admin`, `institution` |
| **Scores** | `GET /scores` | GET | Scores utilisateurs | `super_admin`, `admin`, `institution` |
| **Notifications** | `POST /notifications/bulk` | POST | Envoi groupé | `admin`, `institution`, `super_admin` |
| **Analytics** | `GET /admin/analytics` | GET | Analytics agrégées | `ADMIN` (admin ou super_admin) |

> ⚠️ **Bug** : Les endpoints institutions et dossiers utilisent `@Roles('admin')` (minuscule) mais ce rôle n'existe pas dans l'enum `UserRole` et n'est pas géré par le shorthand `'ADMIN'` du `RolesGuard`. **Conséquence** : les `admin_general` sont exclus de ces endpoints.

#### Lacunes détectées

| # | Problème | Sévérité |
|---|---|---|
| INS1 | **Aucun composant frontend** pour l'institution | P0 |
| INS2 | Pas d'interface « dashboard institution » | P1 |
| INS3 | Pas d'interface « missions assignées » | P2 |
| INS4 | Pas d'interface « analytics / rapports » | P2 |

---

## 3. Rôles back-office (web)

### 3.1 SUPER_ADMIN

**Connexion** : `/backoffice/login` → mot de passe texte

> **Note sur `@Roles('ADMIN')`** : Le `RolesGuard` (ligne 27) gère explicitement le shorthand `'ADMIN'` (majuscule) comme équivalent de `['admin_general', 'super_admin', 'admin_national', 'gestionnaire_zone', 'operateur_terrain']`. C'est un raccourci délibéré, pas un bug.

#### Backend — Endpoints exclusifs

| Module | Endpoint | Description |
|---|---|---|
| **Users** | `PATCH /users/:id/role` | Changer le rôle d'un utilisateur |
| | `DELETE /users/:id` | Supprimer un utilisateur |
| | `PATCH /users/:id/status` | Changer le statut |
| | `POST /users/:id/reset-password` | Réinitialiser le mot de passe |
| | `POST /users/:id/lock` | Verrouiller un compte |
| | `POST /users/:id/unlock` | Déverrouiller un compte |
| | `GET /users/audit-trail` | Piste d'audit |
| **Mutations** | `PATCH /mutations/:id/decision` | Approuver/rejeter une mutation |
| **Zones** | CRUD complet `/zones` | Gestion des zones |
| **Missions** | `POST /missions` | Créer des missions |
| | `DELETE /missions/:id` | Supprimer des missions |
| **Academy** | CRUD `/academy/modules` | Gérer les modules de formation |
| | CRUD `/academy/questions` | Gérer les questions |
| **Wallets Admin** | `POST /admin/wallets/:userId/credit` | Créditer un wallet |
| | `POST /admin/wallets/:userId/debit` | Débiter un wallet |
| | `POST /admin/wallets/:userId/bloquer` | Bloquer un wallet |
| | `POST /admin/wallets/:userId/reinitialiser` | Réinitialiser un wallet |
| | `GET /admin/wallets/export/csv` | Exporter en CSV |
| **Notifications** | CRUD notifications bulk | Envoi groupé |
| **Auth** | `POST /auth/create-admin` | Créer un admin |
| | `POST /auth/lock-account` | Verrouiller un compte |
| | `POST /auth/unlock-account` | Déverrouiller un compte |

#### Frontend existant ❌

Aucun composant back-office trouvé.

---

### 3.2 ADMIN_GENERAL

Même permissions que SUPER_ADMIN, sauf :
- Pas d'accès à `DELETE /users/:id` (super_admin uniquement)
- Pas d'accès à `DELETE /institutions/:id`
- Accès à `POST /auth/create-admin` (super_admin + admin_general)

---

### 3.3 ADMIN_NATIONAL

Permissions réduites :
- Lecture seule sur les utilisateurs (pas de suppression)
- Accès `GET /users/counts-by-role` (comptage par rôle)
- Accès `GET /users/duplicates` (détection doublons)
- Gestion des notifications push
- Accès Academy (CRUD modules + questions)

---

### 3.4 GESTIONNAIRE_ZONE

Permissions :
- Lecture/écriture utilisateurs de sa zone
- `GET /users` (filtré par zone)
- `POST /users/flags` (signaler des problèmes)
- `PATCH /mutations/:id/decision` (décision mutations)
- Accès notifications push

---

### 3.5 OPÉRATEUR_TERRAIN

Permissions :
- `POST /users/flags` (signaler des problèmes)
- `GET /users/flags` (consulter les signalements)
- Lecture utilisateurs (filtré par zone)
- Accès notifications push

---

## 4. Matrice des fonctionnalités par rôle

| Fonctionnalité | Marchand | Producteur | Coopérateur | Identificateur | Institution | Super Admin | Admin Gén. | Admin Nat. | Gest. Zone | Op. Terrain |
|---|---|---|---|---|---|---|---|---|---|---|
| **Frontend** | ✅ 6 fichiers | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Connexion PIN | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Connexion BO | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Wallet / solde | ✅ | ✅ | ✅ | ✅ | ✅ | — | — | — | — | — |
| Recharge mobile | ✅ | ✅ | ✅ | — | — | — | — | — | — | — |
| Caisse / ventes | ✅ | — | — | — | — | — | — | — | — | — |
| Crédits clients | ✅ | — | — | — | — | — | — | — | — | — |
| Rapport hebdo | ✅ | — | — | — | — | — | — | — | — | — |
| Raccourcis vocaux | ✅ | — | — | — | — | — | — | — | — | — |
| Gestion stock | ✅ | ✅ | ✅ | — | — | — | — | — | — | — |
| Cycles culture | — | ✅ | — | — | — | — | — | — | — | — |
| Récoltes | — | ✅ | — | — | — | — | — | — | — | — |
| Publications marché | — | ✅ | — | — | — | — | — | — | — | — |
| Coopérative CRUD | — | — | ✅ | — | — | — | — | — | — | — |
| Gestion membres | — | — | ✅ | — | — | — | — | — | — | — |
| Trésorerie coop | — | — | ✅ | — | — | — | — | — | — | — |
| Commandes groupées | — | — | ✅ | — | — | — | — | — | — | — |
| Enrôlement acteurs | — | — | — | ✅ | — | — | — | — | — | — |
| Dossiers identification | — | — | — | ✅ | — | — | — | — | — | — |
| Carte géo | — | — | — | ✅ | — | — | — | — | — | — |
| Dashboard institution | — | — | — | — | ✅ | — | — | — | — | — |
| Missions | — | — | — | — | ✅ | ✅ | ✅ | — | — | — |
| Analytics agrégées | — | — | — | — | ✅ | ✅ | ✅ | ✅ | — | — |
| Gestion utilisateurs | — | — | — | ✅ | — | ✅ | ✅ | 🔶 | 🔶 | — |
| Wallets admin | — | — | — | — | — | ✅ | ✅ | — | — | — |
| Zones CRUD | — | — | — | 🔶 | — | ✅ | ✅ | — | — | — |
| Academy admin | — | — | — | — | — | ✅ | ✅ | ✅ | — | — |
| Mutations décision | — | — | — | — | — | ✅ | ✅ | — | ✅ | — |
| User flags | — | — | — | — | — | ✅ | ✅ | ✅ | ✅ | ✅ |
| Notifications push | — | — | — | — | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Voice / intent | ✅ | — | — | — | — | — | — | — | — | — |
| Formations | ✅ | ✅ | ✅ | ✅ | ✅ | — | — | — | — | — |

**Légende** : ✅ = accès complet | 🔶 = accès partagé / filtré | — = pas d'accès

---

## 5. Alertes et recommandations critiques

### P0 — Bloquants (compilation ou accès impossible)

| # | Problème | Impact | Recommandation |
|---|---|---|---|
| **A1** | `frontend_src/src/app/types/constants.ts` **absent** — contient `ROLE_ROUTES` et `normalizeRole` | **Build frontend cassé** | Créer le fichier avec les mappings rôle → route |
| **A2** | Répertoire `frontend/` entièrement absent (gitignore) — aucun build frontend possible | **Pas de UI** | Valider que le frontend est bien dans un repo séparé ou restaurer les fichiers |
| **A3** | 9 rôles sur 10 **n'ont aucun composant frontend** | Seul le marchand peut utiliser l'app | Prioriser le développement frontend par rôle d'impact métier |
| **A4** | `institutions.controller.ts` et `dossiers-rest.controller.ts` utilisent `@Roles('admin')` (minuscule) — ne correspond à aucune valeur de l'enum `UserRole` et non géré par le shorthand `ADMIN` du `RolesGuard` | **`admin_general` exclu de ces endpoints** | Remplacer `'admin'` par `'admin_general'` (ou utiliser le shorthand `'ADMIN'`) |

### P1 — Sécurité

| # | Problème | Impact | Recommandation |
|---|---|---|---|
| **S1** | ~25 contrôleurs sans `@Roles()` — tout utilisateur connecté peut y accéder | Escalade de privilège possible | Ajouter des restrictions rôle sur chaque endpoint |
| **S2** | `GET /identifications/geo` — les non-admins voient uniquement leurs données, mais le filtre côté SQL peut être contourné si le user ID est manipulable | Fuite de données géo | Valider l'isolation côté service, pas seulement le contrôleur |
| **S3** | Le portail back-office et le portail mobile partagent le même backend JWT | Un token mobile peut être utilisé sur le backoffice | Différencier les audience JWT (claim `aud` ou token séparé) |
| **S4** | `POST /auth/create-admin` accessible par `super_admin` et `admin_general` | Création de comptes admin sans audit trail | Ajouter un log d'audit obligatoire |
| **S5** | `cooperatives-rest.controller.ts` — 15+ routes (membres, tresorerie, besoins, commandes, cotisations, rejoindre) n'ont **aucune restriction `@Roles()`** | N'importe quel utilisateur connecté peut gérer les membres, la trésorerie, et les commandes de n'importe quelle coopérative | Ajouter `@Roles('cooperateur', 'super_admin', 'admin_general')` sur les routes d'écriture |

### P2 — dette technique

| # | Problème | Impact | Recommandation |
|---|---|---|---|
| **D1** | `institutions.controller.ts` et `dossiers-rest.controller.ts` utilisent `@Roles('admin')` (minuscule) — problème déjà couvert par A4 | Voir A4 | Voir A4 |
| **D2** | Pas de test E2E pour aucun rôle | Régression silencieuse | Ajouter des tests par rôle (au minimum marchand + admin) |
| **D3** | `LoginPassword.tsx` contient 1014 lignes de code monolithique | Maintenance difficile | Extraire la logique de login, le rate-limiting, et le form validation |
| **D4** | Pas de lazy-loading des routes frontend | Performance mobile | Utiliser `React.lazy()` + `Suspense` par rôle |
| **D5** | `CaisseContext.tsx` fait des appels directs vers `/api/caisse/...` sans passer par un service API centralisé | Incohérence des URLs | Créer un `api.ts` centralisé (comme `useApi` existant) |

### P3 — UX / accessibilité

| # | Problème | Impact | Recommandation |
|---|---|---|---|
| **U1** | Pas de composant « profil utilisateur » pour le marchand | Pas de modification du profil | Ajouter une page profil avec édition |
| **U2** | Pas de mode hors-ligne pour les fonctionnalités terrain | L'usage est en zone à faible couverture | Implémenter un cache SW + sync différée |
| **U3** | Pas d'interface « aide / support » intégrée | Les utilisateurs ne savent pas comment contacter le support | Ajouter un chatbot ou un lien vers les tickets |
| **U4** | Le back-office n'a aucun composant trouvé → impossible de vérifier l'UX admin | Inconnu | Auditer le back-office une fois les fichiers disponibles |

---

## Annexe A — Comptes de démonstration

| Téléphone | Nom | Rôle | Code | Données |
|---|---|---|---|---|
| +2250700000009 | Awa Koné | marchand | 1234 | ✅ (caisse) |
| +2250700000010 | Kouassi Yao | marchand | 1234 | — |
| +2250700000011 | Fatou Traoré | marchand | 1234 | — |
| +2250700000012 | Yao Kouadio | producteur | 1234 | — |
| +2250700000013 | Mariam Diallo | cooperateur | 1234 | — |
| +2250700000014 | Ibrahim Touré | identificateur | 1234 | — |
| +2250700000015 | Aïcha Bamba | institution | 1234 | — |
| +2250700000016 | Admin Julaba | admin_general | 123456 | — |

---

## Annexe B — Structure des contrôleurs backend

```
backend/src/
├── auth/                    → login, register, validate, create-admin, lock/unlock
├── users/                   → CRUD utilisateurs, search, duplicates, audit-trail
├── wallets/                 → wallet personnel, transactions, recharge, retrait
├── wallets-admin/           → admin wallets (credit, debit, bloquer, CSV export)
├── admin/                   → stats, analytics, dashboard, rapports, livraison
├── acteurs-rest/            → CRUD acteurs (admin_general, identificateur)
├── dossiers-rest/           → dossiers identification (identificateur, admin)
├── identifications/         → identification CRUD + geo points
├── cooperatives-rest/       → CRUD coopérative, membres, trésorerie, besoins, commandes
├── stocks-rest/             → gestion stock marchand
├── caisse-rest/             → caisse, objectifs, raccourcis, rapport, credits
├── commandes-rest/          → commandes multi-rôles
├── transactions-rest/       → transactions (filtrées par rôle)
├── cycles-rest/             → cycles culture producteur
├── recoltes-rest/           → récoltes producteur
├── publications-rest/       → publications marché
├── marches/                 → données marché
├── notifications/           → CRUD notifications, envoi groupé
├── missions/                → missions (admin, institution)
├── mutations/               → mutations de rôle (validation hiérarchique)
├── zones/                   → CRUD zones géographiques
├── academy/                 → modules, questions, inscription, progression
├── scores/                  → scores utilisateurs
├── financial-score/         → score financier (partenaire)
├── partner/                 → API keys, score financier
├── tickets-rest/            → tickets support (back-office)
├── audit-rest/              → piste d'audit (admin)
├── user-flags/              → signalements (admin, opérateur terrain)
├── voice/                   → analyse intent vocal + TTS
├── bpay/                    → intégration mobile money
├── sms/                     → envoi SMS
├── oneci/                   → vérification identité ONECI
├── revenues/                → revenus
├── misc-rest/               → endpoints divers (admin)
├── admin-divisions/         → subdivisions admin (régions, départements)
└── health.controller.ts     → health check
```

---

*Document généré le 2026-07-22 — Audit basé sur l'analyse de 49 fichiers contrôleurs (51 classes `@Controller`) backend et 10 fichiers frontend disponibles.*

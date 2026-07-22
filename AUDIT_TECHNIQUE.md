# AUDIT TECHNIQUE - JULABA

**Date :** 22 juillet 2026  
**Version du code audite :** depot github.com/Desiralex25/Julabaovh (branche master)  
**Auditeur :** opencode (analyse automatique du code source)

---

## Table des matieres

1. [Resume executif](#1-resume-executif)
2. [Architecture et structure](#2-architecture-et-structure)
3. [Securite](#3-securite)
4. [Base de donnees](#4-base-de-donnees)
5. [API et backend](#5-api-et-backend)
6. [Frontend](#6-frontend)
7. [Infrastructure et deploiement](#7-infrastructure-et-deploiement)
8. [Dette technique](#8-dette-technique)
9. [Recommandations prioritaires](#9-recommandations-prioritaires)

---

## 1. Resume executif

JULABA est une plateforme agri-fintech fonctionnelle avec 40+ modules NestJS, un frontend React, et une infrastructure multi-cible (OVH VPS, Render, Azure DevOps en miroir). Le code couvre un large perimetre fonctionnel : authentification, portefeuille numerique, caisse, cooperatives, identification/enrolement, voix offline, formations, et supervision.

**Points forts :**
- Approche offline-first pour les zones a faible connectivite (Vosk, Piper)
- Double couche de securite PIN (chiffrement AES-256-GCM)
- Idempotence des transactions caisse (anti double-comptage)
- Seed demo automatique pour les tests
- Multi-deploiement (Docker, Render, GitHub Actions)

**Points critiques a traiter :**
- Absence de `package.json` a la racine (npm run dev casse)
- Scripts de test inexistants (tests/ est un placeholder)
- Config TypeScript permissive (strict = false)
- Sentry desactive en production
- Pas de migration TypeORM fonctionnelle (synchronize uniquement)
- Dette technique : node_modules dans l'historique git

---

## 2. Architecture et structure

### 2.1 Organisation du code

```
julaba-app/
  backend/                  # NestJS - 169 fichiers TS, 52+ sous-dossiers
    src/
      auth/                 # JWT, WebAuthn, PIN crypto, guards
      users/                # Entites, services, controllers utilisateurs
      wallets/              # Portefeuille numerique + transactions
      caisse-rest/          # Caisse marchand (produits, sessions, ventes)
      cooperatives-rest/    # Gestion cooperatives et membres
      producteur/           # Cycles, recoltes, publications
      commandes/            # Commandes multi-roles + negociation
      identifications/      # Dossiers d'enrolement
      notifications/        # Push + in-app + alertes automatiques
      voice/                # STT/TTS offline + cloud
      academy/              # Formation et quizzes
      admin/                # Dashboard, analytics, supervision
      admin-divisions/      # Geo CI (districts, regions, departements, communes)
      sms/ + feedbak-sms/   # SMS via API ANSUT
      events/               # WebSocket (Socket.IO)
      bpay/                 # Integration paiements mobiles
      escrow/               # Paiement securise
      institutions/         # Gestion institutions
      missions/             # Missions terrain
      mutations/            # Transferts de zone
      tickets-rest/         # Support utilisateurs
      zones/ + marches/     # Geographie et marches
      scores/               # Scoring utilisateurs
      audit-rest/           # Logs d'audit
      database/             # Config TypeORM + seed + migrations AUTO
      common/               # Paginate utilitaire
      raccourcis/           # Raccourcis utilisateur
      revenus/              # Suivi revenus
      financial-score/      # Score financier
      partner/              # Partenaires
      user-flags/           # Signalements utilisateurs
      misc-rest/            # Routes diverses
  frontend_src/             # Fragments React (9 fichiers)
  database/                 # init.sql (366 lignes)
  nginx/                    # 3 fichiers config
  scripts/                  # deploy-frontend.sh, install-server.sh
  tests/                    # Placeholder Playwright
  docs/                     # 8 fichiers de documentation
  .github/workflows/        # deploy.yml, mirror-azure.yml
```

### 2.2 Nombre de modules

- **Modules NestJS :** 40+ importes dans app.module.ts
- **Entites TypeORM :** 36 fichiers .entity.ts
- **Controllers :** ~25
- **Services :** ~20
- **Fichiers TypeScript total :** ~169

### 2.3 Points de vigilance structure

| Probleme | Severite | Localisation |
|----------|----------|-------------|
| Pas de package.json racine | Haute | Racine du projet |
| Frontend incomplet dans le depot | Haute | frontend_src/ (9 fichiers vs frontend/ reference partout) |
| .gitignore exclut frontend/ | Info | .gitignore ligne 39 |

---

## 3. Securite

### 3.1 Authentification

**Points positifs :**
- JWT avec access + refresh tokens
- PIN chiffre AES-256-GCM (service PinCryptoService)
- Verrouillage progressif : 3 echecs -> 5min, 6 echecs -> 15min, 9 echecs -> bloque
- Max 5 sessions simultanees par utilisateur
- WebAuthn supporte (empreinte/Face ID)
- Rate limiting global (1000 req/min, auth: 5 req/min, voice: 10 req/min)

**Vulnerabilites identifiees :**

| # | Vulnerabilite | Severite | Fichier |
|---|---------------|----------|---------|
| S1 | `strictNullChecks: false` dans tsconfig | Haute | backend/tsconfig.json:15 |
| S2 | `noImplicitAny: false` dans tsconfig | Haute | backend/tsconfig.json:16 |
| S3 | `forbidNonWhitelisted: false` dans ValidationPipe | Moyenne | backend/src/main.ts:95 |
| S4 | Sentry error handler desactive | Moyenne | backend/src/main.ts:138 |
| S5 | CORS hardcode avec domaines specifiques | Basse | backend/src/main.ts:109-113 |
| S6 | Frontend : bypass regex test_phones en production | Moyenne | frontend_src/.../LoginPassword.tsx:56 |
| S7 | `any` utilise dans CaisseContext | Basse | frontend_src/.../CaisseContext.tsx:23 |
| S8 | PINs deja stockes en base sans migration de rechiffrement possible | Haute | JULABA_DECISIONS.md:205 |

### 3.2 Rate Limiting

```typescript
// Configuration actuelle (app.module.ts)
ThrottlerModule.forRoot([
  { name: 'default', ttl: 60000, limit: 1000 },  // 1000/min globalement
  { name: 'auth', ttl: 60000, limit: 5 },         // 5/min pour auth
  { name: 'voice', ttl: 60000, limit: 10 },        // 10/min pour voix
  { name: 'recovery', ttl: 60000, limit: 5 },      // 5/min pour recovery
])
```

**Probleme :** Le ThrottlerGuard est importe mais pas applique comme APP_GUARD global (le tableau `providers` de AppModule est vide a la ligne 131). Le rate limiting n'est actif que si des `@UseGuards(ThrottlerGuard)` sont mis manuellement sur les controllers.

### 3.3 Secrets

- JWT_SECRET genere via Render (automatique) ou `openssl rand -hex 32`
- PIN_ENCRYPTION_KEY pour AES-256-GCM -- rotation dangereuse sans migration
- ANSUT_BASE_URL/USERNAME/PASSWORD pour SMS -- en variables d'env
- PAT Azure expire le 08/09/2026

### 3.4 Helmet

Helmet est configure avec CSP restrictif. Les domaines autorises en connectSrc sont listes explicitement. Pas de `unsafe-inline` pour les scripts.

---

## 4. Base de donnees

### 4.1 Schema

**Tables identifiees :** 35+

| Table | Entite TypeORM | Notes |
|-------|----------------|-------|
| users | User | 50+ colonnes, enum roles/status |
| wallets | Wallet | Solde + solde bloque |
| wallet_transactions | WalletTransaction | Types: credit/debit/escrow_hold/release/payout |
| refresh_tokens | RefreshToken | Session management |
| notifications | Notification | Priorites, categories |
| push_tokens | PushToken | Web push VAPID |
| identifications | Identification | Workflow d'enrolement |
| academy_modules | AcademyModule | Formation |
| academy_questions | AcademyQuestion | Quizzes |
| academy_progress | AcademyProgress | Suivi |
| mutations | Mutation | Transferts zone |
| cooperatives | Cooperative | Structure cooperative |
| cooperative_membres | CooperativeMembre | Membres + roles |
| cycles | Cycle | Cycles de culture |
| recoltes | Recolte | Recoltes producteur |
| publications | Publication | Mises en ligne |
| stocks | Stock | Stock cooperatives |
| caisse_transactions | CaisseTransaction | Ventes/depenses marchand |
| commandes | Commande | Commandes multi-roles |
| tickets | Ticket | Support |
| zones | Zone | Geographie |
| marches | Marche | Points de vente |
| missions | Mission | Missions terrain |
| institutions | Institution | Supervision |
| audit_logs | AuditLog | Traçabilite |
| districts | District | Divisions admin CI |
| regions | Region | Divisions admin CI |
| departements | Departement | Divisions admin CI |
| communes | Commune | Divisions admin CI |
| bpay_transactions | (SQL brut) | Sans entite TypeORM |
| caisse_sessions | (SQL brut) | Sans entite TypeORM |
| produits | (SQL brut) | Sans entite TypeORM |

### 4.2 Strategie de schema

```
Base vierge  -->  prepareDatabase() detecte "pas de table users"
              -->  DB_SYNCHRONIZE=true
              -->  TypeORM construit le schema depuis les entites

Base existante  -->  DB_SYNCHRONIZE=false
                -->  Schema conserve, pas de reconstruction
```

**Probleme :** Les migrations TypeORM sont declarees mais jamais appliquees automatiquement (`DB_MIGRATIONS_RUN=false` en dur). L'historique de migrations est dit "incomplet". Le schema depend entierement de `synchronize` pour les bases neuves, ce qui est dangereux en production.

### 4.3 Tables sans entite TypeORM

3 tables sont creees en SQL brut dans `db-init.service.ts` et `seed-demo.service.ts` :
- `caisse_sessions` -- sessions de caisse marchand
- `produits` -- catalogue produits marchand
- `bpay_transactions` -- transactions B-Pay

Ces tables ne beneficient pas de TypeORM (pas de validation, pas de relations typees, acces SQL brut uniquement).

### 4.4 db-init.service.ts

Effectue des `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` au demarrage pour :
- 10+ colonnes admin-divisions sur `users`
- `current_step` et `form_data` sur `identifications`
- FK correction sur `cooperative_membres`
- Colonnes `seuil_alerte`, `prix_achat`, `prix_vente`, etc. sur `stocks`
- Index unique idempotency_key sur `caisse_transactions`

**Risque :** Ces ALTER TABLE tournent a chaque demarrage du serveur. Sur une base grosse, cela peut etre lent.

---

## 5. API et backend

### 5.1 Endpoints identifies

| Module | Prefixe | Nombre endpoints | Roles autorises |
|--------|---------|-----------------|-----------------|
| Auth | /auth | 15 | Public + Auth |
| Users | /users | 12 | Auth + Admin |
| Wallets | /wallets | 7 | Auth + Admin |
| Caisse | /caisse | 9 | Marchand |
| Cooperatives | /cooperatives | 18 | Cooperateur + Admin |
| Recoltes | /recoltes | 5 | Producteur |
| Commandes | /commandes | varies | Multi-roles |
| Notifications | /notifications | 5 | Auth + Admin |
| Voice | /voice | 5 | Auth |
| Academy | /academy | 13 | Auth + Admin |
| Admin | /admin | 20+ | Admin |
| Zones | /zones | 7 | Auth + Admin |
| Marches | /marches | 6 | Auth + Admin |
| Tickets | /tickets | 8 | Auth + BO |
| Identifications | /identifications | 11 | Identificateur + Admin |
| Institutions | /institutions | 5 | Admin + Institution |
| Missions | /missions | 5 | Admin |
| Mutations | /mutations | 3 | Auth + Admin |
| Transactions | /transactions | 6 | Auth + Admin |
| Stocks | /stocks | 4 | Auth |
| Admin-divisions | /admin-divisions | 5 | Public |
| Audit | /audit | varies | Admin |
| BPay | /bpay | 2 | Auth + Webhook |
| Sms | /sms | varies | System |
| Health | /health | 1 | Public |

**Total estime :** ~180+ endpoints

### 5.2 Points forts

- Validation DTO globale avec `transform: true`
- Paginate utilitaire reutilisable (`common/paginate.ts`)
- Idempotence caisse (idempotency_key + index unique)
- Logs d'audit sur actions sensibles
- Webhook BPay avec secret header validation
- Cron jobs : reconciliation BPay, alertes stock, missions, recap hebdo

### 5.3 Problemes identifies

| # | Probleme | Severite | Fichier:Ligne |
|---|----------|----------|---------------|
| B1 | Pas de test unitaire ni d'integration | Haute | tests/ (placeholder) |
| B2 | `synchronize` en production (base vierge) | Haute | main.ts:35 |
| B3 | ALTER TABLE au demarrage (pas de migration propre) | Moyenne | db-init.service.ts |
| B4 | SQL brut pour 3 tables (pas d'entite) | Moyenne | db-init.service.ts, seed-demo.service.ts |
| B5 | Controllers dupliques (recoltes-rest vs producteur/recoltes) | Basse | recoltes-rest/ vs producteur/recoltes/ |
| B6 | Certains stubs admin non implementes (monitoring, rapports, moderation) | Basse | admin-analytics.controller.ts |
| B7 | Sentry error handler desactive (conflit body-parser) | Moyenne | main.ts:138 |
| B8 | ThrottlerGuard non applique globalement | Moyenne | app.module.ts:129-131 |
| B9 | `any` utilise dans plusieurs fichiers | Basse | Divers |
| B10 | Token refresh non gere proprement coté frontend | Basse | LoginPassword.tsx:497 |

---

## 6. Frontend

### 6.1 Etat du frontend dans le depot

Le frontend complet n'est **pas present** dans ce depot. Seuls 9 fichiers existent dans `frontend_src/` :

```
frontend_src/src/app/
  components/
    auth/LoginPassword.tsx          # 1014 lignes - Ecran connexion
    marchand/GestionStock.tsx       # Gestion stock marchand
    marchand/MarchandAlertes.tsx    # Alertes marchand
    marchand/MarchandHome.tsx       # Accueil marchand
    marchand/VentesPassees.tsx      # Ventes passees
    marchand/MarchandAccueilVoice.tsx  # Accueil vocal
  contexts/
    CaisseContext.tsx               # Contexte caisse (486 lignes)
    StockContext.tsx                # Contexte stock
  utils/
    recu.utils.ts                  # Utilitaires recu
```

Le frontend reel se trouve dans un depot separe ou un dossier `frontend/` (exclu du .gitignore ligne 39).

### 6.2 Stack frontend (depuis le code et render.yaml)

- React 18 + TypeScript
- Vite (build)
- Tailwind CSS
- motion/react (animations)
- lucide-react (icones)
- sonner (toast notifications)
- react-router (routing SPA)
- SpeechRecognition API (dictee vocale)
- WebAuthn (biometrie)

### 6.3 UX / Accessibilite

**Points positifs :**
- Interface concue pour des utilisatrices illettrees (Tata Nanti Lou guide vocale)
- Dictee vocale du numero de telephone
- Clavier numerique geant (pas de saisie textuelle)
- Feedback sonore des erreurs
- Progression visuelle (points verts par chiffre)
- Bandeau ivoirien (orange-blanc-vert)

**Points a ameliorer :**
- Composants en styles inline (pas de Tailwind sur LoginPassword.tsx)
- Fichier LoginPassword.tsx de 1014 lignes (composant monolithique)
- `any` utilise dans CaisseContext.tsx

---

## 7. Infrastructure et deploiement

### 7.1 Environnements

| Environnement | Stack | URL | Etat |
|---------------|-------|-----|------|
| Production OVH | Docker + Nginx + VPS | julaba.online | Actif |
| Render (test) | Render Blueprints | julaba-api.onrender.com | Actif |
| Azure DevOps | Miroir (lecture seule) | dev.azure.com/DevOps-ANSUT/Julaba | Miroir |
| ANSUT (futur) | Non implemente | julaba.ansut.ci | Planifie |

### 7.2 CI/CD

**deploy.yml (GitHub Actions) :**
- Declenche sur push master
- Build frontend (npm ci + npm run build)
- Rsync frontend/dist vers serveur OVH
- Rsync backend source + rebuild Docker container
- Health check (6 tentatives, 10s intervalle)

**mirror-azure.yml :**
- Push master, develop, tags vers Azure DevOps
- Utilise un PAT (expire 08/09/2026)

### 7.3 Docker

**Backend Dockerfile :** Multi-stage
1. Build : node:22-alpine + python3/make/g++ + nest build
2. Runtime : node:22-alpine + ffmpeg + npm ci --omit=dev

**docker-compose.yml :**
- Backend : port 3001:3000, healthcheck, volumes (piper, uploads)
- Frontend : nginx:alpine, port 8080:80, proxy API + WebSocket

### 7.4 Nginx

- Configuration reverse proxy avec SSL (Let's Encrypt)
- Proxy API -> backend:3000
- Proxy WebSocket -> backend:3000
- SPA routing (try_files -> index.html)
- Cache 1 an pour assets statiques
- Headers securite (X-Frame-Options, HSTS, etc.)

### 7.5 Problemes infra

| # | Probleme | Severite | Fichier |
|---|----------|----------|---------|
| I1 | PAT Azure expire le 08/09/2026 | Haute | JULABA_DECISIONS.md |
| I2 | Swap a 99% observe le 13/06/2026 | Haute | JULABA_DECISIONS.md |
| I3 | deploy.yml utilise rsync (pas Docker build sur serveur pour frontend) | Basse | deploy.yml |
| I4 | Pas de backup automatique de la base | Moyenne | Absent |
| I5 | Frontend Dockerfile manque dans le depot | Moyenne | azure-pipelines.yml ref: frontend/Dockerfile |
| I6 | .trivyignore avec CVE unique (CVE-2026-45447) | Basse | .trivyignore |
| I7 | node_modules dans l'historique git (24000+ fichiers) | Moyenne | JULABA_DECISIONS.md |

---

## 8. Dette technique

### 8.1 Prioritaire

| # | Dette | Impact | Effort |
|---|-------|--------|--------|
| D1 | Aucun test (unitaire, integration, e2e) | Qualite, regression | Fort |
| D2 | `synchronize: true` en production (base vierge) | Donnees | Moyen |
| D3 | Pas de migration TypeORM fonctionnelle | Schema | Fort |
| D4 | Tables sans entite (caisse_sessions, produits, bpay_transactions) | Maintenabilite | Moyen |
| D5 | Controllers dupliques (recoltes) | Confusion | Faible |

### 8.2 Moyenne

| # | Dette | Impact | Effort |
|---|-------|--------|--------|
| D6 | TypeScript non strict (noImplicitAny, strictNullChecks off) | Qualite code | Fort |
| D7 | Sentry desactive en production | Monitoring | Faible |
| D8 | ThrottlerGuard pas applique globalement | Securite | Faible |
| D9 | LoginPassword.tsx de 1014 lignes | Maintenabilite | Moyen |
| D10 | Styles inline au lieu de Tailwind (LoginPassword) | Cohérence | Moyen |
| D11 | `any` dans le code | Securite type | Moyen |
| D12 | node_modules dans git history | Taille depot | Fort |
| D13 | frontend_src/ incomplet dans le depot | Reproductibilite | Fort |

### 8.3 Faible

| # | Dette | Impact | Effort |
|---|-------|--------|--------|
| D14 | Stubs admin non implementes (monitoring, rapports) | Fonctionnalite | Moyen |
| D15 | Pas de documentation API auto-generee (Swagger ok mais non deploie) | DX | Faible |
| D16 | Absence de linting (eslint, prettier) configure dans le depot | Qualite | Faible |
| D17 | Package.json racine manquant | DX | Faible |
| D18 | .bak et fichiers temporaires potentiellement presents | Hygiene | Faible |

---

## 9. Recommandations prioritaires

### P0 - A traiter immediatement

1. **Creer les tests** -- minimum : tests d'integration pour auth, wallets, caisse (idempotence). Les flux financiers n'ont AUCUN test.

2. **Corriger le rate limiting** -- Ajouter `ThrottlerGuard` comme `APP_GUARD` global dans `app.module.ts` :
   ```typescript
   providers: [
     { provide: APP_GUARD, useClass: ThrottlerGuard },
   ]
   ```

3. **Renouveler le PAT Azure** avant le 08/09/2026.

4. **Monitorer le swap** du serveur OVH (99% le 13/06).

### P1 - Court terme

5. **Migrer vers des migrations TypeORM** -- arreter de dependre de `synchronize` et de `ALTER TABLE` au demarrage.

6. **Creer des entites TypeORM** pour `caisse_sessions`, `produits`, `bpay_transactions`.

7. **Activer Sentry** en production pour le monitoring d'erreurs.

8. **Rendre TypeScript strict** progressivement (noImplicitAny, strictNullChecks).

9. **Rajouter le package.json racine** avec scripts proxy vers backend/.

### P2 - Moyen terme

10. **Rationaliser les controllers dupliques** (recoltes-rest vs producteur/recoltes).

11. **Decomposer LoginPassword.tsx** en sous-composants.

12. **Migrer les styles inline** vers Tailwind (cohérence avec le reste du frontend).

13. **Purger node_modules** de l'historique git.

14. **Implementer les stubs admin** (monitoring, rapports, moderation) si prevus.

### P3 - Long terme

15. **Backup automatique** de la base PostgreSQL (cron pg_dump + stockage externe).

16. **Pipeline CI/CD** avec tests automatiques avant deploiement.

17. **Documentation API** auto-generee et deployee (Swagger en production, protege).

18. **Audit de securite complet** (pentest, OWASP Top 10).

---

## Annexes

### A. Enums utilisateur

**UserRole :** producteur, marchand, identificateur, cooperateur, institution, admin_general, admin_national, gestionnaire_zone, operateur_terrain, super_admin

**UserStatus :** pending, actif, suspendu, rejete, en_attente_validation, supprime

**TransactionType (wallet) :** credit, debit, escrow_hold, release, payout

**CaisseStatut :** en_attente, validee, annulee, gelee, litige, payee, remboursee

### B. Cron jobs actifs

| Frequence | Job | Fichier |
|-----------|-----|---------|
| Toutes les 5 min | Reconciliation B-Pay PENDING | bpay.cron.ts |
| Toutes les 5 min | Alerte wallet < 1000 XOF | alertes.service.ts |
| Quotidien 08:00 | Alerte stock < seuil | alertes.service.ts |
| Quotidien 07:00 | Missions dues dans 24h | alertes.service.ts |
| Lundi 09:00 | Recap hebdomadaire | alertes.service.ts |
| Toutes les 6h | Resume zone (gestionnaires) | alertes.service.ts |

### C. Table de correspondance routes

Le frontend utilise `ROLE_ROUTES` pour rediriger apres connexion :

| Role | Route |
|------|-------|
| marchand | /marchand |
| producteur | /producteur |
| cooperateur | /cooperatif |
| identificateur | /identificateur |
| institution | /institution |
| super_admin | /backoffice/dashboard |
| admin_national | /backoffice/dashboard |
| gestionnaire_zone | /backoffice/dashboard |
| operateur_terrain | /backoffice/dashboard |

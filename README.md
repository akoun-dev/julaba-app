# JULABA

Plateforme agri-fintech pour les acteurs des marches agricoles de Cote d'Ivoire. Outil du pilote ANSUT.

**Domaine :** julaba.online  
**Porteur :** ICONE Solutions  
**Lead dev :** Alex Degny (CEO)  
**Co-developpeur :** Marco Mancini

---

## Stack technique

| Couche | Technologie |
|--------|-------------|
| Frontend | React 18, Vite, TypeScript, Tailwind CSS, motion/react, lucide-react, react-router |
| Backend | NestJS 10, TypeORM 0.3, Passport JWT, Socket.IO, Swagger |
| Base de donnees | PostgreSQL (Supabase / Render / OVH) |
| Voix | Vosk (offline), Whisper (local + API), Piper TTS (offline), ElevenLabs (cloud) |
| Paiements | B-Pay (Wave, MTN, Moov, Orange Money CI) |
| SMS | API ANSUT CI |
| Conteneurs | Docker multi-stage, Docker Compose |
| CI/CD | GitHub Actions, Azure DevOps (miroir), Render Blueprints |
| Monitoring | Sentry (installe, desactive en prod) |

---

## Architecture

```
julaba-app/
  backend/          # NestJS API (port 3000)
  frontend_src/     # Fragments React (composants, contextes, utils)
  database/         # Script d'initialisation PostgreSQL
  nginx/            # Reverse proxy (Docker + OVH VPS)
  scripts/          # Deploiement et installation serveur
  tests/            # Tests Playwright (placeholder)
  docs/             # Documentation technique
  .github/          # Workflows CI/CD
```

### Deploiements

| Cible | Methode | URL |
|-------|---------|-----|
| Production OVH | GitHub Actions -> rsync + Docker rebuild | julaba.online |
| Miroir Azure DevOps | GitHub Actions -> push refs | dev.azure.com/DevOps-ANSUT/Julaba |
| Render (test) | Render Blueprints (render.yaml) | julaba-api.onrender.com, julaba-web.onrender.com |

---

## Modules backend (40+)

### Authentification
- Login par telephone + mot de passe / PIN
- Inscription producteur, marchand, cooperateur, identificateur
- WebAuthn (empreinte digitale / Face ID)
- Sessions multiples (max 5), refresh tokens
- Verrouillage progressif apres echecs (3/6/9 tentatives)
- Chiffrement PIN AES-256-GCM

### Utilisateurs
- 10 roles : producteur, marchand, identificateur, cooperateur, institution, super_admin, admin_general, admin_national, gestionnaire_zone, operateur_terrain
- Gestion CRUD admin, validation, suspension
- Sous-profil marchand, flags/utilisateurs

### Portefeuille numerique (Wallets)
- Solde, solde bloque, transactions (credit/debit/escrow)
- Paiement marchand via escrow (blocage -> liberation apres livraison)
- Recharge B-Pay (Wave, MTN, Moov, OM)
- Stats et export CSV admin

### Caisse (marchand)
- Ouverture/fermeture journee de caisse
- Ventes et depenses avec idempotence (anti double-comptage)
- Produits (catalogue/stock), rapports, alertes
- Mode offline : file d'attente locale + synchro

### Cooperative
- Gestion membres, tresorerie, cotisations
- Besoins consolides, commandes groupees
- Recherche marchand par telephone

### Produits (producteur)
- Cycles de culture (plantation -> recolte)
- Recoltes (standard/premium/bio)
- Publications / mises en ligne

### Marches et zones
- Zones geographiques avec stats (acteurs, stocks, volume)
- Marches (couvert/decouvert/mixte) avec suggestions
- Divisions admin CI : districts, regions, departements, communes
- Geocodage inverse via Nominatim

### Commandes
- Multi-roles (acheteur -> vendeur)
- Statuts : en_attente, confirmee, livree, annulee, litige
- Negociation integree

### Identification / Enrolement
- Dossiers d'identification avec workflow (en_cours, approuve, rejete, complement)
- Validation par identificateur ou back-office
- GeoJSON pour cartographie

### Notifications
- Notifications in-app (push web via VAPID)
- Broadcast par role, par zone
- Alertes automatiques : wallet bas, stock bas, missions proches

### Voix (Voice)
- STT : Vosk (offline) -> Whisper local -> OpenAI Whisper API
- TTS : Piper (offline) -> ElevenLabs API
- Intent classifier local + fallback LLM (Groq)
- Conversation avec memoire utilisateur

### Academy
- Modules de formation (video/texte/quiz)
- Suivi de progression par module
- Questions par role et chapitre

### Support
- Tickets (ouvert/en_cours/resolu/ferme)
- Reponses BO, compteur non-lus

### Audit et supervision
- Logs d'audit (action, entite, details)
- Dashboard admin : stats, activite recente, sante systeme
- Analytics utilisateurs, monitoring
- Transactions export (CSV, XLSX, PDF)

### SMS
- Envoi SMS via API ANSUT CI
- Templates lifecycle dossier (en_attente, valide, rejete, complement)

### Institutions
- Gestion institutions avec modules assignes
- Dashboard institution : KPIs, acteurs, transactions

### Missions
- Assignation a des identificateurs
- Statuts : en_attente, en_cours, terminee, supprime

### Mutations
- Demande de transfert de zone pour identificateurs
- Workflow approbation/rejet avec notification

---

## Base de donnees

35+ tables couvrant : utilisateurs, portefeuilles, transactions, dossiers d'identification, cooperatives, recoltes, stocks, commandes, notifications, tickets, audit, zones, marches, missions, academie, institutions, divisions admin CI.

Le schema est construit automatiquement au premier demarrage si la base est vierge (synchronize). Les migrations manuelles ne sont jamais auto-appliquees.

---

## Demarrage rapide

### Backend (developpement)

```bash
cd backend
cp .env.example .env    # ou configurer les variables
npm install
npm run start:dev       # demarrage avec hot-reload
```

### Docker (production)

```bash
docker compose --env-file backend/.env.production up -d
```

### Variables d'environnement essentielles

| Variable | Description |
|----------|-------------|
| `DB_HOST` | Host PostgreSQL |
| `DB_PORT` | Port PostgreSQL (defaut 5432) |
| `DB_USERNAME` | Utilisateur base |
| `DB_PASSWORD` | Mot de passe base |
| `DB_NAME` | Nom base (defaut julaba_db) |
| `DB_SSL` | SSL (true/false) |
| `JWT_SECRET` | Cle secrete JWT |
| `JWT_REFRESH_SECRET` | Cle refresh token |
| `PIN_ENCRYPTION_KEY` | Cle AES-256-GCM pour PINs |
| `CORS_ORIGIN` | URL frontend autorisee |
| `SEED_DEMO` | Creer comptes demo (true/false) |
| `OPENAI_API_KEY` | API OpenAI (optionnel) |
| `ELEVENLABS_API_KEY` | API ElevenLabs (optionnel) |

---

## Comptes de demo (SEED_DEMO=true)

| Role | Telephone | Mot de passe |
|------|-----------|-------------|
| Marchand | +2250700000009 | 1234 |
| Marchand | +2250700000010 | 1234 |
| Marchand | +2250700000011 | 1234 |
| Producteur | +2250700000012 | 1234 |
| Cooperateur | +2250700000013 | 1234 |
| Identificateur | +2250700000014 | 1234 |
| Institution | +2250700000015 | 1234 |
| Admin general | +2250700000016 | 123456 |

---

## API

Swagger disponible en non-production : `http://localhost:3000/api/docs`

Prefixe global : `/api/v1`

### Points d'entree principaux

- `POST /auth/login` - Connexion
- `POST /auth/signup` - Inscription
- `GET /health` - Sante systeme
- `GET /wallets/balance` - Solde portefeuille
- `GET /caisse/transactions` - Transactions caisse
- `GET /admin/stats` - Statistiques admin
- `POST /voice/stt` - Reconnaissance vocale
- `POST /voice/tts` - Synthese vocale

---

## Documentation

- [Guide de deploiement](GUIDE_DEPLOIEMENT.md)
- [Decisions projet](JULABA_DECISIONS.md)
- [Deploiement Render](docs/DEPLOIEMENT_RENDER.md)
- [Migration voix offline](docs/MIGRATION_VOIX_OFFLINE.md)
- [Integration voix offline](docs/INTEGRATION_VOIX_OFFLINE.md)
- [Audit bugs voix/caisse](docs/AUDIT_BUGS_VOIX_CAISSE.md)
- [Inventaire recettes V1](docs/INVENTAIRE_RECETTES_V1.md)
- [Notes pour le dev](docs/POUR_LE_DEV.md)

---

## Licence

Propriete privee - ICONE Solutions / ANSUT

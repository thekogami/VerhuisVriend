# VerhuisVriend

**A relocation planner for students moving within the Netherlands.** VerhuisVriend lets students:

- compare student neighborhoods on a map;
- read reviews of moving companies;
- turn a move date into a checklist with deadlines, covering steps from giving notice on a rental to registering at the *gemeente*.

[![CI](https://github.com/thekogami/VerhuisVriend/actions/workflows/ci.yml/badge.svg)](https://github.com/thekogami/VerhuisVriend/actions/workflows/ci.yml)

| Layer | Stack |
| --- | --- |
| API | **Swift 6 toolchain · Vapor 4 · Fluent ORM**, using async/await throughout |
| Database | **PostgreSQL 16** |
| Web client | Vue 3 · TypeScript · Pinia · vue-i18n (6 languages) · Leaflet/OpenStreetMap |
| Quality | Swift Testing + XCTVapor integration tests against a real Postgres; Vitest; ESLint; `vue-tsc` |
| Delivery | Multi-stage Docker images, Docker Compose, and GitHub Actions CI (build, test and image build) |

> The project started in 2022 as a learning prototype. In 2026 it was rewritten end to end, with a focus on security, data integrity and testability. The changes are summarized in [What changed in the 2026 rewrite](#what-changed-in-the-2026-rewrite).

---

## Features

- **Neighborhood explorer:**
  - Filters (city, maximum rent, minimum rating, text search) and sorting.
  - Paginated results, with the filters kept in the URL.
  - Each detail page shows a map and a list of nearby neighborhoods.
- **Proximity search:** the server first narrows candidates with a bounding box in SQL, then computes exact haversine distances for the rows that remain.
- **Moving companies:**
  - Filter by city and spoken language.
  - One review per user per company.
  - Average ratings are recalculated in the same transaction as each review change.
- **Move planner:**
  - Creating a move can generate a **12-step Dutch relocation checklist**. Due dates are set relative to the move day; dates already in the past become today.
  - Tasks can be filtered, toggled with optimistic UI updates, and edited.
  - Each move shows progress and budget.
- **Dashboard:**
  - Next move with a countdown.
  - Overdue and upcoming tasks.
  - Notes that can be pinned, searched, grouped in categories and attached to a move.
- **Accounts:**
  - Registration and login, sign out everywhere, and password change (which revokes all other sessions).
  - Self-service account deletion (GDPR-style cascade).
  - A preferred language that follows the user across devices.
- **Administration:**
  - Role-based access.
  - Admin-only management of the catalogue and of users (deactivating a user revokes their sessions).
- **Internationalization:** English, Dutch, Portuguese, Spanish, German and French. A test fails the build if a translation is missing a key, a placeholder or a plural form.

## Architecture

```
┌──────────────┐  /api  ┌───────────────────────────────────────────────┐      ┌────────────┐
│  Vue 3 SPA   │ ─────▶ │ Vapor API (/api/v1)                           │ ───▶ │ PostgreSQL │
│ (nginx, CSP) │        │ CORS · security headers · rate limiting       │      │ FKs, CHECK │
└──────────────┘        │ bearer auth → controllers → Fluent models     │      │ constraints│
                        └───────────────────────────────────────────────┘      └────────────┘
```

```
Sources/App
├── Config/          AppConfig: typed, env-driven configuration
├── Controllers/     Auth, Neighborhood, Company (+ reviews), Move (+ tasks, dashboard), Note, Admin, Health
├── DTOs/            Request validation and response shapes (models are never exposed directly)
├── Middleware/      Hashed bearer-token authenticator, admin guard, rate limiter (actor), security headers
├── Migrations/      Versioned v1 schema (constraints, cascades, indexes) and seed data
├── Models/          Fluent models: User, UserToken, Neighborhood, Company, CompanyReview, Move, MoveTask, Note
├── Services/        Pure domain logic: MoveChecklist, Geo (haversine, bounding box)
└── Support/         Pagination, input sanitizing, password policy and hashing
Tests/AppTests       Unit tests and end-to-end API tests (Swift Testing + XCTVapor)
verhuisvriend_front  Vue client (see its README)
docs/API.md          Endpoint reference
```

Design choices:

- **DTOs at the boundary.** Every endpoint decodes a validated input type and returns a response type. Fluent models never reach the wire, so internal fields such as password hashes and token digests cannot leak by accident.
- **Ownership in the query, not after it.** Planner lookups filter by `id AND user_id`. A resource owned by someone else returns **404**, which prevents IDOR and ID probing.
- **Correctness enforced by the database.** The schema has:
  - foreign keys with `ON DELETE CASCADE` or `SET NULL`;
  - composite unique constraints (one review per user per company; neighborhood name plus city);
  - `CHECK` constraints on enum values, ratings and coordinates;
  - indexes on foreign keys and the queries that run most often.
- **Concurrency-safe by design.**
  - Swift strict concurrency checking is enabled.
  - The rate limiter is an `actor`.
  - bcrypt runs on the thread pool, so it never blocks an event loop.
  - Multi-row writes run inside transactions.

## Security

| Concern | Measure |
| --- | --- |
| Credential storage | bcrypt password hashes. The password policy requires 8–72 bytes with a letter and a digit (72 bytes is bcrypt's input limit). |
| Session tokens | 256-bit random tokens. **Only a SHA-256 digest is stored.** Tokens expire, each user has a session cap, and users can sign out of one session or all of them. |
| Brute force | Per-IP rate limits: strict on login, register and password change, and looser on the whole API. Responses include `Retry-After` and `X-RateLimit-*` headers. |
| User enumeration | Logging in with an unknown email still performs a bcrypt check, so the response time matches that of a real account. The error message is the same in both cases. |
| Authorization | Role-based admin guard. Every user-owned resource is looked up by owner (no IDOR). Deactivated accounts are rejected even if they still hold a valid token. |
| Input handling | Validation on every write. Text is trimmed and limited in length. Arrays are de-duplicated and capped. A malformed UUID returns 400. LIKE wildcards in search terms are escaped. Request bodies are capped at 256 KB. |
| Transport & browser | CORS allow-list. API headers: `nosniff`, `frame-ancestors 'none'`, `no-store` on authenticated responses, and HSTS in production. The web client is served by nginx with a strict CSP and renders no raw HTML (`v-html` is never used; map popups are built from DOM text nodes). |
| Configuration | Secrets come from the environment only. In production the API refuses to start without database credentials, and the database connection can require TLS. |

## Getting started

### Option A: Docker (everything)

```bash
cp .env.example .env            # optional; the defaults work locally
docker compose up --build
```

- Web app: <http://localhost:8080>
- API: <http://localhost:8081/api/v1>. The web container also proxies it at `/api`.

Migrations and seed data run automatically (`AUTO_MIGRATE=true`). To create an administrator, set `ADMIN_EMAIL` and `ADMIN_PASSWORD` in `.env` before running `up`.

> **Upgrading from the 2022 prototype?** The schema was squashed into a fresh `v1` baseline, so an old development database must be reset first: `docker compose down -v`.

### Option B: run locally

Prerequisites: Swift 6.0+, Node 20+, and PostgreSQL. Postgres can also run from the Compose file: `docker compose up db`.

```bash
# API on http://127.0.0.1:8080
./start_server.sh                  # = DATABASE_TLS=disable AUTO_MIGRATE=true swift run App serve

# Web client on http://localhost:5173 (proxies /api to :8080)
cd verhuisvriend_front
npm install
npm run dev
```

### Tests

```bash
# Backend: needs a Postgres database named vapor_test_database (same credentials as above)
docker compose exec db createdb -U vapor_username vapor_test_database
swift test --no-parallel

# Frontend
cd verhuisvriend_front
npm run test && npm run type-check && npm run lint:check
```

CI runs all of the above on every push, with a Postgres service container, and builds both Docker images.

### Configuration

All settings are environment variables; see [`.env.example`](.env.example).

| Variable | Default | Purpose |
| --- | --- | --- |
| `DATABASE_URL` or `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_NAME`, `DATABASE_USERNAME`, `DATABASE_PASSWORD` | Local development values | Postgres connection. `DATABASE_URL` takes precedence. |
| `DATABASE_TLS` | `prefer` | `disable`, `prefer` or `require`. |
| `CORS_ALLOWED_ORIGINS` | Vite dev and preview origins | Comma-separated list of allowed browser origins. |
| `TOKEN_LIFETIME_DAYS` | 30 | Session lifetime. |
| `MAX_SESSIONS_PER_USER` | 5 | Maximum sessions per user; the oldest is revoked first. |
| `AUTH_RATE_LIMIT` | 10 | Requests per minute per IP on credential endpoints. |
| `API_RATE_LIMIT` | 300 | Requests per minute per IP on the whole API. |
| `AUTO_MIGRATE` | `false` | Run migrations on boot. |
| `TRUST_PROXY` | `false` | Honour `X-Real-IP`. Enable only behind a proxy you control. |
| `ADMIN_EMAIL` and `ADMIN_PASSWORD` | Unset | Create or promote an administrator on boot. |

## API

The full reference is in **[docs/API.md](docs/API.md)**. An overview:

```
GET    /health
POST   /api/v1/auth/register | /auth/login | /auth/logout | /auth/logout-all
GET    /api/v1/users/me      PATCH /users/me      DELETE /users/me      PUT /users/me/password
GET    /api/v1/neighborhoods?q=&city=&maxRent=&minRating=&sort=&page=&per=
GET    /api/v1/neighborhoods/cities | /top-rated | /nearby?lat=&lon=&radius= | /:id
GET    /api/v1/companies?q=&city=&language=&sort=      GET /companies/:id[/reviews]
PUT    /api/v1/companies/:id/reviews/mine              DELETE /companies/:id/reviews/mine
GET    /api/v1/dashboard
CRUD   /api/v1/moves      /moves/:id/tasks      PATCH /moves/:id/tasks/:taskID/completion
CRUD   /api/v1/notes?category=&moveID=&q=
GET    /api/v1/admin/users                             PATCH /admin/users/:id
```

## What changed in the 2026 rewrite

| Before (2022 prototype) | After |
| --- | --- |
| User CRUD with no authentication: anyone could list, edit or delete users | Bearer-token auth, self-service `/users/me`, and an admin-only user area |
| Moves and tasks took `userId` from the request body (IDOR) | The owner always comes from the token, and queries are scoped by owner |
| Anyone could write to the neighborhood and company catalogue | Catalogue writes are admin-only |
| Plaintext tokens that never expired | SHA-256 digests, expiry, a session cap and revocation |
| No rate limiting or CORS policy; ports inconsistent across files | Actor-based rate limiter, a CORS allow-list and security headers |
| `.wait()` on the event loop inside a DTO (could crash the server) | async/await everywhere; bcrypt on the thread pool |
| A model named `Task`, which shadowed Swift Concurrency's `Task` | Renamed `MoveTask` |
| Arrays stored as JSON strings; no foreign keys, cascades or indexes | Native `text[]` columns, foreign keys with cascades, `CHECK` constraints and indexes |
| No tests | Swift Testing unit tests, end-to-end API tests and Vitest, all run in CI |
| The frontend showed mock data and hid API errors | Real data, consistent loading, error and empty states, and toasts |

## Roadmap

- Native **SwiftUI iOS client**, sharing the API's Codable DTOs
- Refresh-token rotation and email verification
- A Redis-backed rate limiter for running more than one instance
- OpenAPI specification generated from the routes

## License

MIT. See [LICENSE](LICENSE).

Built by [@thekogami](https://github.com/thekogami).

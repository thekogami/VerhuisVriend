# VerhuisVriend: web client

A Vue 3 + TypeScript single-page app for the [VerhuisVriend API](../README.md).

## Stack

- **Core:** Vue 3 (`<script setup>`), TypeScript, Vite.
- **App plumbing:**
  - Pinia for state management.
  - vue-router, with auth guards and safe redirects.
  - vue-i18n with typed messages in 6 locales.
- **UI libraries:**
  - axios: one HTTP client, with an auth interceptor and error mapping.
  - Leaflet with OpenStreetMap tiles.
- **Quality:** Vitest (jsdom), ESLint 9 and `vue-tsc`.

## Scripts

```sh
npm install
npm run dev          # http://localhost:5173, proxies /api → http://127.0.0.1:8080
npm run test         # unit tests
npm run type-check   # vue-tsc
npm run lint:check   # eslint, no auto-fix
npm run build        # type-check + production build into dist/
```

Environment variables are read at build time; see [`.env.example`](.env.example) and `env.d.ts`. They end up in the public bundle, so never put secrets in them.

| Variable | Default | Purpose |
| --- | --- | --- |
| `VITE_API_BASE_URL` | `/api/v1` | API base URL. The same-origin default works behind the dev proxy and behind nginx. |
| `VITE_API_PROXY_TARGET` | `http://127.0.0.1:8080` | Where the dev server proxies `/api`. |
| `VITE_MAP_TILE_URL`, `VITE_MAP_ATTRIBUTION` | OpenStreetMap tile server | Map tiles. Use your own provider for real traffic and allow it in the CSP in `nginx.conf`. |
| `VITE_LEGAL_NAME`, `VITE_LEGAL_ADDRESS`, `VITE_LEGAL_EMAIL`, `VITE_LEGAL_KVK`, `VITE_LEGAL_VAT`, `VITE_HOSTING_PROVIDER` | Placeholders | Operator details shown on the legal pages. Until all are set, those pages show a "draft" banner. In Docker they are passed as build args from the root `.env`. |

## Structure

```
src/
├── components/   Layout (header, footer), feedback (toasts, AsyncState), forms, cards, map, modal
├── composables/  useFormat: locale-aware currency, date and number formatting
├── i18n/         Locale files (en is the schema; a test enforces that every locale matches it)
├── legal/        Operator details (from env) and the legal documents (privacy, terms, review policy, legal notice, attributions)
├── router/       Routes, auth guard, page titles
├── services/     http.ts (axios + error mapping) and api.ts (typed endpoint clients and DTOs)
├── stores/       auth (session) and toast
├── utils/        Date helpers (calendar dates ↔ API timestamps) and safe redirects
└── views/        Home, Neighborhoods (+ detail), Companies (+ detail, form), Plan, Move detail, Dashboard,
                  Account, Auth, Admin (moderation), Legal
```

## Legal texts

The legal documents in `src/legal/documents.ts` are written in English only and rendered as plain text. They are drafts and must be reviewed by a lawyer before launch. When they change materially, bump `LEGAL_VERSION` in `src/legal/operator.ts` together with `TERMS_VERSION` on the API.

Data shown in the app must keep its attribution: CBS (CC BY 4.0) next to neighborhood figures, and "© OpenStreetMap contributors" on maps and imported companies.

## Security notes

- **Session token:** kept in `localStorage` so the session survives a page reload.
  - This exposes the token to any successful XSS, so the client is built to prevent XSS: a strict CSP from nginx, no `v-html`, and Leaflet popups built from DOM text nodes.
  - On the server, tokens expire and can be revoked.
- **Expired sessions:** a `401` on an authenticated request clears the session and sends the user to sign-in.
- **Redirects:** `?redirect=` only accepts same-origin paths, which blocks the `//host` and `/\host` tricks.
- **Production serving:** in Docker, the client is served by nginx (`nginx.conf`) with security headers, a SPA fallback and an `/api/` reverse proxy.

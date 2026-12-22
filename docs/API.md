# VerhuisVriend API — v1

Base URL: `/api/v1` (for example `http://localhost:8081/api/v1` with Docker Compose, or `/api/v1` through the web container's proxy).

- **Format:** JSON in and out. Dates are ISO-8601 strings without fractional seconds (`2026-09-01T12:00:00Z`). Calendar dates such as a move day or a task due date are sent as noon UTC.
- **Auth:** `Authorization: Bearer <token>`. Tokens come from register or login and expire after `TOKEN_LIFETIME_DAYS` (30 by default). The server stores only a SHA-256 digest of each token.
- **Errors:** `{ "error": true, "reason": "Human-readable message" }`, with these statuses:

  | Status | Meaning |
  | --- | --- |
  | 400 | Malformed input or failed validation |
  | 401 | Missing or invalid token |
  | 403 | Not allowed |
  | 404 | Not found, or not yours |
  | 409 | Conflict |
  | 422 | Business rule violated |
  | 429 | Rate limited |

- **Rate limits:** about 300 requests per minute per IP for the whole API, 10 per minute for login, register, password change and data export, and 20 per hour for company submissions, claims and review reports.
  - Rate-limited responses carry the `X-RateLimit-Limit` and `X-RateLimit-Remaining` headers.
  - A 429 response also includes `Retry-After`.
- **Pagination:** paginated endpoints accept `?page=1&per=20` and return:

  ```json
  { "items": [ ... ], "metadata": { "page": 1, "per": 20, "total": 57, "pageCount": 3 } }
  ```

Legend: 🌐 public · 🔑 signed-in user · 🛡️ administrator.

---

## Health

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/health` (also `/api/v1/health`) | 🌐 | `200 {status, database, version}`, or `503` when the database is unreachable. The `/health` path is not rate-limited. |

## Auth & account

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| POST | `/auth/register` | 🌐 | Body: `{name, email, password, acceptTerms, phone?, preferredLocale?}`. `acceptTerms` must be `true` (otherwise `422`); the accepted `TERMS_VERSION` and the time are stored. Returns `201 AuthResponse`, or `409` if the email exists. |
| POST | `/auth/login` | 🌐 | Body: `{email, password}`. Returns `AuthResponse`. A deactivated account gets `403`. |
| POST | `/auth/logout` | 🔑 | Revokes the current token. Returns `204`. |
| POST | `/auth/logout-all` | 🔑 | Revokes every session of the user. Returns `204`. |
| GET | `/users/me` | 🔑 | Returns the current `User`. |
| PATCH | `/users/me` | 🔑 | Body: `{name?, phone?, preferredLocale?}`. Returns `User`. |
| PUT | `/users/me/password` | 🔑 | Body: `{currentPassword, newPassword}`. Returns `204` and revokes all *other* sessions. |
| GET | `/users/me/export` | 🔑 | GDPR access/portability (Art. 15 and 20): a JSON file with the profile, sessions, moves with tasks, notes, reviews, claims, review reports and submitted companies. Sent with `Content-Disposition: attachment` and `Cache-Control: no-store`. |
| DELETE | `/users/me` | 🔑 | Body: `{password}`. Returns `204`. Deletes the account with its moves, tasks, notes, reviews, claims and reports. Companies the user submitted or owns stay listed, with the link to the user removed. |

**Email:** case-insensitive.

**Password policy:**
- 8 to 72 bytes long.
- At least one letter and one digit.

**`preferredLocale`** must be one of `en`, `nl`, `pt`, `es`, `de`, `fr`.

```jsonc
// AuthResponse
{
  "user": { "id": "…", "name": "Jane", "email": "jane@example.com", "role": "user",
            "phone": null, "preferredLocale": "en", "createdAt": "…" },
  "token": "q3V…",            // returned once; store it securely
  "expiresAt": "2027-01-20T10:00:00Z"
}
```

## Neighborhoods

Neighborhoods are the **wijken** (districts) of every Dutch municipality, imported from the CBS dataset *Kerncijfers wijken en buurten* through the PDOK OGC API (CC BY 4.0). They are read-only through the API; see [Data imports](#data-imports).

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/neighborhoods` | 🌐 | Paginated (default `per=12`, max 50). Filters are described below. |
| GET | `/neighborhoods/municipalities` | 🌐 | A sorted list of distinct municipalities. |
| GET | `/neighborhoods/nearby?lat=&lon=&radius=3&excludeID=` | 🌐 | Districts within `radius` km (0.1 to 50), closest first, at most 20. Each result includes `distanceKm`. |
| GET | `/neighborhoods/:id` | 🌐 | A single district. |
| PATCH | `/neighborhoods/:id` | 🛡️ | Body: `{description}`. Editorial text only; the statistics come from CBS and cannot be edited. |

**Filters for `GET /neighborhoods`:**

| Parameter | Effect |
| --- | --- |
| `q` | Substring search on name, municipality and CBS code. `%` and `_` are matched literally. |
| `municipality` | Exact municipality. |
| `maxHomeValue` | Maximum average WOZ home value in euros. |
| `maxStationKm` | Maximum average distance to a train station in km. |
| `sort` | `name` (default), `population` (largest first), `homeValue` (lowest first) or `station` (closest first). |

**NeighborhoodResponse:** `id`, `code` (CBS code such as `WK036300`), `name`, `municipality`, `municipalityCode`, `description`, `latitude`, `longitude` (area-weighted centroid of the district polygon), and these CBS figures, each `null` when CBS does not publish it (for example for privacy reasons in small districts):

| Field | Meaning |
| --- | --- |
| `population`, `populationDensity` | Inhabitants, and inhabitants per km². |
| `averageHomeValue` | Average WOZ value in euros. |
| `rentalHomesPercentage`, `ownerOccupiedPercentage` | Share of rented and owner-occupied homes. |
| `singlePersonHouseholdsPercentage` | Share of single-person households. |
| `age15To24Percentage`, `age25To44Percentage` | Share of residents in each age band. |
| `trainStationKm`, `supermarketKm`, `generalPractitionerKm`, `primarySchoolKm`, `daycareKm` | Average road distance in km. |
| `dataYear`, `dataSource` | The CBS year and an attribution string to show next to the figures. |

The nearby search runs in two steps:
1. A bounding box narrows the candidates in SQL.
2. Exact haversine distances are computed for the remaining rows.

## Moving companies & reviews

Companies come from three sources (`source`): `osm` (imported from OpenStreetMap, ODbL), `submission` (suggested by a user) and `admin`. A listing has a `status` of `pending`, `approved` or `rejected`; only approved listings are public. A pending listing is visible only to its submitter, its owner and administrators; everyone else gets `404`.

A company becomes **verified** (`isVerified: true`) when a moderator approves a claim by one of its representatives. From then on that user is the listing's `owner` and can edit it.

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/companies?q=&city=&language=&verified=true&sort=rating\|price\|name&page=&per=` | 🌐 | Paginated approved companies. `city` matches the city or a service area. Verified companies come first, then the chosen sort. |
| GET | `/companies/mine` | 🔑 | Companies the caller owns or submitted, whatever their status. |
| GET | `/companies/:id` | 🌐 / 🔑 | Includes `averageRating`, `reviewCount`, `isVerified` and, with a token, `isMine`. |
| POST | `/companies` | 🔑 ⏱ | Suggest a company. Created as `pending` (an administrator's submission is `approved` at once). Returns `201`. |
| PUT | `/companies/:id` | 🔑 | The verified owner or an administrator edits the listing. Owners cannot change the KvK number checked during the claim. |
| DELETE | `/companies/:id` | 🛡️ | Returns `204`. |
| POST | `/companies/:id/claims` | 🔑 ⏱ | Body: `{kvkNumber, jobTitle, message?}`. Returns `201 CompanyClaim`, or `409` when the listing already has an owner or you already claimed it. |
| GET | `/companies/:id/reviews` | 🌐 / 🔑 | Paginated, hidden reviews excluded. With a token, your own review is flagged with `isMine: true`. Authors are shown by first name only. |
| PUT | `/companies/:id/reviews/mine` | 🔑 | Body: `{rating: 1–5, comment?}`. Creates or replaces your review. The company's owner gets `403`. |
| DELETE | `/companies/:id/reviews/mine` | 🔑 | Returns `204`. |
| POST | `/companies/:id/reviews/:reviewID/reports` | 🔑 ⏱ | Body: `{reason, details?}`. `reason` is one of `fake`, `offensive`, `spam`, `conflict_of_interest`, `personal_data`, `other`. Returns `201`; `422` for your own review, `409` if you already reported it. |

⏱ = covered by the submission rate limit (`SUBMISSION_RATE_LIMIT` per hour per IP).

**Company input:** `name` is required. `website` must be an `http(s)` URL. `kvkNumber` is optional and must be 8 digits (spaces, dots and dashes are removed). `postcode`, `city`, `address`, `email`, `phone`, `description`, `serviceAreas[]`, `services[]`, `languages[]` and `startingPrice` are optional.

**Reviews and transparency** (EU Omnibus Directive):
- Each user can review a company once, enforced by a unique constraint.
- `isVerifiedMove` is `true` when the author has a *completed* move in the planner linked to that company. It is recomputed whenever the review is saved.
- Hidden reviews (after a moderator acts on a report) are excluded from the list and from the rating.
- A company's average rating and review count are recalculated in the same database transaction as the review change.

## Move planner

Every planner endpoint is 🔑 and only reaches the caller's own data. Someone else's move answers **404**, so IDs cannot be probed.

| Method | Path | Description |
| --- | --- | --- |
| GET | `/dashboard` | Returns move, task and note counts, overdue tasks, the next move and the 6 upcoming tasks. |
| GET | `/moves` | Your moves, sorted by date, with `taskCount`, `completedTaskCount` and `progress` (0 to 1). |
| POST | `/moves` | Creates a move. Returns `201 MoveDetail`. Body described below. |
| GET | `/moves/:id` | Returns `MoveDetail`: `{move, tasks, company?, neighborhood?}`. |
| PUT | `/moves/:id` | Full update. Same body as POST; `generateChecklist` is ignored. |
| DELETE | `/moves/:id` | Returns `204`. Also deletes the move's tasks and notes. |
| GET | `/moves/:id/tasks` | Open tasks first, then by due date. |
| POST | `/moves/:id/tasks` | Body: `{title, description?, category?, priority?, dueDate?, isCompleted?}`. |
| PUT | `/moves/:id/tasks/:taskID` | Full update of a task. |
| PATCH | `/moves/:id/tasks/:taskID/completion` | Body: `{isCompleted}`. Keeps `completedAt` in sync. |
| DELETE | `/moves/:id/tasks/:taskID` | Returns `204`. |

**Body of `POST /moves`:**

| Field | Notes |
| --- | --- |
| `title` | Required. |
| `moveDate` | Required. |
| `fromLocation`, `toLocation` | Required. |
| `status` | Optional. |
| `budget` | Optional. |
| `companyID`, `neighborhoodID` | Optional. Must reference an existing company or neighborhood, otherwise `422`. |
| `generateChecklist` | Optional, defaults to `true`. Pre-fills the move with a 12-step Dutch relocation checklist, including the gemeente registration and the deposit. Each task's due date is set relative to `moveDate`. |

**Allowed values:**

| Field | Values |
| --- | --- |
| `status` | `planning`, `in_progress`, `completed`, `cancelled` |
| `priority` | `low`, `medium`, `high` |
| `category` (tasks) | `administration`, `housing`, `packing`, `utilities`, `transport`, `finance`, `other` |

## Notes

All note endpoints are 🔑.

| Method | Path | Description |
| --- | --- | --- |
| GET | `/notes?category=&moveID=&q=` | Pinned notes first, then the most recently updated. |
| POST | `/notes` | Body: `{title, content, category?, isPinned?, moveID?}`. `moveID` must be one of your moves, otherwise `422`. |
| GET / PUT / DELETE | `/notes/:id` | Read, update or delete a note. |

Note `category` is one of `general`, `task`, `reminder`, `checklist`.

## Administration

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/admin/users?q=&page=&per=` | 🛡️ | Paginated list of users, with `isActive` and `lastLoginAt`. |
| PATCH | `/admin/users/:id` | 🛡️ | Body: `{role?, isActive?}`. Deactivating a user revokes their sessions immediately. Admins cannot demote or deactivate themselves. |

| GET | `/admin/companies?status=pending` | 🛡️ | Listings by status (default `pending`). |
| PATCH | `/admin/companies/:id` | 🛡️ | Body: `{status}`: `approved`, `rejected` or `pending`. |
| GET | `/admin/claims?status=pending` | 🛡️ | Claims by status, with the claimant's name and email. |
| PATCH | `/admin/claims/:id` | 🛡️ | Body: `{status: "approved" \| "rejected"}`. Approving makes the claimant the owner, marks the company verified, stores the KvK number, approves a pending listing and rejects the other open claims for it, all in one transaction. |
| GET | `/admin/review-reports?status=open` | 🛡️ | Reports by status (`open`, `dismissed`, `actioned`), with the review text. |
| PATCH | `/admin/review-reports/:id` | 🛡️ | Body: `{action: "dismiss" \| "hide_review"}`. Hiding a review closes all its open reports and refreshes the company rating. |

Moderation decisions are written to the log at `notice` level with the administrator's ID. Before approving a claim, check the KvK number in the [KvK Handelsregister](https://www.kvk.nl/zoeken/).

To bootstrap the first administrator, set `ADMIN_EMAIL` and `ADMIN_PASSWORD`. On boot, that account is created, or promoted to admin if it already exists.

## Data imports

The database starts empty: there is no demo data. Both imports are idempotent upserts and can be re-run at any time.

| Command | Source | Notes |
| --- | --- | --- |
| `swift run App import-neighborhoods [--year 2024] [--prune] [--dry-run]` | PDOK OGC API, CBS *wijken en buurten* | About 3,300 districts; takes a few minutes. Water-only districts and districts without inhabitants are skipped. `--prune` deletes districts that are no longer in the dataset. Refresh once a year when CBS publishes a new edition. |
| `swift run App import-companies --file data/osm/movers.geojson [--dry-run]` | OpenStreetMap `office=moving_company` | Build the file with `scripts/export-osm-movers.sh` (Geofabrik extract + osmium). Overpass JSON is accepted too. New companies are published as `approved`; listings with an owner are never overwritten. |

With Docker: `docker compose run --rm import-neighborhoods` and `docker compose run --rm import-companies`.

**Attribution is required** wherever the data is shown: "CBS (CC BY 4.0)" for the statistics and "© OpenStreetMap contributors" (ODbL) for maps and imported companies. The web client does this on every page that shows the data and on `/legal/attributions`.

## Example session

```bash
API=http://localhost:8081/api/v1

TOKEN=$(curl -s -X POST $API/auth/register -H 'Content-Type: application/json' \
  -d '{"name":"Jane Doe","email":"jane@example.com","password":"Password123","acceptTerms":true}' | jq -r .token)

curl -s -X POST $API/moves -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"title":"To Utrecht","moveDate":"2027-02-01T12:00:00Z","fromLocation":"Amsterdam","toLocation":"Utrecht"}' | jq '.tasks | length'
# → 12

curl -s "$API/neighborhoods/nearby?lat=52.09&lon=5.12&radius=10" | jq '.[].name'
```

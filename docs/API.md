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

- **Rate limits:** about 300 requests per minute per IP for the whole API, and 10 per minute for login, register and password change.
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
| POST | `/auth/register` | 🌐 | Body: `{name, email, password, phone?, preferredLocale?}`. Returns `201 AuthResponse`, or `409` if the email exists. |
| POST | `/auth/login` | 🌐 | Body: `{email, password}`. Returns `AuthResponse`. A deactivated account gets `403`. |
| POST | `/auth/logout` | 🔑 | Revokes the current token. Returns `204`. |
| POST | `/auth/logout-all` | 🔑 | Revokes every session of the user. Returns `204`. |
| GET | `/users/me` | 🔑 | Returns the current `User`. |
| PATCH | `/users/me` | 🔑 | Body: `{name?, phone?, preferredLocale?}`. Returns `User`. |
| PUT | `/users/me/password` | 🔑 | Body: `{currentPassword, newPassword}`. Returns `204` and revokes all *other* sessions. |
| DELETE | `/users/me` | 🔑 | Body: `{password}`. Returns `204`. Deletes the account with its moves, tasks, notes and reviews. |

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

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/neighborhoods` | 🌐 | Paginated (default `per=12`, max 50). Filters are described below. |
| GET | `/neighborhoods/cities` | 🌐 | A sorted list of distinct cities. |
| GET | `/neighborhoods/top-rated?limit=6` | 🌐 | The best-rated neighborhoods. `limit` is 1 to 50. |
| GET | `/neighborhoods/nearby?lat=&lon=&radius=5&excludeID=` | 🌐 | Neighborhoods within `radius` km (0.1 to 200), closest first, at most 20. Each result includes `distanceKm`. |
| GET | `/neighborhoods/:id` | 🌐 | A single neighborhood. |
| POST | `/neighborhoods` | 🛡️ | Creates a neighborhood. Returns `201`, or `409` on a duplicate name+city. |
| PUT | `/neighborhoods/:id` | 🛡️ | Full replacement. |
| DELETE | `/neighborhoods/:id` | 🛡️ | Returns `204`. Moves that point to it keep existing, with `neighborhoodID = null`. |

**Filters for `GET /neighborhoods`:**

| Parameter | Effect |
| --- | --- |
| `q` | Substring search on name and city. `%` and `_` are matched literally. |
| `city` | Exact city. |
| `maxRent` | Maximum average rent. |
| `minRating` | Minimum student rating. |
| `sort` | `rating` (default), `rent` or `name`. |

The nearby search runs in two steps:
1. A bounding box narrows the candidates in SQL.
2. Exact haversine distances are computed for the remaining rows.

**Neighborhood input:**

| Field | Rules |
| --- | --- |
| `name`, `city` | Required. |
| `description` | Optional. |
| `latitude` | Required, from -90 to 90. |
| `longitude` | Required, from -180 to 180. |
| `studentRating`, `safetyRating` | 0 to 5. |
| `transportScore` | Integer, 0 to 5. |
| `averageRent` | At least 0. |
| `universityDistance` | At least 0. |
| `amenities[]`, `tags[]` | Trimmed and de-duplicated, at most 30 entries. |

## Moving companies & reviews

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| GET | `/companies?q=&city=&language=&sort=rating\|price\|name` | 🌐 | Every company that matches the filters. |
| GET | `/companies/:id` | 🌐 | Includes `averageRating` and `reviewCount`. |
| GET | `/companies/:id/reviews` | 🌐 / 🔑 | Paginated. With a token, your own review is flagged with `isMine: true`. Authors are shown by first name only. |
| PUT | `/companies/:id/reviews/mine` | 🔑 | Body: `{rating: 1–5, comment?}`. Creates your review, or replaces it if you already wrote one. |
| DELETE | `/companies/:id/reviews/mine` | 🔑 | Returns `204`. |
| POST / PUT / DELETE | `/companies[/:id]` | 🛡️ | Catalogue management. `website` must be an `http(s)` URL. |

Each user can review a company once, enforced by a unique constraint. A company's average rating and review count are recalculated in the same database transaction as the review change.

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

To bootstrap the first administrator, set `ADMIN_EMAIL` and `ADMIN_PASSWORD`. On boot, that account is created, or promoted to admin if it already exists.

## Example session

```bash
API=http://localhost:8081/api/v1

TOKEN=$(curl -s -X POST $API/auth/register -H 'Content-Type: application/json' \
  -d '{"name":"Jane Doe","email":"jane@example.com","password":"Password123"}' | jq -r .token)

curl -s -X POST $API/moves -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"title":"To Utrecht","moveDate":"2027-02-01T12:00:00Z","fromLocation":"Amsterdam","toLocation":"Utrecht"}' | jq '.tasks | length'
# → 12

curl -s "$API/neighborhoods/nearby?lat=52.09&lon=5.12&radius=10" | jq '.[].name'
```

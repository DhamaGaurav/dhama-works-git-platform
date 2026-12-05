# Dhama Works backend

A small, read-only JSON API for the phone app. It reads repo summaries from GitHub, so the token stays on the server instead of the phone. No dependencies; Node 18+.

## Run

```bash
cd backend
GITHUB_TOKEN=<token> REPOS=dhamagaurav/paisafetch,dhamagaurav/gloss node server.js
```

The token needs read access to Contents and Pull requests on those repos (a fine-grained token works).

- `HOST` defaults to `127.0.0.1`. Set `HOST=0.0.0.0` so the phone on the same Wi-Fi can reach it.
- `PORT` defaults to `8787`.

## Endpoints

- `GET /api/health` → `{ "ok": true, "tracked": 3 }`
- `GET /api/repos` → one summary per tracked repo:

```json
{ "id": "dhamagaurav-gloss", "name": "dhamagaurav/gloss", "visibility": "private",
  "pushed": "5 hours ago", "openPrs": 1, "branches": 2, "needsReview": 0 }
```

`needsReview` counts open pull requests that have a reviewer requested. The lists read only the first page (up to 100 branches and 100 open pull requests).

## Test

```bash
npm test
```

Tests use a fake GitHub, so they need no token or network.

# AGENTS.md

## Cursor Cloud specific instructions

### What this is
Single product: **ShoeStore** — a Django 4.2 + Django REST Framework JSON API for a
sneaker e-commerce store (apps: `store`, `users`; project package: `shoestore`).
The storefront frontend is a separate repo; this repo only serves the JSON API plus an
HTML landing page at `/`. Key routes: `/` (docs landing), `/admin/`, `/api/products/`,
`/api/categories/`, `/api/orders/`, `/api/users/register/`, `/api/users/login/`,
`/api/token/`. See `shoestore/urls.py`, `store/urls.py`, `users/urls.py`.

### Python / commands
- Use `python3` (there is no `python` on PATH). Console scripts (`flake8`, `gunicorn`,
  etc.) install to `~/.local/bin` which is not on PATH — invoke via `python3 -m <tool>`.
- Run dev server: `python3 manage.py runserver 0.0.0.0:8000`.
- Lint: `python3 -m flake8 store users shoestore` (repo has ~225 pre-existing PEP8
  warnings; there is no flake8 config so this is informational).
- Tests: `python3 manage.py test`. `store/tests.py` / `users/tests.py` are empty stubs,
  so 0 tests run. `pytest`/`pytest-django` are installed but there is no pytest config
  (no `DJANGO_SETTINGS_MODULE`), so plain `pytest` will not work without adding config.

### Database (the main gotcha)
- `shoestore/settings.py` is hardcoded to **PostgreSQL** and force-sets
  `OPTIONS={'sslmode': 'require'}` with no SQLite fallback. A non-SSL Postgres will be
  rejected, and the committed `db.sqlite3` is unused.
- A **local PostgreSQL 16** cluster is provisioned in the VM snapshot with SSL enabled
  (Debian snakeoil cert), DB/user `shoestore` / `shoestore`. It is NOT auto-started on
  boot — start it each session with: `sudo pg_ctlcluster 16 main start`
  (check with `sudo pg_lsclusters`).
- Connection is provided via `DATABASE_URL` in `/workspace/.env` (gitignored, loaded by
  `load_dotenv()` in settings):
  `postgresql://shoestore:shoestore@127.0.0.1:5432/shoestore?sslmode=require`.
  If `.env` is missing, recreate it with that line. To recreate the DB from scratch:
  `sudo -u postgres psql -c "CREATE USER shoestore WITH PASSWORD 'shoestore' CREATEDB;"`
  then `... CREATE DATABASE shoestore OWNER shoestore;`.
- Apply schema with `python3 manage.py migrate` (not part of the startup update script).

### Seeding (broken — do not rely on)
The seed helpers are stale vs. the current models and will error:
`populate_db` and `populate_sneakers` reference removed fields (`sku`/`brand`/`category`),
and `loaddata initial_data` fails on a not-null `updated_at`. To get demo data, create
records via the API (authenticated POST to `/api/categories/`, `/api/products/`) or the
Django shell instead.

### Auth note
DRF default permission is `IsAuthenticatedOrReadOnly`. Reads are public; writes need a
JWT: register at `/api/users/register/` (needs `password`+`password2`), get a token at
`/api/users/login/`, then send `Authorization: Bearer <access>`.

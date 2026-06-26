# DevOps — Automated Development Workflow

This document describes the automated CI/CD pipeline for the **Shoe Store** platform across two repositories.

| Repository | Purpose | URL |
|------------|---------|-----|
| `SeyiAyo/shoestore` | Django REST API (Docker) | https://github.com/SeyiAyo/shoestore |
| `SeyiAyo/shoestore-mobile` | Flutter mobile app | Run `./scripts/bootstrap-mobile-repo.sh` (see below) |

---

## Development flow

```mermaid
flowchart LR
  A[Feature branch] --> B[Open PR]
  B --> C[CI checks]
  C --> D{Checks pass?}
  D -->|No| E[Fix & push]
  E --> C
  D -->|Yes| F[Code review]
  F --> G{Approved?}
  G -->|No| E
  G -->|Yes| H[Auto-merge to main]
  H --> I[Deploy workflow]
```

1. Create a branch: `cursor/<description>-5347`
2. Push and open a pull request targeting `main`
3. **CI** runs lint, tests, and Docker smoke checks
4. Request or receive a **code review** (CODEOWNERS applies)
5. On **approval + green CI**, the **Auto Merge** workflow squash-merges the PR and deletes the branch
6. **Deploy** workflow runs on `main` (wire to your host/registry)

Optional: add the `automerge` label to a PR to merge once CI passes, even before a formal approval (if branch protection allows).

---

## Backend CI (`SeyiAyo/shoestore`)

| Workflow | Trigger | What it does |
|----------|---------|--------------|
| `ci.yml` | PR + push to `main` | flake8 critical errors, pytest (SQLite), Docker Compose smoke |
| `automerge.yml` | Review / check events | Squash-merge approved PRs |
| `deploy.yml` | Push to `main` | Build production Docker image (placeholder deploy) |
| `dependabot-automerge.yml` | Dependabot PRs | Auto-merge dependency updates |

### Local parity

```bash
# Unit tests (same as CI)
export DJANGO_TEST=true DJANGO_SECRET_KEY=local-dev
pip install -r requirements.txt -r requirements-dev.txt
python manage.py migrate --noinput
pytest

# Full stack
docker compose up --build
curl http://localhost:8000/api/v1/health/
```

---

## Frontend CI (`SeyiAyo/shoestore-mobile`)

| Workflow | Trigger | What it does |
|----------|---------|--------------|
| `ci.yml` | PR + push to `main` | `flutter analyze`, `flutter test` |
| `automerge.yml` | Review / check events | Squash-merge approved PRs |
| `build.yml` | Push to `main` | Build Android APK (artifact) |

---

## One-time GitHub setup (required)

Run these once per repository (Settings → or via `gh` CLI):

### 1. Branch protection on `main`

- Require pull request before merging
- Require 1 approval
- Require status checks: **Lint & test** (and **Docker build & smoke** for backend)
- Require branches to be up to date
- Allow auto-merge
- Allow GitHub Actions to create and approve pull requests (Settings → Actions → General)

```bash
# Backend example (adjust check names to match workflow job names)
gh api repos/SeyiAyo/shoestore/branches/main/protection \
  --method PUT \
  --field required_status_checks[strict]=true \
  --field required_status_checks[checks][][context]='Lint & test' \
  --field required_status_checks[checks][][context]='Docker build & smoke' \
  --field enforce_admins=false \
  --field required_pull_request_reviews[required_approving_review_count]=1 \
  --field allow_auto_merge=true \
  --field required_linear_history=true
```

### 2. Repository secrets (when deploying)

| Secret | Repo | Purpose |
|--------|------|---------|
| `DOCKER_REGISTRY_TOKEN` | shoestore | Push API image |
| `STRIPE_SECRET_KEY` | shoestore | Payments |
| `STRIPE_WEBHOOK_SECRET` | shoestore | Stripe webhooks |
| `API_BASE_URL` | shoestore-mobile | Prod API URL for builds |

### 3. Cross-repo coordination

- Backend API changes ship first; mobile points to `/api/v1/`
- Tag backend releases (`v1.0.0`) for mobile to pin against in staging
- Use GitHub Issues with labels `backend` / `mobile` / `blocked` for cross-repo work

---

## Cursor / Cloud Agent branch naming

All agent branches use: `cursor/<descriptive-name>-5347`

This keeps automated PRs consistent and easy to filter.

---

## Troubleshooting auto-merge

| Symptom | Fix |
|---------|-----|
| PR not merging after approval | Confirm all required CI checks are green |
| Auto-merge disabled | Enable in repo Settings → General → Allow auto-merge |
| Workflow cannot merge | Enable "Allow GitHub Actions to create and approve pull requests" |
| Fork PRs | Auto-merge is disabled for forks (`MERGE_FORKS: false`) |

# DevOps — shoestore-mobile

Automated workflow mirrors the backend repo ([SeyiAyo/shoestore](https://github.com/SeyiAyo/shoestore)).

## Flow

1. Branch from `main`: `cursor/<feature>-5347`
2. Open PR → CI runs analyze + test
3. Code review approval → auto-merge to `main`
4. `main` push builds Android APK artifact

## Required GitHub settings

- Branch protection on `main`: 1 approval, required check **Analyze & test**
- Allow auto-merge
- Allow GitHub Actions to create/approve PRs

## Secrets & variables

| Name | Type | Purpose |
|------|------|---------|
| `API_BASE_URL` | Repository variable | Production API for release builds |

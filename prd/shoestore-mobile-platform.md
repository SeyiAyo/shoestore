# Shoe Store Mobile Platform — Product Requirements Document

**Version:** 1.0  
**Status:** Draft  
**Last updated:** 2026-06-26  
**Scope:** Flutter mobile app (iOS & Android) + Dockerized Django REST API backend  
**Repositories:** `SeyiAyo/shoestore` (backend) · `SeyiAyo/shoestore-mobile` (Flutter)

---

## 1. Executive Summary

This PRD defines the full product and technical requirements for transforming the existing **Shoe Store** Django REST API into a production-ready backend (containerized with Docker) and building a **Flutter** mobile application that serves as the primary customer-facing storefront.

The backend today is a partially complete JWT-authenticated REST API deployed on Vercel with Supabase PostgreSQL. It exposes basic CRUD for products, categories, orders, and user profiles, but lacks a shopping cart, checkout flow, payment integration, and several mobile-critical API features. The Flutter app will consume a consolidated, secure API contract defined in this document.

---

## 2. Problem Statement

### Current state

| Area | Status |
|------|--------|
| Backend | Django 4.2 + DRF + JWT; API-first (no storefront UI) |
| Deployment | Vercel serverless + Supabase PostgreSQL |
| Mobile client | None |
| Cart / checkout | Not implemented |
| Payments | Not implemented |
| Product sizes | Model exists; not exposed in active API |
| Product–category link | Removed in migration 0005; categories orphaned |
| Order security | Active `OrderViewSet` returns all orders; no user scoping |
| Media storage | Ephemeral `/tmp/media` on serverless; uploads don't persist |
| Docker | Not configured |

### Problems to solve

1. **No mobile shopping experience** — customers cannot browse, cart, and purchase sneakers on iOS/Android.
2. **Incomplete API** — existing endpoints are insufficient and contain bugs (e.g., profile URL at `/api/api/profile/`).
3. **No portable deployment** — Vercel serverless is unsuitable for persistent media, long-running processes, and local/dev parity; Docker is required.
4. **E-commerce gaps** — no cart, atomic checkout, stock validation, or payment processing.
5. **Code drift** — richer logic exists in unused files (`store/views.py`, `store/serializers.py`) while minimal serializers are wired to URLs.

### Goals

| Goal | Success metric |
|------|----------------|
| Launch a Flutter mobile storefront | App published to TestFlight + Google Play Internal Testing |
| Containerize backend for reproducible deploys | `docker compose up` runs full stack locally |
| Complete core e-commerce loop | Browse → cart → checkout → pay → track order |
| Secure, mobile-friendly API | 100% of authenticated endpoints scoped to requesting user |
| Persistent media | Product and profile images served via CDN/object storage |

### Non-goals (v1)

- Web storefront (React/Vue)
- Admin mobile app (Django admin remains web-only)
- Multi-vendor / marketplace features
- Push notifications (deferred to v1.1)
- Social login (Google/Apple) — v1 uses email/username + password only
- Offline-first / full offline catalog sync

---

## 3. User Personas

### Primary: Mobile Shopper (Alex)
- Age 18–35, buys sneakers on phone
- Expects fast browse, size selection, secure checkout
- May browse as guest; creates account at checkout

### Secondary: Returning Customer (Jordan)
- Has order history and saved shipping profile
- Expects order tracking and easy re-order

### Internal: Store Admin (via Django Admin)
- Manages catalog, inventory, and order statuses via existing admin (enhanced in backend work)

---

## 4. User Stories & Acceptance Criteria

### Epic A — Authentication & Account

#### A1 — Register
**As a** new user, **I want to** create an account **so that** I can save orders and profile info.

| # | Acceptance criteria |
|---|---------------------|
| A1.1 | User can register with username, email, password, first name, last name |
| A1.2 | Password must meet Django validators; confirmation field must match |
| A1.3 | On success, user receives JWT access + refresh tokens |
| A1.4 | A `Profile` record is auto-created (via existing signal in `store/signals.py`) |
| A1.5 | Duplicate username/email returns 400 with field-level errors |

**API:** `POST /api/v1/auth/register/`

#### A2 — Login
**As a** registered user, **I want to** log in **so that** I can access my account.

| # | Acceptance criteria |
|---|---------------------|
| A2.1 | User submits username + password; receives access + refresh tokens |
| A2.2 | Invalid credentials return 401 |
| A2.3 | Access token expires in 1 day; refresh in 7 days (existing JWT config) |
| A2.4 | Flutter stores tokens securely (flutter_secure_storage) |

**API:** `POST /api/v1/auth/login/`

#### A3 — Token refresh
**As a** logged-in user, **I want** my session extended **so that** I don't re-login daily.

| # | Acceptance criteria |
|---|---------------------|
| A3.1 | Valid refresh token returns new access token |
| A3.2 | Expired refresh token returns 401; app redirects to login |

**API:** `POST /api/v1/auth/refresh/`

#### A4 — Profile management
**As a** user, **I want to** view and edit my profile **so that** checkout is faster.

| # | Acceptance criteria |
|---|---------------------|
| A4.1 | Single unified profile endpoint returns user fields + shipping profile |
| A4.2 | User can update phone, address, city, state, country, zip, profile picture |
| A4.3 | Profile picture upload returns persistent CDN URL |
| A4.4 | Unauthenticated requests return 401 |

**API:** `GET/PATCH /api/v1/me/`

---

### Epic B — Product Catalog

#### B1 — Browse products
**As a** shopper, **I want to** browse sneakers **so that** I can find items to buy.

| # | Acceptance criteria |
|---|---------------------|
| B1.1 | Product list is paginated (12 per page, matching current DRF config) |
| B1.2 | Each product shows name, price, image URL, rating, review count |
| B1.3 | Products can be filtered by category, price range, gender, min rating |
| B1.4 | Products can be searched by name/description |
| B1.5 | Empty results show appropriate empty state in Flutter |
| B1.6 | Images load from CDN with placeholder on failure |

**API:** `GET /api/v1/products/?category=&min_price=&max_price=&gender=&min_rating=&search=&page=`

#### B2 — Product detail
**As a** shopper, **I want to** view product details and available sizes **so that** I can choose the right size.

| # | Acceptance criteria |
|---|---------------------|
| B2.1 | Detail includes full description, price, rating, images |
| B2.2 | Nested `sizes` array with id, size label, gender, available quantity |
| B2.3 | Out-of-stock sizes are shown disabled in UI |
| B2.4 | Category name/id included on product |

**API:** `GET /api/v1/products/{id}/`

#### B3 — Browse categories
**As a** shopper, **I want to** filter by category **so that** I can narrow my search.

| # | Acceptance criteria |
|---|---------------------|
| B3.1 | Category list returns id, name, description, product count |
| B3.2 | Tapping category filters product list |

**API:** `GET /api/v1/categories/`

---

### Epic C — Shopping Cart

#### C1 — Guest cart
**As a** guest, **I want to** add items to a cart **so that** I can shop before registering.

| # | Acceptance criteria |
|---|---------------------|
| C1.1 | Cart persists locally on device (Hive/shared_preferences) for guests |
| C1.2 | Cart stores product id, size id, quantity, snapshot price |
| C1.3 | Cart badge shows item count on tab bar |

#### C2 — Authenticated cart
**As a** logged-in user, **I want** my cart synced to the server **so that** it persists across devices.

| # | Acceptance criteria |
|---|---------------------|
| C2.1 | Server cart CRUD: list, add item, update quantity, remove item, clear |
| C2.2 | Adding item validates size belongs to product and quantity ≤ available stock |
| C2.3 | On login, local guest cart merges with server cart (server wins on conflict) |
| C2.4 | Cart total computed server-side |

**API:**
- `GET /api/v1/cart/`
- `POST /api/v1/cart/items/`
- `PATCH /api/v1/cart/items/{id}/`
- `DELETE /api/v1/cart/items/{id}/`
- `DELETE /api/v1/cart/`

#### C3 — Cart UI
**As a** shopper, **I want to** review my cart **so that** I can edit before checkout.

| # | Acceptance criteria |
|---|---------------------|
| C3.1 | Cart screen shows product image, name, size, unit price, quantity stepper |
| C3.2 | Swipe-to-delete or explicit remove button |
| C3.3 | Subtotal displayed; empty cart shows empty state with CTA to shop |

---

### Epic D — Checkout & Payment

#### D1 — Checkout
**As a** shopper, **I want to** complete checkout **so that** my order is placed.

| # | Acceptance criteria |
|---|---------------------|
| D1.1 | Checkout requires authentication (prompt login/register if guest) |
| D1.2 | Shipping address pre-filled from profile; editable |
| D1.3 | Order summary shows line items, quantities, sizes, total |
| D1.4 | Submit creates order + order items atomically in one transaction |
| D1.5 | Stock decremented on `Size.quantity` (source of truth) |
| D1.6 | Cart cleared on successful order |
| D1.7 | Insufficient stock returns 409 with item details |

**API:** `POST /api/v1/checkout/`

**Request body:**
```json
{
  "shipping_address": "123 Main St",
  "city": "Portland",
  "state": "OR",
  "country": "US",
  "zip_code": "97201",
  "payment_method_id": "pm_xxx"
}
```

#### D2 — Payment (Stripe)
**As a** shopper, **I want to** pay securely **so that** my purchase is confirmed.

| # | Acceptance criteria |
|---|---------------------|
| D2.1 | Stripe Payment Intents used for card payments |
| D2.2 | Flutter uses `flutter_stripe` for native payment sheet (iOS/Android) |
| D2.3 | Backend creates PaymentIntent before checkout; confirms on success |
| D2.4 | Failed payment does not create order or decrement stock |
| D2.5 | Order status set to `Confirmed` on payment success, `Pending` otherwise |

**API:**
- `POST /api/v1/payments/intent/` — returns `client_secret`
- Webhook: `POST /api/v1/payments/webhook/` — Stripe events

---

### Epic E — Orders

#### E1 — Order history
**As a** customer, **I want to** see my past orders **so that** I can track purchases.

| # | Acceptance criteria |
|---|---------------------|
| E1.1 | List returns only the authenticated user's orders |
| E1.2 | Each order shows id, date, status, total, item count |
| E1.3 | Status displayed with human-readable label (Pending, Confirmed, Shipped, Delivered, Cancelled) |

**API:** `GET /api/v1/orders/`

#### E2 — Order detail
**As a** customer, **I want to** view order details **so that** I know what I bought.

| # | Acceptance criteria |
|---|---------------------|
| E2.1 | Detail includes nested items: product name, size, quantity, price |
| E2.2 | Shipping address and status timeline shown |
| E2.3 | User cannot view another user's order (404) |

**API:** `GET /api/v1/orders/{id}/`

#### E3 — Cancel order
**As a** customer, **I want to** cancel a pending order **so that** I'm not charged for unwanted items.

| # | Acceptance criteria |
|---|---------------------|
| E3.1 | Only `Pending` orders can be cancelled by user |
| E3.2 | Cancellation restores stock to size quantities |
| E3.3 | Status changes to `Cancelled` |

**API:** `POST /api/v1/orders/{id}/cancel/`

---

## 5. Technical Context — Existing Codebase

### Repository structure

```
/workspace/
├── shoestore/          # Django project (settings, urls, wsgi)
├── store/              # Core domain: Product, Size, Order, Profile, Category
├── users/              # Auth: register, login, user detail
├── requirements.txt    # Django 4.2.7, DRF, JWT, psycopg2, gunicorn
└── vercel.json         # Current serverless deployment (to be supplemented by Docker)
```

### Existing models (`store/models.py`)

| Model | Key fields |
|-------|------------|
| `Category` | name, description |
| `Product` | name, description, price, stock, image, rating, review_count |
| `Size` | product FK, size (US prefix), gender (M/W/U), quantity |
| `Order` | user FK, status (P/C/S/D/X), shipping_address, total_amount |
| `OrderItem` | order, product, size, quantity, price |
| `Profile` | user OneToOne, phone, address, city, state, country, zip, profile_picture |

### Existing API (to be migrated to `/api/v1/`)

| Endpoint | Notes |
|----------|-------|
| `POST /api/users/register/` | Works; consolidate under v1 |
| `POST /api/users/login/` | JWT obtain pair |
| `POST /api/users/login/refresh/` | Token refresh |
| `GET/PUT /api/users/profile/` | User model fields only |
| `GET/PUT /api/api/profile/` | **Bug:** double `api/` prefix — fix to `/api/v1/me/` |
| `GET/POST /  /api/products/` | Minimal serializer; no sizes, no filters |
| `GET/POST /api/categories/` | Orphaned from products |
| `GET/POST /api/orders/` | **Security issue:** no user scoping |

### Dead code to wire or remove

- `store/views.py` — filtering, `add_item`, `rate_product`, user-scoped orders
- `store/serializers.py` — nested sizes, order items, image URLs

**Decision:** Refactor and wire enriched logic into v1 API; delete dead duplicates after migration.

---

## 6. Backend Requirements

### 6.1 API versioning

- All new mobile endpoints under `/api/v1/`
- Legacy `/api/` endpoints deprecated; remove after Flutter app ships
- OpenAPI schema at `/api/v1/schema/` (drf-spectacular)

### 6.2 New models

#### Cart

```python
class Cart(models.Model):
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='cart')
    updated_at = models.DateTimeField(auto_now=True)

class CartItem(models.Model):
    cart = models.ForeignKey(Cart, on_delete=models.CASCADE, related_name='items')
    product = models.ForeignKey(Product, on_delete=models.CASCADE)
    size = models.ForeignKey(Size, on_delete=models.CASCADE)
    quantity = models.PositiveIntegerField(default=1)

    class Meta:
        unique_together = ['cart', 'product', 'size']
```

#### Product schema fix

- Re-add `category = models.ForeignKey(Category, null=True, on_delete=models.SET_NULL, related_name='products')`
- Deprecate `Product.stock` in favor of `Size.quantity` as inventory source of truth

#### Payment

```python
class Payment(models.Model):
    order = models.OneToOneField(Order, on_delete=models.CASCADE)
    stripe_payment_intent_id = models.CharField(max_length=255, unique=True)
    amount = models.DecimalField(max_digits=10, decimal_places=2)
    status = models.CharField(max_length=20)  # pending, succeeded, failed
    created_at = models.DateTimeField(auto_now_add=True)
```

### 6.3 Backend fixes (pre-requisite)

| Issue | Fix |
|-------|-----|
| Order user scoping | Filter queryset by `request.user`; set user in `perform_create` |
| Profile URL bug | Single endpoint at `/api/v1/me/` |
| Duplicate auth routes | Consolidate to `/api/v1/auth/*` |
| JWT blacklist | Add `rest_framework_simplejwt.token_blacklist` or remove `BLACKLIST_AFTER_ROTATION` |
| MEDIA_ROOT missing | Configure for Docker volume + S3/Supabase Storage in production |
| Category–Product link | Migration to restore FK |

### 6.4 Media storage

| Environment | Storage |
|-------------|---------|
| Local (Docker) | Volume mount at `/app/media` |
| Production | Supabase Storage or AWS S3; `DEFAULT_FILE_STORAGE` via django-storages |
| API response | Absolute CDN URLs in serializers |

### 6.5 Docker architecture

#### Services (`docker-compose.yml`)

| Service | Image / build | Purpose |
|---------|---------------|---------|
| `db` | `postgres:16-alpine` | PostgreSQL database |
| `api` | `Dockerfile` (Python 3.12) | Django + Gunicorn |
| `redis` | `redis:7-alpine` | Optional: cache, Celery broker (v1.1) |

#### Dockerfile (multi-stage)

```dockerfile
# Stage 1: builder
FROM python:3.12-slim AS builder
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Stage 2: runtime
FROM python:3.12-slim
WORKDIR /app
COPY --from=builder /usr/local/lib/python3.12/site-packages /usr/local/lib/python3.12/site-packages
COPY . .
ENV DJANGO_SETTINGS_MODULE=shoestore.settings
ENV DJANGO_ENV=docker
EXPOSE 8000
CMD ["gunicorn", "shoestore.wsgi:application", "--bind", "0.0.0.0:8000", "--workers", "3"]
```

#### Docker environment variables

| Variable | Description |
|----------|-------------|
| `DATABASE_URL` | `postgresql://shoestore:shoestore@db:5432/shoestore` |
| `DJANGO_SECRET_KEY` | Secret key (required in prod) |
| `DJANGO_ENV` | `docker` / `production` |
| `STRIPE_SECRET_KEY` | Stripe API secret |
| `STRIPE_WEBHOOK_SECRET` | Webhook signing secret |
| `AWS_S3_BUCKET` or `SUPABASE_STORAGE_BUCKET` | Media bucket |
| `ALLOWED_HOSTS` | Comma-separated hosts |
| `CORS_ALLOWED_ORIGINS` | Mobile does not need CORS; include admin tools |

#### Docker compose dev workflow

```bash
docker compose up --build
docker compose exec api python manage.py migrate
docker compose exec api python manage.py populate_sneakers  # after fixing command
```

#### Health check

- `GET /api/v1/health/` returns `{"status": "ok", "db": "connected"}`

### 6.6 Security requirements

- All write endpoints require authentication except register, login, product/category read
- Rate limiting on auth endpoints (django-ratelimit or DRF throttling)
- Stripe webhook signature verification
- No credentials in source control (remove hardcoded Supabase password from `settings.py`)
- HTTPS enforced in production
- Input validation on all serializers

### 6.7 Testing requirements

| Layer | Tool | Coverage target |
|-------|------|-----------------|
| API unit/integration | pytest-django | ≥ 80% on views/serializers |
| Checkout transaction | pytest | Stock rollback on failure |
| Docker smoke | CI script | `docker compose up` + health check |

---

## 7. Flutter Frontend Requirements

### 7.1 Tech stack

| Concern | Choice |
|---------|--------|
| Framework | Flutter 3.x (Dart 3.x) |
| State management | Riverpod 2.x |
| HTTP client | Dio + interceptors for JWT |
| Secure storage | flutter_secure_storage |
| Local cart (guest) | Hive |
| Navigation | go_router |
| Payments | flutter_stripe |
| Image caching | cached_network_image |
| Forms | flutter_form_builder |

### 7.2 Project structure

```
shoestore_mobile/
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── config/
│   │   ├── env.dart              # API base URL per flavor
│   │   └── theme.dart
│   ├── core/
│   │   ├── api/                  # Dio client, interceptors, error handling
│   │   ├── auth/                 # Token storage, auth state
│   │   └── models/               # Freezed/json_serializable models
│   ├── features/
│   │   ├── auth/                 # Login, register screens
│   │   ├── catalog/              # Home, product list, detail, categories
│   │   ├── cart/                 # Cart screen, cart provider
│   │   ├── checkout/             # Address, summary, payment
│   │   ├── orders/               # History, detail
│   │   └── profile/              # View/edit profile
│   └── shared/
│       ├── widgets/              # ProductCard, SizeSelector, EmptyState
│       └── utils/
├── test/
├── integration_test/
├── android/
├── ios/
└── pubspec.yaml
```

### 7.3 App flavors / environments

| Flavor | API base URL |
|--------|--------------|
| `dev` | `http://10.0.2.2:8000/api/v1` (Android emulator) |
| `dev` | `http://localhost:8000/api/v1` (iOS simulator) |
| `staging` | `https://api-staging.example.com/api/v1` |
| `prod` | `https://api.example.com/api/v1` |

### 7.4 Screen inventory

| Screen | Route | Auth required |
|--------|-------|---------------|
| Splash | `/` | No |
| Login | `/login` | No |
| Register | `/register` | No |
| Home / Catalog | `/home` | No |
| Category products | `/categories/:id` | No |
| Product detail | `/products/:id` | No |
| Cart | `/cart` | No (guest); sync on login |
| Checkout | `/checkout` | Yes |
| Payment | `/checkout/payment` | Yes |
| Order confirmation | `/orders/:id/confirmation` | Yes |
| Order history | `/orders` | Yes |
| Order detail | `/orders/:id` | Yes |
| Profile | `/profile` | Yes |
| Edit profile | `/profile/edit` | Yes |

### 7.5 Navigation pattern

- Bottom navigation: **Home**, **Categories**, **Cart**, **Orders**, **Profile**
- Cart tab shows badge with item count
- Unauthenticated users tapping Orders/Profile are prompted to login

### 7.6 UI/UX requirements

| Requirement | Detail |
|-------------|--------|
| Design system | Material 3; primary brand color TBD |
| Loading states | Shimmer placeholders on product lists |
| Error states | Retry button; user-friendly messages from API errors |
| Empty states | Illustrated empty cart, no orders, no search results |
| Pull to refresh | Product list, order history |
| Image aspect ratio | 1:1 product images in grid (2 columns) |
| Size selector | Chips grouped by gender; disabled when qty=0 |
| Accessibility | Semantic labels; min touch target 48dp |
| Dark mode | Support system theme (v1.1 nice-to-have) |

### 7.7 Auth flow (Flutter)

```
App launch
  → Check secure storage for refresh token
  → If valid: refresh access token, set auth state
  → If invalid/missing: guest mode

Dio interceptor
  → Attach Authorization: Bearer {access}
  → On 401: attempt refresh once; on failure, logout
```

### 7.8 Offline & connectivity

- Display connectivity banner when offline
- Guest cart available offline (local storage)
- API calls queue/retry not required for v1; show error when offline

### 7.9 Platform requirements

| Platform | Min version |
|----------|-------------|
| iOS | 15.0+ |
| Android | API 24 (Android 7.0)+ |

---

## 8. API Contract Summary (v1)

### Auth

| Method | Path | Body | Response |
|--------|------|------|----------|
| POST | `/auth/register/` | username, email, password, password2, first_name, last_name | `{access, refresh, user}` |
| POST | `/auth/login/` | username, password | `{access, refresh}` |
| POST | `/auth/refresh/` | refresh | `{access}` |
| POST | `/auth/logout/` | refresh | 204 |

### Me

| Method | Path | Response |
|--------|------|----------|
| GET | `/me/` | `{id, username, email, first_name, last_name, profile: {...}}` |
| PATCH | `/me/` | Updated user + profile |

### Catalog

| Method | Path | Notes |
|--------|------|-------|
| GET | `/categories/` | Paginated |
| GET | `/products/` | Filters: category, min_price, max_price, gender, min_rating, search |
| GET | `/products/{id}/` | Includes nested sizes |

### Cart

| Method | Path | Body |
|--------|------|------|
| GET | `/cart/` | — |
| POST | `/cart/items/` | `{product_id, size_id, quantity}` |
| PATCH | `/cart/items/{id}/` | `{quantity}` |
| DELETE | `/cart/items/{id}/` | — |

### Checkout & payments

| Method | Path | Body |
|--------|------|------|
| POST | `/payments/intent/` | `{amount}` or derived from cart |
| POST | `/checkout/` | `{shipping_address, city, state, country, zip_code, payment_intent_id}` |

### Orders

| Method | Path | Notes |
|--------|------|-------|
| GET | `/orders/` | User-scoped, paginated |
| GET | `/orders/{id}/` | User-scoped detail |
| POST | `/orders/{id}/cancel/` | Pending only |

### Standard error format

```json
{
  "error": {
    "code": "insufficient_stock",
    "message": "Size US 10 is out of stock",
    "details": {"size_id": 42, "available": 0}
  }
}
```

---

## 9. System Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Flutter Mobile App                       │
│  (iOS / Android — Riverpod, Dio, flutter_stripe)            │
└─────────────────────────┬───────────────────────────────────┘
                          │ HTTPS />, JWT Bearer
                          ▼
┌─────────────────────────────────────────────────────────────┐
│              Docker: API Container (Gunicorn)                │
│  Django 4.2 + DRF + SimpleJWT                               │
│  /api/v1/* endpoints                                        │
└──────┬──────────────────┬──────────────────┬────────────────┘
       │                  │                  │
       ▼                  ▼                  ▼
┌──────────────┐  ┌──────────────┐  ┌───────────────────────┐
│ Docker:      │  │ Stripe API   │  │ S3 / Supabase Storage │
│ PostgreSQL   │  │ (Payments)   │  │ (Product images)      │
└──────────────┘  └──────────────┘  └───────────────────────┘
```

---

## 10. Implementation Phases

### Phase 1 — Backend foundation (Docker + API fixes)
- [x] Add Dockerfile and docker-compose.yml
- [x] Environment-based settings (DATABASE_URL / DJANGO_TEST env flags)
- [ ] Fix security issues (order scoping, profile URL, credentials)
- [ ] Restore Product.category FK
- [ ] Expose sizes in product API; add filtering/search
- [x] Add `/api/v1/health/`
- [x] Configure MEDIA_ROOT + local volume
- [ ] OpenAPI schema

### Phase 2 — Cart & checkout
- [ ] Cart + CartItem models and API
- [ ] Checkout endpoint (atomic transaction, stock decrement)
- [ ] Stripe PaymentIntent + webhook
- [ ] Payment model
- [ ] API tests

### Phase 3 — Flutter MVP
- [x] Project scaffold (separate repo `shoestore-mobile`), flavors via `--dart-define`
- [ ] Auth screens + token management
- [ ] Catalog (home, categories, product detail, size selector)
- [ ] Cart (guest local + authenticated sync)
- [ ] Checkout + Stripe payment sheet
- [ ] Order history + detail
- [ ] Profile view/edit

### Phase 4 — Polish & release
- [ ] S3/Supabase Storage for production media
- [x] CI/CD (GitHub Actions: test, build Docker, auto-merge on approval)
- [ ] App Store / Play Store assets and submission
- [ ] Deprecate Vercel deployment or keep as staging fallback
- [ ] End-to-end integration tests

---

## 11. Non-Functional Requirements

| Category | Requirement |
|----------|-------------|
| Performance | Product list API < 300ms p95; app cold start < 3s |
| Scalability | API stateless; horizontal scale via container replicas |
| Availability | 99.5% uptime target for production API |
| Security | OWASP mobile top 10; no secrets in app binary (use env/flavors) |
| Logging | Structured JSON logs from API; Sentry for Flutter + Django |
| i18n | English only for v1; strings externalized for future locales |
| Analytics | Firebase Analytics events: view_product, add_to_cart, purchase |

---

## 12. Edge Cases & Error States

| Scenario | Backend | Flutter |
|----------|---------|---------|
| Out of stock at checkout | 409 with item details | Highlight item; offer remove |
| Payment declined | No order created; 402 | Show retry with different card |
| Token expired mid-session | 401 | Silent refresh; else login redirect |
| Network timeout | — | Retry button, cached catalog images |
| Empty catalog | 200 + empty array | Empty state with message |
| Duplicate cart item | Increment quantity | Update stepper |
| Cancel shipped order | 400 | Disable cancel button for non-Pending |
| Image upload too large | 413 | Client-side size check before upload |
| Invalid size for product | 400 | Prevent via UI (only show product sizes) |

---

## 13. Open Questions

| # | Question | Owner | Default if unresolved |
|---|----------|-------|----------------------|
| 1 | Stripe vs alternative payment provider? | Product | Stripe |
| 2 | Keep Vercel deployment alongside Docker? | Engineering | Docker primary; Vercel deprecated |
| 3 | Supabase Storage vs AWS S3 for media? | Engineering | Supabase (already using Supabase DB) |
| 4 | Guest checkout without account? | Product | Require account before payment |
| 5 | Product reviews in v1? | Product | Defer; show aggregate rating only |
| 6 | Push notifications for order status? | Product | Defer to v1.1 |
| 7 | Apple Pay / Google Pay? | Product | Defer to v1.1 via Stripe |
| 8 | App branding / design mockups? | Design | Material 3 default theme initially |

---

## 14. Acceptance Criteria — Release Definition

The platform is **release-ready** when:

1. `docker compose up` starts API + PostgreSQL; migrations apply cleanly
2. All Phase 1–3 checklist items complete
3. A user can complete this flow on iOS and Android: register → browse → add to cart → checkout → pay (Stripe test mode) → view order
4. API test suite passes with ≥ 80% coverage on new code
5. No authenticated user can access another user's orders or cart
6. Product images persist across container restarts (production: CDN)
7. Flutter app builds successfully for iOS and Android release targets

---

## 16. Repository Split & Automated DevOps

### Two-repository architecture

| Repository | Stack | Responsibility |
|------------|-------|----------------|
| [SeyiAyo/shoestore](https://github.com/SeyiAyo/shoestore) | Django, DRF, Docker, PostgreSQL | REST API, business logic, payments, admin |
| [SeyiAyo/shoestore-mobile](https://github.com/SeyiAyo/shoestore-mobile) | Flutter, Dart | iOS/Android UI, local guest cart, Stripe payment sheet |

The backend and mobile app are **independent git repos** with aligned API contracts (`/api/v1/`). Backend changes that affect the mobile client should be released and tagged before mobile features that depend on them.

### Automated development workflow

Both repos use the same PR automation:

1. Feature branch → open PR to `main`
2. **CI** must pass (backend: pytest + Docker smoke; mobile: analyze + test)
3. **Code review** — 1 approval required (CODEOWNERS)
4. **Auto-merge** — squash-merge and delete branch when approved + green checks
5. **Deploy/build** on `main` (backend: Docker image; mobile: APK artifact)

Full setup instructions: `docs/devops.md` in each repository.

### Branch naming (Cursor Cloud Agent)

All agent branches: `cursor/<descriptive-name>-5347`

### GitHub settings (one-time, both repos)

- Branch protection on `main`: require PR, 1 approval, required status checks
- Enable **Allow auto-merge**
- Enable **Allow GitHub Actions to create and approve pull requests**

---

## 15. References

| Resource | Path |
|----------|------|
| Django models | `store/models.py` |
| Active views | `store/views/product_views.py`, `order_views.py`, `profile_views.py` |
| Auth views | `users/views.py`, `users/serializers.py` |
| Settings | `shoestore/settings.py` |
| Requirements | `requirements.txt` |
| DevOps guide | `docs/devops.md` |
| Docker | `Dockerfile`, `docker-compose.yml` |
| CI workflows | `.github/workflows/ci.yml`, `automerge.yml` |
| Mobile repo | https://github.com/SeyiAyo/shoestore-mobile |

---

*This document is the local source of truth for the Shoe Store mobile platform. Sync to ChatPRD when authenticated.*

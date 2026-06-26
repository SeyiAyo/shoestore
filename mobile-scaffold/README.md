# Shoe Store Mobile

Flutter mobile app for the [Shoe Store API](https://github.com/SeyiAyo/shoestore).

## Repositories

| Repo | Role |
|------|------|
| **shoestore-mobile** (this repo) | Flutter iOS/Android client |
| [SeyiAyo/shoestore](https://github.com/SeyiAyo/shoestore) | Django REST API (Docker) |

## Requirements

- Flutter 3.x (stable)
- Backend running at `http://localhost:8000` or configured via `API_BASE_URL`

## Getting started

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Use `http://10.0.2.2:8000` for the Android emulator; `http://localhost:8000` for iOS simulator.

## CI / auto-merge

- **CI** runs `flutter analyze` and `flutter test` on every PR
- **Auto-merge** squash-merges PRs after 1 approval and green checks
- See [docs/devops.md](docs/devops.md) for branch protection setup

## Project structure

```
lib/
├── main.dart
├── app.dart
└── config/
    └── env.dart
```

Feature modules (auth, catalog, cart, checkout) will be added per the backend PRD.

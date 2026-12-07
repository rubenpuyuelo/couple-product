# Couple Product

Couple Product is a Flutter + Supabase application for a private shared space
between two people: shared plans, daily memories, a photo album and recap,
timeline, story map, countdowns, music compatibility, wishlists and a shared
whiteboard with an Android home-screen widget.

This repository is a sanitized product codebase evolving from a single-couple
prototype into a multi-tenant product using an incremental **Strangler Fig**
migration strategy (see [ADR-0001](docs/decisions/0001-separate-private-and-product-repositories.md),
[ADR-0002](docs/decisions/0002-use-feature-first-layered-architecture.md) and
[ADR-0003](docs/decisions/0003-isolate-data-by-couple.md)). It does not include
Firebase config files, Supabase project links, signing keys, personal photos or
real user data.

> **Status notice:** Not ready for multi-tenant production yet. Core tenancy,
> onboarding, Wishlist, Calendar/Storage, Timeline and Countdown are isolated
> and tested, while legacy surfaces (Whiteboard, Push Notifications and
> private-image rendering in Home/Story Map) are still pending migration.

## Architecture & Module Status

The codebase combines **feature-first layered modules** (`data` / `domain` /
`presentation`) with **PostgreSQL Row Level Security (RLS)** and private
Storage isolation. Legacy screens are migrated incrementally rather than
rewritten at once.

| Module | Flutter Architecture | Backend / RLS Isolation | Automated Coverage | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Auth & Routing** | Layered (`data`/`domain`/`presentation`) + reactive `GoRouter` guards | Supabase Auth (no anonymous sessions) + `public.profiles` RLS | Flutter unit, widget & router tests | **Complete & verified** |
| **Pairing & Tenancy** | Layered (`data`/`domain`/`presentation`) | `couples`, `couple_members`, `couple_invites` (SHA-256 hashed one-time tokens, `SECURITY DEFINER` RPCs) | Flutter foundation/widget tests + **85 pgTAP** assertions | **Complete & verified** |
| **Wishlist** *(pilot)* | Layered (`data`/`domain`/`presentation`, Riverpod controller, zero Supabase imports in UI) | `wishlist_items` isolated by `couple_id` | 10 Flutter test suites + **81 pgTAP** assertions | **Complete & verified** |
| **Calendar & Private Storage** | Legacy pages + isolated `CalendarStoragePaths` & `CalendarPrivateImage` (short-lived signed URLs) | `calendar_*` tables & private Storage buckets (`calendar-day-photos`, `calendar-event-photos`) isolated by `couple_id` | Flutter path tests + **127 pgTAP** assertions (80 DB + 47 Storage) | **Backend isolated; UI refactor WIP** |
| **Timeline** | Legacy page + extracted `timeline_entries_mapper.dart` | Aggregates couple-isolated Calendar data & private signed images | Flutter mapper/storage tests + **32 pgTAP** assertions | **Backend isolated; UI refactor WIP** |
| **Countdown** | Legacy page + extracted `countdown_time.dart` | `shared_countdowns` composite PK `(couple_id, id)` + Calendar sync isolation | Flutter unit tests + **59 pgTAP** assertions | **Backend isolated; UI refactor WIP** |
| **Home** | Legacy page | Reads isolated Countdown & Calendar data | None | **WIP** *(still uses `getPublicUrl` for day photo)* |
| **Story Map** | Legacy page | Reads isolated Calendar events & memories | None | **WIP** *(still uses `getPublicUrl` for private photos)* |
| **Music** | Partial domain/data separation (Last.fm HTTPS API) | Local client preferences (`SharedPreferences`) | Basic settings test | **Legacy / WIP** |
| **Whiteboard & Widget** | Legacy page + Android `home_widget` service | **Not isolated** (legacy `USING (true)` tables & bucket) | None | **Legacy / Blocked by Storage hardening** |
| **Push Notifications** | `PushNotificationService` + Supabase Edge Function | **Not isolated** (legacy single-couple broadcast) | None | **Legacy / Not production-safe** |

## Verification & Quality

* **Flutter test suite:** `199` passing unit, widget and router tests (`flutter test`).
* **Database security suite:** `384` pgTAP assertions across 6 SQL test files (`supabase/tests/database/`) covering RLS, ownership immutability, cross-couple isolation, historical memberships, disconnected couples, unpaired users and `anon` denial.
* **Local E2E runs:** reproducible local Docker Supabase + Mailpit harness in `tool/local_e2e/` with recorded validation runs in `docs/testing/`.
* **CI:** GitHub Actions (`.github/workflows/flutter-ci.yml`) validates formatting (`dart format`), static analysis (`flutter analyze`), unit/widget tests (`flutter test`) and Android debug APK builds on Flutter `3.41.7`.

## Legacy / Known Limitations & Security Roadmap

This repository is intentionally transparent about remaining migration work and
**must not be deployed to external multi-tenant users** until these items are
completed:

1. **Push Notifications (`supabase/functions/send-push-notification/index.ts` & `push_device_tokens`)**:
   * Currently preserves legacy single-couple behavior: queries `push_device_tokens` with `neq("user_id", actor.id)` without scoping to `couple_id`, and `push_device_tokens` keeps a permissive legacy `UPDATE` policy.
   * **Planned:** scope tokens and Edge Function fan-out strictly to active members of the actor's couple.
2. **Whiteboard (`shared_whiteboard*` tables, `whiteboard-stickers` bucket & `whiteboard_page.dart`)**:
   * Still uses legacy `USING (true)` policies and attempts to upload/read previews in `calendar-day-photos` using legacy paths and `getPublicUrl()`, which is now blocked by private Calendar Storage RLS.
   * **Planned:** dedicated couple-isolated Whiteboard tables, private Whiteboard storage bucket/policies and signed-URL rendering.
3. **Private Calendar photo rendering in Home & Story Map**:
   * `home_page.dart` and `story_map_page.dart` still call `getPublicUrl()` on the now-private `calendar-day-photos` and `calendar-event-photos` buckets.
   * **Planned:** reuse `CalendarPrivateImage` (short-lived signed URLs) in both screens.
4. **Incremental refactoring of legacy Flutter pages**:
   * Large legacy screens (`whiteboard_page.dart`, `calendar_*.dart`, `music_page.dart`, `story_map_page.dart`, `home_page.dart`, `countdown_page.dart`) are still coupled to Supabase in `presentation/` and will be migrated incrementally following the `wishlist` / `auth` / `pairing` layered blueprint.
5. **Backend CI automation**:
   * pgTAP tests and `supabase db lint` currently run locally via Docker; adding a Supabase job to GitHub Actions is planned.

## Demo Identity

Use only fictional data while developing this public version:

- Couple: Alex and Sam.
- Cities: Zaragoza and Berlin.
- Music users: `alex_music` and `sam_music`.
- Places: fictional venues or generic city labels.
- Dates: fictional future or historical demo dates.
- Photos: generic placeholders or user-provided local test images.

Live location sharing and experimental map previews are intentionally removed
from this version.

## Configuration

The app runs without real backend configuration and shows a safe configuration
screen or degraded states where needed.

Use `--dart-define` values only with local or throwaway development projects:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY `
  --dart-define=LASTFM_API_KEY=YOUR_LASTFM_API_KEY `
  --dart-define=SELF_LASTFM_USER=alex_music `
  --dart-define=PARTNER_LASTFM_USER=sam_music `
  --dart-define=GOOGLE_MAPS_API_KEY=YOUR_MAPS_KEY
```

Do not commit `.env`, Firebase config files, service accounts, signing keys or
real API keys.

## Android

- Package: `dev.coupleproduct.app`.
- Visible name: `Couple Product`.
- Firebase is not connected by default (`google-services.json` is optional and gitignored).
- Google Maps requires a development key passed at build/runtime.

## Development

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

For local Supabase migrations, pgTAP tests and multi-client E2E testing, see
[docs/backend/local-supabase.md](docs/backend/local-supabase.md) and
[docs/testing/local-auth-pairing-e2e.md](docs/testing/local-auth-pairing-e2e.md).

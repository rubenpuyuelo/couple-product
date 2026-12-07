# Current architecture

## Status

Couple Product originates from a functional private Flutter application and is
being evolved into a multi-couple product through an incremental **Strangler
Fig** migration (see [ADR-0001](../decisions/0001-separate-private-and-product-repositories.md),
[ADR-0002](../decisions/0002-use-feature-first-layered-architecture.md) and
[ADR-0003](../decisions/0003-isolate-data-by-couple.md)).

The product repository starts from a sanitized snapshot with a clean Git
history, generic assets, fictional demo data and independent package identity.

The repository currently:

- Passes `dart format --output=none --set-exit-if-changed lib test`.
- Passes `flutter analyze` with zero issues.
- Passes `199` Flutter unit, widget and router tests (`flutter test`).
- Includes `6` versioned Supabase SQL migrations (`supabase/migrations/`) and
  `384` pgTAP database security assertions (`supabase/tests/database/`).
- Builds an Android debug APK via GitHub Actions CI on Flutter `3.41.7`.
- Runs safely without production Firebase or Supabase configuration.

**Production readiness:** Not yet approved for external multi-tenant users.
Core tenancy, authentication, pairing, Wishlist, Calendar/Storage, Timeline and
Countdown are isolated by couple, while Whiteboard, Push Notifications and
private-image rendering in Home and Story Map remain legacy/in-progress.

## Technology

- Flutter and Dart (`3.41.7` pinned in CI).
- Riverpod (`flutter_riverpod`) and `GoRouter`.
- Supabase Auth, PostgreSQL (RLS + `SECURITY DEFINER` RPCs + pgTAP), Realtime,
  private Storage and Edge Functions.
- Firebase Cloud Messaging (optional; disabled when unconfigured).
- Google Maps (`google_maps_flutter`).
- Last.fm API (HTTPS).
- Kotlin Android integrations and native Android home-screen widget (`home_widget`).

## Current module status

| Feature | Layers (`lib/features/`) | Backend / RLS Status | Automated Tests | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `auth` | Complete (`data`/`domain`/`presentation`) | Supabase Auth (anonymous blocked) + `profiles` RLS | 2 Flutter suites + router suites | Complete |
| `pairing` | Complete (`data`/`domain`/`presentation`) | `couples`, `couple_members`, `couple_invites` + hashed invite RPCs | 2 Flutter suites + 85 pgTAP | Complete |
| `wishlist` | Complete (`data`/`domain`/`presentation`) | `wishlist_items` isolated by `couple_id` | 10 Flutter suites + 81 pgTAP | Pilot feature; zero Supabase imports in UI |
| `calendar` | Partial (`calendar_storage_paths.dart`, `calendar_private_image.dart`; pages still legacy) | `calendar_*` tables & private Storage buckets isolated by `couple_id` | 1 Flutter suite + 127 pgTAP (80 DB + 47 Storage) | Backend hardened; UI refactor pending |
| `timeline` | Partial (`timeline_entries_mapper.dart`; page still legacy) | Aggregates isolated Calendar tables & private Storage | 1 Flutter suite + 32 pgTAP | Backend hardened; UI refactor pending |
| `countdown` | Partial (`countdown_time.dart`; page still legacy) | `shared_countdowns` composite PK `(couple_id, id)` + Calendar sync | 1 Flutter suite + 59 pgTAP | Backend hardened; UI refactor pending |
| `home` | Legacy presentation page | Reads isolated Countdown & Calendar data | None | Still calls `getPublicUrl` on private `calendar-day-photos` |
| `story_map` | Legacy presentation page | Reads isolated Calendar events & memories | None | Still calls `getPublicUrl` on private Calendar buckets |
| `music` | Partial (`domain`/`data`/`presentation`, large page & repo) | Local `SharedPreferences` + Last.fm HTTPS | 1 settings test | UI & repository refactor pending |
| `whiteboard` | Legacy presentation page + Android widget service | **Legacy (`USING (true)`)** | None | Uploads to `calendar-day-photos` are blocked by new Storage RLS |
| Push notifications | Core service + Deno Edge Function | **Legacy (global broadcast / permissive update)** | None | Must be couple-scoped before production |

## Completed milestones

1. **CI & sanitized baseline:** GitHub Actions pipeline (`format`, `analyze`,
   `test`, Android debug APK) and versioned local Supabase baseline migration
   (legacy `supabase/schema.sql` removed once equivalence was confirmed).
2. **Wishlist layered pilot:** Full extraction into `domain`, `data` and
   `presentation` with Riverpod controller, isolated widgets/sheets and 10 test
   suites.
3. **Tenancy, Auth & Pairing foundation:** Multi-couple schema (`profiles`,
   `couples`, `couple_members`, `couple_invites`), `SECURITY DEFINER` pairing
   RPCs with `SET search_path`, reactive `GoRouter` access guards and local E2E
   harness (`tool/local_e2e/`).
4. **Couple-scoped backend isolation:** Migrations, RLS policies, ownership
   immutability triggers and pgTAP verification for Wishlist, Calendar tables,
   private Calendar Storage, Timeline aggregation and Countdown.

## Remaining architectural debt & known limitations

### Large legacy presentation files

Several unrefactored screens still combine rendering, state, dialogs and direct
Supabase queries in large files:

- `calendar_page.dart` (~5,014 lines)
- `whiteboard_page.dart` (~5,010 lines)
- `calendar_album_page.dart` (~3,886 lines)
- `calendar_recap_page.dart` (~3,037 lines)
- `music_page.dart` (~2,139 lines) and `lastfm_repository_impl.dart` (~1,135 lines)
- `story_map_page.dart` (~1,906 lines)
- `home_page.dart` (~1,720 lines)
- `countdown_page.dart` (~1,534 lines)
- `timeline_page.dart` (~1,130 lines)

### Remaining security & multi-tenant gaps

- **Push notifications:** `supabase/functions/send-push-notification/index.ts`
  still queries `push_device_tokens` with `neq("user_id", actor.id)` without
  filtering by `couple_id`, and `push_device_tokens` keeps a permissive legacy
  `UPDATE` policy (`USING (true)`).
- **Whiteboard tenancy & storage:** `shared_whiteboards`,
  `shared_whiteboard_layers`, `shared_whiteboard_archives`,
  `shared_whiteboard_stickers` and `whiteboard-stickers` still use legacy
  single-couple policies. Additionally, `whiteboard_page.dart` writes archives,
  photos and widget previews into `calendar-day-photos` with legacy object paths
  and `getPublicUrl()`, which is now rejected by private Calendar Storage RLS.
- **Private image rendering in Home & Story Map:** `home_page.dart` and
  `story_map_page.dart` still render Calendar images with `getPublicUrl()`
  instead of short-lived signed URLs via `CalendarPrivateImage`.
- **Backend CI coverage:** pgTAP suites and `supabase db lint` currently run
  locally in Docker and are not yet wired into GitHub Actions.

## Next migration priorities

1. Switch `home_page.dart` and `story_map_page.dart` from `getPublicUrl()` to
   `CalendarPrivateImage`.
2. Isolate Whiteboard tables and move Whiteboard media to a dedicated private
   couple-scoped bucket.
3. Isolate `push_device_tokens` and `send-push-notification` by active couple
   membership.
4. Continue decomposing legacy presentation monoliths (`countdown`, `timeline`,
   `calendar`, `home`, `story_map`, `music`, `whiteboard`) into the layered
   structure established by `wishlist`, `auth` and `pairing`.
5. Add automated `supabase test db` (pgTAP) and `supabase db lint` jobs to CI.

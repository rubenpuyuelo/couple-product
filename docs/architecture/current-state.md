# Current architecture

## Status

Couple Product originates from a functional private Flutter application.

The product repository was created from a sanitized snapshot with a new Git
history, generic assets, fictional demo data and independent package identity.

The application currently:

- Passes `flutter analyze`.
- Passes the existing automated tests.
- Builds an Android debug APK.
- Runs without production Firebase or Supabase configuration.
- Uses GitHub Actions for formatting, analysis, tests and Android builds.

## Technology

- Flutter and Dart.
- Riverpod.
- GoRouter.
- Supabase Auth, Postgres, Realtime and Storage.
- Supabase Edge Functions.
- Firebase Cloud Messaging.
- Google Maps.
- Last.fm.
- Kotlin Android integrations.
- Native Android home-screen widgets.

## Current modules

- Home.
- Countdown.
- Calendar.
- Daily memories.
- Album.
- Recap.
- Timeline.
- Story map.
- Wishlist.
- Music compatibility.
- Shared whiteboard.
- Android whiteboard widget.

## Current structure

The repository has begun adopting a feature-first structure:

```text
lib/
  app/
  core/
  features/
```

However, several features still contain presentation, state management,
business rules, Supabase access and transformations inside the same files.

## Largest files

Approximate sizes at the sanitized bootstrap:

- Whiteboard page: 5,010 lines.
- Calendar page: 4,925 lines.
- Calendar album page: 3,879 lines.
- Calendar recap page: 3,029 lines.
- Wishlist page: 2,152 lines.
- Music page: 2,139 lines.
- Story map page: 1,906 lines.
- Home page: approximately 1,700 lines.
- Countdown page: 1,509 lines.
- Timeline page: 1,354 lines.
- Last.fm repository implementation: 1,135 lines.

## Main architectural problems

### Presentation and persistence coupling

Some pages execute Supabase queries directly and convert database records into
UI data inside widgets.

### Large change surfaces

A small change can require editing a file containing unrelated rendering,
dialogs, state, remote operations and transformations.

### Limited testability

Business behavior is difficult to test without rendering a widget or connecting
to infrastructure.

### Database records leaking into UI

Raw maps and storage URLs are sometimes handled directly by presentation code.

### Single-couple assumptions

The current backend originated from an application designed for one known
couple. It does not yet implement secure multi-couple tenancy.

### Infrastructure coupling

Push notifications, storage and shared data are not yet consistently scoped to
an authenticated couple.

## Migration strategy

The application will be migrated incrementally instead of rewritten.

For each feature:

- Characterize its current behavior.
- Extract domain entities.
- Define repository contracts.
- Move infrastructure access into the data layer.
- Introduce Riverpod controllers.
- Separate presentation components by responsibility.
- Add automated tests.
- Preserve visible behavior unless a product change is explicitly documented.

Wishlist will be the pilot feature.

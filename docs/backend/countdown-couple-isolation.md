# Countdown couple isolation

## Overview

Countdown is a shared couple feature backed by:

* `public.shared_countdowns`
* `public.calendar_events`

`shared_countdowns` is the source of truth for Countdown.

Calendar receives a synchronized representation of each Countdown so that Countdown entries can also appear in Calendar and Timeline.

This change isolates Countdown by couple and removes the previous assumption that Countdown identifiers such as `main` or `trip` were globally unique.

## Previous model

The legacy table used a globally unique `id`.

Examples included:

```text
main
trip
```

This caused several multi-tenant risks:

* two couples could not safely use the same functional identifier;
* authenticated users could access or modify rows outside their couple under permissive legacy policies;
* Flutter streams treated `id` as a globally unique row identity;
* Calendar synchronization used global `source_key` values such as `countdown_main`;
* Home could temporarily retain a Countdown belonging to a previous session after the stream became empty.

## Ownership model

`shared_countdowns` now includes:

```text
couple_id uuid not null default public.current_couple_id()
created_by uuid not null default auth.uid()
```

The primary key is:

```text
(couple_id, id)
```

This allows multiple couples to use the same functional Countdown identifier safely.

For example:

```text
Couple 1 → main
Couple 2 → main
```

Both rows may coexist because their `couple_id` values differ.

## Access model

### Forming couple

The active owner of a forming couple can create, read, and update Countdown rows for that couple.

### Active couple

Both active members can read and update shared Countdown values.

A partner who joins later can access Countdown rows created before invitation acceptance.

### Historical membership

A user whose membership has a non-null `left_at` value cannot access the former couple's Countdown rows.

### Disconnected couple

Client access is denied when the couple is disconnected.

### User without a couple

An authenticated user without an active couple cannot access Countdown data.

### Anonymous access

Anonymous access is not permitted.

## Ownership protection

The following fields are protected:

* `couple_id`
* `id`
* `created_by`
* `created_at`

They cannot be changed through normal client updates.

Flutter does not send:

* `couple_id`
* `created_by`
* `created_at`

PostgreSQL derives ownership from the authenticated session.

A client cannot create a Countdown for another couple or impersonate another creator.

## Grants and RLS

The legacy policies are replaced with explicit policies for authenticated couple members.

RLS enforces:

* active membership;
* current couple ownership;
* rejection of disconnected couples;
* rejection of historical memberships;
* rejection of users without a couple;
* anonymous denial.

Column-level grants allow functional Countdown updates without allowing ownership fields to be changed.

Client deletion is not currently part of the Countdown product flow and is not granted.

## Composite identity

Flutter Realtime streams use:

```text
couple_id + id
```

as the row identity.

This prevents two couples using `id = main` from being treated as the same Realtime row.

Countdown and Home both consume the same composite identity model.

## Upsert behavior

Countdown writes use a composite conflict target:

```text
couple_id,id
```

The client payload does not send `couple_id`.

For a new row:

* PostgreSQL applies `current_couple_id()`;
* PostgreSQL applies `auth.uid()` as `created_by`.

For an existing row:

* the conflict is resolved only within the current couple;
* functional fields are updated;
* immutable ownership fields are not included in the update payload.

A row belonging to another couple with the same functional `id` does not conflict.

## Realtime

`shared_countdowns` remains part of the Supabase Realtime publication.

Flutter subscribes using the composite primary key:

```text
couple_id
id
```

Realtime updates are expected for:

* creation;
* date changes;
* title changes;
* completed-state changes;
* any other functional fields consumed by Countdown or Home.

RLS continues to filter Realtime rows by active couple membership.

## Calendar synchronization

Countdown is the source of truth.

Calendar receives a synchronized event using:

```text
source_key = countdown_<id>
```

Calendar already enforces uniqueness per couple through the partial unique index:

```text
calendar_events_couple_source_key_unique
```

The effective uniqueness is:

```text
(couple_id, source_key)
where source_key is not null
```

This permits:

```text
Couple 1 → countdown_main
Couple 2 → countdown_main
```

while preventing duplicate Countdown events within the same couple.

## Synchronization flow

The Flutter synchronization flow is:

1. Try to update the current couple's Calendar event with the expected `source_key`.
2. If no matching event exists, insert a new Calendar event.
3. If another client wins the insert race and PostgreSQL returns unique-violation code `23505`, retry the safe update.

This prevents a concurrent update-then-insert race from leaving Calendar permanently stale.

The synchronization is still best-effort.

Countdown and Calendar are separate PostgreSQL operations initiated by the client and are not one atomic transaction.

## Source of truth

The source of truth is:

```text
shared_countdowns
```

The corresponding `calendar_events` row is a synchronized projection for Calendar and Timeline.

A temporary failure synchronizing Calendar must not change the Countdown ownership model.

Future server-side reconciliation may be useful if stronger guaranteed consistency is required.

## Home integration

Home subscribes to the same couple-isolated Countdown stream.

The previous implementation could continue displaying `_lastCountdownRow` after the stream emitted an empty list because of logout, loss of access, deletion, or session change.

Home now clears the cached row when the current stream has emitted authoritative empty data.

The cache is used only while new data is still loading, not after a real empty result.

This prevents a Countdown belonging to user A from remaining visible after user B signs in.

## Date and time handling

Countdown uses a shared pure helper for time calculations.

The helper:

* accepts PostgreSQL and ISO timestamp values;
* handles explicit UTC values;
* handles explicit positive and negative offsets;
* converts instants to the device's local time;
* supports local timestamp values;
* treats invalid or missing values safely;
* never returns a negative remaining duration;
* returns zero for expired Countdown values.

Both Countdown and Home use the same calculation rules.

This prevents divergent Countdown values between the main feature and the Home summary.

## Timers and lifecycle

Countdown timers recalculate from:

```text
DateTime.now()
```

rather than permanently decrementing a stored counter.

Timers are cancelled during widget disposal.

This limits drift and allows the displayed duration to recover after rendering delays.

Background and foreground lifecycle behavior is validated manually because automated unit tests do not fully reproduce Android lifecycle transitions.

## Storage

Countdown does not use Supabase Storage.

It does not:

* upload files;
* read buckets;
* create signed URLs;
* use public Storage URLs.

## Local persistence

No Countdown data or selected Countdown identity is persisted through:

* SharedPreferences;
* hydrated state;
* device files;
* local Storage.

The current authenticated session and RLS-protected stream determine the visible data.

## Legacy guard

The migration aborts if `shared_countdowns` contains legacy rows.

It does not:

* assign rows to the current couple;
* copy ownership automatically from `user_id`;
* delete rows;
* invent a couple;
* apply unsafe backfills.

A backend containing legacy Countdown rows requires a dedicated data migration.

This migration must not be applied directly to the original private application.

## Testing

The PostgreSQL suite verifies:

* schema and composite primary key;
* ownership defaults;
* foreign keys;
* indexes;
* RLS;
* grants;
* forming owner access;
* active couple collaboration;
* historical membership denial;
* disconnected-couple denial;
* unpaired-user denial;
* anonymous denial;
* spoofing rejection;
* immutable ownership fields;
* two couples using the same functional `id`;
* Realtime publication;
* Calendar `source_key` uniqueness per couple;
* duplicate prevention within one couple;
* isolation of Calendar synchronization between couples;
* legacy guard behavior.

Flutter tests verify:

* UTC timestamps;
* explicit offsets;
* local timestamps;
* midnight boundaries;
* zero and expired Countdown values;
* invalid and missing values;
* non-negative durations;
* shared selection logic;
* Home cache cleanup after an authoritative empty stream;
* source-key and Countdown identity behavior.

## Validation baseline

The implementation passed:

```text
PostgreSQL: 384 assertions
Flutter: 199 tests
```

Commands:

```text
npx supabase stop --no-backup
npx supabase start
npx supabase db reset
npx supabase test db
npx supabase db lint --level error
npx supabase status
npx supabase stop --no-backup

dart format lib test
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
git diff --check
```

## Known limitations

* Countdown-to-Calendar synchronization is best-effort and not transactional.
* A temporary client or network failure may delay Calendar synchronization.
* Stronger consistency may require a future server-side RPC, trigger, worker, or reconciliation job.
* Realtime behavior with a composite primary key requires real-client E2E validation.
* Android background and foreground behavior requires manual lifecycle validation.
* Two simultaneous native Android clients are not part of the current test environment.
* The separate Pairing automatic-refresh observation is outside this change.

## Remote deployment status

No remote Supabase project was accessed.

No remote migrations were applied.

All implementation and validation used Supabase local in Docker.

No data, credentials, or configuration from the original private application were used.

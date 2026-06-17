# Timeline couple isolation

## Overview

Timeline is a read-only aggregated view over data owned by other product features.

It does not currently have a dedicated PostgreSQL table, Storage bucket, write model, or independent backend domain.

Timeline consumes:

* `calendar_events`
* `calendar_day_memories`
* `calendar_event_photos`

Those tables and their associated Storage objects are isolated by couple through the Calendar tenancy and Storage migrations.

Timeline therefore relies on the security contract already enforced by Calendar rather than introducing a duplicate ownership model.

## Scope

This change secures the Timeline consumer flow by:

* validating its dependency on the Calendar tenancy contract;
* validating its dependency on Calendar Realtime;
* removing the remaining Timeline use of public Storage URLs;
* preserving private Storage references as separate bucket and object-path values;
* rendering Calendar images through temporary signed access;
* preserving external music artwork as external URLs;
* adding Timeline-specific PostgreSQL contract tests;
* adding Flutter tests for Timeline entry mapping and private-image references.

This change does not introduce a new Timeline database table or a new Timeline migration.

## Data sources

Timeline aggregates the following Calendar tables.

### `calendar_events`

Provides Calendar event entries.

Its couple ownership is enforced through:

* `couple_id`;
* `created_by`;
* compatibility rules for legacy `user_id`;
* row-level security;
* minimal grants;
* immutable ownership fields;
* active couple membership;
* rejection of disconnected and historical memberships.

### `calendar_day_memories`

Provides day-memory entries and their private image references.

The table stores stable Storage references rather than signed URLs.

### `calendar_event_photos`

Provides private photos attached to Calendar events.

The relation between photo and event is protected by a same-couple parent relationship.

## No dedicated Timeline migration

An initial implementation created a Timeline migration that verified the existence and configuration of Calendar security objects.

That migration was removed during review because it did not transform the database or add a new security guarantee.

Calendar already owns and enforces:

* table ownership;
* row-level security;
* grants;
* parent-child integrity;
* private Storage buckets;
* Storage object policies;
* object-reference validation;
* Realtime publication;
* legacy-data guards.

Duplicating those checks inside a product migration would make valid installations depend on implementation details such as policy names without improving data isolation.

Timeline-specific expectations are instead covered by pgTAP contract tests.

## Couple access model

Timeline inherits the Calendar access rules.

### Forming couple

The active owner of a forming couple can access Timeline content created for that couple.

### Active couple

Both active members can view the shared Timeline.

Content created before invitation acceptance becomes visible to the accepted partner after the couple becomes active.

### Historical membership

A user whose membership has a non-null `left_at` value cannot access the former couple's Timeline rows or private objects.

### Disconnected couple

Client access is denied when the couple is disconnected.

### Other couples

A member of one couple cannot read Calendar rows or private Calendar objects belonging to another couple.

### User without a couple

An authenticated user without an active couple cannot access Timeline data.

### Anonymous access

Anonymous access is not permitted.

## Realtime

Timeline subscribes to:

* `calendar_events`;
* `calendar_day_memories`;
* `calendar_event_photos`.

All three tables are included in the existing Supabase Realtime publication.

The Flutter streams do not need to send or trust a client-provided `couple_id`. PostgreSQL RLS limits emitted rows to the authenticated user's active couple.

Timeline can react to:

* event creation;
* event updates;
* event deletion;
* event-photo creation;
* event-photo deletion;
* day-memory creation;
* day-memory deletion.

The three streams may emit at slightly different times. Temporary intermediate UI states are possible while the aggregate is recomputed, but rows from another couple remain excluded by RLS.

## Private Calendar images

Timeline previously called `getPublicUrl` for images stored in Calendar buckets.

That behavior was invalid after Calendar Storage became private and could also bypass the intended temporary-access model.

Timeline now preserves private image references as:

* `bucketId`;
* `objectPath`.

It renders those references through `CalendarPrivateImage`, which requests short-lived signed URLs when needed.

Signed URLs are:

* generated only for private Calendar objects;
* held temporarily in UI memory;
* not stored in PostgreSQL;
* not included in Timeline entry equality or persistent state;
* not printed to logs;
* refreshed before expiration;
* invalidated when the user, bucket, or object path changes.

## Timeline entry mapping

Timeline uses a pure mapper to distinguish between private Calendar images and external images.

A Calendar image is accepted as a private reference only when:

* the expected Calendar bucket is present;
* the object path is non-empty;
* the reference matches the expected Timeline source;
* the value is not an external URL.

Invalid, incomplete, or unexpected bucket/path combinations do not create a private image entry.

This prevents:

* an external URL from being interpreted as a Storage object path;
* a path from an unexpected bucket from being signed;
* a null bucket or null path from creating a broken image;
* a legacy URL from bypassing the private-image renderer.

## External music artwork

Music artwork is not stored in the Calendar Storage buckets.

External album or track artwork continues to use its original external URL and is rendered separately from private Supabase Storage images.

External artwork:

* is not passed to `CalendarPrivateImage`;
* is not interpreted as a Storage object path;
* does not receive a Supabase signed URL.

The privacy and availability of external artwork remain subject to its external provider.

## Session changes

`CalendarPrivateImage` invalidates asynchronous signing operations when:

* the authenticated user changes;
* the Storage client changes;
* the bucket changes;
* the object path changes;
* the widget is disposed.

A late signed-URL response from a previous user or object reference is ignored.

Timeline list entries must use stable identity derived from their content rather than only their list index so that image widgets are not incorrectly reused after reordering or session changes.

## Testing

Timeline has a dedicated PostgreSQL contract suite.

The suite verifies the Calendar-backed contract required by Timeline, including:

* access for a forming owner;
* access for active couple members;
* visibility of content created before invitation acceptance;
* isolation between two couples;
* denial for historical memberships;
* denial for disconnected couples;
* denial for authenticated users without a couple;
* denial for anonymous users;
* private photo references;
* same-couple event-photo relations;
* Realtime publication of all consumed tables.

The suite does not duplicate every Calendar implementation assertion. Calendar remains the owner of its underlying schema and security rules.

Flutter tests cover:

* private event-photo references;
* private day-memory references;
* expected bucket validation;
* null and incomplete references;
* rejection of external URLs as private object paths;
* preservation of external music artwork;
* multiple-photo mapping;
* stable distinction between private and external image sources;
* absence of public Calendar Storage URL generation.

## Validation baseline

The implementation was validated locally with:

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

Validated totals at the time of this change:

```text
PostgreSQL: 325 assertions
Flutter: 185 tests
```

## Known limitations

* Timeline remains coupled to the Calendar relational and Storage models.
* Timeline does not have an independent domain or repository layer.
* The three Realtime streams may produce temporary intermediate aggregate states.
* Signed URLs retain the limitations documented for Calendar Storage, including temporary validity after issuance and possible client-side caching.
* Music artwork may be loaded from external providers and is not controlled by Supabase Storage policies.
* Storage and PostgreSQL operations remain non-transactional.
* The automatic Pairing-to-Home refresh observation is outside this change.
* Two simultaneous native Android clients, background lifecycle, FCM, and Android widgets are outside this validation scope.

## Remote deployment status

No remote Supabase project was accessed while implementing or validating this change.

No remote migrations were applied.

This work was validated only against Supabase local in Docker.

The migration and data-isolation procedures of the original private application are outside the scope of Couple Product and must not be inferred from this document.

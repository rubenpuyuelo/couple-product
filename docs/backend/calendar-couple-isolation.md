# Calendar couple isolation

This document describes the Calendar isolation migration for Couple Product.
It applies only to this repository and the local Couple Product Supabase model.
It must not be applied directly to the original private application backend.

No remote project, remote credentials, `service_role` client usage, commit, push,
or PR operation was used for this change.

## Discovered schema

Calendar is made of these database tables:

- `public.calendar_events`: central event table.
- `public.calendar_event_photos`: child rows for event photos, with
  `event_id -> calendar_events(id)` and `on delete cascade`.
- `public.calendar_day_memories`: day-level memories and day photo paths.
- `public.calendar_interactions`: per-user interaction counters. `target_id`
  is legacy text and may point to an event id for `plan_detail`.

Wishlist keeps a legacy Calendar relation:

- `public.wishlist_items.planned_event_id -> public.calendar_events(id)`,
  nullable, previously protected only by the single-column foreign key.

Calendar uses Supabase Realtime for all four Calendar tables. Calendar also
uses Supabase Storage through the `calendar-day-photos` and
`calendar-event-photos` buckets.

## Tables Included

The migration isolates:

- `calendar_events`
- `calendar_event_photos`
- `calendar_day_memories`
- `calendar_interactions`
- the Wishlist to Calendar relationship

No unrelated feature tables are changed.

## Ownership Model

Each Calendar table now has:

- `couple_id uuid not null default public.current_couple_id()`
- `created_by uuid not null default auth.uid()`

The legacy `user_id` column remains for Flutter compatibility and also defaults
to `auth.uid()`. Client inserts require:

- `couple_id = public.current_couple_id()`
- `created_by = auth.uid()`
- `user_id = auth.uid()`
- `user_id = created_by`
- membership in the target couple
- couple status not `disconnected`

`id`, `user_id`, `couple_id`, `created_by`, and `created_at` are immutable by
trigger. `calendar_event_photos.event_id` is also immutable.

## Access States

`forming`: the active owner can create, read, update, and delete Calendar data
for the forming couple.

`active`: both active members can collaborate on the couple Calendar. A partner
who accepts an invite can read events created by the owner during `forming`.

`disconnected`: no client access is granted.

Historical memberships with `left_at` do not grant access.

Users without a couple and `anon` have no Calendar access.

## RLS And Grants

Calendar RLS uses `public.calendar_couple_allows_client_access(uuid)`, a
`security definer` helper with `search_path = ''`. It checks active membership
and rejects disconnected couples.

Legacy broad Calendar policies were removed and replaced with explicit
`SELECT`, `INSERT`, `UPDATE`, and `DELETE` policies where needed.

`anon` has no table privileges. `authenticated` has column-scoped grants:

- insert only on client-written functional columns plus legacy `user_id`
- update only on mutable content columns
- no update grant on ownership or audit columns

`service_role` keeps table administration for backend operations. Flutter must
not use `service_role`.

## Wishlist To Calendar Integrity

The legacy single-column FK was replaced with a composite relationship:

- `calendar_events` has `unique (id, couple_id)`.
- `wishlist_items(planned_event_id, couple_id)` references
  `calendar_events(id, couple_id)`.
- `planned_event_id` remains nullable.
- `on delete set null (planned_event_id)` preserves `wishlist_items.couple_id`
  when an event is deleted.

This protects inserts and updates even when RLS is bypassed by an
administrative role.

## Child Tables

`calendar_event_photos` stores its own `couple_id` and has a composite FK to
`calendar_events(id, couple_id)`, so a photo cannot point to an event from
another couple.

`calendar_day_memories` is directly isolated by `couple_id` because it is not
event-owned.

`calendar_interactions` is directly isolated by `couple_id`. For
`target_type = 'plan_detail'`, a trigger requires `target_id` to be a valid
Calendar event id in the same couple. `day_photo` remains a legacy text target.

## Realtime

The existing Realtime publication is preserved for:

- `calendar_events`
- `calendar_interactions`
- `calendar_event_photos`
- `calendar_day_memories`

The migration does not add duplicate publication entries.

## Storage

Calendar uses Storage buckets:

- `calendar-day-photos`
- `calendar-event-photos`

The legacy baseline creates both as public buckets and Flutter currently renders
images with `getPublicUrl`. Knowing an object URL is enough to download the
object without an authenticated session. Database rows containing photo paths
are now isolated by RLS, but public buckets mean Calendar is not fully isolated
by couple at the file-delivery layer.

Current object paths include user ids, dates, event ids, and timestamps, for
example:

- day photos: `<user_id>/<yyyy-MM-dd>/<milliseconds>.<ext>`
- event photos: `<user_id>/<event_id>/<microseconds>.jpg`

The legacy Storage policies also allow any authenticated user to update or
delete objects in these Calendar buckets based only on `bucket_id`; they do not
verify couple membership or object ownership. Deleting SQL rows does not
guarantee object deletion, and failed cleanup can leave orphaned public objects.
URLs may remain usable after logout, historical membership, or couple
disconnection.

This migration does not restructure Storage paths or convert the UI to signed
URLs. It should be described as relational/database isolation, not complete
Calendar privacy.

Storage hardening is a beta blocker if Calendar photos remain enabled. It
should be a separate unit of work that makes buckets private, uses couple-aware
paths or metadata, updates Storage policies, handles orphan cleanup, and updates
Flutter image loading to use signed/authenticated URLs.

## Flutter Compatibility

No Flutter changes were required for the relational isolation:

- existing inserts that send `user_id` still work when it matches `auth.uid()`
- Flutter does not send `couple_id` or `created_by`
- streams continue to rely on RLS rather than client filters
- Wishlist scheduling still creates or updates Calendar events and then writes
  `planned_event_id`

The only known Flutter follow-up is Storage rendering if the photo buckets are
made private.

## Legacy Guard

The migration aborts before ownership changes if any of these tables already
contain rows:

- `calendar_events`
- `calendar_interactions`
- `calendar_event_photos`
- `calendar_day_memories`

The error states that legacy Calendar data exists, a specific data migration is
required, the migration must not be applied directly to the private application
backend, and rows will not be reassigned or deleted automatically.

## Local Validation

Run from the repository root:

```powershell
npx supabase stop --no-backup
npx supabase start
npx supabase db reset
npx supabase test db
npx supabase db lint --level error
npx supabase status
npx supabase stop --no-backup
git diff --check
```

Do not copy full local keys from `supabase status` into documents, tickets, or
chat output.

## Pending Risks

Storage buckets remain public in the legacy baseline. Calendar table access,
Wishlist/Event integrity, spoofing protection, and Realtime preservation are
covered by this migration and tests; private Storage delivery remains pending
and blocks treating Calendar as fully isolated by couple.

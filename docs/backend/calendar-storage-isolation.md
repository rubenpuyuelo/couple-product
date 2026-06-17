# Calendar Storage isolation

This document covers the local-only Calendar Storage hardening for Couple
Product. It must not be applied directly to the private backend when legacy
Calendar photo objects or legacy photo references exist.

No remote Supabase project, remote credentials, `db push`, commit, push, PR, or
Flutter `service_role` client is involved.

## Previous state

The legacy baseline created these buckets as public:

- `calendar-day-photos`
- `calendar-event-photos`

Flutter stored object paths in PostgreSQL but rendered them with
`getPublicUrl`. Anyone who knew a URL could download the object without a
session. Legacy `storage.objects` policies were bucket-only and allowed overly
broad authenticated read, update, and delete access.

## Buckets

Both Calendar buckets are now set to `public = false`. The existing 256 KiB
file size limit is preserved. MIME restrictions are not changed because the
baseline did not define bucket-level MIME allowlists, and Flutter already
uploads optimized JPEGs for event photos and normalized day-photo formats.

## Object paths

Calendar object paths are stable references, not signed URLs:

- `calendar-event-photos`: `<couple_id>/events/<event_id>/<unique_file_name>`
- `calendar-day-photos`: `<couple_id>/days/<memory_id>/<unique_file_name>`

The first segment must match `public.current_couple_id()`. The resource id must
exist in the relational Calendar table for the same couple. UUID-shaped names
alone are not trusted.

## PostgreSQL references

`calendar_event_photos` and `calendar_day_memories` keep `photo_path` as the
stable object path and add `photo_bucket_id`.

Event photo rows require:

- `photo_bucket_id = 'calendar-event-photos'`
- path couple id equals row `couple_id`
- path resource id equals row `event_id`
- parent event belongs to that same couple
- the referenced private Storage object already exists

Day memory rows require:

- `photo_bucket_id is null` when `photo_path is null`
- `photo_bucket_id = 'calendar-day-photos'` when a path exists
- path couple id equals row `couple_id`
- path resource id equals row `id`
- the referenced private Storage object already exists

Signed URLs are never stored in PostgreSQL.

## Storage policies

New `storage.objects` policies are operation-specific:

- `SELECT`: active members of the owning couple can read.
- `INSERT`: active members can upload only under their current couple and a
  valid parent resource path; `owner` must be `auth.uid()`.
- `UPDATE`: Calendar object rename and overwrite are denied.
- `DELETE`: active members of the owning couple can delete shared Calendar
  photos.

The policy helper validates bucket, path shape, UUID parsing, current couple,
active membership, non-disconnected couple status, and parent resource
ownership. Malformed paths, crossed buckets, missing parents, historical
members, disconnected couples, unpaired users, other couples, and `anon` are
rejected.

## Flutter

Calendar no longer calls `getPublicUrl` for these buckets. Rendering uses
short-lived signed URLs created in presentation state by
`CalendarPrivateImage`. The signed URL is kept only in widget memory, refreshed
before expiry, and cleared when bucket, path, client, or widget lifecycle
changes.

The default signed URL TTL is 10 minutes, refreshed about 30 seconds before
expiry. A signed URL can still be used without a session until it expires, and
logout, user change, or couple disconnection do not revoke an already issued
URL. Sharing the URL gives temporary access to the receiver, and browser,
Flutter, or HTTP image caches may keep decoded bytes. The short TTL limits this
window but does not eliminate it. `CalendarPrivateImage` discards late signing
responses if the authenticated user changed before the response arrived.

Uploads build private paths through `CalendarStoragePaths`. Event photos use an
existing `event_id`. Day photos create an empty memory row first when necessary
so the path can include the real `memory_id`.

## Upload lifecycle

Event photos:

1. Existing event is the relational parent.
2. Flutter builds `<couple_id>/events/<event_id>/<unique>.jpg`.
3. Flutter uploads to the private bucket without upsert.
4. Flutter inserts the SQL row with `photo_bucket_id` and `photo_path`.
5. If SQL insert fails, uploaded objects are removed as compensation.

Day photos:

1. Existing memory row is reused, or a placeholder memory row is inserted.
2. Flutter builds `<couple_id>/days/<memory_id>/<unique>.<ext>`.
3. Flutter uploads to the private bucket.
4. Flutter updates the memory row with `photo_bucket_id` and `photo_path`.
5. If upload or SQL update fails, the uploaded object is removed and a newly
   created placeholder row is deleted when viable.

Storage and PostgreSQL are not atomic together. The client performs best-effort
compensation; a future server-side cleanup job remains the durable orphan
cleanup mechanism.

## Delete lifecycle

Event photo deletion deletes the SQL row and then removes the private object.
Day photo deletion deletes the memory row when the user removes the photo and
then removes the old object. If object cleanup fails after SQL succeeds, the
object can become orphaned but remains private and couple-policy protected.

Deleting an event cascades SQL event-photo rows through the relational FK, but
Storage object deletion still needs client or future server-side cleanup.
Because Storage and PostgreSQL are not transactional together, event deletion
can still leave private orphaned objects if the SQL cascade removes the last
reference before object cleanup. This branch does not introduce a server-side
cleanup worker.

## Legacy guard

The migration aborts before changes if either Calendar Storage bucket contains
objects, or if relational Calendar photo references already contain paths. It
does not delete, rename, copy, or infer ownership for legacy objects, and it
does not derive ownership from `owner_id`.

Clean local databases apply normally. A private backend with existing photos
needs a specific legacy-object migration first.

## Client states

`forming`: the active owner can upload, read, and delete Calendar photos.

`active`: both active members can upload, read, and delete shared Calendar
photos.

`disconnected`: no client Storage access is granted.

Historical memberships with `left_at`, unpaired users, and `anon` have no
Calendar Storage access.

## Platforms

Flutter Web and Android both use Supabase signed URLs with `Image.network`.
Download for re-cropping continues to use authenticated Storage `download`,
which works with private buckets under the same RLS rules.

## Tests

SQL tests cover private buckets, legacy policy removal, path validation,
cross-couple operations, malformed paths, update/rename denial, SQL reference
validation, historical membership, disconnected couples, unpaired users, anon,
and legacy guards.

Flutter tests cover deterministic path construction, bucket validation,
extension normalization, unique object names, and invalid UUID rejection.

## Remaining risk

Client-side compensation is best effort. Orphan detection and cleanup should be
implemented server-side before relying on automatic cleanup after all partial
failure modes.

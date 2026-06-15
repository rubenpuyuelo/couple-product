# Wishlist couple isolation

This document describes the first legacy table isolated by couple in Couple
Product. It applies only to this repository and the future Couple Product
Supabase backend. It must not be applied directly to the original private
application backend.

## Ownership columns

`public.wishlist_items` keeps its legacy columns and adds:

- `couple_id uuid not null`: references `public.couples(id)` with `on delete
  restrict`.
- `created_by uuid not null`: references `auth.users(id)` with `on delete
  restrict`.

`couple_id` defaults to `public.current_couple_id()`. `created_by` defaults to
`auth.uid()`. `created_by` is the new canonical authorship column.

The legacy `user_id` column remains temporarily for compatibility with the
current Flutter DTO and insert payload. It also defaults to `auth.uid()`.
During this transition, inserts require `user_id`, `created_by`, and
`auth.uid()` to match, so clients cannot spoof either the legacy owner field or
the canonical author field. `user_id` should be removed or migrated after
Flutter no longer depends on it.

## Access model

Wishlist access uses `public.wishlist_couple_allows_client_access(uuid)`, a
small `security definer` helper with an empty search path. It returns true only
when the authenticated user has an active `couple_members` row for the target
couple and the couple status is not `disconnected`.

RLS policies on `wishlist_items` are:

- `SELECT`: active members can read rows for their couple unless the couple is
  disconnected.
- `INSERT`: the user must have a current couple, `couple_id` must match
  `public.current_couple_id()`, `created_by` and `user_id` must match
  `auth.uid()`, `user_id` must match `created_by`, and the couple must not be
  disconnected.
- `UPDATE`: active members can update shared mutable content for rows in their
  couple. `USING` and `WITH CHECK` both enforce couple access.
- `DELETE`: active members can delete rows only in their couple.

During `forming`, the owner can create wishlist data. After the invite is
accepted and the couple becomes `active`, the partner can see and collaborate on
items created during `forming`. A `disconnected` couple has no client access to
wishlist rows. Historical memberships with `left_at` set do not grant access.

## Grants

`anon` has no table privileges on `wishlist_items`.

`authenticated` has:

- `SELECT` on visible wishlist columns.
- `INSERT` only on columns the current client sends:
  `user_id`, `category`, `title`, `notes`, `planned_event_id`, `planned_for`.
- `UPDATE` only on mutable columns:
  `category`, `title`, `notes`, `planned_event_id`, `planned_for`,
  `updated_at`.
- `DELETE` on the table.

`authenticated` does not have `UPDATE` on `id`, `user_id`, `couple_id`,
`created_by`, or `created_at`.

`service_role` keeps table administration. New internal functions revoke
`EXECUTE` from `PUBLIC` and `anon`; only required roles receive grants.

## Immutability

`wishlist_items_prevent_immutable_update` rejects changes to:

- `id`
- `user_id`
- `couple_id`
- `created_by`
- `created_at`

This trigger is defense in depth beyond column-level grants and RLS.

## Legacy data guard

The migration begins by checking whether `public.wishlist_items` already
contains rows. If rows exist, it aborts with a clear error explaining that
legacy data was detected, a dedicated data migration is required, and this
migration must not be applied directly to the private application backend.

The migration does not delete rows, invent ownership, or reassign existing
wishlist data. It is intended for the new Couple Product backend, where the
legacy baseline is empty.

## Calendar boundary

Wishlist can still link to `public.calendar_events` through
`planned_event_id`, and the Flutter scheduling flow still writes calendar rows.
This migration does not isolate `calendar_events`, add `couple_id` to calendar,
change planning logic, or alter legacy calendar foreign keys.

Planning is therefore not safe for external users until calendar tables are
isolated in a later migration.

## Flutter boundary

Flutter is intentionally not adapted in this change. The current client can
continue inserting wishlist rows with its existing payload because `couple_id`
and `created_by` have safe defaults, and `user_id` remains accepted only when it
matches the authenticated user. New clients may omit all three ownership and
authorship columns.

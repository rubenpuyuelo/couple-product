# Tenancy model

This document describes the first multi-user backend foundation for Couple
Product. It belongs only to the new `couple-product` backend and does not read,
link, migrate, or modify the original private app or its Supabase project.

## Tables

- `public.profiles`: one row per Supabase Auth user. The primary key is
  `auth.users.id`. A trigger creates the profile automatically and copies only a
  non-sensitive `display_name` metadata value when present.
- `public.couples`: one couple record created by an authenticated owner. Status
  is `forming`, `active`, or `disconnected`.
- `public.couple_members`: historical membership rows. Active membership is
  represented by `left_at is null`; leaving a couple should set `left_at`
  instead of deleting rows.
- `public.couple_invites`: invitation records with lifecycle status `pending`,
  `accepted`, `revoked`, or `expired`.

## Relationships and invariants

Each couple has active members through `couple_members`. A user can have only
one active membership, enforced by a partial unique index. A couple can have at
most two active members, enforced by transactional validation while locking the
couple row. The first active member must be the creator with role `owner`; the
second active member must have role `partner`.

## Pairing flow

An authenticated user calls `public.create_couple()`. The function rejects users
that already have an active membership, creates a `forming` couple, and inserts
the owner membership in the same transaction. Clients cannot insert directly
into `couples` or `couple_members`.

The owner calls `public.create_couple_invite()`. The function locks the couple,
checks owner membership, rejects couples with two active members, expires stale
pending invites, revokes any previous pending invite, creates a new invite, and
returns the plain token exactly once with the invite id and expiry.
Invite durations must be between one hour and 30 days and cannot include month
or year interval components.

The invited user calls `public.accept_couple_invite(token)`. The function hashes
the provided token, locks the invite and couple rows, rejects invalid, reused,
revoked, expired, self-accepted, or cross-couple tokens, inserts the partner
membership, marks the invite accepted, and activates the couple atomically.

Owners can call `public.revoke_couple_invite(invite_id)` to mark a pending
invite as revoked while preserving history.

## Token handling

Invite tokens are generated from `extensions.gen_random_bytes(32)` and returned
to the caller only during creation. The database stores only
`extensions.digest(token, 'sha256')` in `token_hash`, indexed uniquely. Later
reads never expose the plain token.

State/timestamp constraints keep `forming`, `active`, `disconnected`,
`pending`, `accepted`, `revoked`, and `expired` rows internally consistent.

## RLS and access

RLS is enabled on all four tables.

Authenticated users can read their own profile and the active partner profile,
and can update only their own `display_name` and `avatar_path`. Active members
can read their own couple and memberships for that couple. Invite reads are
limited to the active owner of the invite's couple. Direct inserts, updates, and
deletes are blocked except for the narrow profile update grant.

`anon` has no table access and cannot execute the pairing RPCs.

## Client functions

The client may execute:

- `public.current_couple_id()`
- `public.is_couple_member(uuid)`
- `public.shares_active_couple(uuid)`
- `public.create_couple()`
- `public.create_couple_invite(interval)`
- `public.accept_couple_invite(text)`
- `public.revoke_couple_invite(uuid)`

Helper and trigger functions are not granted to client roles.

## Legacy scope

This migration deliberately does not adapt `wishlist_items`, calendar tables,
memories, whiteboards, countdowns, push tokens, Storage buckets, Storage
policies, Realtime, Edge Functions, Flutter, Android, or iOS. Those legacy
surfaces remain pending for later couple-scoped migrations.

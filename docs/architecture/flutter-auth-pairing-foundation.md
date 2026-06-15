# Flutter Auth and Pairing Foundation

This foundation belongs only to the `couple-product` repository and the future
independent Couple Product Supabase project. It does not access, link, migrate,
or modify the original private application or any remote Supabase project.

## Separation

Auth and Pairing are separate feature-first modules:

- `features/auth` owns email/password authentication state.
- `features/pairing` owns profiles, couples, memberships and invites.

Both features keep domain entities and repository contracts free of Flutter,
Riverpod, Supabase, sessions, JWTs and raw maps. Supabase details stay in the
data layer. Controllers stay in presentation and coordinate state only; they do
not know routes, widgets, SnackBars or GoRouter.

## Auth

Auth domain exposes `AuthIdentity` and `AuthSignUpResult`. `AuthIdentity`
contains only the user id, optional email and email-confirmation state.

`AuthRepository` supports:

- current identity lookup;
- identity stream observation;
- email/password sign-up with optional `display_name` metadata;
- email/password sign-in;
- sign-out.

`SupabaseAuthRepository` maps Supabase `User` and `AuthResponse` values into
domain objects. A sign-up response with a user but no session is represented as
`pendingEmailConfirmation`, matching Supabase email confirmation behavior.

The new Auth flow never calls `SupabaseAccess.ensureUser()` and never creates
anonymous users.

## Pairing

Pairing domain models:

- `UserProfile`;
- `Couple`;
- `CoupleMembership`;
- `CoupleMember`;
- `CoupleInviteSummary`;
- `CreatedCoupleInvite`;
- `PairingSnapshot`.

Backend enum values are mapped explicitly. Unknown couple status, member role
or invite status throws a mapping error instead of silently becoming a valid
state.

`SupabasePairingRepository` uses the current backend surface:

- `current_couple_id()`;
- `create_couple()`;
- `create_couple_invite(invite_duration)`;
- `accept_couple_invite(invite_token)`;
- `revoke_couple_invite(invite_id)`.

It selects only granted columns from `profiles`, `couples`, `couple_members`
and `couple_invites`. Invite reads intentionally exclude `token_hash`.

## Controller States

`AuthState` distinguishes:

- Supabase not configured;
- checking session;
- signed out;
- pending email confirmation;
- authenticated;
- busy operation;
- error.

`PairingState` distinguishes:

- Supabase not configured;
- unauthenticated;
- loading;
- no couple;
- forming;
- active;
- busy operation;
- error.

## Temporary Invite Token

The plain invite token is present only in `CreatedCoupleInvite`, immediately
after `create_couple_invite`. It is not persisted, not selected from
`couple_invites`, not logged by the new code, and redacted from `toString`.

`PairingController` clears the temporary token when:

- the user signs out;
- the auth user changes;
- a new invite creation starts;
- the invite is revoked;
- an invite is accepted;
- UI code explicitly discards it.

Dart strings cannot be physically zeroed after allocation, so the client
minimizes lifetime instead: the token is never persisted, never selected again,
redacted from debug output, and removed from controller state as soon as it is
no longer the current invite result.

## Session Change Strategy

`PairingController` listens to `AuthController`. Every auth transition bumps an
internal session version. Pairing loads capture that version and are discarded
if a newer auth transition happens before they complete. This prevents a stale
load from restoring an old snapshot or invite token after sign-out or rapid
user switching.

## Legacy Coexistence

The legacy app entry, router, Home, Wishlist and visible onboarding are not
changed by this foundation. Legacy features may still call
`SupabaseAccess.ensureUser()` and use anonymous sign-in until the next PR wires
the new Auth and Pairing flow into navigation.

Both flows must not coexist in the final production behavior. The next phase is
expected to connect visible auth/onboarding, add router guards, remove automatic
entry into the product without pairing, and then retire anonymous legacy access.

## Boundaries

This change does not add UI, router guards, redirects, deep links, sharing UI,
forms, migrations, Storage, Edge Functions, Android or iOS changes. It does not
run Supabase remote commands and does not depend on the private app backend.

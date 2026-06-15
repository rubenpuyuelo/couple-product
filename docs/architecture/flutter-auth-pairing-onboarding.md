# Flutter auth and pairing onboarding

This repository owns the Couple Product Flutter app and uses its own Supabase
project configuration. This change did not connect to, link, push, or modify any
remote Supabase project.

## Flow

Startup first checks local Supabase configuration. Without configuration the app
shows a configuration-required screen. With configuration, Auth loads the current
session before Pairing is allowed to load. Signed-out users see Login/Register.
Users pending email confirmation see the email confirmation screen. Authenticated
users without an active couple enter the Pairing flow. A forming owner can create
an invite. An active couple can enter the existing product routes.

## Access matrix

| State | Destination | Route |
| --- | --- | --- |
| Supabase not configured | Configuration required | `/configuracion-requerida` |
| Auth checking or Pairing loading | Bootstrapping | `/iniciando` |
| Signed out | Login/Register | `/auth/login`, `/auth/registro` |
| Pending email confirmation | Confirmation | `/auth/confirmar-email` |
| Authenticated without couple | Pairing | `/pairing` |
| Forming couple | Invite | `/pairing/invitacion` |
| Pairing error | Safe error | `/pairing/error` |
| Active couple | Product | `/` and product routes |

## Routes

Public controlled routes are configuration, bootstrapping, Login, Register,
email confirmation, Pairing, create Pairing, join Pairing, forming invite, and
Pairing error. Protected routes are Home, Account, Countdown, Music, Calendar,
Timeline, Story Map, Whiteboard, and Wishlist.

## Router integration

`GoRouter` depends on Riverpod Auth and Pairing controller state. Redirects call
the pure `decideAppAccess` function and never call Supabase or perform network
work. A small `ChangeNotifier` refreshes redirects when Auth or Pairing changes.
After logout, protected routes redirect to Login; Back navigation is expected to
remain blocked by the same redirect matrix.

## Legacy anonymous sessions

Couple Product no longer creates anonymous users. `SupabaseAccess.ensureUser()`
temporarily remains for existing feature calls, but delegates to
`requireAuthenticatedUser()`. Missing sessions are rejected. Anonymous sessions
are signed out and rejected, then the app returns to Login through Auth state.

## Invite token

The plain invite token is only held in `PairingState.createdInvite` immediately
after creation. It can be copied or hidden. If a pending invite exists but the
plain token is no longer in memory, the UI explains that the code is shown once
and lets the owner generate a new invite.

## Current limits

There are no resend email actions or auth deep links in this flow. The account
page only shows available local Auth/Pairing information and offers logout. It
does not disconnect couples, delete accounts, upload avatars, or manage billing.
Password recovery is not implemented yet. Some legacy product tables outside the
new Pairing model, including non-Wishlist areas, are not isolated by `couple_id`
in this Flutter task; access is instead gated by the active-couple router guard.

## Private app independence

No private Supabase project, SQL migration, storage bucket, edge function,
Android/iOS project, or separate private application repository was accessed or
modified for this work.

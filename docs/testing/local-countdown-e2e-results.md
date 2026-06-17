# Local Countdown E2E Results

## Execution date

```text
2026-06-17
```

## Scope

This execution validated Countdown couple isolation, composite identity, Realtime behavior, Home integration, and Calendar synchronization.

The execution used only the local development environment:

```text
Backend: Supabase local in Docker
Email: Mailpit local
Client A: Flutter Web in Chrome
Client B: Android physical device
```

No remote Supabase project was accessed.

No real accounts, personal data, private credentials, invitation tokens, or production information were used or recorded.

## Result

```text
Countdown E2E scope: PASS
```

All planned Countdown scenarios completed successfully.

## Authentication and pairing

* Two fictitious users registered and confirmed their email addresses through local Mailpit.
* The users formed an active couple.
* Both clients accessed the protected product routes.
* Countdown and Home loaded without exposing data belonging to another couple.

## Shared Countdown creation

* The first couple created the functional Countdown identified as `main`.
* The Countdown appeared in both Chrome and Android.
* Home displayed the same shared Countdown.
* The title and target date matched on both clients.

## Realtime collaboration

* The second active member updated the shared Countdown.
* The updated title and date propagated automatically to the other client.
* Countdown and Home remained consistent.
* No manual refresh was required for Countdown data updates.

## Calendar synchronization

* Countdown produced a synchronized Calendar event using:

```text
source_key = countdown_main
```

* Editing Countdown updated the existing Calendar event.
* Repeated updates did not create duplicate events within the same couple.
* Calendar and Timeline reflected the synchronized Countdown state.

## Concurrent update behavior

Both clients attempted to save Countdown changes within a short interval.

The execution confirmed:

* no raw database or PostgREST error was shown;
* no duplicate Calendar event was created;
* both clients converged on one valid final value;
* Calendar retained one event for the Countdown source key;
* the update-then-insert conflict recovery completed successfully.

The final value followed normal last-write-wins behavior.

## Composite identity

A second fictitious couple was created.

Both couples used:

```text
id = main
```

The execution confirmed:

* both Countdown rows coexisted;
* each row had a different `couple_id`;
* the second couple did not conflict with the first couple;
* each couple saw only its own `main` Countdown;
* returning to the first couple restored only the first couple's data.

## Calendar source-key isolation

Both couples used:

```text
source_key = countdown_main
```

Supabase Studio showed:

* two Calendar events with `source_key = countdown_main`;
* different `couple_id` values;
* no duplicate `countdown_main` events within either individual couple.

This validates per-couple uniqueness rather than global uniqueness.

## Home session isolation

The Home Countdown summary was checked across logout and user changes.

The execution confirmed:

* Home did not retain the previous user's Countdown after authoritative empty or replacement stream data;
* a later user session did not briefly display the previous couple's title;
* Home displayed only the current couple's Countdown;
* Countdown and Home used the same couple-isolated identity.

## Date and time behavior

The execution validated:

* future Countdown dates;
* completed or past Countdown behavior;
* non-negative remaining durations;
* consistent values between Chrome and Android;
* recalculation after returning from Android background;
* no visibly duplicated timer updates;
* no stale frozen counter after resume.

## Realtime primary key

Flutter consumed `shared_countdowns` using the composite identity:

```text
couple_id
id
```

The execution confirmed:

* insert propagation;
* update propagation;
* correct separation of two rows using the same functional `id`;
* no merging of rows from different couples;
* correct Home and Countdown rendering;
* no stale row after session changes.

## Scenario matrix

```text
C01 PASS
C02 PASS
C03 PASS
C04 PASS
C05 PASS
C06 PASS
C07 PASS
C08 PASS
C09 PASS
C10 PASS
C11 PASS
C12 PASS
C13 PASS
```

## Clients

```text
Chrome + Android physical device
```

## Supabase Studio verification

```text
Two shared_countdowns rows with id = main and different couple_id values: YES
Two calendar_events rows with source_key = countdown_main and different couple_id values: YES
Duplicates within the same couple: NO
```

Full UUID values, account details, credentials, and tokens were not recorded.

## Automated validation baseline

The implementation had already passed:

```text
PostgreSQL: 384 assertions
Flutter: 199 tests
```

Validation commands:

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

* `shared_countdowns` is the source of truth, while Calendar is a best-effort synchronized projection.
* Countdown and Calendar updates are separate client-driven database operations and are not one atomic transaction.
* A temporary network or client failure may delay Calendar synchronization.
* Future server-side reconciliation may be required for stronger consistency guarantees.
* Two simultaneous native Android clients were not tested.
* Extended Android background lifecycle behavior was not tested.
* The separate Pairing automatic-refresh observation is outside this scope.

## Conclusion

Countdown passed local E2E validation for:

* composite couple-scoped identity;
* two couples using the same functional Countdown ID;
* active-member collaboration;
* Realtime insert and update behavior;
* Home integration;
* session isolation;
* Calendar synchronization;
* per-couple Calendar source-key uniqueness;
* concurrent client updates;
* date and timer behavior;
* Android background and foreground recalculation.

No blocking Countdown defect was observed during this execution.

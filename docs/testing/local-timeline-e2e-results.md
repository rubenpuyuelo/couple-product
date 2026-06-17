# Local Timeline E2E Results

## Execution date

```text
2026-06-17
```

## Scope

This execution validated Timeline as a couple-isolated aggregate of Calendar data and private Calendar images.

The execution used only the local development environment:

```text
Backend: Supabase local in Docker
Email: Mailpit local
Client A: Flutter Web in Chrome
Client B: Android physical device
```

No remote Supabase project was accessed.

No real accounts, personal data, private credentials, invitation tokens, signed URLs, or personal images were recorded.

## Result

```text
Timeline E2E scope: PASS
```

All planned scenarios completed successfully.

## Authentication and pairing

* Two fictitious users registered and confirmed their email addresses through local Mailpit.
* The users formed an active couple.
* Both clients accessed the protected product routes.
* Timeline loaded without exposing data belonging to another couple.

## Calendar event aggregation

* An event without a photo appeared automatically in Timeline on both clients.
* Editing the event propagated to both clients.
* Deleting the event removed it from both clients.
* Multiple events remained correctly ordered by date.
* Realtime updates did not require a manual Timeline refresh.

## Private event photos

* A private photo attached to an event appeared in Timeline on both clients.
* Reloading Timeline generated usable temporary private access again.
* Deleting the photo removed it from both clients.
* Photos remained associated with the correct events.
* Multiple images were not mixed between Timeline entries.

## Day memories

* A day memory appeared in Timeline on both clients.
* A private image attached to the memory appeared on both clients.
* Deleting the memory removed it from both clients.
* Deleted images and memories did not reappear after refreshing the view.

## External music artwork

* External music artwork continued to load as an external image.
* The artwork was not interpreted as a Supabase Storage object path.
* External artwork was not passed through the private Calendar image renderer.

## Session isolation

* Logging out removed access to protected routes.
* Back navigation did not restore Timeline.
* A later user session did not briefly display Timeline images belonging to the previous user.
* Late asynchronous image operations did not expose previous-user content.
* No signed URLs, JWTs, or internal Supabase errors appeared as visible application text.

## Couple isolation

A second fictitious couple was created.

* The second couple could not see events, memories, or photos belonging to the first couple.
* The second couple could create and view its own Timeline content.
* Editing or deleting content belonging to the second couple did not alter the first couple's Timeline.
* Returning to the first couple showed only the first couple's content.

## Private Storage behavior

* Timeline loaded Calendar images using temporary signed access.
* Timeline did not use the public Storage object endpoint.
* Attempting to use the equivalent public object path failed.
* Private bucket and object-path references remained separate.
* Signed URLs were not persisted in Timeline entries or PostgreSQL.

## Scenario matrix

```text
T01 PASS
T02 PASS
T03 PASS
T04 PASS
T05 PASS
T06 PASS
T07 PASS
T08 PASS
T09 PASS
T10 PASS
T11 PASS
T12 PASS
T13 PASS
T14 PASS
T15 PASS
T16 PASS
T17 PASS
T18 PASS
T19 PASS
T20 PASS
T21 PASS
T22 PASS
T23 PASS
T24 PASS
```

## Clients

```text
Chrome + Android physical device
```

## Automated validation baseline

The implementation had already passed:

```text
PostgreSQL: 325 assertions
Flutter: 185 tests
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

* Timeline remains an aggregate consumer of Calendar rather than an independent backend domain.
* Its three Realtime streams may briefly emit intermediate aggregate states.
* Signed URLs retain their temporary validity after issuance.
* Client or browser caches may temporarily retain downloaded image bytes.
* Music artwork depends on an external provider.
* Storage and PostgreSQL operations are not a single atomic transaction.
* Two simultaneous native Android clients were not tested.
* Background lifecycle, FCM, and Android widgets were outside this scope.

## Conclusion

Timeline passed local E2E validation for:

* couple-isolated relational data;
* Realtime creation, update, and deletion;
* private Calendar event photos;
* private day-memory images;
* external music artwork;
* session changes;
* logout protection;
* isolation between two independent couples;
* rejection of public Calendar Storage access.

No blocking Timeline defect was observed during this execution.

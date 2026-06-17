# Local Calendar Storage E2E Results

Date:

```text
2026-06-17
```

## Scope

This execution validated the Calendar private Storage flow introduced by the Calendar Storage isolation change.

The execution used only the local development environment:

```text
Backend: Supabase local in Docker
Email: Mailpit local
Client A: Flutter Web in Chrome
Client B: Android physical device
```

No remote Supabase project was accessed.

No private application data, real credentials, real email addresses, invitation tokens, signed URLs, or personal images were used or recorded.

## Result

```text
Calendar Storage scope: PASS
```

All planned Calendar Storage scenarios completed successfully.

## Executed scenarios

### Authentication and pairing

* User A registered, confirmed the fictitious email address, and signed in.
* User A created a couple and generated an invitation.
* User B registered, confirmed the fictitious email address, and signed in.
* User B accepted the invitation.
* The couple reached the active state.
* Both users accessed the protected product routes.

### Event photos

* An event was created.
* A private event photo was uploaded from one client.
* The other couple member could view the photo.
* Reloading and reopening the view generated usable private image access again.
* The photo refreshed correctly between clients.
* Either active couple member could remove the shared photo.
* The removed photo disappeared from both clients.

### Day memories

* A day memory with a private image was created.
* The other couple member could view it.
* The other active member could remove it.
* The deletion propagated to both clients.
* Reloading did not restore the deleted image or expose a broken reference.

### Private bucket behavior

* Calendar images were loaded through temporary signed access.
* Calendar did not use the public Storage object endpoint for the tested images.
* Attempting to access the equivalent public object path failed.
* Signed URLs and internal Storage errors were not exposed as visible application text.

### Logout and session change

* Logout removed access to protected routes.
* Back navigation did not restore Calendar.
* A later session did not briefly display the previous user's Calendar images.
* Late image-loading operations did not expose raw errors or signed URLs.

### Couple isolation

A second fictitious couple was created.

* The second couple could not see the first couple's events, memories, or photos.
* The second couple could create its own Calendar data and upload its own private image.
* Each couple saw only its own relational data and private Calendar objects.

### Event deletion and object cleanup

An event containing a private photo was deleted.

For this execution:

```text
EVENT_DELETE_ORPHAN: PASS
```

The tested object did not remain visible as an orphan after the event deletion flow.

This successful execution does not make the client-side Storage and PostgreSQL cleanup transactional. A failure between operations can still leave a private orphan, so future server-side reconciliation or cleanup remains recommended.

## Scenario matrix

```text
S01 PASS
S02 PASS
S03 PASS WITH OBSERVATION
S04 PASS
S05 PASS
S06 PASS
S07 PASS
S08 PASS
S09 PASS
S10 PASS
S11 PASS
S12 PASS
S13 PASS
S14 PASS
S15 PASS
S16 PASS
S17 PASS
S18 PASS
S19 PASS
S20 PASS
S21 PASS
S22 PASS
S23 PASS
S24 PASS
S25 PASS
S26 PASS

EVENT_DELETE_ORPHAN: PASS
```

## Observed issue outside the Calendar Storage scope

After the invited partner accepted the invitation, the other client did not automatically transition from the pairing flow to the product Home screen.

A manual refresh caused the client to load the active couple state and enter Home successfully.

Observed behavior:

```text
Invitation acceptance: successful
Couple state transition to active: successful
Automatic router/UI reaction on the other client: failed
Manual refresh: successful
```

This is a reactive Pairing/router issue, not a Calendar Storage isolation failure.

It must be addressed in a separate code change so that the client observes the remote pairing-state transition and refreshes the protected router automatically.

## Known limitations

* Signed URLs have a ten-minute validity window.
* Logout or couple disconnection does not revoke an already issued signed URL immediately.
* Browser or image caches may retain downloaded bytes.
* Storage and PostgreSQL operations are not one atomic transaction.
* Client compensation is best-effort and cannot guarantee that private orphan objects never occur.
* The test used Chrome plus one physical Android device.
* Two simultaneous native Android clients were not tested.
* Background lifecycle, FCM, and Android widgets were not part of this execution.

## Conclusion

The Calendar Storage change passed the planned local E2E validation for:

* private buckets;
* signed image access;
* shared access within an active couple;
* cross-couple isolation;
* uploads;
* individual deletion;
* logout;
* refresh;
* event deletion in the tested execution.

The separate Pairing automatic-refresh defect remains open and must be fixed in a dedicated branch.

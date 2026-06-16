# Local Auth Pairing E2E

This runbook validates Couple Product against the local Supabase Docker stack
only. Do not run `supabase login`, `supabase link`, `supabase db push`, commands
with a remote project ref, or commands against the private application backend.
This branch prepares the local Android E2E infrastructure, but no Android A/B
manual run has been executed here because no Android devices are currently
detected. Treat multidispositivo scenarios as prepared, not validated, until a
real run records `PASS`, `FAIL`, or `SKIPPED` in a results file.

Do not create `docs/testing/local-auth-pairing-e2e-results.md` until a real run
has been executed. Keep sanitized, versionable results separate from local logs,
screenshots, and other unsanitized evidence.

## Requirements

- Docker running locally.
- Node/npm available for `npx supabase`.
- Flutter.
- Android SDK/ADB.
- Two Android emulators, two Android devices, or one of each.
- Two PowerShell terminals.
- A browser for the local Supabase email catcher.

## Start

```powershell
.\tool\local_e2e\start-local.ps1
.\tool\local_e2e\open-mailpit.ps1
flutter devices
```

Start one app instance per Android device:

```powershell
.\tool\local_e2e\run-android.ps1 -DeviceId "<DEVICE_A>"
```

```powershell
.\tool\local_e2e\run-android.ps1 -DeviceId "<DEVICE_B>"
```

If `flutter devices` and `adb devices` report different identifiers for the
same Android target, pass the exact Flutter id as `-DeviceId` and the exact ADB
serial from `adb devices` as `-AdbSerial`.

The scripts generate `.dart_tool/local_e2e/supabase.local.json` with only
`SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. The key is not printed in full.
On Android devices and emulators, the script first uses `adb reverse` for the
detected local Supabase API port and the generated URL remains
`http://127.0.0.1:<API_PORT>`. If `adb reverse` is unavailable for a standard
Android emulator, use the emulator host address `http://10.0.2.2:<API_PORT>` in
a temporary local dart-define file. A physical device without `adb reverse`
needs a LAN URL that is reachable from the device and allowed by the host
firewall. Do not hardcode any of these URLs into product files.

## Test Data

Use unique fictitious addresses only:

```text
e2e-a-<timestamp>@example.test
e2e-b-<timestamp>@example.test
e2e-c-<timestamp>@example.test
e2e-d-<timestamp>@example.test
```

Use fictitious local-only passwords. Do not store passwords, full emails, UUIDs,
JWTs, anon keys, service-role keys, invite tokens, or screenshots containing
sensitive values.

## Scenario A/B

### User A

1. Open Register.
2. Enter a fictitious display name, email A, and fictitious local password.
3. Verify the app shows email confirmation.
4. Open the local email catcher.
5. Open the message for A.
6. Confirm with the local confirmation link in the browser.
7. Return manually to the app.
8. Go to Login.
9. Sign in as A.
10. Verify Pairing appears.
11. Create a couple.
12. Create an invite.
13. Copy the token only long enough to enter it on device B.

Do not save the invite token in files, documentation, terminal output, or
screenshots.

### User B

1. Register with email B.
2. Verify email confirmation appears.
3. Confirm B through the local email catcher.
4. Sign in as B.
5. Choose Join.
6. Paste the token exactly.
7. Confirm the couple becomes active.

Expected result:

- A and B enter the product.
- Both see active couple state.
- The invite screen stops being accessible.
- The temporary token disappears.
- No technical IDs, SQL details, or internal errors are shown.

## Wishlist

With A and B active:

1. A creates an item titled `E2E-AB-<timestamp>`.
2. B checks whether the item appears automatically, after refresh, or only after
   reopening the screen.
3. Record the real behavior. Wishlist currently subscribes to Supabase Realtime
   streams for wishlist rows, so automatic propagation is expected.
4. B changes a mutable field.
5. A verifies the change.
6. B deletes the item.
7. A verifies the deletion.

If Realtime should update automatically but does not, record the defect,
investigate Wishlist only, add a focused test when possible, and make the
smallest fix. Do not change tables or policies for this run.

## Second Couple and Isolation

1. Sign out on both devices.
2. Verify Back does not restore Home or Wishlist.
3. Register and confirm C and D.
4. Form a second couple C/D.
5. Open Wishlist.
6. Confirm `E2E-AB-<timestamp>` is not visible.
7. Create `E2E-CD-<timestamp>`.
8. Sign out C or D.
9. Sign in again as A.
10. Confirm A sees A/B data and does not see `E2E-CD-<timestamp>`.

Do not test isolation for other legacy features in this run.
Other legacy tables are not fully isolated by this E2E scope yet; the isolation
check in this runbook is limited to Wishlist. The private app does not
participate in this validation.

## Additional Cases

Invitation revoked:

1. Owner creates an invite.
2. Owner revokes it.
3. Another user tries to accept it.
4. The app shows a safe error.
5. The error does not include the token.

Token discarded:

1. Create an invite.
2. Hide or discard the token.
3. Verify it cannot be recovered from the app.
4. Generate a new invite.

Application restart:

1. With an active user, fully close the app.
2. Open it again.
3. Verify bootstrap, safe session restoration, Pairing load, later product
   access, and no Home display before loading completes.

Logout:

1. Open Account.
2. Sign out.
3. Verify Login appears.
4. Press Back.
5. Confirm protected data does not reappear.

## Validation Commands

```powershell
dart format lib test
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
npx supabase db reset
npx supabase test db
npx supabase db lint --level error
.\tool\local_e2e\status-local.ps1
.\tool\local_e2e\stop-local.ps1
.\tool\local_e2e\stop-local.ps1
git check-ignore -v .dart_tool/local_e2e/supabase.local.json
```

## Stop

```powershell
.\tool\local_e2e\stop-local.ps1
```

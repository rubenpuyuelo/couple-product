# Local Auth and Pairing E2E Results

## Execution

* Date: 2026-06-17
* Environment: Windows
* Backend: local Supabase Docker stack
* User A client: Flutter Web on Google Chrome
* User B client: Flutter Android on a physical device
* Email confirmation: local Mailpit
* Remote Supabase access: not used
* Original private application: not involved

## Result summary

The local authentication, couple pairing and shared Wishlist flow completed successfully using two independent clients connected to the same local Supabase stack.

## Test matrix

| Scenario                                      | Result | Notes                                                   |
| --------------------------------------------- | ------ | ------------------------------------------------------- |
| Start and reset local Supabase                | PASS   | Migrations applied successfully                         |
| Register user A                               | PASS   | Fictitious local test account                           |
| Confirm user A email through Mailpit          | PASS   | No external email service                               |
| Sign in user A                                | PASS   | Authenticated session restored correctly                |
| Create couple as user A                       | PASS   | Couple entered forming state                            |
| Generate invitation                           | PASS   | Plain token displayed once                              |
| Register user B                               | PASS   | Fictitious local test account                           |
| Confirm user B email through Mailpit          | PASS   | No external email service                               |
| Sign in user B                                | PASS   | Pairing onboarding displayed                            |
| Accept invitation as user B                   | PASS   | Couple became active                                    |
| User A enters protected product               | PASS   | Active couple required                                  |
| User B enters protected product               | PASS   | Active couple required                                  |
| Invitation screen disappears after activation | PASS   | Router reacted to pairing state                         |
| Shared Wishlist item created by A             | PASS   | Visible to the active couple                            |
| Wishlist item visible to B                    | PASS   | Shared couple access confirmed                          |
| Wishlist item updated by B                    | PASS   | Shared modification confirmed                           |
| Updated item visible to A                     | PASS   | Cross-client refresh confirmed                          |
| Wishlist item deleted by B                    | PASS   | Shared deletion confirmed                               |
| Deleted item disappears for A                 | PASS   | Cross-client state confirmed                            |
| Logout redirects to Login                     | PASS   | Protected route access removed                          |
| Back navigation after logout                  | PASS   | Protected data did not reappear                         |
| Invitation token persisted                    | PASS   | Token was not recoverable after its temporary lifecycle |
| Remote Supabase project accessed              | PASS   | No login, link or db push commands used                 |

## Wishlist synchronization

Wishlist synchronization was tested between Chrome and a physical Android device.

Observed behavior:

* Creation propagated successfully between both clients.
* Updates propagated successfully between both clients.
* Deletion propagated successfully between both clients.

Record the exact observed refresh behavior here:

* Automatic through Realtime

## Isolation scope

The verified shared-data scenario was limited to `wishlist_items`.

Other legacy feature tables remain outside the completed couple-isolation model and were not treated as validated by this execution.

A complete A/B versus C/D second-couple isolation run should only be marked PASS when it has been executed explicitly.

## Security observations

* No service-role key was used by Flutter.
* No remote Supabase project was linked.
* No invitation token was written to documentation or logs.
* No real email address or password was used.
* Anonymous authentication was not used.
* Protected routes required an authenticated user and an active couple.

## Defects found

No blocking defect was observed during this execution.

## Pending validation

* Two native Android clients simultaneously.
* Android widget behavior.
* Push notifications.
* Android lifecycle/background behavior.
* Full second-couple A/B versus C/D isolation scenario, unless executed separately.
* Legacy feature tables other than Wishlist.

## Conclusion

The local Auth, email-confirmation, pairing, protected-routing and shared-Wishlist workflow passed successfully using Flutter Web and a physical Android device against the local Supabase Docker environment.

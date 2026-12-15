# Other-device sign-out

## Confirmed cause
Profile already called Auth signOut with scope `others`. AuthProvider listened to local authentication events and refreshed profiles, but did not periodically validate the session with the Auth server. Independent browsers do not share local sign-out events. The supplied logs include successful logout responses and a revoked refresh-token failure; they do not prove every remote device was logged out.

## Change
- Validate with Auth getUser immediately, every 15 seconds while visible, and on focus/visibility return.
- Clear only the revoked browser session for definite authentication failures; retain state on outages and ignore disposed checks.
- Prevent stale profile hydration from restoring user state after sign-out.
- Keep the initiating device signed in (`others` scope), report failure without success, allow retry, and describe revocation accurately.
- No database, Auth settings, backend services, genuine accounts or business records changed. No publication.

## Verification
- Six focused tests passed: definite failures, valid sessions, periodic revocation, focus, outage preservation, cleanup and disposed responses; existing deactivation tests included.
- Running Profile tested in two isolated browser contexts, all external requests intercepted: failed logout shows error and permits retry; successful `others` leaves current device on Profile; remote session_not_found returns other browser to Sign In on focus. No page errors. Screenshots inspected.
- Preview build entry after source change: build OK (2026-12-15T12:31:39Z).
- Script and output: /tmp/browser/remote-signout/check.py and out.txt (temporary verification only).

## Limits
Not a live cross-device certification. No genuine account used and no existing synthetic live sessions supplied. The screenshots show the published custom domain, which will retain old frontend behavior until an authorized publication. Existing JWTs can remain usable by endpoints that check only token expiry; this frontend change is not immediate server-side token revocation. Hidden/offline devices check when they return online/visible.
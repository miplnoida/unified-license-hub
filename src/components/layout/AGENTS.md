# src/components/layout

- `AppShell` sends a signed-out visitor to sign-in (`loginRedirectPath`) before applying the package gate — the package setting is unreadable without a session, so the gate must never render its error to anonymous visitors.
- `AppShell` applies `forcedPasswordGate` before rendering anything: an account that must change its password gets only the password screen (no sidebar/header) and every other shell route redirects to it — so a page with a different or missing guard can never be opened first.

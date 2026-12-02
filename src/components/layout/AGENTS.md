# src/components/layout

- `AppShell` sends a signed-out visitor to sign-in (`loginRedirectPath`) before applying the package gate — the package setting is unreadable without a session, so the gate must never render its error to anonymous visitors.

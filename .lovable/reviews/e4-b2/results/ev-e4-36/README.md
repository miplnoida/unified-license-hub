# EV-E4-36 - Final security closure, 4 Dec 2026

## Applied
- 0082: optional browser fingerprint on registration codes. 0083: `profile_names` lookup (visibility identical to today's rules).
- Deployed: audit-export, registration-file-access, generate-license-certificate, application-acknowledgement (file returned after access check; 30-second link kept only for the published screens), send/verify-registration-otp, register-pre-licensee (browser binding; attempts protected), perform-workflow-action, perform-return-workflow-action, perform-registration-workflow-action (plain-text rewording only).
- App: all 20 storage link call sites (17 files) replaced by an access-checked fetch; non-displayable file types forced to download; 29 name reads in 25 files moved to the shared lookup.

## Evidence
- Second sign-in check, QA administrator account, rolled-back database test T1-T8: password-only refused on data requests; status and sign-out paths reachable; verified session accepted; code replay refused (same and other session); other session and session-less token refused; expiry and sign-out refuse again. Account read back unchanged (off), 0 session rows, 0 test codes. This is a database-level test with a simulated session, not a browser sign-in.
- Gate attached to the Data API role; restrictive rule present on stored files and three live-update tables; 0 accounts currently have the check switched on.
- Signed-out refusals: name lookup 401; audit export, certificate, acknowledgement file requests 401; registration file with a bad capability refused; workflow action 401.
- Tests: 5 download tests, 3 notice tests, 3 binding tests pass. Full regression result: see final report.

## Not done / not proven
- S7: pickers, lists and institution-name reads (about 22 reads) still use direct access; the profile read rule is unchanged. Tightening by regulator scope depends on item E (48 staff without a regulator).
- Downloads: a person who still has access can ask the storage service directly for a long-lived link. Closed by `sql/v14/post-publish-switch.sql` after publish (unapplied, operation names unverified).
- Notification-recipient signed-in test and browser second sign-in test: no QA session; on the QA checklist (M1, F1).
- Registration, password setup and download journeys not exercised in a browser.
- GitHub CI not confirmed.

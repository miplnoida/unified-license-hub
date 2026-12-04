# Final security closure and release readiness

Approving this plan switches the project to build mode and starts execution. No further approval rounds are needed for anything listed here.

## Execution order

1. **Commit and compatibility**
   - Commit all outstanding changes.
   - Compare the published site with the backend for complaint tracking, registration and password setup. Where the published screens still expect the older behaviour, keep a safe transition in the backend (no weakening of the access-code rule) and list exactly what a coordinated publish will switch over. Publishing itself stays with you.

2. **Parallel implementation**
   - S7: move all 58 screens to one shared, record-scoped name lookup. Existing profile access is removed only after every screen is migrated and names still show for legitimate viewers.
   - File downloads: files are streamed through the backend, which re-checks access to the owning record on every request, so a download stops working the moment access is revoked. Signed links are not handed to the browser.
   - Registration codes: bind each code to the browser session that requested it.
   - Workflow notices: staff with workflow configuration permission keep editing notice templates and recipient rules as today; a request raised from a screen can no longer override recipients or wording at send time.

3. **Authorization tests (no real email)**
   - Notification recipients: controlled QA records, queue and log checks only.
   - Second sign-in check: verified on one controlled QA account (qa-e4-admin unless you name another) before security sign-off: password-only session refused on data, files, live updates and backend functions; allowed after the code; refused again after sign-out. The check is switched on for that account only for the test and switched back afterwards. If no QA session can be opened, sign-off stays withheld and the exact steps go to your analyst.

4. **Finding reconciliation**
   - Each of the 8 Critical, 62 Warning and 34 database Warning findings is checked against current code and marked Fixed, Contained, Open or Not applicable with a reason. Nothing genuine is suppressed.

5. **One consolidated verification run**
   - Targeted tests for the newly changed areas as each group lands.
   - Then a single full regression, typecheck, build, lint baseline and one final deep scan.

6. **Reporting**
   - Update the QA checklist, the 369-case tracker and one short final GO/NO-GO report.

## Held or unchanged

- Item E is not deployed until regulator assignments are resolved.
- AML/CFT functional freeze, Apex memberships, Primary User containment and bulk intake containment remain.
- No business records changed, no real emails, no publishing, no role grants.
- Browser journeys are delegated to your QA analyst through the existing checklist; no case is marked PASS without that evidence.

## Credit use

- Reuse existing tests, scripts and evidence; no intermediate scans or repeated code review.
- Related fixes are grouped and tested together.
- Short progress notes only.

## Technical details

- S7: a shared hook backed by a server routine that returns display names only for people attached to records the caller can read; `profiles` read rules are tightened in a later migration once all screens use it.
- Downloads: storage read rules stay private; an edge function re-checks record scope (`recordScope.ts`) on each request and streams the bytes with `Content-Disposition: attachment`; the app fetches to a Blob and saves it. Existing direct signed-URL call sites are moved to this path.
- Registration: a session token stored with the code record and checked in `verify-registration-otp` and `register-pre-licensee`; uniform answers kept.
- Workflow notices: send-time recipient/template/wording fields honoured only under `__workerGate`, matching `dispatch-notification-event`; stored configuration edits remain governed by the existing workflow configuration permission.
- Each database change is its own migration with in-change assertions and a rollback script that never re-grants client access.

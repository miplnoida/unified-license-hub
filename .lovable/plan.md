# Final security closure and release readiness

Approving this plan switches the project to build mode and starts execution. No further approval rounds are needed for anything listed here.

## Execution order

1. **Commit and compatibility**
   - Commit all outstanding changes.
   - Compare the published site with the backend for complaint tracking, registration and password setup. Where the published screens still expect the older behaviour, keep a safe transition in the backend (no weakening of the access-code rule) and list exactly what a coordinated publish will switch over. Publishing itself stays with you.

2. **Parallel implementation**
   - S7: move all 58 screens to one shared, record-scoped name lookup. Existing profile access is removed only after every screen is migrated and names still show for legitimate viewers.
   - File downloads: short-lived, revocable links issued only after a read check on the owning record.
   - Registration codes: bind each code to the browser session that requested it.
   - Workflow notices: only trusted backend callers may choose recipients or wording.

3. **Authorization tests (no real email)**
   - Notification recipients: controlled QA records, queue and log checks only.
   - Second sign-in check: rolled-back database tests plus signed-out and pending-session refusals. No account is enabled for it; what needs a signed-in QA session is listed for your analyst.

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
- Downloads: storage read rules stay private; an edge function re-checks record scope (`recordScope.ts`) before signing a short-lived URL.
- Registration: a session token stored with the code record and checked in `verify-registration-otp` and `register-pre-licensee`; uniform answers kept.
- Workflow notices: `__workerGate` check on recipient and template fields, matching `dispatch-notification-event`.
- Each database change is its own migration with in-change assertions and a rollback script that never re-grants client access.

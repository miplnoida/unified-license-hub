# Security remediation — execution order for today

This is the work list I will execute as soon as it is approved; plan mode is the only reason nothing has changed yet. It is short on purpose.

## Where things stand (checked now, read-only)

- The saved deep scan is marked incomplete and every finding in it is dated 3 Dec 09:03-14:11 UTC, before changes 0066-0073. It lists 14 Critical and 70 Warning code findings (your panel groups them as 9 and 59), plus 38 Warning and 29 informational database findings, no database Critical. Dependency and connector scans are clear.
- Confirmed already closed in the live system (will be verified, not rebuilt):
  - Screening "verified" flag: protection trigger is present on the connections table.
  - Second sign-in check: the browser no longer trusts its own stored marker; the central server gate from 0069 is in place; no account has the second check switched on (0).
  - File extraction: caller file-scope check is in the deployed code.
  - Expire-all-licences routine: signed-in accounts can no longer run it.
  - Formula-safe exports: shared helper used in 19 of the 23 files that produce spreadsheets.
- Confirmed still open in the live database: five routines any signed-in account can run where I found no caller check by keyword (review-access probe, correspondence attachment, two address-link routines, licensing readiness = DEF-E4-73). Their bodies must be read before changing them.
- Not yet confirmed either way (first step of each batch): notification sending paths, invited-account claim after 0065, duplicate-complaint decision after 0068, staff guidance, and the 50-odd warnings below.

## Batch 1 — Authentication

1. Re-check each of the six "skip the second sign-in check" Criticals and the invited-account Critical against current code and database; record evidence per finding.
2. Close any gap found on a route or routine the central gate does not cover. No account gets the second check switched on.
3. Registration warnings: uniform responses so nobody can learn whether an address exists, is verified or hit a limit; per-requester attempt limits so one person cannot exhaust another's codes; registration links built from the configured site address, never the request's Origin.

## Batch 2 — Notifications

1. Verify the four email/notification Criticals against the deployed functions (trusted server callers only, recipients and wording derived on the server).
2. Apply the same shared trusted-caller control to the remaining paths: inbox notifications, workflow and return-workflow content/recipient overrides, sector reviewer look-ups that accept caller filters, acknowledgement creation and delivery state by read-only users.
3. Test-send functions (two providers): recipient restricted to the caller's own verified address; no email is sent during testing.
4. Credential emails from user creation: only to the address of the account being created, inside the creator's scope.
5. Remove recipient addresses from failure logs and job diagnostics.

## Batch 3 — Authorization

1. Verify the duplicate-complaint and screening-verified Criticals; close forced escalation by view-only staff and out-of-scope triage.
2. User creation cannot grant supervisor or other protected roles; licence actions limited to the caller's regulator scope.
3. Saved reports and schedules run only by their owner or an authorised administrator.
4. Application assessment and sufficiency checks limited to applications the caller may act on; screening findings limited to the caller's assessment scope.
5. Examination and finding pages: page gate aligned with the database rule per domain.

## Batch 4 — Database and storage

Sensitive items are prepared with exact statements, impact, tests and rollback in one package (v13), each individually approvable. Already-approved classes (closing internal routines to client roles, as in 0057/0070) are applied directly after dependency checks; anything that changes who may read or write business records waits for your yes.

- Five open routines above: add caller checks or close to clients.
- Legal referral cannot be inserted already "completed"; documents cannot be self-approved; AI insight acceptance not by its creator; membership managers cannot grant themselves access; required information requests cannot be skipped; deactivated committee members and former institution members lose read access; attachment ownership bound to the uploader; public complaint history requires the tracking credential, not just an email.
- Shared file links: stop working after revocation.
- 38 database warnings: each classified as fixed, justified with evidence (public reference lists such as countries and sectors), or added to the package.
- S7, all-regulators item E and package v7 items 3-7 stay as they are, pending your separate approval.

## Batch 5 — Common weaknesses

- Formula-safe helper applied to the remaining 4 export files, with a guard test that fails if a new export skips it.
- Closure printout and any other place that renders stored text as page markup: sanitised through the existing helper.
- Connection tests: destination allow-list, private and internal addresses refused.

## Verification and report

- Targeted tests per batch (rolled back, no business rows changed), signed-out and forged-caller refusals, then one full regression, build, typecheck and lint baseline.
- Fresh quick and deep scans after the last change; every one of the 84 + 67 findings gets a line: fixed, already fixed, justified, or pending approval.
- Tracker, evidence (EV-E4-33), defect register and roadmap updated.
- Final GO / NO-GO.

## What can prevent a GO today

- Signed-in verification still needs QA sessions I am not permitted to open; fixes stay "Fixed - Verification Pending" until then.
- Items in package v13, S7 and item E need your approval before they are applied.
- The deep scan takes time and has returned incomplete twice; a clean result cannot be claimed until one completes.
- GitHub pipeline status cannot be read from here.

## Unchanged

Business records, legitimate permissions, maker-checker rules, Apex memberships, Primary User containment, AML/CFT freeze, bulk intake disabled. No scanner findings ignored, no real emails.

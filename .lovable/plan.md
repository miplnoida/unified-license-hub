# E4 Batch 1 — completion plan (synthetic institutions, access proof, safety evidence, GO/NO-GO)

Revised for the owner's Completion Approval (10 corrections) and the mandatory email-testing instruction, both received 2026-12-01.

## Guardrails that stay in force
- No publishing, no real payments, no external QA emails, no scheduler changes, no scanner bypass.
- AML-CLOSE-08/09 freeze, D2, SEC-01 and all earlier holds untouched. No existing business or demo record is edited or deleted.
- Positive journeys run only through the normal screens as QA accounts. Direct backend calls are used only to read, or to prove that something is refused.
- No additional operational roles are assigned in this batch. Nothing is fixed in this batch; defects are recorded only.
- Email testing: no real emails for functional testing. Notification behaviour is verified with mocked providers, the notification queue, the delivery log and in-app notifications. Real delivery, if ever essential, is at most 1–2 emails in the whole of E4, only to a mailbox you name, only after your approval; none is planned in Batch 1. No test email to any existing employee, administrator, applicant or licensee. Historical failed or processing emails are never retried. Genuine business notifications are not disabled or interrupted.
- No completed check is repeated (reset switch, origin stamp probes, mocked-provider tests, signed-out refusals, offline regression).

## Confirmed starting point (read today)
- Five QA employees exist and are active: admin, officer, supervisor, analyst, approver (`@qa.olras.invalid`), each with one role. No secondary roles.
- Reset switch is off. Six regulators exist, one of them the QA-only "QA-B1 Regulator". One synthetic institution from E3 exists ("QA-E3 Registration Applicant Ltd"); the E3 QA accounts are inactive.
- Email delivery log: 800 processing, 205 failed, 617 skipped (72 failed was the earlier reviewed subset; step 6 reconciles the figure).
- Scanner posture: 79 files pending scan, 11 clean, 7 legacy unverified. No scanning service configured.
- Role tables: the sign-in role table accepts changes only from a Super Admin; the secondary role table accepts inserts from anyone holding the built-in "admin" level. The QA Approver account received that "admin" level automatically from its role when the QA administrator created it. This is directly relevant to DEF-E4-01 and is examined in step 8.

## Order of work
1 (sign-in) → 6 (email classification, must finish before any notification-generating journey) → 5a (payment isolation review) → QA-B2 instruction sheet to owner → 2, 3 (institutions and users) → 4 (access) → 7 (notification verification) → 8 (DEF-E4-01) → 9, 10.

## Steps

### 1. Sign-in and effective permissions for the five QA employees
- Sign in through the normal login page as each account (forced password change on first sign-in), capture the landing page and visible menu.
- Read each account's effective permission list from the server and compare it with its role definition. Record any permission that is present but not expected, or expected but missing.
- If a temporary password is no longer available, it is reset by the QA administrator through User Management (no email leaves; already proven).

### 2. Synthetic institutions
Target set, all clearly named "QA-E4 …":

```text
QA-B1 Regulator            QA-B2 Regulator (new, QA-only)
 ├─ Institution A (E3, existing, read-only reference)
 ├─ Institution B (new)      └─ Institution C (new)
```

- Institution B: created by the supported route — public registration with a QA address → registration approval → application under the QA-B1 category (existing QA form, QA fee, QA approval workflow from E3) → simulated payment (only after step 5) → officer review → approver decision → licence issued.
- Institution C: same route under a second QA-only regulator "QA-B2" with its own sector, sub-sector, category, one form, one EC$10 fee and a two-step approval workflow.
- QA-B2 set-up is done by you as Super Administrator. I first confirm each screen address and field name from the app, then give you one instruction sheet: relative page addresses, exact field values and the order of steps (regulator → sector → sub-sector → category → form → fee → workflow). The QA administrator receives no extra role.
- Isolation: every QA-B2 item is named "QA-B2 …" and attached only to the QA-B2 regulator. After you finish, I verify read-only that nothing is linked to a genuine regulator, sector, form, fee or workflow. Where a QA item must be visible on a public screen (the sector on public registration), that exposure is recorded with its switch-off step.
- Registration code capture (approved): switched on for `@qa.olras.invalid` only, before-state and undo saved; authorization, expiry, single-use and rate-limit controls are left exactly as they are and re-checked; switched off immediately after the B and C registrations and confirmed off.
- Documents uploaded during these journeys stay "pending scan". Any step that requires a clean scan result is recorded as Blocked, not bypassed.

### 3. QA applicant, Primary User and Secondary User accounts
- Applicant: the registrant of each institution (created by registration).
- Primary User: the supported provisioning and assignment process is identified from the app and then exercised for B and C. Automatic provisioning at licence approval is not assumed: after approval I check whether the account, its role and its institution link actually exist. If they do not, the supported manual route (portal users on the licensee detail screen) is used, and the failure is logged in the defect register.
- Secondary User: requested by the Primary User through the existing portal-user request (authorisation letter upload → officer review → different officer decides). If the letter must be scan-clean to proceed, the Secondary User for that institution is recorded as Blocked by scanner.
- All addresses `@qa.olras.invalid`; each new account checked in the QA identity registry and for zero outbound email.

### 4. Positive and negative access scenarios (synthetic records only)
- Before any cross-scope test: read and record the actual regulator of each institution, application and licence, and the actual institution link and role of every QA external user. Tests start only if these match the intended set-up.
- Cross-scope tests run in both directions (B → C and C → B; QA-B1 → QA-B2 and QA-B2 → QA-B1).
- Positive: each external user sees its own institution, application, licence and payments; each QA employee can open what its role allows on QA-B1 / QA-B2 records.
- Negative, institution level: B's Primary and Secondary Users cannot read or act on A's or C's records (screens, direct page addresses, and read-only server calls).
- Negative, cross-regulator: QA-B1-scoped activity cannot read QA-B2 records and the reverse.
- Negative, role level: applicant cannot reach licensed-only pages; Secondary User cannot do Primary-only actions; analyst cannot decide; officer cannot approve own review.
- Every refusal recorded with who, what, expected and actual. A read that succeeds where it should be refused is logged as a defect, not fixed.

### 5. Simulated payment isolation (before any payment)
- Re-confirm from source and live settings that the payment step makes no outbound call, that the gateway connection is inactive, and that no payment-related secret is in use.
- Then perform one EC$10 payment on Institution B's application and confirm: record stored locally, receipt numbered, no outbound request in function logs, no email leaves. Only after that is Institution C's payment made.
- If any outbound call is found, payments stop and both applications are recorded as Blocked.

### 6. Classification of processing and failed email rows (read-only; completed before steps 2–4 and 7)
- Group all 800 processing and all 205 failed rows by age, activity type, recipient kind (QA / internal / external), origin state, attempt count and last error.
- Classify each group: stuck-and-abandoned, provider rejection, invalid address, held test email, or still eligible for retry by an active job.
- Reconcile the 617 skipped rows: why each group was skipped (held test email, preference, missing address, other) and whether any should not have been.
- Explain the difference between the 72 failed rows reviewed earlier and the 205 now counted.
- Trace every retry path (retry function, retry worker, failure sweep, any scheduled job) and state for each whether it can pick up these rows and whether the origin check stands in front of it. An uncontrolled path is reported at once and journeys do not start until you decide. No row is changed, retried or deleted. Output: `.lovable/reviews/e4-b1/email-row-classification.md`.

### 7. Notification verification per activity (simulated only)
One controlled QA action for each: registration, application, licence, payment, complaint, correspondence, declaration, password reset. Wherever a journey in steps 2–4 already produces the event, that event is used instead of a separate action.
- For each activity, from the queue, delivery log and in-app notifications: trigger fired, template selected, recipients resolved, dynamic values filled in, attachments referenced, origin state, held status, and zero provider calls in the function logs.
- Template content and retry behaviour (attempt counting, back-off, final failure) are checked with mocked providers in offline tests; tests are added only where an activity has no case (test files only).
- Password reset is exercised for a QA account only. Complaint and declaration use synthetic records against Institution B.
- Results are recorded in two separate columns: "simulated verification" (filled in) and "actual provider delivery" (stated as not performed). No case is described as delivered.
- Any provider call for a QA action stops the batch immediately and is reported. Genuine notifications arriving during the window are observed only, never held or altered.

### 8. DEF-E4-01 — confirmation without changing anything
- Record it in the defect register (it is currently only in the tracker).
- Source review: the account-creation function and every other path that writes role assignments.
- Live policy inspection: role-table rules, protections and triggers as they exist now, documenting exactly which callers can add role rows.
- Non-mutating authorization checks: read-only calls under QA sign-ins showing what each account can see and which permission answers; requests that the source shows are refused at the permission check before anything is created (for example a QA account without user-management permission). No request that could create an account or a role row is sent.
- Documented observation from existing data: an account created by the Security Administrator received the built-in "admin" level through its role mapping.
- No role-table write is attempted, rolled back or otherwise. No Super Administrator grant is attempted. If runtime proof would need either, the defect stays "source- and policy-confirmed, runtime not exercised".
- Remediation is listed as the first activity of Batch 2, with proposed approach and undo for your approval there.

### 9. Scanner
- Remains Blocked. Record the current pending counts and list every Batch 1/2 test case that depends on a clean scan. None of them is marked passed.

### 10. Records and assessment
- Update `.lovable/reviews/functional-tracker.md` (E4 Batch 1 section) and `roadmap.md` with actual results.
- Add a workbook batch file for E4 Batch 1 and apply it to the certification workbook using the existing apply script; no case is marked PASS without browser or server evidence.
- Update the defect register with DEF-E4-01 and anything found in steps 1–8.
- Extend `.lovable/reviews/e4-b1/` with: accounts and institutions created, QA-only configuration created, and an exact cleanup checklist (accounts to block, sessions, QA-B2 records to retire, code capture to switch off).
- Deliver a consolidated GO / NO-GO for Batch 2 with the criteria below.

## GO / NO-GO criteria for Batch 2
A GO authorizes security remediation of DEF-E4-01 first; it does not authorize unrestricted functional certification while that defect is open.
GO only if all hold: five employees sign in with expected permissions; institutions B and C exist with verified regulator and institution assignments and Applicant, Primary and (unless scanner-blocked) Secondary Users; no cross-institution or cross-regulator read succeeded in either direction; payment isolation proven; zero provider calls across all eight activities; all processing, failed and skipped rows classified with no uncontrolled retry path; code capture confirmed off again; business record counts unchanged. Scanner-dependent cases are carried as Blocked.

## Owner involvement (only these)
1. QA-B2 configuration as Super Administrator, following the instruction sheet.
2. Any Super Admin-only screen action that turns out to be needed mid-journey, raised one at a time with the exact reason.
3. Any genuinely new approval (for example an uncontrolled retry path, or a request for a real test email, which is not planned).

## Technical details
- Data changes in this batch: only records created through the screens by QA accounts (and by you for QA-B2), plus the approved code-capture settings row, switched on and off again, with before-state and undo in `.lovable/reviews/e4-b1/`.
- No migrations, no function deployments, no policy or grant changes, no changes to `src/` other than test files.
- Read-only verification uses the read-only database role; refusal tests use the QA accounts' own sign-ins against the public interface.
- Browser scripts live under `/tmp/browser`, one folder each; credentials are never written to the repository or chat.

# E4 Batch 1 — completion plan (synthetic institutions, access proof, safety evidence, GO/NO-GO)

## Guardrails that stay in force
- No publishing, no real payments, no external QA emails, no scheduler changes, no scanner bypass.
- AML-CLOSE-08/09 freeze, D2, SEC-01 and all earlier holds untouched. No existing business or demo record is edited or deleted.
- Positive journeys run only through the normal screens as QA accounts. Direct backend calls are used only to read, or to prove that something is refused.
- No additional operational roles are assigned in this batch. Nothing is fixed in this batch; defects are recorded only.
- No completed check is repeated (reset switch, origin stamp probes, mocked-provider tests, signed-out refusals, offline regression).

## Confirmed starting point (read today)
- Five QA employees exist and are active: admin, officer, supervisor, analyst, approver (`@qa.olras.invalid`), each with one role. No secondary roles.
- Reset switch is off. Six regulators exist, one of them the QA-only "QA-B1 Regulator". One synthetic institution from E3 exists ("QA-E3 Registration Applicant Ltd"); the E3 QA accounts are inactive.
- Email delivery log: 800 processing, 205 failed, 617 skipped (72 failed was the earlier reviewed subset; step 6 reconciles the figure).
- Scanner posture: 79 files pending scan, 11 clean, 7 legacy unverified. No scanning service configured.
- Role tables: the sign-in role table accepts changes only from a Super Admin; the secondary role table accepts inserts from anyone holding the built-in "admin" level. The QA Approver account received that "admin" level automatically from its role when the QA administrator created it. This is directly relevant to DEF-E4-01 and is examined in step 8.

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
- QA-B2 set-up needs Master Configuration, Form Builder, Fee Management and Workflow screens. The QA administrator (Security Administrator) is not expected to have these. See "Owner involvement" item 1.
- The registration code is read through the existing QA code capture, which must be switched back on for QA addresses only (it was switched off in the E3 cleanup). See "Owner involvement" item 2.
- Documents uploaded during these journeys stay "pending scan". Any step that requires a clean scan result is recorded as Blocked, not bypassed.

### 3. QA applicant, Primary User and Secondary User accounts
- Applicant: the registrant of each institution (created by registration).
- Primary User: provisioned by the existing licence-approval onboarding for B and C.
- Secondary User: requested by the Primary User through the existing portal-user request (authorisation letter upload → officer review → different officer decides). If the letter must be scan-clean to proceed, the Secondary User for that institution is recorded as Blocked by scanner.
- All addresses `@qa.olras.invalid`; each new account checked in the QA identity registry and for zero outbound email.

### 4. Positive and negative access scenarios (synthetic records only)
- Positive: each external user sees its own institution, application, licence and payments; each QA employee can open what its role allows on QA-B1 / QA-B2 records.
- Negative, institution level: B's Primary and Secondary Users cannot read or act on A's or C's records (screens, direct page addresses, and read-only server calls).
- Negative, cross-regulator: QA-B1-scoped activity cannot read QA-B2 records and the reverse.
- Negative, role level: applicant cannot reach licensed-only pages; Secondary User cannot do Primary-only actions; analyst cannot decide; officer cannot approve own review.
- Every refusal recorded with who, what, expected and actual. A read that succeeds where it should be refused is logged as a defect, not fixed.

### 5. Simulated payment isolation (before any payment)
- Re-confirm from source and live settings that the payment step makes no outbound call, that the gateway connection is inactive, and that no payment-related secret is in use.
- Then perform one EC$10 payment on Institution B's application and confirm: record stored locally, receipt numbered, no outbound request in function logs, no email leaves. Only after that is Institution C's payment made.
- If any outbound call is found, payments stop and both applications are recorded as Blocked.

### 6. Classification of processing and failed email rows (read-only)
- Group all 800 processing and all failed rows by age, activity type, recipient kind (QA / internal / external), origin state, attempt count and last error.
- Classify each group: stuck-and-abandoned, provider rejection, invalid address, held test email, or still eligible for retry by an active job.
- State explicitly whether any row could still be sent by a retry path and whether the new origin check covers it. No row is changed, retried or deleted. Output: `.lovable/reviews/e4-b1/email-row-classification.md`.

### 7. Notification safety per activity
One controlled QA action for each: registration, application, licence, payment, complaint, correspondence, declaration, password reset.
- For each: the queued event's origin state, the delivery log status (expected held/skipped), and zero provider calls in the function logs.
- Offline mocked-provider tests extended only where an activity has no existing case (test files only).
- Password reset is exercised for a QA account only. Complaint and declaration use synthetic QA records against Institution B.
- Any activity that produces a provider call stops the batch immediately and is reported.

### 8. DEF-E4-01 — backend confirmation without changing anything
- Record it in the defect register workbook (it is currently only in the tracker).
- Safe checks, in order:
  1. Read the live role-table rules and protections (already partly read above) and document exactly which callers can add role rows.
  2. As the QA administrator, send requests that must be refused before any account is created (invalid or missing fields plus an elevated role) to learn which check answers first. No account is created.
  3. Attempted direct writes to the role tables as QA administrator and as QA Approver, each wrapped so that it cannot persist (refusal expected; if it would succeed, it is rolled back and recorded as confirmed).
  4. Document the observed side-effect: an account created by the Security Administrator received the built-in "admin" level through its role mapping.
- No attempt is made to create or grant a Super Administrator. If the only remaining way to prove the defect is to create such an account, it stays "source-confirmed, runtime not exercised".

### 9. Scanner
- Remains Blocked. Record the current pending counts and list every Batch 1/2 test case that depends on a clean scan.

### 10. Records and assessment
- Update `.lovable/reviews/functional-tracker.md` (E4 Batch 1 section) and `roadmap.md` with actual results.
- Add a workbook batch file for E4 Batch 1 and apply it to the certification workbook using the existing apply script; no case is marked PASS without browser or server evidence.
- Update the defect register with DEF-E4-01 and anything found in steps 1–8.
- Extend `.lovable/reviews/e4-b1/` with: accounts and institutions created, QA-only configuration created, and an exact cleanup checklist (accounts to block, sessions, QA-B2 records to retire, code capture to switch off).
- Deliver a consolidated GO / NO-GO for Batch 2 with the criteria below.

## GO / NO-GO criteria for Batch 2
GO only if all hold: five employees sign in with expected permissions; institutions B and C exist with Applicant, Primary and (unless scanner-blocked) Secondary Users; no cross-institution or cross-regulator read succeeded; payment isolation proven; zero provider calls across all eight activities; email rows classified with no uncontrolled retry path; business record counts unchanged. Scanner-dependent cases and DEF-E4-01 are carried as stated limitations, with DEF-E4-01's effect on Batch 2 spelled out.

## Owner involvement (only these)
1. QA-B2 set-up: either you create the QA-B2 regulator and its taxonomy/form/fee/workflow as Super Administrator (I supply the exact field values), or you approve a temporary configuration role for the QA administrator so it is done under that account.
2. Approval to switch the QA registration-code capture back on for `@qa.olras.invalid` only (one settings row, undo recorded).
3. Any Super Admin-only grant that turns out to be needed mid-journey, raised one at a time with the exact reason.

## Technical details
- Data changes in this batch: only records created by QA accounts through the screens, plus the single code-capture settings row (item 2) with before-state and undo in `.lovable/reviews/e4-b1/`.
- No migrations, no function deployments, no policy or grant changes, no changes to `src/` other than test files.
- Read-only verification uses the read-only database role; refusal tests use the QA accounts' own sign-ins against the public interface.
- Step 8.3 uses rolled-back transactions only; nothing is committed.
- Browser scripts live under `/tmp/browser`, one folder each; credentials are never written to the repository or chat.

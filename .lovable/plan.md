# E2 execution: notification safety, approved fixes, functional testing

## 1. Notification safety (first, blocks all write testing)
- Capture current notification configuration (event configs, recipients, channels, templates) to a restore file.
- N1a: temporarily switch external email dispatch off for QA activity only; in-app stays on. Record exact change and restore SQL.
- N2a: build an isolated QA workflow routed only to QA roles/users under the QA regulator.
- Check every path: role change, workflow transition, credential email, OTP, password reset, reminders, escalations, approvals. Confirm none reaches a real mailbox.
- Move QA identities off public disposable mailboxes for anything sending credentials, OTPs or reset links.
- Suppression covers any QA-originated activity, even when the recipient is a real administrator; real business notifications are never switched off globally. Zero external emails confirmed before write testing resumes.
- After each test batch: read the notification queue, dispatch log and outbox; report counts.

## 2. Approved fixes (capture definition, grants and rollback first)
- B2: Communications feed uses `licensees.name`; Entity 360 timeline clears only its temporary working table with an explicit always-true condition. Confirm the cleared table is session-local temporary data; database safety settings stay unchanged. Retest Communications (applications, conduct investigations), Entity 360 timeline, F&P positions.
- G01, G08/G09/G10, G12: apply the exact reviewed SQL and rollback. Before G12 grants, confirm RLS, entity/organisation scope and refusal for unauthorized users.

## 3. D1 and D3
- D1: discount/exemption rules only, applied in priority order, active and within effective dates, same currency, rounded to 2 decimals, floor at zero, no stacking: only the single highest-priority applicable discount or exemption applies (no new columns; only existing fee-rule fields are used). Formula rules labelled "Not supported" in the UI. Existing invoices and payments untouched. Tested through a real QA application fee.
- D3: disabled duplicate rules add nothing to the score; with no custom rules, scoring stays as it is today. Tests cover normalization, thresholds and false positives. No auto-merge or delete.
- D2 stays on hold.

## 4. Public register and application visibility
- Public register only through a narrow read function exposing named public licence/institution fields. No table grants to anonymous visitors.
- Check primary, secondary, delegated, regulator and entity-scope access. Propose a correction only where authorized access is broken.

## 5. Functional browser testing (runs alongside 1 to 4 where unaffected)
Order: configuration/users/roles/form builder/workflow designer (including D4 preview and workflow publish/version/routing) → registration, Entity 360, Person 360 → application submit, correct, resubmit, review, approve, licence issue → F&P → post-licensing and lifecycle → fees, payments, reconciliation → returns → prudential → planning and thematic → examinations → findings and remediation → complaints, investigations, enforcement, appeals → correspondence, notifications, SLA → documents → dashboards, reports, operations.
- Routes taken from the route files only.
- Separate QA maker and checker users, plus QA applicant and licensee identities.
- Action-level checks, including server-side refusal of unauthorized actions.

## 6. Constraints
Shared database affects preview and test server. Business records preserved. No real emails. SEC-01 A/B/C held, AML-CLOSE-08 frozen, no publishing, no unapproved SQL or deployment.

- A blocked module is logged and testing moves on. Narrow frontend defects are fixed as found; any extra database or backend change needs approval.

## 7. Reporting
Update the existing tracker with outcomes. Report features passed out of 123, cases passed/failed/blocked/remaining out of 369, journeys out of 26, module-wise completion, fixes retested, open decisions, QA record IDs with role evidence, and notification checks.

## Technical details
- Notification tables: `notification_event_queue`, `notification_dispatch_log`, `notifications`, `notification_outbox`.
- Prepared B2 SQL: `/tmp/e1/ctf_fix.sql`, `/tmp/e1/e360_fix.sql` (to be re-checked against live definitions before applying).
- The QA approver currently holds legacy `admin`. Remove it, grant the least-privilege workflow role, and confirm maker and checker are different users and self-approval is refused.

# QA analyst: one list to unblock certification (3 Dec 2026)

Replaces `qa-assignment-matrix.md` and `qa-execution-prerequisites.md` as the working list (both kept for detail).
The assistant cannot open a session for a named account (refused three times; workspace admins and owners only),
and may not create replacement QA accounts. Every step below is done by a person in the normal screens.

## 1. Sign-in (each account, once per test session)
1. Open the preview, choose Sign in, enter the QA account's address and its current password.
2. If the forced password change appears, complete it and note the new password privately.
3. Tell the assistant in chat which account is signed in; it then drives that browser session.

## 2. Accounts needed
| Account | Used for | Needs before testing |
|---|---|---|
| qa-e4-admin | Web Users, deletion, roles, Institution 360, activity logs | Signed in. For scoped lists: QA-B1 regulator assigned by a Super Administrator |
| QA Officer | Applications review, complaints workspace, correspondence | Password reset by a Super Administrator; QA-B1 regulator |
| QA Approver | Final approval, access-request decision (must differ from reviewer) | Password reset; QA-B1 regulator |
| QA Analyst | Returns review, refusal cases | Password reset; QA-B1 regulator |
| QA Supervisor | Access-request review, reassignment | Password reset; QA-B1 regulator |
| qa-e3-primary | Institution portal journeys | Signed in (password known to the owner) |
| A QA Secondary user for QA-E3 | Delegated preparation and signing (T07-04) | Created by qa-e3-primary through an access request, approved by two different officers |
| One account with the second sign-in check on | Item A enforcement test | Owner to choose (question open in chat) |
The four inactive QA accounts stay untouched.

## 3. Test data (normal screens, QA-B1 only)
1. Post-licence services for the QA sector: activate renewal, variation and surrender and attach their forms (Admin > Post-licence services).
2. Returns: one return obligation for the QA sector with an open reporting period (Returns configuration), so New Return offers it.
3. Fees: the QA fee rows listed in `qa-execution-prerequisites.md` under "Fees".
4. One open deadline, one fit-and-proper request and one enforcement action for QA-E3 (for T07-05 and T07-06).
5. Second regulator QA-B2 with its own institution, for cross-regulator cases.

## 4. Cases waiting on a signed-in check (Fixed - Verification Pending)
- DEF-E4-59 officer approves normally; applicant refused. DEF-E4-57 bulk intake refused without Import.
- DEF-E4-26 second Primary User refused on screen. DEF-E4-49 access-request approval refusals and the no-account path.
- DEF-E4-30/35 Web Users listing per scope. DEF-E4-34 deletion of a QA account without activity.
- DEF-E4-31 correspondence drafts; correspondence list refresh after send. Institution 360 sections, including Regulatory history.
- DS-1, DS-3, DS-4, DS-5, DS-6, D1-D3 positive paths for legitimate users.
- T15-01-C staff-side view of complaint CMP-2026-000135.

## 5. Security closure checks added 3 Dec 2026 14:00 UTC (EV-E4-32)
Do these in order; tell the assistant the result of each or let it drive the signed-in browser.
1. Regression, any staff account (check off): sign in, open Dashboard, Applications, Complaints, Notifications, a document download and Help > User Manual. All must load as before.
2. Institution user (qa-e3-primary): open Help > User Manual. Entity 360, AI & human control and Demo playbook tabs must be absent and no "Internal only" chapter listed.
3. Staff: Help > User Manual shows all seven tabs with chapters.
4. Second sign-in test (one QA account only, never a genuine one): a Super Administrator switches the check on for the QA account in its profile. Sign in with password: only the code step appears. Before entering the code, open /applications directly: the code step must remain and no data shows. Enter the emailed code (QA mailbox capture): the account loads normally. Sign out, sign in again: code is asked again. Switch the check off afterwards.
5. Same test with qa-e4-admin (administrator): result must be identical.
6. Complaints > Duplicate detection as an officer with triage and QA-B1: confirm or dismiss one QA pair - succeeds. As an account with view only: refused. As a triage officer without the complaint's regulator: refused.
7. Settings > Integrations as a settings editor: edit and save a connection's description - succeeds; the "verified" state cannot be changed.
8. Export from Applications list, Rule library, Rule overrides, Security events, Compliance audit logs and Early warnings: a value starting with "=" opens as text.
9. Workflow approval, return analysis, report generation and web-user listing still work for a signed-in officer (backend functions now carry the sign-in gate).

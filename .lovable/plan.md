# Licensing defects: final approval, RFI response, application editability

Review only. Nothing was changed. Evidence comes from the live record APP-2026-002022 (the application open in the preview), its audit trail, and the current database routines and screens.

## 1. Final approval: "Licensing prerequisites are not satisfied"

### Exact failing prerequisite
The refusal was recorded five times on 3 Dec (12:56 to 13:01). Every time, six of the seven server gates passed (registration handoff, workflow, fees 2,500.00 verified, fit and proper not applicable, conditions not applicable, coordination). The one failing gate was **forms and documents**, state "business configuration required", reason "No form/document requirements are bound to this application", required count 0.

### Confirmed root causes
1. **Server and screen disagree on which forms apply.** The application was created under the QA regulator. When the applicant changed the sector to Credit Unions, the server routine looked for forms using the application's stored regulator, found none, and deleted the pinned form requirements. The screen then matched the Credit Union form itself (using the regulator that owns the sector) and saved it into the draft. The applicant filled and submitted that form, but the server never had a requirement row for it.
2. **Submission does not pin or check requirements.** Submission only checks the form list saved by the screen, and only reconciles requirement rows that already exist. With zero rows it does nothing. The regulator is corrected to the sector's owner only at submission, after the form set was already resolved wrongly.
3. **No fallback declaration.** With zero requirement rows the readiness check asks the gate configuration whether forms are required. Only "fit and proper" is declared for either regulator; "forms and documents" has no entry, so the result is "configuration required" and approval is refused.
4. **The screen never shows the server's gates.** The application page only shows the coordination gate and sufficiency result, so it looks clear. The approval service also discards the per-gate detail returned by the database, so the approver sees only the generic sentence.

### Current state of this record (changed since the refusals)
After submission the applicant account changed the classification three more times (see section 3). A requirement row now exists but is marked pending and unlinked, although a matching submitted response exists. The saved answers were moved to the archived area of the record; the submitted response row itself is intact. Approval would still be refused today, now as "required and incomplete".

### Proposed permanent fix
- Resolve applicable forms on the server with the regulator that owns the selected sector or category (same rule submission already uses), and store that regulator at the same time.
- Stop the screen from writing its own form list; it displays what the server returns.
- At submission, inside the same transaction: pin requirements if none exist, reconcile them with submitted responses, and refuse submission if a required form is unanswered. Completeness is judged from requirement rows, not the screen-saved list.
- Readiness check reconciles before evaluating, so stale "pending" rows with a submitted response cannot block.
- Pass the per-gate detail through the approval service and show a readiness panel on the application page (same server check), so screen and server always agree. Disable final approve with the named blocking gate when not ready.
- No blanket "forms not required" declaration is added; that would hide real gaps.

## 2. RFI response refused for applicants

### Confirmed root cause
The response routine and the response access rule both require the applicant to be allowed to change the application. That permission is refused whenever the application is "in progress" with a submission date (under review). Raising an RFI switches the application to "information requested" only when the status is submitted, under review or clarification requested. Once the first workflow step is completed the status is "in progress", so the switch never happens and the applicant is refused with "Not authorised to respond to this information request".

Live confirmation: this application's RFI was raised at 12:47 while "in progress", status never changed, zero responses, closed at 12:53. The four earlier RFIs that received responses were all raised while "submitted".

### Proposed permanent fix
- Decide RFI response rights with a dedicated check: the caller is the applicant (or an institution user holding the existing "respond to RFI" capability) for that application, and the RFI is open. Staff permissions unchanged. No widening of general edit rights.
- Make the RFI-raised switch also cover "in progress with a submission date", remembering the prior status so closure restores it.
- Remove the inconsistent direct status change in the RFI close routine; the existing restore-on-close trigger (which respects other open RFIs) remains the single path.

## 3. Editability across the lifecycle

### Confirmed gaps (server accepts these today)
| Route | Finding |
|---|---|
| Classification change routine | Treats "in progress" as editable without checking the submission date. Live proof: applicant changed classification on the submitted application on 3 Dec 13:47 and 4 Dec 04:33 and 04:34, which rewrote form requirements and archived submitted answers. |
| Submit routine called directly | Accepts "in progress" without checking the submission date, so an under-review application can be submitted again, bypassing the checks done by the submission service. |
| Form responses table | Owner can insert, change or delete own responses at any time. Live proof: a new draft response for an unrelated form was created on this application on 4 Dec 04:36, after submission. |
| Draft save routine | Correct: refuses under review. |
| Direct table update rule | Correct: refuses under review. |
| Screens | Mostly use the applicant-aware rule, but the New Application page and several inline status lists use the older status-only rule. The exact screen path used for the post-submission classification changes is not yet pinned down; the server accepted them regardless. |

### Proposed permanent fix
- One server function answers "may the applicant side edit this application now": true for unsubmitted draft or in progress; true while a correction is outstanding (information requested, query raised, returned for correction, resubmission requested or required); false otherwise.
- Use it in the classification change, draft save, form version resolution, fit-and-proper subject and establishment target routines, and in a guard on form responses for applications (insert, update, delete).
- Submit routine: refuse when already submitted and no correction is outstanding; keep it idempotent for retries.
- After resubmission the status returns to submitted (already the case) and open RFIs are marked responded; after RFI closure the prior status is restored unless another RFI is still open.
- Screens: replace inline status lists with the one shared rule that mirrors the server function.

## Impact
- Applicants: no change before submission; locked after submission; can answer RFIs at any review step; editing reopens only while a correction is outstanding.
- Staff: approver sees the exact blocking gate. Staff edit permission is unchanged.
- Existing records: no rows are rewritten by the fixes. Applications already under review become correctly locked.
- Risk: drafts whose stored regulator differs from the sector's owner will have forms re-resolved on next classification change; answers for forms that no longer apply are archived, never deleted (existing behaviour).
- Primary User containment, Apex memberships, maker-checker separation, second sign-in gate and AML/CFT freeze are untouched.

## Regression scenarios
1. New application, sector owned by a different regulator than the applicant's default: requirement rows exist before and after submission; all seven gates pass; final approval succeeds and issues the licence.
2. Required form unanswered: submission refused with the form named.
3. Final approval with a real blocker: approver sees the gate name and reason on screen and in the refusal.
4. RFI raised at step 1 (submitted) and at a later step (in progress): applicant can respond in both; unrelated applicant and uncovered institution user refused; second answer to the same item refused; closed RFI refused.
5. Under review: classification change, draft save, form response insert/update/delete and repeat submit all refused through the screen and through direct calls.
6. RFI open or correction requested: edits accepted; after resubmission refused again; closing one of two open RFIs keeps it editable, closing the last locks it.
7. Double-click and retried submit produce one submission, one acknowledgement, one workflow instance.
8. Post-licence requests and renewals: submission and approval unchanged.
9. Maker-checker: applicant or filer still cannot approve.
Positive journeys run in the browser with QA accounts; direct calls only for the refusal cases.

## Needs your separate decision
- **Repair of APP-2026-002022** (a business record): relink the pending requirement to the existing submitted response, restore the archived answers to their original place, remove the stray post-submission draft response, correct the stale licence type label. Exact statements and rollback will be shared before anything is run. Alternative: leave untouched and test on a fresh application.
- **Related observation, not confirmed as exploitable:** the payments access rule lets a user move their own pending payment to "completed" directly. Guards may exist elsewhere; I recommend verifying this in the same work since submission depends on a completed payment.

## Technical details
- Database (one migration, with rollback script that restores previous function bodies but never reopens the edit gaps): `application_classification_update`, `application_resolve_form_set` caller regulator, `submit_application` (pin + reconcile + submitted_at guard), `application_licensing_readiness` (reconcile first; becomes volatile), `application_rfi_submit_response`, RLS `application_rfi_responses_write`, `trg_application_rfi_open_sets_info_requested`, `application_rfi_close`, new `application_applicant_can_edit(uuid)` and `application_can_respond_rfi(uuid, uuid)`, BEFORE trigger on `form_responses` for `entity_type = 'application'`, `set_application_fp_subject`, `set_application_establishment_target`, `resolve_application_form_version`. `can_mutate_application` and `application_draft_save` reuse the new predicate.
- Edge functions: `perform-workflow-action` (return `readiness` in the refusal body), `verify-and-submit` (completeness from requirement rows; drop reliance on `data.form_template_ids`).
- Screens: `src/pages/NewApplication.tsx` (remove client `form_template_ids` writes at lines 1397 and 1501; use applicant-aware rule), `src/pages/applications/ApplicationDetail.tsx`, `ApplicationsList.tsx`, `src/lib/applicationStatus.ts`, `src/components/applications/WorkflowPanel.tsx`, new readiness panel, `ApplicationRfiTab.tsx` error text.
- Tests: database self-tests inside a rolled-back transaction for scenarios 2, 4, 5, 6, 7; unit tests for the shared editability rule and the refusal message; browser runs for 1, 3, 4, 6.

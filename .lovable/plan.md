# Security closure: execution on approval of this card

Approving this card is the only step left: it returns the project to build mode, which is required before any change can be made. No new decision is requested.

## Owner approval received 09:19 UTC
Approved: D1, D2, D3, DS-1, DS-3, DS-4, DS-5, DS-6 and the preventive DS-7 changes. DS-2 is to be prepared for approval, not applied.

## Execution order and the conditions attached
1. DS-6, D2, D3, D1 (database). Before each: confirm internal callers run with owner rights, check alternate routine and read-rule paths to the same data, confirm the legitimate screen still loads. After each: read back effective rights, refused direct call, regulator-scope check.
2. DS-3, DS-4, DS-5 (backend functions) with tests for permitted, refused, other-regulator and other-institution requests.
3. DS-1: direct email path closed to signed-in callers; Fit and Proper invitations sent from the server using the stored invitation, with invitation authorisation, a duplicate-send guard and QA suppression kept. Rollback keeps the path closed.
4. DS-7: simulated payments labelled as simulated, refused outside a non-production environment on the server, and unable to satisfy a production payment requirement; full payment-to-licence trace recorded. The existing 11 online and 24 simulated rows are not modified.
5. DS-2 package: exact SQL and implementation for server-side second check (session binding, expiry, replay prevention, sign-out invalidation, direct API protection), delivered for approval.
6. Account-by-account impact report for the 56 staff accounts without a regulator assignment, with recommended assignments for approval. No assignment is made and no scope rule is weakened.
7. Both security scans and the regression suite after each group; evidence recorded in EV-E4-30. Roadmap, tracker and defect register updated.
8. Remaining authorised work continues alongside: all-regulators sweep, Primary User integrity checks, Web User deletion follow-up, functional blockers, QA access and return setup dependencies.

Apex memberships, Primary User containment, genuine business records and the AML/CFT functional freeze stay untouched. No case is marked PASS without browser evidence.

---

# Reference: results so far and approval package v8

## Results obtained this turn (read-only; the project is in plan mode, so nothing was changed)

- Quick security scan re-run at 09:14 UTC: Critical database findings fell from 5 to 3. `returns_calculate_metrics` and `supervisory_evidence_source_resolve` are no longer reported. Status: Fixed - Verification Pending.
- Still pending for those two: a direct call from a signed-in account, and evidence linking and return submission in the browser. Both need a QA staff session; none was available and no genuine account was used.
- Root causes of the three remaining database Criticals and DS-1 to DS-7 were confirmed by reading the live rules, routines and code (details below).
- DS-7 review result: the online payment routine completes a payment with no provider confirmation and records it as `online / completed`, the same label a genuine payment would carry. Live data holds 11 such rows and 24 labelled `simulated`. So simulated payments can be mistaken for genuine ones today. No licence-issuing routine was found that reads payments directly; the link from a completed payment to issuance through staff approval was not traced end to end.
- Certification totals unchanged: 85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen.

## Approval package v8 (each item can be approved on its own)

### D1. Classification impact count open to any signed-in account - Critical
- Root cause: `classification_dependency_impact(text, uuid)` runs with owner rights and has no caller check. It returns how many licences, applications, complaints and filings reference a classification. Table and column names come from a fixed list, so commands cannot be injected; the exposure is the counts.
- Change: add a caller check at the top of the routine (Super Administrator or settings view permission; calls from the five internal status routines keep working because they already require settings edit). The classification screen calls it directly, so it cannot simply be closed.
- Impact: staff without settings access lose the impact preview. No data change.
- Rollback: remove direct access for signed-in accounts (`REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated`), never restore the unchecked version.

### D2. Methodology question rules readable by any signed-in account - Critical (AML/CFT security-only)
- Root cause: read rule "Signed-in staff read question rules" only tests `auth.uid() IS NOT NULL`. The screens read through an owner-rights routine, not the table.
```sql
DROP POLICY "Signed-in staff read question rules" ON public.supervisory_methodology_question_rule;
CREATE POLICY "Supervisory staff read question rules" ON public.supervisory_methodology_question_rule
  FOR SELECT TO authenticated USING (public.sup_can_read_domain(auth.uid(), 'AML_CFT'));
```
- The domain code and the same check inside `supervisory_methodology_question_rules(uuid)` will be confirmed in a rolled-back run before applying.
- Impact: institution users and unrelated staff can no longer read rule definitions. Assessment logic, pinned policy snapshots and records unchanged.
- Rollback: drop the new rule and leave the table readable by the trusted backend role only.

### D3. Evidence basis types readable by any signed-in account - Critical (AML/CFT security-only)
- Root cause: read rule uses `USING (true)`. The table lists internal source table and column names. The assessment evidence screen reads it directly.
- Change: same replacement as D2 with `sup_can_read_domain`, so supervisory staff keep the screen.
- Impact: non-supervisory accounts lose read access. Rollback: as D2.

### DS-1. Any signed-in user can send email to any address - Critical
- Root cause: the direct email path of `send-notification` accepts any valid session. Four screens (Fit and Proper declarations, invitations, request dialog) build the recipient, subject and HTML in the browser.
- Change: direct email path accepts only trusted server callers. The Fit and Proper screens switch to queued notices whose recipient and wording are resolved on the server from the stored invitation; signed-in callers get 403 on the direct path.
- Impact: no change for users of those screens; other accounts can no longer send mail. Rollback: redeploy the previous screens together with a permission-gated (Fit and Proper manage) direct path, never the open one.

### DS-2. Second sign-in check is remembered only in the browser - Critical
- Root cause: `AuthContext` treats a browser storage value as proof of the second check; no server rule looks at it.
- Change: record a completed second check on the server per session (new table written only by the code-verification function) and add one shared server predicate that staff data rules and backend functions call for accounts with two-step sign-in enabled. Screens read the server state.
- Impact: large; touches sign-in for every two-step account. I recommend applying it in stages, starting with the record and the screen read, then enforcement. Exact SQL will be prepared for approval before anything runs.
- Rollback: disable enforcement through a single setting; the record table stays.

### DS-3 and DS-4. Return analysis and evaluation for any institution's return - Critical
- Root cause: `generate-return-analysis` and `evaluate-return-prudential` check only returns view permission, then read with full backend rights. The shared gate enforces scope only when asked.
- Change: both pass the return as scope to the shared gate, which calls `can_view_entity_returns`. Out-of-scope requests get 403 before any read. Tests added for in-scope, out-of-scope and unknown return.
- Impact: officers lose nothing they can already open on screen. Rollback: none needed that re-opens access; a faulty deploy is replaced by a fixed one.

### DS-5. Document extraction reads any uploaded file by id - Critical
- Root cause: `document-extract` looks up the file with full backend rights after a general application-edit check.
- Change: resolve the file's owning record and require the caller to be allowed to read it (same rule the download path uses) before creating the link. Refusal returns 403 and creates no extraction row.
- Impact: none for files on records the officer can open. Rollback: as DS-3.

### DS-6. Complaint editor can insert a forged quality-review approval - Critical
- Root cause: insert rule `ccr_insert` only tests complaint edit permission. All screens write through four routines; none inserts directly.
```sql
DROP POLICY ccr_insert ON public.complaint_closure_reviews;
REVOKE INSERT ON public.complaint_closure_reviews FROM anon, authenticated;
```
- Before applying: confirm the four routines run with owner rights (rolled-back run).
- Impact: none on screens. Existing review rows untouched (append-only). Rollback: none that re-opens direct inserts.

### DS-7. Simulated payment recorded as a genuine online payment - Critical, owner decision
- Change proposed: the routine records method `simulated`, receipts and the payments list show "Simulated payment", and the routine refuses to run unless the environment is marked non-production. Existing 11 rows are not altered; they are listed for your decision.
- Impact: none on QA journeys. Rollback: keep the label; only the environment refusal can be relaxed.

## Work that starts as soon as build mode resumes (already authorised, no further approval)
- Signed-in negative calls and browser regression for the two closed routines, once a QA session exists.
- DS-3, DS-4 and DS-5 are code-only scope checks in line with the approved all-regulators sweep; I will apply them with tests unless you prefer to approve them individually.
- Continue the sweep on the remaining backend functions in report-only mode, Primary User integrity re-check (read-only), and the workflow final-approval blocker.

## QA dependencies still blocking verification
- QA staff sign-ins (officer, supervisor) and regulator assignment: 56 staff accounts hold roles without a regulator assignment, so scope enforcement cannot be switched on broadly.
- QA-B1 return and post-licence setup, and QA-B2 for cross-regulator cases.

## Technical notes
- Database items run as migrations with read-back of effective rights and a refused direct call as evidence.
- Backend function changes are deployed individually with a negative request recorded.
- Apex memberships, Primary User containment, AML/CFT functional freeze and business records are not touched by any item.

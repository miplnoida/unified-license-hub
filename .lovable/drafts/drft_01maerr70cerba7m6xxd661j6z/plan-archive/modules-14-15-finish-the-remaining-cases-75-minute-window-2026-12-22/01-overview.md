# Modules 14–15: finish the remaining cases (75-minute window)

Target: Module 14 — 18/18 PASS; Module 15 — 24/24 PASS. Same draft, same test records and accounts. No preparation is repeated and no Module 14 journey is re-run unless a fix touches it.

Rules carried over unchanged: no bypass of maker-checker, permissions or regulator boundaries; no invented penalty amounts, deadlines or appeal policies; AML/CFT stays closed; no real emails or payments; nothing is accepted or published; PASS only with on-screen evidence, saved-record read-back and the refusal checks that apply. A defect with no progress after 5 minutes is parked and reported.

## 1. Save and complaint routing — 10 minutes

1. Save the outstanding changes to the draft's history.
2. Routing. The existing rule already prefers the regulator of the complaint's primary named institution and falls back to the configured default intake regulator. Earlier in this run a public complaint about an identified institution still landed with the default regulator. First step: confirm on a fresh complaint at which point the receiving regulator is fixed relative to the named institution being saved. Then make the existing rule apply once the institution is known, on the server, for every intake route.
3. Unidentified institution, or an institution whose regulator cannot be determined: the complaint goes to the configured default intake regulator (the existing triage route). No new ownership rule is added.
4. Restore the default intake regulator setting in this draft's example data to what the app uses, so routing is tested as the app behaves.
5. "Not linked" on the complaint staff screen: complaint staff cannot read the institution list directly, so the name comes back empty. Show the name of the complaint's own institution through a complaint-scoped read (name only, only for complaints the officer can already open). The same read fills the blank institution name in the information-request dialog and notice.
6. Check: one complaint against a QA-B1 institution and one against an institution of another regulator. Each is visible only to its own regulator's complaint staff, the other is refused on screen and on the server, and the institution-side view shows no complainant identity.

## 2. Complaints and investigation — 20 minutes

- T15-03-B: on a new redress item on the existing complaint record set, the officer who recorded delivery is refused verification (screen and server); a second officer verifies. A request on the closed complaint stays refused.
- T15-04-A: signal CS-2026-00002 validated, assigned, escalated into an investigation; history read back after reload.
- T15-04-B: signal with no institution or sector refused by the server (retest of the latest rule); DEF-E3-67 closed with the on-screen evidence; signal outside the officer's regulator refused.
- T15-04-C: evidence attached, investigation concluded with independent approval, linked finding created once (a duplicate is refused), visible to a second role after sign-in.

## 3. Enforcement and appeals — 30 minutes

- T15-06-C: ENF-2026-00001 taken through notice, institution representation and decision, with the decision made by an officer other than the case originator and mandatory evidence enforced.
- T15-07-A/B/C: appeal lodged by the institution inside the configured window, reviewed and determined by the appeals officer; late or duplicate appeal refused; outcome reflected on the enforcement case; institution sees only its own.
- T15-08-A/C: sanction monitoring items recorded and completed; publication of the decision follows the configured publication rule, checked on the public page with no confidential fields; out-of-scope officer refused.
- Where the workbook wording of a case does not fit ENF-2026-00001, a second case is opened from an existing finding rather than bending the case.
- Each outcome is read back after reload and after signing in as a second role.

## 4. Verification and merge preparation — 15 minutes

- Retest the Modules 12–13 finding and corrective-action steps touched by the independence fixes.
- Focused automated tests (findings register, institution findings, complaint timeline), build and type check.
- Compare this draft's recorded database changes (0251 onward) with the app's latest version; if the app has gained changes with the same numbers, renumber this draft's entries after them without altering the app's own.
- Workbook v15, functional tracker, defect register and one consolidated 42-case report saved to Files.
- Save to the draft's history and give an explicit merge-readiness verdict: ready, ready with listed conditions, or not ready.

## Technical details

- Routing: `resolve_complaint_intake_regulator` (candidate → primary respondent's sector regulator → `complaint_public_intake_config.default_intake_regulator_id`) and `trg_complaints_normalize_regulator_route`. Planned change: re-resolve when the primary respondent / `licensee_id` is set while the complaint is still at intake, using the same function; regulator derived as in `entity_regulatory_scope` (sub-sector's sector, then sector). No client-supplied regulator is trusted for a named institution.
- Institution name: `licensees_read` is `can_read_licensee`, which needs licensee-view permission. New read-only function returning `id, name` for the complaint's `licensee_id` and respondents, guarded by the existing complaint view guard (`mc02_complaint_guard(..., 'view')`); used by `ComplaintDetail`, `ComplaintOverviewSummary`, `ReviewRfiDialog` and the RFI approval notice.
- Remove from `db/snapshots/07-m14-m15-prerequisites.sql` the override of `default_intake_regulator_id` once routing follows the institution.
- Every database change is recorded with an undo file under `.lovable/reviews/m14-m15-2026-12-22/sql/`; they reach the app only if the draft is accepted.
- Test leftovers to list in the report, not delete: CS-2026-00001, the cancelled draft request, the pre-fix self-verified redress item, CMP-2026-000001.

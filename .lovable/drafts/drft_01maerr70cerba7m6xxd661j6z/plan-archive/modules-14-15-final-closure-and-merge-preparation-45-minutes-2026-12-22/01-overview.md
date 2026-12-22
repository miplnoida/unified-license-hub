# Modules 14–15: final closure and merge preparation (45 minutes)

Your brief asks for immediate execution. This draft is currently in plan mode, where nothing can be changed, so approving this card is the one step needed to start. No further planning follows.

Scope: same draft, existing QA-B1 test records and accounts, no repeat of the 42-case exercise, no AML/CFT work, nothing touches your app's data, nothing is accepted, merged or published.

## 1. Enforcement publication and confidentiality (10 min)

Confirmed today: the public outcomes page lists every enforcement case whose status is decided or closed, and sends the full decision rationale text. There is no publication step and no enforcement-specific publication permission (the only "request/approve publication" permissions belong to documents).

Changes:
- Deciding or closing a case no longer publishes anything.
- New two-step publication on the case screen: an officer requests publication with a written public summary; a different eligible officer authorises or refuses it.
- The authorising officer must not be the requester, the referrer or the officer who took the decision. Regulator scope applies. Super Administrator is not exempt.
- Authority to authorise: the existing enforcement decision authority (no new role, no role changes to test accounts). If you prefer a dedicated publication permission, say so and I will add it instead.
- The public page shows only: institution name, action type, outcome, decision date and the approved public summary. Internal rationale, evidence, representations, complainant details and penalty workings are never sent.
- Withdrawing publication is available to the same authority and is recorded.
- Existing decided or closed cases start as unpublished.

Checks on screen: outcome absent from the public page after decision and closure; request refused for read-only, out-of-scope and institution users; self-authorisation refused; authorised by an independent officer; public page then shows only the approved fields.

## 2. Remaining business defects (15 min)

- Redress before outcome review: the server will refuse a new redress item until the complaint's outcome review is recorded. T15-03-B is re-run entirely on screen (record outcome, add redress, mark delivered, same-officer verification refused, second officer verifies). The earlier directly created item is not used as evidence.
- Institutions and their own enforcement case: an approved, current user of the institution can see formally issued notices and the issued decision for their own institution only, and can submit a representation while the representation period is open and lodge an appeal where the existing rules allow. Internal assessment, evidence review notes and internal rationale stay hidden. Existing deadlines and appeal rules are kept as they are; none are invented.
- Assigned investigator cannot progress the case: first confirm which rights the investigator role holds. Every investigation step currently demands the "start investigation" right. The fix lets the assigned investigator, in scope and holding the investigation workspace right, progress their own case; opening a case and approving closure keep their current requirements.
- Appeal status: after an appeal is determined the case shows the determination result instead of staying "appealed"; the original decision is preserved.
- T15-06-C: re-verified on a fresh enforcement case raised from the existing finding, so the refusal evidence does not rely on the reset record.
- Monetary penalties: QA-B1 has no approved penalty currency, so this is recorded as a stated limitation. No amount or currency is invented.
- Investigations stuck at opening: the automatic correction is removed from this draft's changes. In its place: a read-only count and list of affected investigations, and a separate correction plan for your review.

## 3. Reconciling database changes with your app (10 min)

- Bring this draft up to date with the latest saved version of your app.
- Keep your app's changes 0251–0256 exactly as they are.
- Renumber this draft's 17 changes, plus the new ones from sections 1–2, to follow them (0257 onward), in the same order so dependencies hold.
- Rename the matching undo files and update the mapping table.
- Run the integrity check on the change history and confirm the build.

## 4. Final verification and records (10 min)

- Read the complete Modules 12–13 regression output, not just its end, and report each result.
- Run focused tests for the changed rules: publication independence, redress prerequisite, institution enforcement visibility, investigator progression, appeal status, plus the existing 11.
- Confirm clean build and type check.
- Write workbook v15, functional tracker, defect register and the consolidated 42-case report. Any PASS not supported by clean screen evidence is downgraded.
- Save everything to the draft's history.

Final report: case-by-case results for both modules, old-to-new numbering map, regression results, limitations, and a clear merge-readiness verdict.

## Technical details

- Publication: additive columns on `enforcement_actions` (publication state, public summary, requested/authorised by and at, refusal reason) and two new actions inside `enforcement_case_action` (or a sibling routine) enforcing permission, `can_read_enforcement` scope and actor separation. `public-registry` `enforcement` action filters on authorised publication and drops `decision_rationale` and `penalty_amount` unless approved. `PublicEnforcement.tsx` reads the public summary.
- Redress: guard in `complaint_redress_save` on the current `complaint_outcomes` review state; test in `src/test`.
- Institution view: narrow owner-rights read routine returning issued notice and decision fields, gated by `entity_membership_current` / `entity_link_current`; representation and appeal submission through the existing case action with an institution branch; new page under the entity portal behind `LicensedInstitutionRoute`.
- Investigator: `conduct_investigation_advance` accepts the assigned owner with `market_conduct_investigation.access_investigation_workspace` in regulator scope.
- Appeal: `DECIDE_APPEAL` sets the case status from the determination.
- Migration 0263: remove the `UPDATE conduct_investigations` statement before renumbering; draft database already holds the corrected test row.
- Renumbering follows the draft repair procedure: main entries byte-exact, draft `idx`, tags, snapshot `prevId` and `when` re-chained, `bunx drizzle-kit check` clean. Undo files in `.lovable/reviews/m14-m15-2026-12-22/sql/` kept.
- Update uses the draft refresh; shared files to merge by hand: journal, `roadmap.md`, `src/integrations/supabase/types.ts`, `src/routes/dashboardRoutes.tsx`.

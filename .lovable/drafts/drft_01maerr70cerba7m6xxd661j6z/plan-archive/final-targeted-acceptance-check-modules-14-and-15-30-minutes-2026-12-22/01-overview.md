# Final targeted acceptance check — Modules 14 and 15 (30 minutes)

## Where things stand (checked just now)
- This draft's data holds the 19 test sign-ins and the test institutions, but no complaints and no enforcement cases. They were removed when the draft was updated from the app.
- The QA-B1 test regulator has no currency set up. The app-wide default currency is XCD.
- The last version of the app this draft has seen ends at change 0256; the draft's changes are 0257–0279.

## 1. Minimum test records (5 minutes)
Journeys are not recreated. Instead, two starting records are placed directly in this draft's data and clearly labelled as test fixtures in the report:
- one complaint about Soufriere Credit Services Ltd, positioned just before outcome review;
- one enforcement case for the same institution, already decided by the decision officer and referred by the second supervisor.
One test sign-in is given the Enforcement Supervisor role for QA-B1, and one for another regulator. Nothing is sent by email and nothing touches the app.

Because these two records are placed directly rather than reached through their earlier steps, the report will say so. Only the steps listed below are evidenced on screen.

## 2. Publication authorisation on screen (7 minutes)
- The referring officer requests publication with a public summary, on screen.
- Refused, each checked on screen and at the server: the requester, the original decision maker, an officer without the publication permission, an Enforcement Supervisor of another regulator.
- An independent QA-B1 Enforcement Supervisor authorises on screen. After reload the case shows Published, and the public page shows only institution, action type, outcome, date and the approved summary.

## 3. T15-03-B redress (7 minutes)
- On screen, adding redress before outcome review is refused.
- The complaint is moved to outcome review through its normal screen step.
- Redress is added and marked completed on screen. The same officer cannot verify it (button disabled, server refuses).
- A different authorised officer verifies it on screen. History is read back after reload.
- PASS only if every step above succeeds on screen. Otherwise it stays Partial with the exact step that failed.

## 4. T15-08-A monetary penalty (6 minutes)
- Dependency: QA-B1 needs a currency. The plan sets it to XCD, the app's existing default, through the Currency settings screen as an administrator, in this draft only. No amount policy is invented; the penalty amount is a test figure and no payment is taken.
- Approved by the owner: XCD for QA-B1 in this draft only, fictional penalty amounts and test payment records, no real financial transaction. The app's own currency setup is not changed.
- If the already-decided fixture case cannot legitimately receive a monetary penalty, an eligible test case is taken through its decision by the independent decision officer on screen. No decision or approval rule is bypassed.
- With the currency in place: impose a monetary penalty on the fixture case on screen, confirm the obligation and outstanding balance, record a part payment and confirm the balance falls, confirm closure is refused while a balance is outstanding, then record the remainder and close.

## 5. Compatibility, tests, records (5 minutes)
- Check the app's latest saved version again. If it still ends at 0256, confirm 0257–0279 follow it and the change-history check is clean. If it has moved, stop and report the new numbering needed rather than renumber inside this window.
- Run the focused publication, appeal, redress and findings tests and confirm a clean build.
- Update the workbook (v16, Modules 14–15 rows and totals only), the functional tracker, the defect register and the final report. Save everything to the draft's history.
- Give the final acceptance verdict. Nothing is accepted or published.

## Owner conditions (2026-12-22)
- QA-specific settings, accounts and fixture records stay out of the changes that reach the app: they live only in this draft's data and its hand-applied test setup file.
- The Enforcement Supervisor publication permission is verified with independent authorisation and cross-regulator refusal.
- Execution follows this plan without another planning cycle.

## Technical details
- Fixtures: rows in `complaints` (plus the minimum investigation/readiness rows `complaint_investigation_readiness` requires) and `enforcement_actions` (stage SANCTION, `decision_authority` = decision persona, `referred_by` = supervisor2), added to `db/snapshots/07-m14-m15-prerequisites.sql` and applied with psql; role grants in `sec_user_roles` for `enforcement_supervisor` (QA-B1 and FSRA scope).
- If the complaint readiness rows prove too many to place safely in 5 minutes, the complaint is created through public intake on screen and only the readiness prerequisites are placed directly.
- Currency: `monetary_config_regulator_setup` via `/settings/currency`.
- Screen drivers reuse `/tmp/browser/m1415/lib.py`, `pub.py`, `m15c.py`.
- No migration is expected. If a defect needs one, it becomes 0280, contains no QA data, and is reported.
- The QA-B1 currency row is created only through the settings screen in this draft's database; it is not written to any migration or to `db/seed.sql`.

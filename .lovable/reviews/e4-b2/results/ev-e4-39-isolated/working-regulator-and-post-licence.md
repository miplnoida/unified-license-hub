# EV-E4-39 isolated run - working regulator chooser and post-licence defects

Environment: draft "QA Certification EV-E4-39", its own test database. 9 Dec 2026, 10:20-10:35 UTC. Python Playwright, headless Chromium, 1280x1800. Scripts `scripts/w1.py`, `w2.py`, `x1.py`, `y1.py`, `y2.py`. No email left the system.

## 1. Working regulator on configuration screens (owner decision 9 Dec 2026) - D-ISO-01

Change made in the draft (screens only):
- A "Working regulator" bar at the top of Master Configuration, Fee Management, Form Management / Form Builder, Workflows, Return Configuration, Return Configs, Due Dates, Late Fees, Cut-off, Licence Action Forms, Licence Expiry settings.
- Options: only regulators the signed-in admin may manage for that screen's own permission (server answer `user_regulator_scope_for`; Super Administrator: all active; permission without explicit scope: the officer's own regulator). One option is shown as a fixed label; none shows a notice.
- Master Configuration, form lists and the Form Builder's sector/service lists now follow the selected regulator (they listed everything before). Workflows no longer switches regulator by itself.
- 7 rule tests (`src/lib/workingRegulator.test.ts`).

Browser results

| Check | Persona | Result |
|---|---|---|
| Bar offers the 5 active regulators; the 2 inactive ones are not offered | Super Administrator | Met |
| Sectors list changes with the choice (CSD: Co-operative Financial Institutions; ACB: Education & Training) | Super Administrator | Met |
| Choice kept after reload and carried to Services, Fees, Forms, Workflows, new-form page | Super Administrator | Met |
| Fee list follows the choice | Super Administrator | Met |
| Workflows keeps the chosen regulator (no silent switch) | Super Administrator | Met |
| New service saved under the selected regulator's sector, kept after reload | Super Administrator | Met (service "Change of Principal Officers", CSD) |
| Only own regulator offered (fixed label); a remembered other regulator is replaced | Fees/forms administrator limited to CSD (synthetic, `setup/setup-config-admin.sql`) | Met |
| Officer without configuration permission | Reviewer | Page refuses access ("Access Denied"), no bar |
| Direct save for another regulator refused by the server | CSD-only administrator, direct call | **NOT met - D-ISO-19** |

D-ISO-19 (high, security). `config_save` checks the permission but not the regulator: the CSD-only administrator saved a fee under Apex Commercial Bank Regulatory Authority by a direct call (HTTP 200). Reproduce: sign in as an account whose fee permission has no all-regulators scope, call the configuration save for `fee_configurations` with another regulator's id. The test row was removed (`setup/cleanup-refusal-test-rows.sql`); its creation stays in the change history. Proposed fix with rollback: `proposed-changes/P5` (not applied). Until P5 is applied the chooser is a display rule only; D-ISO-01 is closed for the screens, open for the server refusal.

Also seen: the "System Administrator" role is mirrored to the Super Administrator level when granted (recorded in `setup/setup-config-admin.sql`); the same account's returns permission carries an all-regulators scope, which is why the chooser is decided per screen.

## 2. Post-licence defects

| Defect | Finding | State |
|---|---|---|
| D-ISO-13 Service created on the admin screen cannot be requested | Cause confirmed: the server requires the service to be marked post-licence or renewal; the Services screen never sent that field. The existing save command accepts it. Fixed in the draft: "Used for" field (New licence application / Post-licence request / Renewal) and a "Used for" column. Browser: service created as New licence is not offered to the Primary User; after changing it to Post-licence request on the screen (kept after reload) it is offered. | Fixed in draft (screen), verified |
| D-ISO-14 Refusal shows nothing | Correction of the earlier record: a message did appear, but only as a passing notice with a technical code, gone before the earlier check read the page. Fixed in the draft: the reason stays on the page beside the button, in plain words with the next step, no code. The page also no longer offers services the server would refuse for their stage. Browser: "This licence is not recorded under your institution ... licence LIC-2026-000001", still shown after 8 seconds, 0 requests created. | Fixed in draft, verified |
| D-ISO-15 Primary User cannot create a request on the issued licence | Traced: see `licence-ownership-links.md`. The Primary User sees the licence on My Licences, the dashboard and My Institution; only request creation refuses, because it reads the licence holder (the applicant account) as the institution. | Open - needs P6 (prepared, not applied) |
| Post-licence review declaration | Not retested: no request can be created through the normal browser flow until P6 is applied. Dependency: P6. Affected: post-licence declaration check, T05 post-licence cases, J04 link 05. | Open |

# Save the three safe entries now, hold the rest until duties stay function-specific

Nothing has been saved yet. Approving this card saves entries 1–3 below through Rohit's Super Administrator session, then runs the checks. No code change, migration, draft acceptance or publishing.

## Save now
All are for Licensing & Authorisation only.

| # | Who | Entry | Why it is safe |
|---|---|---|---|
| 1 | Apex | LEAD duty: Education & Training | Duties open no records, and enforcement stays off |
| 2 | International Bank Regulators | LEAD duty: International Banks | Same |
| 3 | Anisha Thakur | International Bank Regulators: International Banks, AI Investment, International Peace place | It is already her own regulator, so no other area opens |

## On HOLD
| # | Who | Entry |
|---|---|---|
| 4 | Anisha | Saint Lucia: the nine approved sectors, without Demo sector |
| 5 | Anisha | Apex: Education & Training, Real Estate |
| 6 | Aarti Saraswat | Saint Lucia, whole regulator |
| 7 | Aarti | Apex: Education & Training, Real Estate |

These stay approved but are not saved yet, because today they would open other areas. Holding them costs nothing now: the current app does not use licensing responsibilities to limit licensing work, so both can already open these applications.

## The exact issue
The app keeps one list of "regulators this person belongs to". Any responsibility adds its regulator to that list, whatever the area of work. Three places then use the list without checking the area:
- **Complaints:** both would open Saint Lucia complaints (21 today) and any future Apex ones.
- **Fit & Proper:** Anisha would gain Saint Lucia and Apex records. Aarti's role has no Fit & Proper rights.
- **Notices:** staff notices for a regulator also go to anyone with any responsibility there, if their role covers the subject.

Fees and some supervision checks use the same list. Neither role has fee rights, but the correction should cover them too. The latest version of the draft I can read has the same issue, so accepting it would not solve this.

**Correction needed, in the draft only:** a responsibility counts only for its own area of work. A person's own regulator and existing role permissions keep working as today, and AML/CFT is untouched. The draft already uses this rule for supervision, conduct and examinations, so it is one focused change with tests.

## Real Estate
- The sector keeps no owning regulator. Nothing is derived from selecting it with Education & Training.
- Entries 5 and 7 will name Apex explicitly, on your instruction. The Real Estate applications and approval workflows already name Apex themselves.

## Existing staff you can choose from
No real operational employee holds either role today.

**Licensing Officer: people who hold the role now**
| Person | Status |
|---|---|
| Certification - Licensing Officer | Active test account, last signed in 24 Dec, no regulator |
| QA-E4 Officer | Test account, never signed in |

**Real Estate final approver (Approver/Decision-Maker): people who hold the role now**
| Person | Status |
|---|---|
| QA-E4 Approver | Test account, never signed in |

**Real employees who would first need the role, with your approval**
| Person | Current role | Note |
|---|---|---|
| Aarti Saraswat | Licensing Analyst | Closest fit for Licensing Officer; has never signed in |
| Anisha Thakur | Licensing Supervisor | Closest fit for final approver; already covers the Supervisor Decision step |
| Isha Chaudhary | Demo role | No application rights |

Rohit and Manjeet Kumar are Super Administrators. They can step in, but that is an override rather than operational cover. The officer and the final approver must be different people. I will not assign any role until you name them.

## The 13 open applications without a regulator
No records will be changed.
- **APP-2026-002015:** Commercial Bank (an inactive sector), in progress, not submitted.
- **12 submitted test records** from the Certification - Pre-Licensee account, dated 29 Aug to 10 Sep, with no sector or answers:
  VRF-RS-11960e32, 26fdd603, 3471a53d, 426c6c75, 5a3b666f, a2f9e50c, a3845614, a6323e45, b92ddac0, bbde4750, c5f66c2b, f13a0ef7

Once the draft is accepted, only Super Administrators could open these 13.

## Checks after saving
1. Read entries 1–3 back after a reload, and confirm enforcement is still off.
2. Confirm the activity log shows each change with Rohit as the actor.
3. Compare before and after: no other employee, role, sector, form, fee, workflow or AML/CFT setting changed, and Anisha reaches no new regulator.
4. Run the read-only staff impact assessment twice: as things stand, and with entries 4–7 added. It lists who gains or loses access, and which open work has no officer.
5. Save the results as a document in Files.

## Shortest path to acceptance
1. **Now:** approve this card. Entries 1–3 are saved and checked.
2. **You:** name the Licensing Officer for Apex and Saint Lucia, and the Real Estate final approver.
3. **In the draft's chat:** update the draft from the app, make the one correction, and test that a licensing responsibility opens no Complaints, Fit & Proper, fee or other records or notices. I will give you the exact message to paste.
4. **Here:** repeat the read-only impact assessment against the corrected draft and give the final verdict.
5. **You accept the draft.** I then save entries 4–7 straight away, plus any roles you approved, and check them. In between, only Super Administrators can work on Saint Lucia and Apex applications.

## Current verdict: HOLD
- Responsibilities are not yet limited to their own area.
- No operational Licensing Officer or Real Estate final approver exists. APP-2026-002073 is waiting for a Licensing Officer now.
- Aarti must sign in and change her temporary password.
- The draft needs updating from the app. Its last checkpoint I can read also listed one incomplete check and one supervision-report visibility decision.

## Technical details
- Root cause: `sec_user_regulators(_user_id)` unions the profile regulator with every active `staff_portfolios.regulator_id` and ignores `regulatory_function_id`.
- Users of it: `complaint_read_within_portfolio` (when no complaints responsibility exists), `fp_staff_covers`, `fp_regulator_visible`, `fp_my_regulators`, and `sec_actor_covers_regulators` / `sec_actor_covers_entity`. `notification_regulator_permission_holders` has the same gap in its own query.
- Draft: `0329` and `0380` redefine these but keep the area-blind list. `module_staff_regulators(_user, _modules)` from `0345` is the existing area-aware pattern to reuse.
- Entries 1–2: Operating Structure → Authority & Governance → New mandate (`regulator_mandate_upsert`).
- Entry 3: Operating Structure → People & Responsibilities → Add responsibility (`staff_responsibilities_batch_save`). All three sectors are owned by International Bank Regulators, and I confirm that regulator before saving. No direct table writes.
- Entries 5–7 later use the same command with the regulator stated explicitly. The current screen would derive it from the sector selection.
- To undo entries 1–3: retire the duties and end the responsibility on the same screens. History is kept.

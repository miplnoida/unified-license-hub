# Save the licensing duties for Apex, International Banks, Anisha and Aarti, then give the draft verdict

Nothing has been saved yet. Approving this card starts the work, and I run it to the end without another planning step.

## What I checked today
- Rohit's Super Administrator sign-in is available to me, so the changes will be saved and logged under his name.
- Saint Lucia is the only regulator with recorded duties. Apex and International Bank Regulators have none. Enforcement is off everywhere.
- Neither Anisha nor Aarti has a recorded responsibility. Anisha's International Bank Regulators link comes only from her profile.
- "Anisha" is Anisha Thakur, Licensing Supervisor (anisha.k@yopmail.com). Kumari Anisha is a company user and is not touched.
- Saint Lucia has exactly nine active sectors besides Demo sector.

## What will be saved
All entries are for Licensing & Authorisation only, in this order.

| # | Who | Entry |
|---|---|---|
| 1 | Apex | LEAD duty: Education & Training |
| 2 | International Bank Regulators | LEAD duty: International Banks |
| 3 | Anisha | International Bank Regulators, whole regulator |
| 4 | Anisha | Saint Lucia: Credit Unions, Domestic Insurance & Pension, Internation Services, International Insurance, International Mutual Funds, Money Services Business, Registered Agents & Trustees, Saint Lucia Development Bank, Virtual Asset Business |
| 5 | Anisha | Apex: Education & Training, Real Estate |
| 6 | Aarti | Saint Lucia, whole regulator |
| 7 | Aarti | Apex: Education & Training, Real Estate |

Entry 3 comes before Anisha's other entries on purpose. Once she has any licensing responsibility, only the listed ones count, so without it she would lose International Bank Regulators.

Enforcement stays off. Sector ownership, roles, forms, fees, workflows, AML/CFT and all other staff stay unchanged.

## One side effect you accept by approving
The entries are licensing-only, but the app also uses them to decide which regulators a person belongs to. Both roles already include complaint rights, so:
- **Aarti**, who reaches no regulator's complaints today, will be able to open Saint Lucia complaints (21 today) and any future Apex ones.
- **Anisha** will gain the same complaints, and Fit & Proper records for those two regulators.

The draft keeps this complaint rule. No existing setting prevents it, and stopping it would need a code change. If this is not acceptable, reject the card and tell me.

## Checks after saving
1. Read every entry back after a reload, and confirm enforcement is still off.
2. Confirm each change is in the activity log with Rohit as the actor.
3. Confirm no other employee, role, sector, form, fee, workflow or AML/CFT setting changed.
4. For each open Apex, Saint Lucia and International Bank Regulators application, list who can work on it, who can act on its current step, and who can approve it independently.
5. Run the read-only staff impact assessment using the draft's access rules: who gains access, who loses it, and what work is left without an officer.
6. Save the results as a document in Files.

## Expected verdict: HOLD
The four open Apex applications are APP-2026-002027, 002033, 002073 and 002074. The new entries will cover all four, but these gaps remain:

- **No Licensing Officer for Apex or Saint Lucia.** APP-2026-002073 is waiting at Officer Review, which needs that role. Aarti is a Licensing Analyst and Anisha a Licensing Supervisor, so only a Super Administrator could act on it. The Saint Lucia new-licence workflow also has a Licensing Officer step.
- **No operational final approver for Real Estate new licences.** The only account with that role is a QA account that has never signed in.
- **Aarti has never signed in** and must first change her temporary password.
- **Demo sector (3 applications) and Merchant Bank (1)** would have Aarti as the only operational officer. **International Bank Regulators (3)** would have only Anisha.
- **13 open applications have no regulator** and would be open to Super Administrators only once the draft is accepted.
- **Draft release items.** The last draft checkpoint I can read says HOLD: one check was incomplete, and a visibility issue in supervision reports awaited your decision. I cannot see later work from here.

The verdict changes to SAFE TO ACCEPT only if these are closed.

## Decision needed from you afterwards
Name the Licensing Officer for Apex and Saint Lucia, and the final approver for Real Estate. I will not change any role or other employee without that.

## Technical details
- Entries 1–2: Operating Structure → Authority & Governance → New mandate (`regulator_mandate_upsert`), under Rohit's session.
- Entries 4, 5 and 7: Operating Structure → People & Responsibilities → Add responsibility. For a second regulator, tick "Update existing responsibilities"; the save matches on person, regulator and function, so it creates a separate entry.
- Entries 3 and 6: the screen cannot choose a regulator for "All sectors" when several are active. I call the same command the screen uses, `staff_responsibilities_batch_save`, with `applies_to: all`, under the same session and with a dry run first. No direct table writes.
- Real Estate has no owning regulator. The screen resolves it to Apex only when selected together with Education & Training and after entry 1 exists. I confirm the resolved regulator before each save.
- Complaint side effect: `complaint_read_within_portfolio` falls back to `sec_user_regulators`, which counts any active responsibility. `fp_staff_covers` uses the same list.
- If a save is refused or the session is unavailable, I stop, report what was saved, and give the remaining screen steps.
- To undo: end each responsibility and retire each duty on the same screens. History is kept.
- No code, migration, draft acceptance, merge, publish or deployment.

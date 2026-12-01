# E4 Batch 1 — Super Administrator actions (QA-B2 configuration)

Sign in as the existing Super Administrator. Every item is QA-only and named "QA-B2 …". Do the steps in order. Values in **bold** are to be typed exactly.

Confirmed from the app source on 2026-12-01: every screen address below and the field names on the regulator, taxonomy, fee, form-header and new-workflow dialogs. Not confirmed field by field: the wording of buttons (Add / Save / Publish), the form-builder field palette, and the step editor. For those, open the matching QA-B1 record (QA-B1 Form, QA-B1 Application Fee, QA-E3 Application Approval) and mirror it; tell me if a screen differs from this sheet and I will correct it rather than have you guess.

## 1. Regulator — `/admin/regulators`
- Add regulator → Name * **QA-B2 Regulator** · Code * **QAB2** · Description **QA-only regulator for E4 cross-regulator access tests. Retire after certification.** · Status **Active** → Save.
- Leave "Assign Sectors" empty (the sector is created in step 3).

## 2. Switch the header regulator
- In the page header regulator switcher choose **QA-B2 Regulator**. Steps 3–6 store their records under the regulator selected here; check it before each step.

## 3. Taxonomy — `/admin/masters/sectors`
- Sectors tab → Add → Sector Name **QA-B2 Sector** · Status **Active**.
- Sub-Sectors tab (`/admin/masters/sub-sectors`) → Add → Sector * **QA-B2 Sector** · Sub-Sector Name **QA-B2 Sub-Sector** · Status **Active**.
- Categories tab (`/admin/masters/categories`) → Add → Sector * **QA-B2 Sector** · Sub-Sector * **QA-B2 Sub-Sector** · Category Name **QA-B2 Category** · Status **Active**.
- Services tab: nothing.
- Note: an active sector appears in the public registration sector list. It is switched to Inactive at cleanup.

## 4. Application form — `/admin/forms/create`
- Sector **QA-B2 Sector** · Sub-Sector **QA-B2 Sub-Sector** · Category **QA-B2 Category** · Service: leave empty.
- Form Name **QA-B2 Form** · Description **QA-only application form for E4.**
- Add one section **Institution details** with two fields: text field **Institution name** (required) and text field **Contact person** (required).
- Save, then publish from `/admin/forms` (tab Pre-License) → QA-B2 Form → Publish → confirm.

## 5. Fee — `/admin/fees`
- Add fee → Fee Scope * **Category** · Sector **QA-B2 Sector** · Sub-Sector **QA-B2 Sub-Sector** · Category * **QA-B2 Category** · Form * **QA-B2 Form** · Fee Name * **QA-B2 Application Fee** · Fee Type(s) * **Application Fee** · Currency **XCD** · Amount **10.00** · Active **on** → Save.

## 6. Approval workflow — `/workflows`
- New Workflow → Workflow Name **QA-B2 Application Approval** · Used For: the same choice as "QA-E3 Application Approval" (stored as pre-application) · Sector **QA-B2 Sector** · Sub-Sector **QA-B2 Sub-Sector** · Category **QA-B2 Category** · Service: empty · Description **QA-only.** → Create.
- Edit Steps:
  - Step 1 **QA-B2 Officer Review** — role **Licensing Officer**, remarks required, action Approve → next step.
  - Step 2 **QA-B2 Approver Decision** — role **Approver/Decision-Maker**, action Approve → Mark as Approved.
- Publish the workflow.

## 7. Tell me when done
I then verify, read-only, that all six items belong only to QA-B2 and that nothing is linked to a genuine regulator, sector, form, fee or workflow, before Institution C is started.

## New approval needed for Institution C (not a screen action)
The fit-and-proper gate setting has no screen (known defect DEF-E3-12). For QA-B1 one settings row was approved in E3 (`fit_and_proper = NOT_APPLICABLE`, QA-B1 only). Institution C's application cannot be approved without the same single row for QA-B2 only. Exact statement and undo will be written to `e4-b1/qa-b2-fp-gate.sql` / `.rollback.sql` once the QA-B2 regulator exists (its id is needed). Nothing is applied without your approval.

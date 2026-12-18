# Emerald Isle Realty Ltd. — post-licence preparation inventory (internal, 2026-12-18)

All records created through the website's own screens on https://olras.mishainfotech.com with test staff personas
(registered test identities; outside email withheld). Nothing below existed before; "original value" = absent.
Entity `5aad857e-894a-4aa2-890b-0796bb963e5a` · licence LIC-2026-000172 `3029b58c-7d1d-4919-91db-c8fe4fcd7059`
· application APP-2026-002051 (approved by the owner by hand, 07:53 UTC).

## 1. Portal users (Admin → Entity Web Users, as Certification Super Admin)
| Person | Sign-in | Account id | Type |
|---|---|---|---|
| Aisha Greenaway-Cole | aisha.greenaway-cole@qa.olras.invalid | c4a8a2ff-e2d2-4b69-acde-9ba20be331ec | Primary |
| Janelle Osborne | janelle.osborne@qa.olras.invalid | 8514a805-0434-4e09-99ec-a2410654eeb2 | Secondary |
- Password: first-time password replaced at first sign-in by the standing certification password (secret `CERT_V2_DEFAULT_PASSWORD`); never written down.
- Both auto-registered in the test-identity registry; creation notices carry test origin (queue rows 08:04–08:05 UTC). No setup email requested.
- Observation (not changed): the account service also left `applicant` (both) and `licensee_primary` (Janelle) in `user_roles`; institution authority is decided by membership (Primary Representative / Filing User), which is correct.
- Rollback: Entity Web Users → deactivate each account; or remove via the governed access-request route. Do not delete rows by hand.

## 2. Regulatory return
- Filing FIL-2026-000001-08db `3f790e56-be7d-4abe-b3bf-7bdfb3dceb75`, period 2026-Q4 `127df63f-383f-4a45-a829-0289a5bbc098` (period row untouched; still SCHEDULED — the system lets a scheduled period be filed).
- Filed by Janelle Osborne 08:10 UTC on form V2.0; Level 1 approved by Certification System Administrator; Level 2 approved and accepted by Certification Super Admin.
- Figures: units 24 / completed 0 / progress 18% / under construction 8 · sold in period 3 / to date 7 · sales 2,550,000 · deposits in period 255,000 · escrow 595,000 · costs to date 3,348,000 · financing outstanding 2,100,000 · complaints 0 · costs in period 1,116,000 · revenue 0 · cash 1,460,000 · assets 9,843,000 · liabilities 2,695,000.
- Rollback: accepted filings are immutable by design; correct only through Request amendment. No deletion.

## 3. Fit & Proper (as Certification Fit & Proper Officer)
| Person | Individual id | Role (id) | Assessment id |
|---|---|---|---|
| Mary Ryan | 0ccc1050-0829-4924-8df5-e10070bda576 | CEO (900dd9a7-d8d7-4b79-82dd-1ba9f052287b) | 8136c578-5539-4593-b60b-8d2ea44ce6eb (started from the profile; not linked to the role) |
| Desmond A. Farrell | d874e1bb-0912-4e84-a224-a738bd40f1e5 | Chairperson (e507c75d-a9de-4cf6-8ff9-15aec3dea775) | 8d710ca6-ded7-4fe5-bcd2-8b03c79f995f |
| Aisha Greenaway-Cole | ac8a71e3-5b03-4828-aad8-b40363fd101f | CFO (a0e0a312-4aab-42cd-aa87-ebd372769c57) | 3678afa4-3f11-4761-bffb-988a7d4b6423 |
| Janelle Osborne | a574c636-19eb-40de-b4db-87ee1e6068e6 | Key Person (a5f27d3a-3275-456c-adbf-40cbc334b44f) | 5aacbd73-bf8b-4832-a517-45f36d2ba20b |
- Declarations requested with no recipient email (nothing sent) and completed through the secure declaration link; automatic screening list was empty for all four.
- Automated screening was deliberately NOT run: it calls the outside sanctions/AML connections and an AI adverse-media check.
- Rollback: Individual Register → set each individual inactive and cease the role (governed commands); assessments cannot be deleted, set to withdrawn from Current step.

### Fit & Proper decisions (owner answer 08:27 UTC: no screening or AI calls; override only if the workflow cannot proceed)
- Committee route tried first and refused by the system ("Cannot route to committee: no successful screening run and no override"); there is no screen to create manual screening tasks without a run. The authorised supervisor override was therefore used, with the exact reason recorded on each decision. No sanctions, PEP or adverse-media result is asserted anywhere.
- Maker: Certification Fit & Proper Officer (started assessments). Checker: Certification Fit & Proper Supervisor (decisions).
| Person | Determination id | Outcome |
|---|---|---|
| Mary Ryan | 789cac32-5638-406c-b89c-84c867fe7254 | Fit |
| Desmond A. Farrell | 8be801a5-53f5-406c-933b-4ac51223c17f | Fit |
| Janelle Osborne | 8ab801eb-9a0c-48c0-950e-a55df316248d | Fit |
| Aisha Greenaway-Cole | a5379a0c-ce59-4ae5-800e-54836d9b5b98 | Conditionally Fit |
- Condition `e3cd1b67-f350-4106-99ed-a0460827c08c` (Ongoing disclosure, due 2027-02-16, open) on Aisha's decision, added by the Officer (the Supervisor role lacks condition-create).
- Rollback: decisions are superseded, never deleted — record a new determination; close the condition from Conditions & SLA.

## Observations for the owner (not changed)
- Licence LIC-2026-000172 carries regulator "Saint Lucia Financial Services Regulatory Authority", not Apex Commercial Bank Regulatory Authority; the institution has no lead regulator or assigned supervisor.

## Supervision assignments (Operating Structure → Sector Coverage → Entity ownership; Certification Super Admin)
Original state: none for this institution.
| Area | Lead | Alternate | Id |
|---|---|---|---|
| Prudential Supervision | Certification - Prudential Analyst | Certification - Prudential Supervisor | 25dcb13f-1219-4a21-b155-c7f7a33b093c |
| Onsite Examination | Certification - Inspector | Certification - Inspection Supervisor | f4da77a1-fa1f-4bc8-bb0e-c0a19390283d |
| AML/CFT Supervision | Certification - AML/CFT Supervision Supervisor | Certification - Inspection Supervisor | b06f9b34-6200-4f5a-b5d7-1009ae55cf02 |
Regulator on all three: Saint Lucia Financial Services Regulatory Authority (the licence's regulator). Rollback: "End" each assignment on the same screen with a closure reason.
The AML/CFT Supervision Officer was refused as lead ("portfolio does not cover this entity"); that persona's responsibilities were not changed.

## Prudential
- Assessment `75c7fa7a-294e-4d90-908d-5d6e172659a0` (PA-ASMT-75c7fa7a), period 2026-10-01 → 2026-12-31, linked to FIL-2026-000001-08db. Rating 2 - Satisfactory. Prepared by Prudential Supervisor, reviewed by Certification Super Admin, approved by Certification Licensing Supervisor (three different people). Status Approved; published as prudential risk of record v1.
- No metric facts: the return form has no prudential metric mappings, so Ratios/Early Warning show nothing for this company.
- Rollback: approved assessments are never deleted; supersede with a new assessment.

## Examination
- EXM-2026-00030 `4d0f1691-d611-49cf-9d4d-466e61c91c91`, Targeted onsite, "First-year review: buyer deposit handling and project financing", stage Fieldwork. Scope approved by Certification Super Admin. Team: Prudential Supervisor (lead), Inspector, Inspection Supervisor (reviewer).
- Information request EXM-2026-00030-RFI-001 recorded, not sent.
- Workpaper EXM-2026-00030-WP-001, prepared and reviewed (reviewer: Inspection Supervisor).
- Finding SF-PRU-2026-00398 `21149900-5f52-4e88-bbd9-243cca1df48f`, Medium, issued by Certification Super Admin; status Remediation required. Corrective action RA-2026-00342, target 2027-03-31. Management response not recorded (window closed once the corrective action was raised).
- Known inconsistency: engagement dates 2027-01-18 → 2027-01-22 are later than the workpaper and finding dates.
- Rollback: withdraw the finding (Closure tab) and cancel the examination (More actions); records are kept as history.

## AML/CFT
- Applicability record `44dc4d53-3765-4fff-b1ff-e48ee768549b` (AML_CFT, applicable), set once at 08:39 UTC by Certification Super Admin through `supervisory_domain_perimeter_set` (owner approval 08:37 UTC). Original state: no row. Rollback: run the same command with applicable = false and a basis; the row is audited, not deleted.
- Risk assessment NOT created. Server refusal: `programme_not_in_effective_policy`. Cause: AML/CFT derives the regulator only from the sector's owner; Real Estate has none, so the policy lookup selects FSRA-AML-CFT-POLICY 1.0 while the assessment-type lookup falls back to the reference list. No entity-level route exists; no Apex AML/CFT policy exists. Owner refused the sector assignment (08:45 UTC). Nothing changed.
- AML/CFT examinations, findings and remediation start from an assessment and plan, so none exist for this company.

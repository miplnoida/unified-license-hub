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

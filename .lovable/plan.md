# Emerald Isle Realty Ltd. — post-licence presentation preparation

Approving this starts execution straight away. It is the same agreed scope, updated only for what you completed by hand and what I found when checking the records just now.

## What is already in place (checked now, nothing changed)

- Application APP-2026-002051: approved today, submitted 07:51 UTC.
- Licence LIC-2026-000172: active, valid 2026-12-18 to 2027-12-18.
- Institution record "Emerald Isle Realty Ltd." (`5aad857e-…`): active, linked to that licence.
- Quarterly return obligation: active (Real Estate Developer – Quarterly Return, due 90 days after quarter end).
- Not yet present for this company: portal users, Fit & Proper assessments, return filings, examinations, supervisory assessments, AML/CFT perimeter record.

None of these will be recreated.

## Three decisions included in this approval

1. **Return period.** The company's only reporting period is 2026-Q4 (1 Oct – 31 Dec 2026), still scheduled and not open because the quarter has not ended. To show an accepted return today, I will open this one period early. It belongs only to Emerald Isle's own obligation, so no other institution, schedule or shared setting is touched. Original state and rollback go in the inventory. The return will carry the agreed Q4 figures (7 units sold, deposits XCD 595,000, costs XCD 3,348,000).
2. **Portal users.** Mary Ryan's password was never saved, so I cannot sign in as her. I will first check whether licence approval already made her the Primary User. If it did, she stays Primary and I create only the Secondary user; the Primary sign-in is then shown by you during the demo. If it did not, I create Aisha Greenaway-Cole (Finance Director) as Primary company representative. In both cases Janelle Osborne (Compliance Officer) is the Secondary user for compliance and returns. New users get internal non-deliverable addresses, are registered as test identities before creation, and receive passwords set by staff, so no email leaves the system.
3. **AML/CFT perimeter.** An AML/CFT assessment needs a record stating the company falls under AML/CFT supervision. I will create it for this company only through the existing screen. No methodology, calculation policy, frozen case or global setting is changed.

## Execution order

Each step is done through the normal screens on olras.mishainfotech.com with the proper role, then read back.

1. **Safeguards first** — register new identities as test identities, confirm email suppression for them, confirm no scheduled job will act on the new records beyond this company.
2. **Portal users** — create Primary/Secondary as above, check institution link and permissions, sign in as each, check licence, dashboard, returns and post-licence services, confirm both show in Entity 360.
3. **Fit & Proper** — individuals and roles from the agreed scenario: Mary Ryan (Managing Director, 40%), Desmond A. Farrell (Chairman, 35%), Aisha Greenaway-Cole (Finance Director, 25%), Janelle Osborne (Compliance Officer/MLRO). Assessments taken through the existing approval steps with documents, findings, recommendation and decision. Maker and checker are different staff personas.
4. **Regulatory return** — open 2026-Q4 for this company, file the quarterly return (V2.0 form) as the Secondary user, complete both regulator approval levels with two different officers, confirm it shows as accepted.
5. **Prudential** — supervisory profile, indicators from the accepted return, financing exposure (XCD 9,000,000 facility against XCD 18,600,000 project cost), liquidity and early-warning notes, one examination with finding, corrective action and follow-up.
6. **AML/CFT** — perimeter record, company profile and MLRO, risk assessment through the existing calculation run and separate approval, two purchaser cases (standard and enhanced due diligence) with ownership, source of funds and manually recorded screening evidence, examination, finding, remediation and monitoring. Nothing sent to any outside screening service.
7. **Reports and dashboards** — check licensing, ownership, approved persons, Fit & Proper, returns, financial, Prudential and AML/CFT reports and registers: filters, drill-down, exports, and that totals match the records.
8. **Entity 360** — every tab, one company, no duplicates or orphaned records.
9. **Rehearsal** — fresh sign-in per role on the website, then the demonstration guide with addresses, references, roles, steps and expected results.

If one module is blocked, I continue with the others and report all blockers together.

## Safeguards kept throughout

- Only this company's records are created or changed; no unrelated institution, staff account or record.
- No real emails, payments, outside screening or regulatory submissions.
- Realistic wording only; internal test markers stay out of sight.
- Every created or changed record goes in the private inventory with original value and rollback.
- Approval gates and maker-checker separation are used as they stand, never bypassed.
- AML/CFT exception stays limited to this company.

## What this approval does not cover

- **Publishing.** Several screen fixes from today (read-only views, Current Step tab, submission redirect, date and phone checks) are saved but not on the website. The preparation above does not depend on them. If the rehearsal shows one is needed for the demo, I will list exactly which and ask once.
- Any change to shared configuration, AML/CFT code or global AML/CFT settings — asked separately if it ever becomes necessary.

## Deliverables

- Demonstration guide (document in your Files).
- Private record inventory with rollback instructions.

## Technical details

- Entity `5aad857e-894a-4aa2-890b-0796bb963e5a`; licence `3029b58c-7d1d-4919-91db-c8fe4fcd7059`; obligation `eb1ed79e-e3f7-4802-8745-8e2217e3c49b`; period `127df63f-383f-4a45-a829-0289a5bbc098` (SCHEDULED → open, this row only).
- `entity_user_access` and `profiles.licensee_id` currently return no rows for this entity; Mary Ryan (`52c46387-…`) is an active `pre_license_users` row. Step 2 resolves her post-approval association before any user is created (single Primary User rule).
- New identities are added to `qa_identity_registry` before account creation so `notification_event_queue.qa_origin` is stamped server-side.
- AML rating only from the engine run and `supervisory_assessment_approve`; perimeter via `supervisory_domain_perimeter`; publication via the governed publish command.
- Period opening uses the existing period command if one is exposed to staff; a guarded single-row statement with recorded rollback only if no screen exists.
- Inventory continues under `.lovable/reviews/demo/emerald-isle-2026-12-18/` (files 05 onward).

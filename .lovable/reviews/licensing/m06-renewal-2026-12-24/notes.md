# Property Developers renewal set-up (24 Dec 2026, owner request 06:10 UTC, fee confirmed 06:12 UTC)

Created signed in as the certification Super Admin through the same commands the admin screens use. IDs in `created.json`. No application, payment or licence was created or changed.

- Service, fee (XCD 100), fee link, two approval steps, form V1.0. Scoped to the Apex regulator, Real Estate > Property Developers (form, fee link and approval steps: Residential).
- Level 2 has Approve switched off (`allowed_actions` = reject only), because the general refusal the owner relied on no longer applies: since 0180-0190 post-licence answers bind form requirements, so the `forms_documents` gate can pass for any post-licence service. Found by reading the rules; not exercised. Conflicts with owner decision 2026-12-21 (QA-B1 services only) - owner decision needed.
- Emerald Isle (LIC-2026-000172, other regulator) also sees the service in the list but gets "No form configured" and cannot proceed; the server refuses it (SERVICE_LICENSE_INCOMPATIBLE).
- Undo: retire the service (Master Configuration), archive the form, switch off the fee and its link, retire the approval steps.

## Limit restored (0324, owner decision 06:17 UTC)
- Refused in the approval command (audited) and on any status change to approved, for services outside the QA-B1 sector. Test: `src/test/postLicenseFinalApprovalLimit.sql` (always rolls back).
- Undo: drop trigger `trg_post_license_final_approval_limit`, run `perform_final_workflow_approval.before.sql`, drop the two functions.
- Not covered: staff renewal steps on the licence page itself (no application involved) are unchanged.

## Independent review (24 Dec)
One finding: the exemption uses the QA-B1 sector's fixed id. Kept on purpose: the live database and `db/seed.sql` carry the same id, sector names can be edited by administrators (a name match could open final approval for a real sector), and on an unknown database the rule refuses, which is the safe outcome.

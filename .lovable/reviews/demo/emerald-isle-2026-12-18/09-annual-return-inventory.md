# Annual return, quarterly form V3.0 and mandatory-field rule — 2026-12-18

Owner approvals: plan "Real Estate annual return, corrected quarterly return, and blocking empty returns" (approved unchanged);
question "Annual return scope" answered **Emerald Isle only** (10:07 UTC). Publishing the app was offered and **declined** by the owner.

## 1. Rule: returns with blank mandatory fields are refused
- Server (live): migration `0128_return_mandatory_field_check` — `returns_validate_filing` adds blocking finding `REQUIRED_FIELD_MISSING`
  (uses `form_missing_required_items`; hidden conditional fields not counted). Sealed filings are not recalculated.
  Rollback: apply `07-return-mandatory-field-check.rollback.sql` as a new migration (original function text).
- Screen (preview only, not published): `FormRenderer.onCompletionValidator` + `EntityFilingForm` — "Mark form complete" and
  "Save & continue" check every section. Test `src/test/returnCompletionValidation.test.tsx` (4 cases).
- Proof on olras.mishainfotech.com: the annual draft was marked complete while empty and submitted; server answered
  `submitted:false`, screen showed "Mandatory fields are blank in Real Estate Developer Annual Return: Licence Number, Reporting
  Currency, Financial Year Start, Financial Year End, Registered Office Address and 54 more".

## 2. Forms (drafts saved through the signed-in Super Admin session, published from Form Management)
| Form | Earlier (kept) | New published |
|---|---|---|
| Real Estate Developer Quarterly Return `2d26dbbf-…` | V2.0 `4babcced-…` (23 fields), V1.0 `d82e6e08-…` | V3.0 `9666674a-05e4-4bb6-9a99-d591b7e80a4d` (6 sections, 38 fields), effective 2026-12-18 10:11 UTC |
| Real Estate Developer Annual Return `dd2c4e59-63b0-4701-826a-b8f76384ccec` (new) | — | V1.0 `e93c7b7d-c03d-4ad3-8020-79d12b313067` (10 sections, 64 fields), effective 2026-12-18 10:11 UTC |
- Content: `08-quarterly-form-v3.json`, `08-annual-form.json`; `08-return-form-drafts.sql` documents the same rows (it was not run;
  the rows were written with the Super Admin's own session, then published in the browser).
- Quarterly V3.0 keeps all V2.0 field names and ids. FIL-2026-000001-08db stays on V2.0 unchanged.
- Rollback: while unused, delete the new versions (delete guard refuses once used) and the annual template; otherwise publish a further version.

## 3. Configuration (one data change, 10:13 UTC)
- Form checks `return_form_validation_rules`: `fc424f63-…` (quarterly escrow reconciliation), `89e9e83f-…` (annual balance sheet),
  `b5895054-…` (annual escrow reconciliation). Rollback: set `is_active = false`.
- Return `REAL_ESTATE_DEVELOPER_ANN` `e6cc78b8-00f9-422d-813e-458a86b3e81b`: ANNUAL, SOLO, due 120 days after year end, declaration
  required, same regulator as the quarterly return; form link to `dd2c4e59-…`. **No applicability rule** — so no other developer
  (Manjeet Ray `e83deb62-…`) receives it. Rollback: set status/is_active off (retire only once filed against).
- Obligation `a3f1c2d4-5b6e-4f70-8a91-b2c3d4e5f601`: Emerald Isle only, origin AD_HOC (not closed by rule derivation), period 2026
  (2026-01-01..2026-12-31, due 2027-04-30) from `returns_generate_periods_internal`.

## 4. Filing
- FIL-2026-000002-993c `77755d70-45e6-4515-b869-24c4b626a18b`; draft started from Aisha Greenaway-Cole's account at 10:14 UTC (not by
  the agent); filled and submitted by Janelle Osborne 10:18 UTC; Level 1 `system_administrator@`, Level 2 `super_admin@`; ACCEPTED 10:20 UTC.
- Figures (XCD): assets 9,843,000 = cash 865,000 + escrow 595,000 + land 4,500,000 + work in progress 3,348,000 + other 535,000;
  liabilities 2,695,000 = financing 2,100,000 + buyer deposits 595,000; equity 7,148,000 = share capital 5,600,000 + retained
  earnings 1,548,000; loss before tax 470,000; escrow 0 + 595,000 − 0 − 0 = 595,000; 24 units, 7 sold, 18% complete.
  Cash differs from the plan (865,000, not 1,460,000) because the business scenario's 1,460,000 includes the escrow balance.
- Documents uploaded: `/mnt/documents/emerald-isle/06-…`, `07-…`, `08-…` (PDF).
- Checked on the website: answers visible to Super Admin, Returns Officer and Returns Supervisor for both filings; Entity 360 →
  Return filings lists both.
- Not possible to undo an accepted filing; it is immutable by design.

## Known limits
- Filed before the financial year actually ends (period generator uses calendar years; today is 2026-12-18).
- Quarterly V3.0 was previewed, not filled end to end (no open quarterly period for Emerald Isle).
- "Units sold ≤ units planned" and an assets-vs-liabilities warning are not built: the form-check engine only supports "one field equals the sum of others".

## Notifications
- Six events queued for the filing (validation_failed, submitted, submitted.confirmation, validation_passed, workflow_action_taken, approved);
  all stamped `qa_origin = true` by the server, so they follow the test-identity suppression path. No form-publish event was queued.

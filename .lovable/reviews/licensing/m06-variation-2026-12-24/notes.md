# Property Developer Licence Variation — 24 December 2026

Owner requested service and form for the Primary User's existing Real Estate licence, with final approval switched off.

## Added configuration
- Service: 95fc322a-419a-4481-a65d-77725b78009c — Property Developer Licence Variation; active, post_license; Apex / Real Estate / Property Developers.
- Form: b8ad766d-3740-4b6e-a113-63f4c1b3b7d8 — Property Developer Licence Variation Form; Residential, published.
- Version: 04f6f984-771a-423b-8f08-65c8b6d1688c — 1.0 published, effective immediately; six mandatory fields: variation type, current scope/condition, proposed scope/condition, reason, impact, supporting plan (document formats; 20 MB).
- Workflow: 01bb85a1-fbfc-49e7-8f1c-260f7e99b897; version 59d9ea46-e6ae-4521-a8b6-ddc34d30b32c. Existing Licensing Officer review (48h) and Licensing Supervisor decision (72h). First level approves to next or rejects; final level rejects only, Approve disabled.
- No fee created; no requested price was supplied. Existing fees left unchanged.

Configuration added through the data-management tool after privileged session minting was refused; no permission or authentication bypass was introduced. No application, payment or licence changed. First attempted transaction failed on an incorrect column type; existence query confirmed complete rollback before retry.

## Verification
Actual named Primary User session, no mocked entitlements: /post-license/new shows LIC-2026-000171; Variation selectable; one applicable Variation form; Proceed enabled. Repeated after reload. No Proceed click (would create a draft), submission or approval attempted. Screenshot and form-set response retained here.
The taxonomy-wide server response includes both forms; existing client service matcher correctly displays only Variation, per project architecture. No resolver changes.
Final-approval action disabled in live steps and published snapshot; existing server approval trigger remains enabled. No live approval attempt on this institution. Licence remains active with expiry 2027-12-17.

## Manual steps
Sign in as manjeet.k+isha@mishainfotech.com → New Post-License Application → LIC-2026-000171 → Property Developer Licence Variation → Proceed to Application. Supply the six answers/documents and follow the existing submission requirements. Review under the existing authorised roles. T06-02 approval/scope update and post-approval persistence remain blocked by the owner's final-approval limit; this setup is not a PASS certification of those tests.

## Rollback
Retire only the added service, archive its form, deactivate its workflow through the normal admin screens. Do not delete configuration used by an application.

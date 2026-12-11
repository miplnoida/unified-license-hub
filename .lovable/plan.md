# Remove Working Regulator from Approval Workflows

## What is happening
`/workflows` explicitly displays the shared Working Regulator banner. Its warning appears when the banner receives no manageable regulator options; it is not an actual refusal from a workflow save.

The workflow list already requests every workflow the account may read, independently of the remembered working regulator. However, new workflows still take their owning regulator from that remembered selection. Simply hiding the banner would leave this hidden dependency in place.

The exact reason the screenshot’s Super Admin session has no manageable options is unconfirmed. The current code normally returns every loaded active regulator for a recognised Super Admin. No permission change is justified by this warning alone.

## Changes
1. Remove the Working Regulator banner and its warning from **Approval Workflows** for every user.
2. Keep the page available through its existing authorised-access checks, with all readable workflows visible by default. Preserve the optional list filter and ownership labels; these do not grant access.
3. Replace the hidden creation dependency with an explicit **Regulator** field inside **New Workflow**, offering only regulators the account may manage. Start unselected, require a choice before saving, and narrow the creation taxonomy to that choice. Clear dependent taxonomy choices if the regulator changes.
4. Use the chosen regulator consistently for duplicate checks and both workflow creation paths, including templates. Do not alter the ownership of existing workflows.
5. Show loading, retryable lookup errors and genuine no-authority states inside creation rather than presenting an unconditional page-wide access warning. Do not reinterpret an unsuccessful lookup as a permission refusal.

## Verification
- Test that list visibility remains independent of remembered regulator selection.
- Test explicit creation ownership, missing-selection refusal, taxonomy reset and both template creation paths.
- Retain and run existing workflow scope and authorisation tests.
- Verify with an authorised synthetic QA browser session that the banner is absent, permitted workflows open, and creation uses its selected owner. Do not use the genuine Super Admin account or change real workflow records; report session-dependent checks as unverified if QA access is unavailable.

## Technical scope
Frontend changes to `/workflows` only. Reuse regulator options and existing server-enforced configuration authority. No database, role, permission or regulator-assignment changes; no changes to Working Regulator on other administrative pages. Preserve all business records, certification holds, email suppression, and the prohibitions on publishing and live payments.

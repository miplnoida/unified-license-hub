# Real Estate Start Return verification — 2026-12-17

## Reported blocker

The non-Primary filing-permission correction enabled **Start Return**, but the user's next attempt returned `REGULATOR_MONETARY_CONFIG_MISSING:074dbd46-12dd-43da-9076-8a335d88b9cf`.

Read-only inspection confirmed that Apex Commercial Bank Regulatory Authority had no active row in `monetary_configs`. `returns_open_filing` creates the filing and snapshots its currency through `returns_snapshot_filing_currency`; the strict regulator resolver refuses to substitute the platform default. The failed call left no filing.

## Configuration change

Exact statement: `real-estate-return-currency-2026-12-17.sql`.
Rollback (not run): `rollback-real-estate-return-currency-2026-12-17.sql`.

Created monetary configuration `c8df2b70-6a54-4e91-9f3d-21d8f5b0a6c2` for regulator `074dbd46-12dd-43da-9076-8a335d88b9cf`:

- Base currency: XCD.
- Reporting currency: XCD.
- Transaction, accepted-payment and settlement currencies: XCD only.
- Cross-currency settlement and refunds: disabled.
- Reason: XCD is the established currency of the Real Estate application fee.

Read-back confirmed the active configuration and its `monetary.config.provisioned` audit entry. No existing filing, payment, licence or institution row was changed.

## Browser verification

Used the existing managed **Certification - Licensee Secondary User** fixture with a temporary non-Primary **Filing User** membership for Manjeet Ray. Signed in through the normal Preview login screen; did not use a genuine user's account.

Initial run (`real-estate-start-return-2026-12-17-initial-browser.txt`):

1. Normal credential sign-in succeeded.
2. New Return showed Real Estate, reporting year 2026, Real Estate Developer - Quarterly Return, period 2026-Q4, due 2027-03-31.
3. **Start Return** was enabled and the permission-refusal message was absent.
4. Clicking **Start Return** received a successful `returns_open_filing` response and opened filing `13e7c1c8-f4e8-4451-a6e3-c6f87c9ab3bf`.
5. The form, XCD currency, due date and filing controls rendered. The script then stopped on a strict-locator issue because three buttons share the name **Review & submit**; this was a test-selector failure, not an application failure.

Final run (`real-estate-start-return-2026-12-17-continue-browser.txt`) exited 0:

1. Normal sign-in succeeded.
2. The same period now offered **Continue Return**, enabled for the non-Primary Filing User.
3. Continue Return reopened the saved draft.
4. Assertions confirmed filing summary, due date 2027-03-31, reporting currency XCD, one pinned Real Estate Developer Quarterly Return form, **Validate**, and **Review & submit** controls.

Screenshots:

- `real-estate-start-return-2026-12-17-dialog.png` — initial Start Return state.
- `real-estate-start-return-2026-12-17-workspace.png` — successfully opened filing workspace.

The certification account has multiple memberships; its institution names were not readable through the current membership query and the selector displayed the fallback label "Entity". The intended Manjeet Ray membership was selected by its verified position. This did not affect the single-membership journey reported by the user and was not changed in this request.

## Resulting filing and cleanup

Read-back confirmed exactly one filing for the period:

- Reference: `FIL-2026-000001-1579`.
- Status: DRAFT; not submitted.
- Version: 1, DRAFT.
- Required pinned forms: 1.
- Reporting currency: XCD.
- Currency source: REGULATOR_BASE.
- Currency fixed as at: 2026-12-31.
- Monetary configuration: `c8df2b70-6a54-4e91-9f3d-21d8f5b0a6c2`.
- Due date: 2027-03-31.

The draft remains available for Manjeet Ray's authorised users to continue. No answers, declaration, validation findings or submission were entered.

All three temporary memberships used while locating the correct synthetic persona are REVOKED, each with separate grant and revocation audit entries:

- `da6f9b42-71c3-4e58-9a20-bfd1fb863594` (unused older QA account).
- `bf67aa20-d51c-4e8b-92f4-9dbfb5e3a718` (pre-licence applicant; route gate correctly refused licensed-institution access).
- `ae78c44d-9f62-4f31-b5c8-2f4c76d10b93` (successful certification Secondary User check).

Access statements and cleanups are preserved as `qa-filing-user-access-2026-12-17.sql`, `qa-filing-user-access-cleanup-2026-12-17.sql`, `cert-filing-user-access-2026-12-17.sql`, `cert-filing-user-access-cleanup-2026-12-17.sql`, `cert-secondary-filing-user-access-2026-12-17.sql`, and `cert-secondary-filing-user-access-cleanup-2026-12-17.sql`.

No application source code, security rule, scheduler, email, payment or published-app setting was changed. Latest platform check: build OK.

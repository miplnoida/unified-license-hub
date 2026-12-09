# Entity 360: stop the "Something went wrong" error on Reporting & Currency, and check every tab

## What is going wrong (confirmed)

The Reporting & Currency tab asks the backend for the institution's reporting currency. For most institutions the answer is complete. For some, the backend cannot work the currency out and sends back only a short "could not resolve" answer with no currency details. The tab then tries to display a detail that is not there, and the whole page falls over.

Checked against the current records (read-only):

| Institutions | Backend answer |
|---|---|
| 84 | Complete, tab opens normally |
| 5 | The institution's regulator has no currency setup yet |
| 4 | The institution has no regulator assigned |

So the tab crashes for 9 of 93 institutions. No data is wrong and nothing needs to be changed in the records for this fix.

## What will change

1. Reporting & Currency tab
   - When the currency cannot be worked out, show a clear notice inside the tab instead of crashing:
     - "This institution's regulator has no currency setup yet. Ask an administrator to complete Monetary Configuration for the regulator."
     - "No regulator is assigned to this institution, so a reporting currency cannot be determined."
     - Any other reason: "Reporting currency could not be determined for this institution."
   - Sections that still have information (override history, pending proposals, regulator list) stay visible.
   - Setting a new override is not offered while the currency cannot be determined.
   - Every value the tab displays tolerates a missing detail and shows "—" or "Not configured".

2. All other Entity 360 tabs (Overview, Timeline, Onboarding, Addresses, and each section in the left list such as Ownership, Fit & Proper, AML/CFT, Prudential, Conduct, Returns, Licences)
   - Go through each tab's display code for the same weakness (showing a value that the backend may leave out) and make each one tolerate missing details.
   - AML/CFT is frozen: its tab is only read for this check. If a fault is found there, it is reported to you and not changed.

3. Safety net for the page
   - Wrap the content of each tab so that if one tab ever fails, only that tab shows "This section could not be displayed" with a Retry button. The page heading, the tab list and the other tabs keep working.

## What will not change

- No backend, database or permission change. No records edited.
- No change to how currency is resolved, overridden, approved or superseded.
- Tabs that work today keep the same content and layout.
- Nothing is published.

## Checks before reporting done

- Automated tests for the Reporting & Currency tab with: a complete answer, "regulator has no currency setup", "no regulator assigned", and an answer with lists missing. Each must display without error.
- An automated test that a failing tab shows the in-tab notice while the tab list stays usable.
- Build passes.
- Signed-in check in the browser on one working institution and one of the 9 affected ones, opening every tab, if an administrator session is available to me. If not, I will say so plainly and name an affected institution for you to open.

## Technical details

- Cause: `entity_currency_profile_overview` returns `{ ok: false, error }` merged with lists when `entity_reporting_currency_resolve` raises (`REGULATOR_MONETARY_CONFIG_MISSING:<id>`, `ENTITY_REGULATOR_UNRESOLVED`). `EntityReportingCurrencyPanel.tsx` then calls `data.returns_fx_date_policy.replace(...)` on `undefined`; `data.mandated_definitions.length` and `data.history` are read unguarded as well.
- `src/hooks/useEntityCurrency.ts`: mark the resolve fields of `EntityCurrencyOverview` optional, add `error?: string`, and a small pure helper `currencyUnresolvedNotice(overview)` mapping the error code to the wording above.
- `src/components/entity-detail/EntityReportingCurrencyPanel.tsx`: guard the unguarded reads, render the notice when `ok === false`, hide the "Set override" action in that state.
- `src/pages/entities/Entity360Detail.tsx`: wrap each tab body in the existing `src/components/shared/ErrorBoundary.tsx`, keyed by tab so switching tabs resets it, with a compact in-tab fallback.
- Review for unguarded reads: `Entity360SectionView`, `SupervisoryTimelinePanel`, `Entity360TimelinePanel`, `OnboardingActivityPanel`, `SubjectAddressPanel`, `OwnershipTreePanel`, `EntityFitAndProperPanel`, overview cards; `EntityAmlPanel` read-only.
- Tests in `src/test/`: `entityReportingCurrencyPanel.test.tsx`, `entity360TabBoundary.test.tsx`.

## Optional ideas

- A short list for administrators of the 9 institutions that need a regulator or a regulator currency setup, so the underlying gaps can be closed in configuration.

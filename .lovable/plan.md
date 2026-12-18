# Real Estate annual return, corrected quarterly return, and blocking empty returns

## What I checked (read-only, on the working database behind olras.mishainfotech.com)

- **Emerald Isle's accepted quarterly filing FIL-2026-000001-08db is not empty.** It stores 21 answers (24 units planned, 7 sold, deposits in escrow 595,000, costs to date 3,348,000, total assets 9,843,000, total liabilities 2,695,000, and so on).
- **It can look empty in two places:** its Metrics tab shows "No metrics extracted" and its Validation tab shows nothing, because the quarterly form's fields are not linked to any measurement and no checks are set up for it.
- **Staff who are not Super Admin, Admin, Supervisor or Analyst cannot read return answers**, so for those roles the "Submitted answers" tab opens with blank fields. This may be what you saw.
- **An empty return really can be accepted.** The "Mark form complete" and "Save & continue" buttons do not check mandatory fields, and at submission the server only checks that each form is marked complete. It never checks that mandatory fields have values.
- **No annual return exists for Real Estate.** Only the quarterly return is set up (Real Estate → Property Developers, due 90 days after quarter end). Other sectors have annual returns due 120 days after year end.
- The accepted Q4 filing is sealed. 102 filings exist in total, 99 already filed; none of them will be altered.

## Steps

1. **Stop empty returns (rule fix).**
   - Screen: "Mark form complete" and "Save & continue" run the same mandatory-field and format checks as the form's own submit, jump to the first problem and show it inline. "Save draft" stays unrestricted.
   - Server: submission is refused with a clear message listing the form when any mandatory field of a required form is blank, so the rule cannot be bypassed. Conditional fields that are hidden are not counted.
   - Applies to all return types from now on. Already filed returns are not re-checked or changed.
   - Tests for: blank mandatory field refused, complete form accepted, hidden conditional field ignored, draft still saves.

2. **Correct the quarterly form (new version V3.0; V2.0 kept for the filing already made).**
   - Keeps every existing field name so nothing downstream breaks.
   - Adds: buyer-deposit escrow movement (opening balance, received, released to project, refunded, closing balance), escrow bank and account reference, financing drawn and repaid in the period, sales contracts cancelled, expected completion date, supporting documents (escrow bank statement, quantity surveyor progress certificate), and a declaration by the authorised officer.
   - Checks: escrow closing = opening + received − released − refunded; units sold to date ≤ units planned; total assets ≥ total liabilities shown as a warning.

3. **Create the annual return for Real Estate.**
   - Form "Real Estate Developer Annual Return", sections:
     - Reporting details (licence number, financial year, reporting currency)
     - Statement of financial position (cash, restricted buyer deposits, land, development work in progress, other assets, total assets; project financing, buyer deposits, other liabilities, total liabilities; share capital, retained earnings, total equity)
     - Income statement (revenue recognised, cost of sales, administrative expenses, finance costs, profit or loss before tax)
     - Project portfolio (table: project, location, units planned, completed, sold, percentage complete, expected completion)
     - Buyer deposits and escrow reconciliation for the year
     - Project financing (lender, facility limit, drawn, repaid, outstanding, covenant compliance)
     - External audit (auditor, opinion, audit report reference)
     - Governance and compliance (changes in directors or shareholders, complaints, AML/CFT officer, policy review)
     - Supporting documents (audited financial statements, auditor's report, escrow account confirmation)
     - Declaration
   - Checks: total assets = total liabilities + total equity (blocking); escrow reconciliation (blocking).
   - Return set up as annual, due 120 days after year end, for Real Estate → Property Developers under the same regulator as the quarterly return, with a declaration. No fee, workflow, role or other sector is changed.
   - This adds an annual obligation for every licensed Property Developer, not only Emerald Isle. Today Emerald Isle is the only one holding the quarterly obligation; I will confirm the same is true for the annual one before switching it on and stop if any other institution would be affected.

4. **File Emerald Isle's annual return for the 2026 financial year through the website.**
   - Filed by Janelle Osborne, approved at Level 1 and Level 2 by two different officers, as for the quarterly return.
   - Figures agree with the accepted Q4 filing:
     - Assets 9,843,000: cash 1,460,000, restricted buyer deposits 595,000, land 4,100,000, development work in progress 3,348,000, other 340,000
     - Liabilities 2,695,000: project financing 2,100,000 (Leeward Commercial Bank, limit 9,000,000), buyer deposits 595,000
     - Equity 7,148,000: share capital 5,600,000, retained earnings 1,548,000
     - Lookout Ridge Residences: 24 units planned, 7 sold, 18% complete, completion 2028-06-30; no revenue recognised yet
   - Supporting documents are prepared as professional PDFs with no demo wording.
   - No real email, payment or external submission; nothing is sent to anyone outside.

5. **Show the data where it looked empty.**
   - Open the accepted Q4 filing and the new annual filing on the website as Super Admin and as a returns reviewer, and confirm the answers are visible.
   - If a reviewer role still sees blank answers, I will report the exact role and ask before widening who can read return answers, since that is an access rule.

6. **Record and verify.**
   - Add the new records, original values and rollback notes to the internal Emerald Isle inventory and update the presentation guide with the annual return step.
   - Verify on olras.mishainfotech.com: annual form opens, an empty attempt is refused, the filled return is accepted, and Entity 360 → Return filings lists both filings.

## Approvals this plan asks for

- Publishing the app to the live website, because the screen part of step 1 only takes effect there. This also puts the earlier preview fixes live (read-only asterisks, validations, fee type selector, profile phone, submission redirect, Current Step, declaration dates, name erase, RFI due date).
- One database rule change: the mandatory-field check at return submission.
- New shared configuration: quarterly form V3.0, the annual form, the annual return and its applicability rule for Property Developers.

## Not included

- The sealed Q4 filing stays on form V2.0 with its current answers; the next quarterly filing uses V3.0.
- Linking return fields to prudential measurements (the reason the Metrics tab is empty) is not part of this request.
- AML/CFT remains frozen.

## Technical details

- Screen: `EntityFilingForm.persist(..., 'COMPLETED')` currently only runs the declaration-date validator; expose a full-form validator from `FormRenderer` (same pattern as `onDeclarationDateValidator`) and require it for completion.
- Server: add a `REQUIRED_FIELD_MISSING` blocking finding in `returns_validate_filing`, reading mandatory fields from the pinned `form_versions.schema_snapshot` and honouring field visibility conditions; applied through a migration.
- Forms are drafted as version snapshots and published from Form Management, as done for V2.0 on 2026-12-18; return definition, form link and obligation rule are created through Admin → returns configuration; periods come from the existing period generator.
- Form checks use `return_form_validation_rules` (left field = sum of right fields, with tolerance).

# Updated Master Certification workbook for row-by-row checking

## Goal
Deliver a new workbook, `OLRAS_Master_Certification-E3_v3.xlsx`, in Files, so each row can be checked manually. The existing v1 and v2 files stay untouched.

## What the new file will contain
1. All 13 existing sheets, with every row and column kept as in v2.
2. Dashboard filled with actual numbers (it is currently blank when opened without recalculation): tests 369, Pass 88, Partial, Blocked, Not tested, Frozen 24, features, journeys, open gaps, open defects, sign-off gates.
3. Modules sheet filled per module: verified features, test count, evidence-backed passes.
4. Test Cases: status of each of the 369 rows reconciled against the working tracker (last entry 9 Dec 2026). The two sources differ by two rows (workbook 36 Partial / 214 Not tested, tracker 34 / 216); those rows will be identified and corrected to the evidence-backed status, with the reason noted in the row.
5. New Defects: a new "Status group" column beside the existing status text, using five plain values: Closed, Fixed – retest pending, Partly fixed / contained, Open – owner decision, Open. The original wording stays.
6. A new first sheet, "Status Summary", with the done/pending tables shared in chat (overall, by module, features, journeys, defects, gates).
7. A new sheet, "Changes since 10 Dec", listing work done after the last workbook update (RFI cancel and due-date rules, RFI status wording, receipt placement, 12 security findings), each marked "Not run as a certification case" so nothing is counted as passed without evidence.
8. Colour coding and filters on the status columns (Pass green, Partial amber, Blocked red, Not tested grey, Frozen blue), frozen header rows.

## Rules
- No status is upgraded without recorded evidence; totals are never inflated.
- AML/CFT rows stay Frozen.
- No app, database or settings change; this is a document only.

## Checks before delivery
- Row counts per sheet match v2.
- Dashboard and Status Summary totals equal the row-level counts.
- File opens cleanly and is attached in chat.

## Technical details
- Built with openpyxl from `/mnt/documents/OLRAS_Master_Certification-E3_v2.xlsx`; dashboard values written as numbers alongside formulas so they display in any viewer.
- Tracker source: `.lovable/reviews/functional-tracker.md`.

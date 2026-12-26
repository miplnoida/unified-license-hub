# AML/CFT portfolio correction - APPROVED and applied 26 Dec 2026

Status: owner approved this correction only at 11:22 UTC; applied as 0427. Every account measured after the change matches the prediction (measured-before.txt, measured-after.txt, read through the real report). Assessments (407) and risk records (23) are unchanged (frozen-records-before/after.txt). The rest of the freeze stays.

Undo: apply `rollback.sql`.

## The fault
The AML/CFT portfolio and its outcome totals check a person's general supervisory permission but skip the institution check every other area uses. Staff with a general supervisory view therefore see every institution, whichever regulator owns it.

## Measured on the development database (read only, 26 Dec 2026, 11:04 UTC, 98 institutions)
| Account | Sees now | Would see |
|---|---|---|
| AML/CFT officer | 14 | 14 |
| Auditor | 7 | 7 |
| AML/CFT supervisor | 98 | 27 |
| Prudential analyst / supervisor | 98 | 45 / 43 |
| Inspection supervisor / inspector | 98 | 26 / 1 |
| Conduct, enforcement, complaints, licensing, fit and proper, executive management and other staff (13 accounts) | 98 | 0 |

The 0 results are staff with no AML/CFT or general supervisory responsibility for any regulator. **Decision for the owner:** if executive management should keep an overview, give that account an explicit responsibility; the rule itself should not be loosened.

## The correction
Two functions gain one extra condition each, the same institution check used elsewhere. Ratings, assessments, publications, configuration and permissions are untouched. No table or row changes.

## Private test (test.sql, test-result.txt)
- AML/CFT supervisor of one regulator: 25 institutions before and after, none of another regulator.
- Conduct supervisor without an AML/CFT responsibility: 40 before, 15 of them another regulator's; 25 after, none of another regulator.
- Outcome totals still answer. Undoing restores both functions exactly.

## Same fault, not covered by this approval
`supervisory_monitoring_register` and `supervisory_risk_monitoring_due_list` rely on the same check, which leaves AML/CFT out of the institution rule. Not changed; needs separate approval.

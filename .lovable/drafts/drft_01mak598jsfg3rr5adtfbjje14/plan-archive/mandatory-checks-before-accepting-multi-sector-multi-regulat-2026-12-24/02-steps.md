## Steps, run together where possible

Target: your 30–45 minutes.

1. **Upgrade and rollback rehearsal.** Fill this draft with representative records. In one trial that cancels itself, undo all 63 changes, check the structure matches the live app, apply them again, and compare every record before and after. The responsibility backfill gets its own check: every record must land on the expected value, and nothing else on it may change except its updated time.
2. **Licence regression.** Allowed and refused attempts for renewal (with the exception), suspension, reinstatement, revocation, final approval and post-licence requests.
3. **Access regression.** Other regulator, other sector, legitimate officer, own-work approval, institution user.
4. **AML/CFT officer list.** If confirmed, restore today's behaviour with one small correction and retest it.
5. **Full app and database tests, build, typecheck and independent review.** Failures caused by the draft are blockers; ones already in the app are listed separately.
6. **Test account check** on code and setup files.
7. **Staff notes on Employee Management.** The help text says an employee left "Not assigned" sees every regulator's records. That becomes wrong after acceptance, so correct that sentence.
8. **Hand over** the staff impact script and one final SAFE TO ACCEPT or HOLD, with the exact blockers and administrator actions.

## Security defects already in the live app

These stay listed as open and are **not** acceptable for production just because the draft didn't cause them.

- **High, still open:** the AML/CFT portfolio report and its download list every regulator's institutions to any staff member with a supervision view right. The AML/CFT freeze stops me changing it without your separate approval. It blocks publishing.
- Any others found during the review are added with their severity.

## Decision rule

- **SAFE TO ACCEPT:** steps 1–6 pass and you have confirmed the staff recommendation. Publishing stays on hold while a High defect is open.
- **HOLD:** the exact blocker and its shortest safe fix.

E-04 stays incomplete. The workbook, the 100-case report and other documentation wait until after acceptance. Nothing will be accepted, merged, published or deployed, and no live staff, permission, licence or record will be changed.

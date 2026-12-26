# Checks and rules

## Fixes first

| Fix | People who keep access | People who lose it |
|---|---|---|
| Returns: read, start, file, amend, assign, compare, queue, counts, trends, downloads, reports, direct requests | Super Administrator; staff whose regulator covers the institution; the institution's own users; staff filing within their regulator | Returns staff of another regulator |
| Older return approval command | The approval screen, acting as the signed-in person | Anyone calling it directly in another person's name |
| Older compliance returns | As for returns | Staff of another regulator |
| Uploaded documents | Uploader; Super Administrator; staff who may open the record the file belongs to; explicitly granted cross-module and audit access, within their regulator | Staff whose only link is the same regulator |

Finance keeps payment proofs for payments it may verify. AML/CFT documents and rules are not changed. Every practice account is compared before and after, and any legitimate loss is corrected before moving on.

## Remaining checks (39)

| Group | Checks |
|---|---|
| One step missing (11) | T01-01-A/C, T01-05-A/C, T02-05-A/C, T03-06-A/C, T04-01-A, T04-04-A/C |
| Returns (2) | T09-03-B, T09-04-B, on a new quarter |
| Post-licence, Fit & Proper, compliance (5) | T05-01-B, T05-04-B, T06-01-B, T07-07-A, T10-02-B |
| Draft reopening, correspondence, documents, reports, platform (8) | T04-01-C, T16-05-C, T17-03-A, T18-01-C, T18-02-B, T19-04-A/B/C |
| Scenarios (7) | 10, 11, 12, 19, 25, 26, 28 |
| Supplementary (3) | R-03, D-08, E-04 |
| Background access (3) | All three, against the final rules |

T04-04-A/C need a licence type that requires a Fit & Proper check.

## Rules while working

- Records are created on screen. Direct requests only prove refusals or read back.
- Existing practice accounts, institutions, licences, applications and examinations are reused. APP-2026-000002, SP-2026-00001 and SP-2026-00009 are never counted.
- Critical and High defects are fixed at the cause and retested. Medium only if it blocks a check or real use. Low is recorded.
- An AML/CFT security issue is reported as a release blocker and not changed, because of the freeze.
- After 5 to 8 minutes without progress on a check, the evidence and blocker are saved and independent checks continue.
- Results, evidence and changes are saved after every group.

## Release checks, on the final version

- Independent review of all changes, with findings fixed or listed.
- Full automated tests, every database access test, build and typecheck.
- Combined database changes replayed on a separate copy with existing records, then a rollback rehearsal there.
- AML/CFT access compared before and after.
- Read-only staff impact script: who gains or loses access, ended responsibilities, and open work with no eligible officer.
- Proof that practice accounts, passwords and example records cannot reach the app.

## Final report

All 100 checks listed one by one with evidence, defects fixed and open, test results, remaining blockers, time spent, and ACCEPT or HOLD. Draft, historical and app results are kept separate.

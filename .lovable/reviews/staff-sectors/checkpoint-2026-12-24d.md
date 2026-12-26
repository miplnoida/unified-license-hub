# Checkpoint 24 Dec 2026, fourth (draft only) - Recommendation: HOLD

Results by case: results.md. Changes this round: 0350-0354 (earlier definitions for rollback: 26-, 27-, 29-, 30-before.sql).

## Fixed and retested
- 0350 The lead examiner offered for a prudential examination could not carry it out. AML/CFT examinations keep their own rule.
- 0351 HIGH: portal rights ignored which institution they were for, so an institution user could reach other institutions' approved applications, licences, returns and file names. Uploaded document details and files now follow the record they were filed on.
- 0352 Return documents find their filing.
- 0353 My Work links for plans and examination requests opened the wrong page; work could be passed to another regulator's officer.
- 0354 HIGH: a conduct supervisor of another regulator could open or change investigations; complaint work items had no regulator check. The responsible officer of a finding must belong to the institution's regulator.
- Test added: supabase/tests/regulatory/portal_capability_and_documents.sql.

## Open, NOT fixed
- HIGH, returns: people of regulator 7ddec9a7 (m09-returns-other, m1415-readonly) read filing 687d5101 of regulator 8dd8ac87, and m09-returns-other passes the submit permission check. Look at return_filings row rules and returns_submit_filing; can_read_entity_returns tests only the permission. Staff filing itself stays allowed (owner decision).
- Release blocker: the app's 0324-0329 clash with this draft's numbers, and two functions were changed on both sides. The approved approach is in the archived plan. Not started.
- Medium, owner decision: any staff member with view rights in applications, complaints, returns or audit can open any uploaded document of their own regulator, whatever module it belongs to.
- Low: officer picker on an investigation lists everyone (server refuses); a complaint of another regulator shows "Loading" before the refusal.

## Restart point
1. Returns regulator gap, then finish T09-03-B on FIL-2026-000001-b9ad (already submitted by the staff returns officer during the check, so start another quarter), then T09-04-B.
2. T10-02-B, T05-01-B, T05-04-B, T06-01-B, T07-07-A, T16-05-C, T17-03-A, T18-01-C, T18-02-B, T19-04-A/B/C, T04-01-C.
3. One step missing: T01-01-A/C, T01-05-A/C, T02-05-A/C, T03-06-A/C, T04-01-A, T04-04-A/C.
4. Scenarios 10, 11, 12, 19, 25, 26, 28; R-03, D-08, E-04; three background checks.
5. Combine the app's six changes, retest what they touch, release checks, report.
Tools: copy scripts/ to /tmp/ss. People: db/snapshots/11 (applied here by hand). Uploads need the draft's file-scan-worker run once before staff can open them.

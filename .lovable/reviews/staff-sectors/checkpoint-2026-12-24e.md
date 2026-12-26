# Checkpoint 24 Dec 2026, fifth (draft only) - Recommendation: HOLD

Results by case: results.md. Changes this round: 0359-0370 (earlier definitions: 35-, 37-, 38-, 39-, 41-, 42-, 44-, 45-before.sql; 0367 = drop trigger trg_prudential_assessment_period; 0370 = re-apply 45 and drop the two message/attachment triggers and policy correspondence_dispatch_follows_record).

## Fixed
- 0362 A return is given only to an officer who can act on it; the page lists only those.
- 0363-0364 A permanent committee decision was possible before the quorum had voted.
- 0365 A person assessed again no longer blocks the application through the earlier finished case. (0365 applies to cases started after it; the practice link of the first case was set by hand.)
- 0366 HIGH licence files and actions ignored ended and sector responsibilities.
- 0367 An assessment period could end before it started.
- 0368 HIGH prudential assessments could be made for an institution outside the officer's sectors.
- 0369-0370 HIGH any staff member could read and act on conversations about another regulator's institutions; read-only staff could write in them.

## Open, NOT fixed
- HIGH notices: a correspondence deadline-breach notice (with its subject) and Fit & Proper committee notices (names left blank) reach supervisors of other regulators; "Screening completed" reaches every analyst. Fix in dispatch-notification-event: send these through record_notice_recipients, and make document_source_in_scope understand correspondence_thread and fp_assessment.
- Release blocker: combine the app's SEVEN newer changes (0324-0330). Only license_adverse_matter_case needs merging by hand: take the app's version and add license_scope_require as its first statement. perform_final_workflow_approval: this draft's version already equals the app's plus one check. Rehearsal not done.
- Low: free-text overall rating accepted while drafting; correspondence officer list shows everyone (server refuses); one officer may start and approve the same renewal (existing rule, owner to confirm); refusal wording on licences names the regulator even when the sector is the reason.
- The live request gate (0323) is not active on this draft's local server; its rule was run directly and refuses an ended officer.

## Restart point
1. Fix the notice recipients above, retest T16-05-C. No regression test exists yet for 0368-0370.
2. T04-04-C read back, licensing recheck, T17-03-A with D-08, T18-01-C, T18-02-B, T19-04-A/B/C, scenarios 10, 11, 12, 25, 26, 28.
3. Combine the app's changes, retest what they touch, release checks, workbook, report.

# Real Estate return — submitted-state verification (2026-12-17)

## Finding

- Filing `FIL-2026-000001-1579` (`13e7c1c8-f4e8-4451-a6e3-c6f87c9ab3bf`) was already submitted at `2026-12-17 10:29:08.816769+00`.
- Version 1 and its required form are `SUBMITTED` / `COMPLETED`; the version is immutable and its declaration was accepted by the submitting user.
- No second filing or submission was created during diagnosis or verification.
- The source of confusion was presentational: the read-only submitted view still used the label **Review & submit** and did not show a submitted confirmation inside that section.

## Focused correction

`EntityFilingWorkspace` now:

- labels a submitted version **Review submission** instead of **Review & submit**;
- shows a **Return submitted** confirmation with the version, submission date/time and read-only lock explanation;
- includes the submitted timestamp in Filing summary;
- retains the completed form review without another declaration or submit control;
- uses a `div` for the summary value container so nested status badges no longer produce invalid HTML.

No server command, filing record, permission, notification or lifecycle rule was changed.

## Rule and surface check

Rule: a completed return can be submitted once; after submission, every user-facing path must show the canonical submitted state and must not invite a duplicate submission.

Checked now:

1. **Institution filing workspace** — the only screen calling `returns_submit_filing`; it follows the rule. Its read-only submitted presentation was corrected and browser-verified.
2. **My Returns and Obligations Calendar** — open/continue the canonical filing and display its canonical status; neither submits a filing. They follow the rule and need no change.
3. **New Return dialog** — opens or continues the existing period filing; it does not submit. It follows the rule and needs no change.
4. **Internal filing detail** — staff use validate/review actions, not the institution submission command. It follows the rule and is unchanged.
5. **Legacy filing links and retired creation route** — resolve or redirect to the canonical workspace; they provide no alternate submission path. They follow the rule.
6. **Shared internal mutation hook** — its unused `submitFiling` mutation calls the same governed command; no screen consumes it for an alternate submit journey. No change needed.
7. **Submission notifications** — `returns_notify` events are emitted only by the successful server submission command with per-version idempotency keys; they do not submit filings independently. No change needed.
8. **Database commands/read models** — `returns_submit_filing` enforces obligation filing authority, draft/correction status, declaration and validation, then locks the version and writes the canonical filing status, audit and notifications. `returns_filing_detail`, calendar, history and summary expose that canonical state. They follow the rule and are unchanged.

## Browser verification

- Synthetic certification Secondary User signed in through the normal login screen; the genuine user account was not used.
- Opened the exact filing through `/entity/returns/filings/13e7c1c8-f4e8-4451-a6e3-c6f87c9ab3bf`.
- Confirmed **Submitted**, the submitted timestamp, and guidance that the regulator has the submission.
- Opened **Review submission** and confirmed the **Return submitted** alert, completed form review, no **Review & submit** action, no **Submit return** button and no new declaration checkbox.
- Browser script exited 0. The final run had no React DOM-nesting warning on this screen.
- Evidence: `real-estate-submitted-review-2026-12-17.png`, `real-estate-submitted-workspace-2026-12-17.png`, `real-estate-submitted-state-browser-2026-12-17.txt`.
- Regression check: `bunx vitest run src/test/returnsCanonicalTruth.test.ts --maxWorkers=2` — 4 tests passed.
- Platform build entries after the correction: build OK.

## Temporary access cleanup

- Temporary certification membership `c547e4af-92db-4dbb-9608-e5f632db670d` was granted only for the browser checks and audited.
- It was revoked after verification with an audit entry; the exact grant, regrant and cleanup SQL is preserved alongside this report.

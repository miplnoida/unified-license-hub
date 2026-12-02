# Execute the approved items from consolidated-approval-v5

Your note approves items 1 to 6 with conditions and asks for immediate execution. This conversation is currently in plan mode, where nothing can be applied, so approving this plan is the step that starts the work. Nothing has been changed in this turn.

## Order of work

1. **Primary User hold** - apply `v7/s16-containment-primary-user-replacement.sql` as tested, then read back the three routines to prove replacement is refused and first-time assignment still works. The pending Primary User change request is not decided.
2. **S16** - re-confirm that the reviewed statements still match the live routines (prechecks), re-run the rollback in a cancelled run so it is proven executable, then apply `v5/s16-institution-access-integrity.sql` followed by `v5/s16b-certificate-storage.sql`.
3. **Post-S16 checks** - repeat the 26-routine and 8-rule measurements against the live database (read-only and cancelled runs with synthetic QA identities). The hold stays on until these all pass and DEF-E4-26 is resolved or safely contained. The real certificate download check waits for a QA session and is reported as not done until then.
4. **DEF-E4-24 complaint attachments** - the prepared after-S16 variant still accepts the old "admin" role without scope, so it is revised to your conditions before applying: complainant, eligible institution user (not for confidential complaints by membership alone), assigned officer, staff with complaint permission inside their regulator scope, and Super Administrator. Tested for the six caller types you listed in a cancelled run, then applied with its rollback.
5. **DEF-E3-46b and menu icon** - apply both prepared corrections, confirm the database and both correspondence screens agree on "Received", and re-run the menu-icon check. No emails sent.
6. **DEF-E4-26 one Primary User per institution** - first verify the suspected gap on all four paths (account creation, direct assignment, portal-request approval, both membership stores). The account-creation function does write a Primary membership for a new "primary" account; whether it checks for an existing one is the first thing verified. Then refuse a second active Primary User there, pointing to the replacement process, keeping first-time assignment and Secondary User creation, on every account-creation route and both membership stores, with a lock so two simultaneous attempts cannot both succeed and no half-created account remains. Any database rule needed beyond the approved package is written with rollback and listed for your approval, not applied.
7. **S7** - finish the statements, screen changes, authorization tests and executable rollback in `s7-final.md`. Not applied.
8. **Conduct Analyst** - check whether Licensing Analyst on `qa-e4-analyst@qa.olras.invalid` conflicts with conduct work, write the exact Role Management steps and the regulator needed, and name a separate existing QA identity for approval steps. No role is granted.
9. **Functional cases** - try the existing QA sign-in again; if it opens, run the queue (33 Partial, then 227 Not tested, then 8 Blocked). The sign-in is tried once; if it is still refused, the blocker is reported once, no case is marked, and the other work continues. Cases do not wait for the security items.
10. **Regression and records** - full test suite, typecheck, build and existing CI checks; update tracker, workbook, defect register and evidence with actual outcomes and totals.

## Stop conditions

- A precheck mismatch or a failed post-S16 check stops that item; the hold stays on and the result is reported.
- Unchanged: no decision on the pending request, no rollback of migration 0046, no new accounts, no use of your own account, no emails, no publishing, S7 not applied.

## Technical details

- Each database change goes through the migration tool with the exact file contents; each file's rollback is kept beside it and evidence goes to `.lovable/reviews/e4-b2/results/`.
- DEF-E4-26 touches `supabase/functions/create-web-user/index.ts` (membership writes near lines 219 and 252) and possibly a partial unique rule on the membership stores; the latter is the part that would need separate approval.
- The revised DEF-E4-24 file replaces `v7/def-e4-24-complaint-attachments.after-s16.sql`; the standalone variant is retired once S16 is live.

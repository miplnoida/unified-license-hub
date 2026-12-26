# Resume the approved release work

This continues the work you already approved, in your priority order. Approving it only unlocks changes. The site is not published. Database and sign-in service corrections do take effect in the shared environment, which your published site also uses, so each one goes in only after its compatibility check passes. The AML/CFT freeze stays, the 19 complaint notices stay pending, and the `database_export_08_12_26` folder stays untouched.

## Where things stand (checked 26 Dec, 10:54 UTC)

- **Automated tests:** 3,710 of 3,710 passed at 10:51 UTC, including the latest password corrections.
- **Saved:** the password corrections, the production package tools and today's database corrections.
- **Not saved:** the generated production package files and the AML/CFT draft. Both are recreated and committed early.
- **Security scans:** older than the latest corrections, so fresh scans are still required.
- **Code style:** 148 entries above the accepted level.

## Work, in your new order

1. **Sign-in and recovery**
   - Make a reset link able to set a password and nothing else, enforced by the server.
   - Give new accounts an unknown starting password, so staff never know a working one.
   - Unlock a locked account only after the new password is really saved.
   - Show "signed out" after a reset only when sign-out succeeded.
   - Refuse access to anyone who signs in around the app's own sign-in.
   - Test sign-in, lockout, password change, staff reset, emailed recovery, expired and reused links, and login codes with test accounts only.
2. **Compatibility with the published app**
   - Check each correction against the version people use now, before it takes effect.
   - Hold back any correction that would break that version until you publish.
3. **Production installation package**
   - Rebuild it, install it on an empty private database, compare its structure and commit the files with the evidence.
   - Test the optional regulator packages, all inactive.
   - Add the setup guide, checklist and controlled transfer process, then have it reviewed independently.
4. **AML/CFT correction:** recreate the draft, test it on the private copy, commit it and bring it to you. It is not applied.
5. **Speed and remaining defects**
   - Apply the last institution-list improvement after its access comparison passes, then repeat five-user timings in the isolated copy.
   - Fix confirmed open defects, high severity first: the Fit & Proper screening deadlock, examination scope checks, notices with unknown origin, and the supervision loop refusal.
   - Walk only the unfinished critical journeys: payment with institution creation, annual plan and registration. Passed cases are not repeated.
6. **Mandatory final checks:** code style, full tests, every GitHub check step, database checks, then fresh quick and deep security scans.

**Alongside:** Monday's guide for all 369 cases, starting with the modules planned for Monday. The package, the AML/CFT draft and the guide run beside the sign-in work. Database changes go one at a time.

## Expected working time after approval

| Work | Remaining time |
|---|---|
| 1. Sign-in and recovery | about 45 minutes |
| 2. Compatibility | about 15 minutes |
| 3. Production package | about 35 minutes, mostly in parallel |
| 4. AML/CFT draft | about 10 minutes, in parallel |
| 5. Speed and defects | about 2 to 2.5 hours |
| 6. Final checks and scans | about 45 minutes |
| Guide | about 60 minutes, mostly in parallel |

Overall: about 4 to 5 hours. The defects are the least certain part.

## If today's time runs out

Everything finished is committed as it is completed. The task list in the project records:

- the exact remaining tasks and the exact next step
- the latest test and scan results
- unresolved production blockers
- a measured time estimate

Tomorrow's work resumes from that point, with no new assessment or plan. Unfinished work is never marked complete.

## What will still need people before go-live

- An independent assessment of sign-in security.
- The separate production environment, and a check of the package there. The private test cannot prove hosted sign-in, file storage or email.
- Your decision on the AML/CFT correction.
- Manual testing by your team from Monday.
- A successful run on GitHub itself. I can run the same steps here, but I have no access to GitHub's own results.

The recommendation stays NO-GO until these are complete.

## At each checkpoint

Tasks completed, tasks remaining, percentage per batch from the actual task list, latest test and scan results, time left per batch, expected completion time and genuine blockers.

## Technical details

- **Session boundary:** extend the existing central request gate (`second_factor_satisfied` and the pre-request check) to refuse link-only sessions outside password completion, and password sessions not issued by `secure-sign-in`. Apply the same rule to the shared function gate and storage policies. Compare access for existing test accounts before and after, and allow already-open sessions to continue until they expire.
- **Residual limit:** older development accounts can still have passwords guessed at the platform address until their next app sign-in. No bulk resets. Production accounts are created sealed, public sign-up is off, and transferred users set a new password by link.
- **Compatibility:** `complete-password-change` now requires the current password. Its rollout must keep the currently published screens working until you publish.
- **Package:** run `build_candidate.py`, `test_candidate.py` and `rehearse.py`; add the missing `compare_schema.py`; commit the output. Migration history is unchanged.
- **Speed:** `15-institution-lists-at-production-size.sql` is the outstanding migration, applied as a new versioned migration.
- **AML/CFT draft:** `supervisory_portfolio_internal` and `supervisory_outcome_portfolio_totals_internal`, saved under `.lovable/reviews/release-2026-12-26/aml-proposal/`, never in the migration folder.
- **Rules:** no broadened permissions to clear an error, no real emails or charges, no load tests on the shared database, one test per rule changed, and work committed after each batch.

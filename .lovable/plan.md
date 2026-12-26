# Resume the approved release work

This continues the work you already approved, in your priority order. Approving it only unlocks changes. Nothing is published. The AML/CFT freeze stays, the 19 complaint notices stay pending, and the `database_export_08_12_26` folder stays untouched.

## Where things stand (checked 26 Dec, 10:51 UTC)

- **Saved:** the password corrections, the production package tools and today's database corrections.
- **Not saved:** the generated production package files and the AML/CFT draft. Both must be rebuilt.
- **Automated tests:** the full run against the latest changes has not finished. The last completed run passed 3,701 of 3,701, before those changes.
- **Security scans:** the last scan is older than the latest corrections, so it does not count as final.
- **Code style:** 148 entries above the accepted level.
- **Defect register:** out of date. Several items marked open were corrected today.

## Work, in order

1. **Sign-in and recovery**
   - Make a reset link able to set a password and nothing else, enforced by the server.
   - Give new accounts an unknown starting password, so staff never know a working one.
   - Unlock a locked account only after the new password is really saved.
   - Show "signed out" after a reset only when sign-out succeeded.
   - Refuse access to anyone who signs in around the app's own sign-in.
   - Prove on an isolated copy that no production account starts with the older, exposed password form.
   - Test sign-in, lockout, password change, staff reset, emailed recovery, expired and reused links, and login codes with test accounts only.
2. **Production installation package**
   - Rebuild it, install it on an empty private database, and compare its structure with the release.
   - Test each optional regulator package, all inactive.
   - Add the controlled transfer process, setup guide and checklist, then have it reviewed independently.
3. **Speed**
   - Apply the last institution-list improvement after its access comparison passes.
   - Repeat five-user tests on staff, company, complaint and licence lists in the isolated copy, and save the timings.
4. **Defects and journeys across the 19 modules**
   - Re-check each open defect once, then fix those still present, high severity first.
   - Start with the Fit & Proper screening deadlock, examination scope checks, notices with unknown origin, and the supervision loop refusal.
   - Walk through registration, application, payment with institution creation, licence, returns, annual plan, complaint and enforcement on screen with test records.
5. **AML/CFT correction:** recreate the draft, test it on the private copy, and bring it to you. It is not applied.
6. **Final checks on the release candidate:** code style, full tests, every GitHub check step, database checks, then fresh quick and deep security scans.
7. **Manual testing guide:** all 369 cases with logins, steps, example values and expected results, using the existing sample files. It is written alongside the other work and finalised last, so its wording matches the final screens.

## Expected working time after approval

| Batch | Remaining time |
|---|---|
| 1. Sign-in and recovery | about 45 minutes |
| 2. Production package | about 35 minutes |
| 3. Speed | about 30 minutes |
| 4. Defects and journeys | about 90 to 120 minutes |
| 5. AML/CFT draft | about 10 minutes |
| 6. Final checks and scans | about 45 minutes |
| 7. Guide | about 60 minutes, partly in parallel |

Overall: about 4 to 5 hours. Batch 4 is the least certain, because it depends on how many defects are still real.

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

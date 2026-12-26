## Work, in order

1. **Tests and safeguard**
   - Update the four outdated tests to the current rule, and prove each one checks the approved master-data behaviour by confirming it fails when that behaviour is broken.
   - Reproduce and fix assignment to a sector with no regulator, with tests for one clear organisation, none, several, and one the officer is not permitted to use.
   - Fix the test application's missing licence type and complete the open-work tests: removal refused when nobody eligible remains, allowed once valid cover exists, and nothing transferred automatically.
   - Cover all four routes: sector removal, ending the whole responsibility, shortened dates and narrowing.
   - Super Administrators stay excluded from routine cover. Licensing Supervisor permissions stay as they are.
2. **Three licensing journeys on screen**
   - Two Banking applications by Officers A and C, and one Real Estate application by Officer A.
   - Each goes through submission, fee, assignment, scrutiny, independent approval and licence issue, with one supervisor reassignment.
3. **Three background access checks**
   - Shared permission check, application remarks and decision-document preview.
   - Each is called as an allowed officer, an out-of-sector officer, an officer whose responsibility has ended, and signed out.
4. **Mandatory cases**
   - All 28 scenarios, 63 regression cases and 6 supplementary checks, plus cases affected by the changes, reusing the same records and sessions.
   - A PASS needs on-screen evidence and a saved-record read-back.
5. **Defects**
   - Each is reproduced, fixed, given an automated test and retested before moving on.
6. **Release readiness**
   - Fresh independent review of the full set of changes.
   - Full automated tests, build and typecheck.
   - Database changes replayed on a representative existing state, and rollback rehearsed.
   - Read-only check of affected real staff, and one consolidated report with actual results and an ACCEPT or HOLD recommendation.

Progress is saved to draft history after each group. Work continues through on-screen verification and does not stop at code or automated tests.

## Limits

- Existing data, ownership, configuration, role permissions and AML/CFT functionality are preserved.
- No real emails, payments or outside calls.
- Nothing is accepted, merged, published or deployed.
- This draft holds no real staff, so the impact assessment needs a read-only look at the live app's records. If that is not available from this draft, you will get a read-only check to run, and the recommendation stays HOLD until you have reviewed its results.
- If a platform limit forces a stop, you get the saved reference, exact passed and pending IDs, evidence and the continuation point.

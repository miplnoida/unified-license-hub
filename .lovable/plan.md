# E3 functional verification (execution brief)

Plan mode blocks running tests and changing data, so this is only the go-ahead for E3 as the user wrote it. Approving switches to build mode and execution starts right away.

## Order of execution
1. Blockers: remove the legacy admin role from the QA Approver through the normal UI, check least-privilege for each QA user, revoke old QA sessions, confirm email suppression with one controlled action, and use separate maker, checker, applicant and licensee identities. Ask for a temporary test sign-in when one is needed.
2. Browser retests: G01, G08 (valid and invalid return data), G09, G10, G12 (including access denial), D1 (fee assessment saved), D3 (rules on and off), D4, B2, and the public register (no confidential fields when signed out).
3. Batches A to D in the uploaded order, with no pause between batches. Small frontend defects get fixed and retested on the spot. New database or backend changes wait for approval.
4. Reporting: only `.lovable/reviews/functional-tracker.md`, with cumulative figures out of 123, 369 and 26, a status per module, defects, QA record IDs, emails sent and blockers. Logic-only tests and screen loads do not count as journeys.

## Holds
D2, SEC-01 A/B/C and AML-CLOSE-08 stay unchanged. Existing business records are left alone. No real email and no publishing.

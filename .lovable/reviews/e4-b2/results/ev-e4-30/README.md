# EV-E4-30 - security closure v8 (2026-12-03, owner approvals 09:10 and 09:19 UTC)

All positive screen checks and signed-in negative calls below are PENDING: no QA staff session was available and no genuine account was used. Status of every item: Fixed - Verification Pending, except DS-2 (Open, package awaiting approval).

| Defect | Item | Change | Evidence obtained | Still to verify |
|---|---|---|---|---|
| DEF-E4-39 | Two internal routines runnable by any signed-in account | Migration 0057: execute removed from PUBLIC/anon/authenticated | Rights read back; signed-out calls 401 `permission denied`; quick scan 09:14 no longer reports either | Signed-in direct call; evidence linking and return submission in browser |
| DEF-E4-47 | DS-6 forged complaint quality review | 0058: insert rule dropped, INSERT revoked; `complaint_record_closure_review` no longer accepts `qa_*` decisions (alternate path) | Policy/ACL read back (authenticated = SELECT only); signed-out insert refused; the four writer routines run with owner rights; 19 existing rows unchanged | Signed-in direct insert refused; closure and QA screens |
| DEF-E4-41 | D2 methodology question rules | 0058: read rule = same predicate as methodology questions; listing routine `supervisory_methodology_question_rules` given the same check (alternate path); surplus table rights removed (anon had full rights, signed-in had TRUNCATE) | Policy/ACL/routine read back; signed-out table read and routine call refused | Supervisory officer still sees rules in Methodology Studio; institution user refused |
| DEF-E4-42 | D3 evidence basis types | 0058: same predicate; surplus rights removed | Policy/ACL read back; signed-out read refused; 11 rows unchanged | AML assessment evidence panel still lists basis types for a supervisory officer |
| DEF-E4-40 | D1 classification impact count | 0058: caller must be Super Administrator or hold settings view/edit; anon execute removed | Routine read back; signed-out call 401 | Status-change dialog preview for a settings user; refusal for a non-settings user. Scanner still flags the routine's structure (fixed identifier list + caller check) |
| DEF-E4-45 | DS-3 / DS-4 return analysis and evaluation | `refuseUnlessReturnReadable` (can_read_return_filed) before any read; shared gate's return scope repaired (it called a non-existent overload) | 10 unit tests (permitted, other regulator, other institution, unknown, malformed, rule failure); deployed; unauthenticated and anon-key calls 401 | Signed-in in-scope 200 and out-of-scope 403 with QA officer; cross-regulator needs QA-B2 |
| DEF-E4-46 | DS-5 document extraction | File must be readable by the caller's own session before any privileged read | Unit tests; deployed; 401 for unauthenticated/anon | Signed-in permitted and refused file |
| DEF-E4-43 | DS-1 open email path | `send-notification` direct email = trusted server callers only (403 for sessions); new `fp-declaration-notify` resolves recipient/wording from the stored invitation, checks caller can read it, one send per invitation (`sent_at` claim), QA hold before claim, HTML escaped; four screens switched | 10 unit tests; deployed; unauthenticated/anon 401 on both | Signed-in direct email attempt 403; invitation and reminder from the three screens with QA hold (no real email) |
| DEF-E4-48 | DS-7 simulated payments | 0059: routine labels `simulated`, refuses in production; `payment_satisfies_requirement` used by licence issue (`provision_application_entity`) and by submission (`verify-and-submit`); existing 11 online + 24 simulated rows unmodified (counts read back) | Routine bodies read back; row counts unchanged; environment is `non_production` so QA journeys unchanged | Applicant payment in browser shows method "simulated"; production refusal cannot be exercised here |
| DEF-E4-44 | DS-2 second sign-in check browser-only | None applied. Package: `consolidated-approval-v8-ds2.md` | 0 accounts have two-step enabled today | Owner approval |

## Payment-to-licence trace (DS-7)
Applicant pay button -> `complete_or_get_application_payment` (no provider; marks completed) -> `verify-and-submit` requires a completed payment -> staff workflow -> `perform_final_workflow_approval` -> `provision_application_entity` requires status approved AND a settled payment -> licence row. An applicant alone cannot cause licence issue; a simulated payment did satisfy both payment gates. Both gates now use one rule that excludes simulated payments in production.

## Scans
- Quick scan 09:14: Critical 5 -> 3. Quick scan 09:24 (after 0058): Critical 3 -> 1 (D1 structure flag).
- Deep scan: to be re-run on the saved project after this round's commit.

## Other
- Staff regulator assignment: `staff-regulator-assignment-report.md` (53 accounts; no assignment made).
- Observed, not changed: `evaluate-return-prudential` -> `generate-return-analysis` and `resubmit-return` -> `evaluate-return-prudential` are invoked with the backend credential, which the user-permission gate rejects (pre-existing; the calls are best-effort). Logged for the functional blocker list.

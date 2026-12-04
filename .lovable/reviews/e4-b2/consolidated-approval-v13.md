# Approval package v13 — security remediation of 4 Dec 2026

**Status 4 Dec 2026: P01–P10 approved by the owner ("Apply all ten") and applied as change 0075 (`drizzle/migrations/0075_v13_p01_p10_write_tightening.sql`). Sections B and C are not applied.** Exact statements are in `.lovable/reviews/e4-b2/sql/v13/`. Every item only narrows who may do something; none widens access, changes a role or edits an existing record. Rollback for each item is stated in its file; no rollback re-opens access silently.

## A. Database changes — APPLIED (change 0075)

| Item | What changes | Who is affected | Live check done | Finding |
|---|---|---|---|---|
| P01 | Forcing a complaint escalation needs triage or escalate permission; view-only is no longer enough | Staff who only view complaints lose the manual escalate action | routine read live | c8459a2a |
| P02 | A legal referral can only be created in its starting state, never already "returned" or "completed" | Nobody in normal use | 0 referrals exist | c590ecbb |
| P03 | A document owner who is not staff cannot set their own document to verified/accepted; they may only leave it or send it back to pending | Applicants and institution users; staff and backend jobs unaffected | value lists read live | cdcd607e |
| P04 | A new AI insight is always created pending, with no reviewer | Report creators | 21 insights exist, unchanged | 5bedaeeb |
| P05 | A membership manager cannot create or change their own institution membership (Super Administrator excepted) | Membership managers | rule read live | f3418283 |
| P06 | An information-request answer needs text or a document | Applicants answering a request | 0 empty answers exist | 68e1cd99 |
| P07 | A deactivated committee member can no longer read or change committee votes | Deactivated members only | rules read live | b389789e, 61c24b4f |
| P08 | An institution user with no current link to the institution can no longer read review comments on a return they once created | Former institution users | routine read live | cc0ad5bb |
| P09 | Proposing an address link needs the subject to be inside the proposer's scope. Side effect: the batch "project sources" action fails for staff who do not cover every source subject; Super Administrators unaffected | Address staff | routines read live | 9af11e37, 9957626b, e6fb6b8f, 1f4c2dd8 |
| P10 | An attachment can only be tied to a message of the same thread | Nobody in normal use | 0 mismatched attachments exist | f22b925f |

Tests run inside change 0075 (rolled back; counts read back unchanged afterwards: 0 referrals, 21 insights, 23 votes, 9 active committee members, 5 information requests, 85 pending documents, 6 address links, no test rows):

| Item | Refusal exercised | Allowed exercised | Read-back |
|---|---|---|---|
| P01 | view-only complaint account refused | Super Administrator escalates | yes |
| P02 | referral inserted as "returned" refused through the access rule | "referred" accepted | yes |
| P03 | non-staff sets verified / accepted refused | non-staff back to pending; staff sets verified | yes |
| P04 | insight inserted as accepted refused through the access rule | pending accepted | yes |
| P05 | not exercised: clients hold no write right on the membership table (only read), so the rule is defence in depth | — | yes |
| P06 | blank answer refused, nothing stored | real answer stored | yes |
| P07 | deactivated member reads 0 votes and changes 0 votes | active member reads votes | yes |
| P08 | not exercised: no filed return exists; unrelated account refused, applicant keeps own application | — | yes |
| P09 | not exercised: no account other than a Super Administrator holds the propose permission | Super Administrator proposal accepted | yes |
| P10 | attachment tied to another thread's message refused | same-thread attachment accepted | yes |

All ten remain Fixed — Verification Pending until signed-in browser checks; P05, P08 and P09 additionally lack a behavioural refusal test.

## B. Database changes that need a decision first

| Item | Decision | Why it is not simply applied |
|---|---|---|
| P11 | Signed-out complaint tracking by access code only (no longer by reference + email) | 18 of 27 complaints have no active access code; their complainants could then track only after signing in or being issued a code. P11a is written; the older signed-in routine (P11b) is drafted with it once decided |
| P12 | Examination and finding records limited by supervision domain in the database, not only on the page | Draft only: touches AML/CFT read access (security-only, no functional change intended) and its columns/helpers are not yet verified |
| Item E (held) | Licence actions limited to the officer's regulator scope (a85ffdcc) | 45 active staff have no regulator assignment and would be refused; same hold as all-regulators item E |
| v12 W-DYN | 9 configuration routines that build commands from input | Still outstanding from package v12 |
| v12 W-CFG | Internal settings tables readable by any signed-in account | Still outstanding from package v12 |
| S7 | Profile visibility | Still outstanding, unchanged |

## C. Findings that can only be closed by changing how a feature works

| Feature | Finding | Option to close it |
|---|---|---|
| Signed-out registration codes (5 warnings) | Anyone can ask for a code for any address, learn whether it is registered/verified/limited, or use up its attempts | Bind the code to the browser session that requested it. This is a change to the public registration flow and needs its own test round |
| Editing notice wording at a workflow step (2 warnings) | Staff acting on a step can change the wording of the notice sent to the applicant | Remove wording edits (recipients are already fixed by configuration), or keep as an accepted staff capability |
| Credential email at account creation (1 warning) | The temporary password goes to the address typed by the creating officer | Replace with an invitation link; or keep, since scope and role rules already limit who can create accounts |
| Five-minute file link (1 warning) | A link issued just before revocation works until it expires | Serve the file through the checked function instead of a link |
| Acknowledgement panel (2 warnings) | Opening it with read access creates the acknowledgement record | Move creation into submission; panel becomes read-only |
| Starting an AI assessment (1 warning) | View-only staff can start one (record scope is now checked) | Require edit or workflow-action permission |

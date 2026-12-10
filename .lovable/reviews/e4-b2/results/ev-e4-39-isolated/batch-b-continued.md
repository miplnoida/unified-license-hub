# EV-E4-39 isolated run - Batch B continued (stopped early at the owner's credit check-in)

Environment: draft "QA Certification EV-E4-39", its own test database. 9 Dec 2026, 10:32-10:42 UTC. Python Playwright, headless Chromium, 1280x1800. No email left the system (email: skipped only). Scripts `z2.py`, `wd1.py`, `rj1.py`-`rj3.py`, `fb1.py`-`fb3.py`.

No status was changed in this part. Results below are supporting evidence; proposed statuses are for the next session to confirm against the workbook criteria. Totals stay 88 PASS / 34 Partial / 7 Blocked / 216 Not tested / 24 Frozen (369), journeys 0/26.

## J04 negative dispositions (T04-06-A / -B / -C) - run, not yet promoted

Set-up through the screens: approval workflow published as v2 with Reject at Final Decision (kept after reload).

Withdrawal - applicant B, APP-2026-000002 (already at Final Decision):
- Reason shorter than 5 characters keeps Withdraw disabled; confirmation asked; state "Application Withdrawn" with time and reason; kept after reload; reviewer sees the same state.
- Stored: status withdrawn, reason and time saved, review case cancelled, audit entry "application_withdrawn", in-app notice to the applicant.
- Refusals (direct calls): signed-out 401; other applicant "You cannot withdraw this application"; approved application "Cannot withdraw an application in 'approved' status"; blank reason "A withdrawal reason is required"; second withdrawal answers "already processed" without a second change.
- A new application after withdrawal was allowed (APP-2026-000003).

Rejection - applicant B, APP-2026-000003 (new application: form, declaration, offline payment EC$ 750.00 ref BT-2026-120977, one submit call):
- Reviewer forwarded; approver sees Approve and Reject; Reject without remarks -> "Remarks are required to reject this application."; with remarks -> status Rejected, review case completed, no licence created (still 1 licence in total), audit "application.rejected".
- Applicant sees Rejected, stage Closed, "Appeal this decision - 30 days left, deadline 08 Jan 2027", no edit or withdraw control; Continue link goes to a fresh New Application page; withdrawal of a rejected application refused; direct status change 403.

Open points before any PASS:
- D-ISO-21 (medium). The applicant's page does not show the rejection reason, and the in-app "Determination issued" notice was recorded for the setup Super Administrator's account, not confirmed for the applicant. Needs checking who receives the decision notice.
- D-ISO-22 (low). The offline payment of the rejected and of the withdrawn application stays "pending verification" with no closing state.
- Not run: rejection by a non-assigned officer, rejection at the reviewer step, lodging the appeal, reports reconciliation (T04-06-C).
- Proposed: T04-06-A Partial, T04-06-B Partial, T04-06-C not yet.

J04 stays Partial. Now evidenced: rejection and withdrawal (with the open points above). Still missing: licence application AI, links 05 (blocked by P6), 06, 09, 17, and task/report comparison.

## T01-03-B Form studio refusals - run, proposed Partial

- Save with no name -> "Please enter a form name." Nothing saved.
- Wrong actor (direct calls): signed-out 401; applicant, reviewer, approver, Finance: create refused (403), rename and delete change nothing. Changing a field of a published version is refused for everyone (D-ISO-16 text).
- Deleting a published form in use is refused (still referenced by applications).
- D-ISO-20 (medium). A form with a name only - no sector, no section, no field - is saved as Draft and can be published ("Form status changed to published"). Reproduce: Form Management > Add Pre-License Form > type a name > Save Form > set status to Published. The test form "Co-operative Annual Return Cover Sheet" was set to Archived on the screen afterwards.
- Slip recorded: the refusal loop also ran as the forms administrator, who is allowed to edit forms; it renamed the published QA form and created one test form. Both were reversed at once through the same account (name restored, test form removed; content and version unchanged).

## Skipped / not reached (dependency and test IDs)

| Dependency | Test IDs |
|---|---|
| P6 (institution of a licence) not applied | Post-licence review declaration retest; T05 post-licence cases; J04 link 05 |
| P5 not applied | Server refusal of another regulator's configuration save (part of D-ISO-01 verification) |
| P1 / P2 not applied | T02-05-C and staff-role cases |
| P3 / P4 not applied | T04-04-C, T08-02-A |
| Shared or production-like environment | T19-06-A/B/C, T19-07-A/B/C, T19-08-A/B/C |
| Not reached (session stopped) | T01-02-A/B/C, T01-04-A/B/C, T01-05-A/B/C, T01-06-A/C (+ calendar part of T01-06-B), T19-01-B/C, T19-03-A/C, T19-05-A/B/C, T02-01-C, T02-02-A/B/C, T02-03-A/B/C, T02-04-A/B/C, T02-06-C; Batches C to G |

Next runnable case: T01-05-B (workflow configuration refusals), then T01-05-A/C (workflow v2 is already published and a case ran on it), T19-03-A.

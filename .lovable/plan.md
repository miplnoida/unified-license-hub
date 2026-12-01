# E3 close-out: source-review findings, priority testing and final deliverables

Deadline: workbook and module readiness report delivered by 3:45 PM IST (10:15 UTC). This plan contains no backend changes. Approving it starts execution immediately; there is no further planning round.

## 1. Add the source-review findings to the defect register (first, about 10 minutes)

Existing DEF-E3-01 to DEF-E3-74 are kept unchanged (73 = complaint export names, 74 = licence step checks state before authority); the new findings are DEF-E3-75 to DEF-E3-79. Each is recorded with root cause, affected source, severity, dependencies and recommended fix. Classification below was checked against the code just now.

| ID | Finding | Classification | Severity | Affected source | Recommended fix (not applied) |
|---|---|---|---|---|---|
| DEF-E3-75 | The notification QA-origin trigger sets `qa_origin = false` when anything unexpected fails, and also when origin cannot be determined (`coalesce(v_qa,false)`). Unknown origin is therefore treated as genuine activity and can be emailed. | Source-confirmed | High | `trg_notification_queue_qa_origin` (migration 0032, lines 28-31) | Store unknown origin as "unclassified" and have the dispatcher hold unclassified email until classified; alert on trigger failures. Depends on a dispatcher change. |
| DEF-E3-76 | Examination creation takes institution, regulator, initial stage and lead examiner straight from the request. The only check in the function is the general "manage examination" permission and the engagement type. No institution-scope, lead-examiner eligibility or initial-stage check is visible in the function. | Source-confirmed gap in the function; runtime verification still needed for any table trigger or row rule that may refuse it | High | `examination_create` (migration 0030) | Require regulatory scope for the institution, derive the regulator from the institution, force stage `planned`, and require the lead examiner to hold examination authority in scope. |
| DEF-E3-77 | Variation and appeal visibility still accept the older staff-role test (`is_internal_staff_user`) without the licence-view permission. Scope and external-user exclusion do apply to both branches. This is the root cause of DEF-E3-31. | Source-confirmed (and already observed at runtime with the test Analyst) | High | Variation and appeal visibility functions (migration 0030, lines 136-140, 161-165, 184-188) | Require `license_management.view` on both branches once the business owner confirms which older roles should keep access. |
| DEF-E3-78 | The scheduled-report runner reads every due schedule with the service-role client and runs the query with full access, attributing the result to the schedule creator. It does not re-check that the creator still has permission or scope for that report. | Source-confirmed; impact needs runtime verification (the scheduler has not been run, by instruction) | High | `supabase/functions/run-scheduled-reports/index.ts` (lines 36-82) | Run each schedule through the same caller-scoped generator used for on-screen reports, as the owner; skip and log when the owner is inactive or no longer permitted. |
| DEF-E3-79 | The correspondence creation function gained an 18th argument. | Partly verified: only one app caller exists (`useCorrespondence.ts` line 382) and it sends the flag only for staff capture; access grants were re-issued for the new signature. Requires runtime verification: an outgoing message end to end, the unchanged 11-argument version, and author/capture audit entries. | Medium | `create_correspondence_thread`, `src/hooks/useCorrespondence.ts` | Close after the outgoing and audit checks below; fix only if they fail. |
| Note on portal blocker | Recorded as: use the existing Primary User provisioning process; licence issuance is not to be redesigned without a confirmed business requirement. | Guidance | - | - | - |

## 2. Priority testing (browser journeys, test accounts only)

1. **Portal access and returns** - provision the test institution's Primary User through the existing supported screens (User Management / User Access Requests with authorisation letter, separate reviewer and decider). Then sign in to the portal and attempt a return. If the supported process cannot complete without a backend change or an external email, it is recorded as Blocked with the exact cause, not worked around.
2. **Module 08 fees and simulated payments** - fee assessment, discount/exemption application, simulated gateway payment, receipt, and refusal checks. Simulated gateway only; no real payment.
3. **Module 12 supervisory planning** - create, submit and independently approve a plan for the test institution, with persistence and refusal checks.
4. **Remaining safe tests** - outgoing correspondence and audit (closes or confirms DEF-E3-79), examination authorisation check for DEF-E3-76: an authorised examination officer attempts an institution outside their scope (refusal test only, no existing record changed), then other untouched modules as time allows.

Before each module: confirm that test notices are held back. Stop that module immediately if any email could reach a real recipient.

Normal writes through existing supported screens are used for isolated test records only. A blocker is recorded with its exact cause and the next independent test continues.

## 3. Final reconciliation and delivery (starts no later than 3:20 PM IST)

- Correct known overstatements: the examination issued a draft report only (no final report); corrective-action validation was recorded with no linked evidence; licence suspension/reinstatement is Partial.
- Add the outstanding licence-lifecycle defects (stale suspended banner, silent failure on an invalid reference, no independent checker).
- Update the single tracker, apply the next workbook batch, re-open the workbook to confirm 369 tests / 123 features / 26 journeys still reconcile, and regenerate the module-wise readiness report.
- Deliver also: consolidated defect register (root cause, severity, affected source, recommended fix), remaining implementation and testing requirements ordered by dependency and severity, the test-record / temporary-permission / notification-incident / cleanup checklist, and the latest commit with regression results.
- Anything not exercised stays "Not tested".

## Safeguards (unchanged)

No database, function or security changes; no publishing; no real payments; no external test emails; no scheduler activation; existing business records untouched; D2, SEC-01 A/B/C, AML-CLOSE-08/09 and all other holds preserved. Temporary test roles, assignments and the code-capture mechanism remain on the rollback checklist.

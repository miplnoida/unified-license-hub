# Restricted licensing roles and Real Estate stage eligibility — 26 December 2026

**Recommendation: HOLD.** Everything below was done in this draft only. No real employee holds either role. Nothing was accepted, merged, published or deployed.

## What was set up
| Stage of the Real Estate Licence Approval Workflow | Role kept | Role added |
|---|---|---|
| 1. Licensing Officer Review | Licensing Officer | Licensing Officer — Licensing Operations (8 permissions) |
| 2. Final Approval | Approver/Decision-Maker | Approver — Licensing Decisions (12 permissions) |

Stage order, actions, remarks, readiness checks and existing eligible roles are unchanged. Every existing role's permissions and every existing role grant were compared before and after: identical.

These two roles and the two added entries reach the app when the draft is accepted. If the stages have been changed there in the meantime, acceptance stops and says so.

## Gaps found and closed on the server
1. **A comment could move an application on.** Any staff member could pass the officer stage by saving a comment. In this workflow, a comment from someone who may not act on the stage is now only a remark.
2. **One officer could complete both stages.** A holder of either new role who moved an application on earlier is now refused its final approval.
3. **Licence setup warning after approval.** The new approver's final approval succeeded but showed "Insufficient permissions" for the follow-up setup. The setup now runs as system work after the approval, as the background service already does.

Standard-role holders and Super Administrators keep today's behaviour.

## Verification with synthetic accounts
- On screen, twice: the operations officer recommended, the approver gave final approval, and the licence was issued. The second run was after the setup fix and showed no warning.
- Direct requests refused: approver at the officer stage; officer at final approval, including through a comment; acting in another person's name; changing the outcome or stage directly; creating a licence directly; approving one's own filing.
- Another regulator's officer cannot read or act on the application. An officer covering a different sector of the same regulator is refused.
- The officer is refused final approval even when also holding the standard approver role. An expired grant no longer counts.
- The licensing responsibility opens no complaints, Fit & Proper, returns, fees, supervision, enforcement or examinations at that regulator.
- Permanent test `restricted_licensing_stage_authority.sql`: 23 checks pass. The six earlier affected security tests, including AML correspondence compatibility, still pass.
- Full app tests: 3,648 of 3,665 pass. The 17 failures are the ones already recorded for the app's own version; none is new. Build and typecheck are clean.
- Undo and re-apply rehearsed: routines, stages, applications and standard permissions returned exactly.

## Administrator note for the real grants (still on HOLD)
Add the new role **alongside** the person's existing role. Saving roles replaces the whole list, so leave the existing one ticked. With the new role alone, the officer cannot see the automated sufficiency results.

- Aarti Saraswat: keep Licensing Analyst, add Licensing Officer — Licensing Operations.
- Anisha Thakur: keep Licensing Supervisor, add Approver — Licensing Decisions.

If a role is later edited on the Roles screen, check that "review" is still included for the operations role; that screen's older permission list does not carry it.

## Other Saint Lucia and Apex licensing workflows
Update, 26 December: the owner approved the officer-stage addition for the two Apex and four Saint Lucia workflows; it is recorded and verified (see `OLRAS_six_workflow_verification.md`). The optional entries and Post-License Notification were not approved and are unchanged. The four applications without a workflow are covered by `../workflow-proposals/proposal.md`.

| Workflow | Stage | Listed now | Adjustment needed |
|---|---|---|---|
| Apex: Property Developer Licence Renewal Approval | 1 Officer Review | Licensing Officer | Add the operations role. APP-2026-002073 waits here. |
| | 2 Supervisor Decision | Licensing Supervisor | None; Anisha already qualifies. |
| Apex: Property Developer Licence Variation Review | 1 Officer Review | Licensing Officer | Add the operations role. |
| | 2 Supervisor Decision | Licensing Supervisor | None. |
| Saint Lucia: Pre License Approval Workflow | 1 Licensing Supervisor Review | Super Admin, Licensing Supervisor | None; Anisha qualifies. This stage moves on by comment, so today any staff member can pass it. |
| | 2 Licensing Officer | Licensing Officer, Super Admin | Add the operations role. |
| | 3 Final Approval | Super Admin only | Optional: add the decisions role. Anisha could not then approve one she passed at stage 1. |
| Saint Lucia: Post Application Workflow | 1 Legal/Compliance Review | Legal/Compliance Reviewer, Super Admin | None. |
| | 2 Licensing Officer | Licensing Officer, Super Admin | Add the operations role. |
| | 3 Final Approval | Super Admin only | Optional: add the decisions role. |
| Saint Lucia, Building Society: Standard Post-License Approval | 2 Licensing Officer | Licensing Officer | Add the operations role. Aarti already qualifies for stage 1, so she could pass both. |
| Saint Lucia, Building Society: Fit & Proper Post-License Approval | 3 Licensing Officer | Licensing Officer | Add the operations role. |
| Saint Lucia, Building Society: Post-License Notification | 2 Acknowledge & Close (last stage) | Licensing Officer | Do not add the operations role: it can never decide a last stage. Add the decisions role instead if wanted. |
| Saint Lucia, Building Society: Enhanced Post-License Approval | all | Analyst, Prudential Supervisor, Licensing Supervisor | None. |

"Comment moves the application on" still applies in every workflow that does not list a new role. This is how the live app works today.

## Live application position (read-only)
The 19 real open applications:
- **10 are not submitted yet.**
- **5 wait at a stage.** APP-2026-002073 (Apex renewal, officer stage) needs the addition above for Aarti. APP-2026-002024 (Saint Lucia, stage 1) can be taken by Anisha. APP-2026-002022 and APP-2026-000163 (Saint Lucia, final approval) need a Super Administrator. APP-2026-002025 (Saint Lucia, stage 1) is in Demo sector, which is excluded for Anisha, so it also needs a Super Administrator.
- **4 were submitted with no approval workflow**, so no stage exists for anyone to act on (workflows since approved and set up in this draft; see workflow-proposals/proposal.md): APP-2026-002027 and APP-2026-002033 (Apex, Education & Training), APP-2026-002041 and APP-2026-002045 (International Bank Regulators, AI Investment).

Correction: earlier working notes named a workflow from this draft's example data. The live workflow is `ca9bbe0a-6d29-40b4-891b-861a214070c2`; its two stages were read from the live app and are the ones changed here.

## Remaining before acceptance
1. Decide the additions above and the approval route for the four applications without one.
2. Clear the real role grants and the remaining Saint Lucia and Apex responsibilities; an administrator records them, then they are checked read-only. The roles exist in the app only after acceptance, so the grants must follow it.
3. Confirm the draft includes the app's latest version; its last update is marked as failed.
4. Publishing remains blocked by the existing AML/CFT portfolio report finding. AML/CFT functionality was not changed.

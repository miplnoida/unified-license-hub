# Operations role at six officer stages — verification, 26 December 2026

**Result: verification passed in this draft. Real-employee grants stay on HOLD.** No employee holds the role. Nothing was accepted, merged, published or deployed.

## What changed
The role **Licensing Officer — Licensing Operations** was added after the existing roles at one stage of each workflow. A before-and-after comparison shows no other stage, setting, role permission or role grant changed.

| Workflow | Stage | Roles kept | Final approval stays with |
|---|---|---|---|
| Apex: Property Developer Licence Renewal Approval | 1 of 2 | Licensing Officer | Licensing Supervisor |
| Apex: Property Developer Licence Variation Review | 1 of 2 | Licensing Officer | Licensing Supervisor |
| Saint Lucia: Pre License Approval Workflow | 2 of 3 | Licensing Officer, Super Admin | Super Admin |
| Saint Lucia: Post Application Workflow | 2 of 3 | Licensing Officer, Super Admin | Super Admin |
| Saint Lucia: Standard Post-License Approval | 2 of 3 | Licensing Officer | Licensing Supervisor |
| Saint Lucia: Fit & Proper Post-License Approval | 3 of 4 | Licensing Officer | Licensing Supervisor |

## Checked in all six
- The officer moves the application on at the officer stage only.
- The officer is refused final approval by direct request and by comment, including when also holding a deciding role.
- Officers of another regulator, or of another sector of the same regulator, are refused at every stage.
- The existing final approver still approves, and existing reviewers still take their stages.
- A supervisor who moved an application on cannot also approve it, where that role gives the final decision.
- 133 automated checks pass, plus on-screen and direct-request checks with synthetic officers. The seven earlier security tests, including AML/CFT compatibility, and 535 workflow-related app tests also pass.
- Undo and re-apply were rehearsed with no other change.

## Behaviour to know about
1. **The operations role cannot reject.** All six officer stages offer rejection, but the permissions you approved for this role leave it out. The server therefore refuses it. The standard Licensing Officer can still reject.
2. **Comments no longer move an application on** in these six workflows when made by someone who may not act at that stage. This matters most at Saint Lucia pre-licence stage 1. Past stage moves by comment there were all made by staff who are eligible today.
3. **Aarti could take two stages of Standard Post-License Approval.** Her existing Licensing Analyst role covers stage 1 and the new role covers stage 2. In Fit & Proper Post-License Approval she could take stages 1 and 3. Final approval remains with another person.
4. **Two workflows have no buttons for anyone.** Standard and Fit & Proper Post-License Approval have no stage actions set up in the live app, so no officer can work them on screen. Both cover Building Society, an inactive sector with nothing waiting. I left this unchanged; the officer stage was tested there by direct request.

## Still needed before real grants
The role reaches the app only if the draft is accepted, so grants follow acceptance. Aarti's Saint Lucia and Apex entries must also be recorded. APP-2026-002073 is waiting at a stage she could then take.

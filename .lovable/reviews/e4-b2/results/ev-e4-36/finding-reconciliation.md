# Finding reconciliation - 4 Dec 2026

Source: stored deep scan (08:37 UTC, incomplete, taken before changes 0079-0083). Status is from the implementation record and the checks named; nothing is marked closed until the final scan and QA sign-in checks confirm it.

## Code findings (8 Critical, 62 Warning)

| Level | Finding | Status | Basis |
|---|---|---|---|
| Critical | A settings editor can run code through form activation | Fixed in code/database - awaits final scan | Dialog text escaped (dialogHtmlEscaping test). |
| Critical | A settings editor can run code through item removal | Fixed in code/database - awaits final scan | Dialog text escaped. |
| Critical | A settings editor can run code through master-data removal | Fixed in code/database - awaits final scan | Dialog text escaped (dialogHtmlEscaping test). |
| Critical | Any entity user can run code through staff account removal | Fixed in code/database - awaits final scan | Dialog text escaped (dialogHtmlEscaping test). |
| Critical | Any settings editor can mark screening providers verified | Fixed in code/database - awaits final scan | Verified flag only from trusted backend (0066); rolled-back test in 0077. |
| Critical | Any settings manager can send screening data to any site | Fixed in code/database - awaits final scan | Host approval by a second Super Administrator (0076); runtime refuses unapproved hosts. Rolled-back tests. |
| Critical | Signed-in users can email arbitrary recipients | Fixed in code/database - awaits final scan | Signed-in callers cannot set recipient/template/wording (dispatch strips them; only trusted backend). Unit-tested; signed-in live test delegated to QA (no email sent). |
| Critical | Signed-in viewers can mark complaints as duplicates | Fixed in code/database - awaits final scan | Decision needs triage permission + scope, no client write rule (0068); rolled-back test in 0077. |
| Warning | A correspondence participant can fake another user's attachment | Open - not rechecked | Attachment routine checks thread visibility; uploader attribution not reviewed. |
| Warning | A deactivated committee member can still read committee votes | Open - not rechecked | Committee vote read rule for deactivated members not reviewed this round. |
| Warning | A deactivated committee member can still read committee votes | Open - not rechecked | Same. |
| Warning | A license manager can change any license status | Open - not rechecked | Licence action scope not reviewed this round. |
| Warning | A settings editor can run code through type removal | Fixed in code/database - awaits final scan | Dialog text escaped. |
| Warning | A supervisor can read cases outside their assignments | Open - not rechecked | Supervisory AI analysis assignment scope not reviewed this round. |
| Warning | A workflow manager can run code through workflow removal | Fixed in code/database - awaits final scan | Dialog text escaped. |
| Warning | Address proposers can link another entity's address | Fixed in code/database - awaits final scan | Same. |
| Warning | Address staff can attach links outside their scope | Fixed in code/database - awaits final scan | Same. |
| Warning | Any membership manager can grant themselves entity access | Fixed in code/database - awaits final scan | Own membership edit refused (P05, tested 0077). |
| Warning | Any report creator can mark their own AI insights accepted | Fixed in code/database - awaits final scan | Insights start pending; creator cannot accept at creation (0075). |
| Warning | Any signed-in user can expire every overdue license | Fixed in code/database - awaits final scan | Not callable by signed-in users (read 4 Dec). |
| Warning | Any signed-in user can fake completed exports | Open - not rechecked | Audit export job write rule limited to admin/supervisor roles; forging by those roles not reviewed. |
| Warning | Any signed-in user can mark their documents approved | Fixed in code/database - awaits final scan | Non-staff owner cannot set verified/accepted (0075). |
| Warning | Any signed-in user can see another application's entity link | Open | Still callable by any signed-in user (read 4 Dec); returns institution ids only. Used inside access rules, so restricting needs a rewrite. |
| Warning | Any signed-in user can see another license's entity link | Open | Same. |
| Warning | Any signed-in user can send false application notices | Fixed in code/database - awaits final scan | Caller must be able to read the named record; stored applicant/institution win over request values. |
| Warning | Any signed-in user with view access can see unassigned addresses | Open - not rechecked | address_projection_queue requires address view permission; regulator scoping not reviewed. |
| Warning | Any workspace member with edit access can approve their own assessment | Open - not rechecked | Prudential assessment self-approval not reviewed this round. |
| Warning | Anyone can check an email's verification status | Open - reduced | registration-file-access still answers whether an address verified in the last 24h; closes when browser binding becomes mandatory after publish. |
| Warning | Anyone can check whether an email is already in use | Open - not rechecked | Registration answer for an address already in use not reviewed. |
| Warning | Anyone can check which addresses completed verification | Open - reduced | 24-hour window only; bound codes answer only to the requesting browser. Closes when binding is mandatory after publish. |
| Warning | Anyone can check which emails passed verification | Open - reduced | Same. |
| Warning | Anyone can exhaust another person's email verification attempts | Fixed in code/database - awaits final scan | A request from another browser is refused before it uses an attempt (this change) - applies to codes requested from the new screens. |
| Warning | Anyone can learn when an address hit the code limit | Fixed in code/database - awaits final scan | Limited sends answer like a normal send. |
| Warning | Anyone can learn when an address hit the code limit | Fixed in code/database - awaits final scan | Same. |
| Warning | Anyone can learn when an address hit the code limit | Fixed in code/database - awaits final scan | Same. |
| Warning | Anyone can make warning exports run formulas | Fixed in code/database - awaits final scan | Formula-safe exports. |
| Warning | Anyone can probe registration-code activity | Fixed in code/database - awaits final scan | Same. |
| Warning | Anyone can request codes for another person’s email | Open - owner decision | Same. |
| Warning | Anyone can send verification emails to any address | Open - owner decision | Registration must email an unverified address by nature; limited to 5 per address per hour. A per-device or challenge limit is a product decision. |
| Warning | Anyone can send verification emails to other people | Open - owner decision | Same. |
| Warning | Anyone can send verification emails to other people | Open - owner decision | Same. |
| Warning | Anyone can view other complainants’ case histories | Fixed in code/database - awaits final scan | Same. |
| Warning | Anyone who can manage users can send credentials to any mailbox | Fixed in code/database - awaits final scan | No password is emailed; one-time set-password link only. End-to-end journey not exercised (no email sent). |
| Warning | Anyone who can view applications can change another's assessment | Fixed in code/database - awaits final scan | Start requires edit or workflow-action permission. |
| Warning | Anyone with a complaint reference and email can read it | Fixed in code/database - awaits final scan | Access code required (0080). |
| Warning | Anyone with apply permission can add address links anywhere | Open - not rechecked | address_project_sources requires apply permission; scoping not reviewed. |
| Warning | Anyone with assessment editing access can approve AML reviews | Open - held | AML/CFT area under functional freeze; needs a security-only owner instruction. |
| Warning | Applicants can skip required information requests | Fixed in code/database - awaits final scan | Answers only through the submit routine; no applicant write rule (0071). |
| Warning | Connection testers can probe caller-configured destinations | Contained - rescan to confirm | Private/internal and non-HTTPS destinations refused; public hosts need approval for provider calls. Test-connection to an unapproved public host not re-proven. |
| Warning | Examination viewers can read other domains' cases | Fixed in code/database - awaits final scan | Same. |
| Warning | Former committee members can still read committee votes | Open - not rechecked | Same. |
| Warning | Former entity members can still read return review comments | Fixed in code/database - awaits final scan | Former linked user loses review comments (P08, tested 0077). |
| Warning | Read access permits acknowledgement creation | Fixed in code/database - awaits final scan | Read access never creates an acknowledgement. |
| Warning | Read-only application access can change delivery state | Fixed in code/database - awaits final scan | Same. |
| Warning | Settings editors can probe arbitrary public hosts | Contained - rescan to confirm | As above. |
| Warning | Settings managers can send requests to arbitrary sites | Contained - rescan to confirm | As above. |
| Warning | Signed-in users can trigger others’ notifications | Fixed in code/database - awaits final scan | Same. |
| Warning | Someone with a correspondence link can keep access after removal | Fixed in code/database - awaits final scan | App no longer hands out signed links; every open is re-checked (this change). Residual: direct link creation through the storage service until the post-publish switch. |
| Warning | Someone with a file link can keep access after removal | Fixed in code/database - awaits final scan | As above. |
| Warning | Someone with a support file link can keep access after removal | Fixed in code/database - awaits final scan | As above. |
| Warning | Someone with an acknowledgement link can keep access | Fixed in code/database - awaits final scan | As above; acknowledgement returns the file itself. |
| Warning | Someone with an export link can keep access after removal | Fixed in code/database - awaits final scan | As above; audit export returns the file itself. |
| Warning | Someone with the link can download files after revocation | Fixed in code/database - awaits final scan | As above. |
| Warning | Staff who propose addresses can attach out-of-scope records | Fixed in code/database - awaits final scan | Out-of-scope proposal refused (P09, tested 0077). |
| Warning | Staff with complaint viewing access can force escalations | Open - not rechecked | Complaint escalation write rule not reviewed this round. |
| Warning | Supervisory staff can read findings from other domains | Fixed in code/database - awaits final scan | Server rule by supervision domain (0079). |
| Warning | View permission can trigger privileged breach writes | Fixed in code/database - awaits final scan | Caller-scoped evaluation deployed. |
| Warning | Workflow actors can override per-action notification content | Fixed in code/database - awaits final scan | Rewording limited to plain text on notices configured for the step being acted on; recipients/templates from stored configuration (this change, 3 tests). |
| Warning | Workflow callers can write recipient notification emails | Fixed in code/database - awaits final scan | Same. |
| Warning | Workflow staff can falsely complete legal review | Fixed in code/database - awaits final scan | Referrals start "referred"; creator cannot set outcome (0075). |

## Totals

- Critical / Fixed in code/database: 8
- Warning / Contained: 3
- Warning / Fixed in code/database: 37
- Warning / Open: 22

## Database findings (Warning)

- Caller input shapes the commands a database function runs: 4
- Whoever signs up can read every record in this table: 3
- Caller input shapes the commands rule_inventory_search runs: 1
- Caller input shapes the commands config_retire runs: 1
- Caller input shapes the commands config_save runs: 1
- Caller input shapes the commands config_delete runs: 1
- Stored data decides which commands accept_review_suggestion runs: 1
- Whoever signs up can read every record in fee_configurations: 1
- Anyone can read every record in complaint_public_intake_config: 1
- Whoever signs up can read every record in field_conditions: 1
- Whoever signs up can read every record in fee_rules: 1
- Anyone can read every record in complaint_intake_rules: 1
- Whoever signs up can read every record in forms: 1
- Whoever signs up can read every record in return_configurations: 1
- Whoever signs up can read every record in form_versions: 1
- Anyone can read every record in registry_publication_policies: 1
- Whoever signs up can read every record in form_fields: 1
- Whoever signs up can read every record in return_templates: 1
- Whoever signs up can read every record in late_fee_penalty_tiers: 1
- Whoever signs up can read every record in return_types: 1
- Anyone can read every record in complaint_status_catalogue: 1
- Whoever signs up can read every record in late_fee_structures: 1
- Whoever signs up can read every record in complaint_types: 1
- Whoever signs up can read every record in return_cutoff_config: 1
- Whoever signs up can read every record in master_data_types: 1
- Whoever signs up can read every record in master_data_items: 1
- A file storage rule does not tie files to who uploaded them: 1
- A rule lets anyone add files to secure-documents: 1

These are advisor checks on definer routines and search paths. Routines that must be called from access rules or screens stay callable by design; internal ones were closed in 0057, 0069, 0070 and 0074. Each remaining entry is reviewed against the final scan, not suppressed.

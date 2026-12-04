# EV-E4-33 - finding-by-finding status (code scan of 3 Dec, 84 findings)

| ID | Level | Finding | Status | Evidence / note |
|---|---|---|---|---|
| 61c48cbe | Critical | A supervisory user can skip the second sign-in check | Already fixed - confirmed in current code | Browser marker no longer trusted (AuthContext); central server gate 0069 covers data and routine calls; 86 backend functions gated. No account has the second check switched on, so it has not been exercised by a real sign-in. |
| 089e96a6 | Critical | Any settings editor can mark screening providers verified | Already fixed - confirmed in current code | Change 0066: protection trigger trg_integration_connections_protect_verified present live. |
| 289a65f4 | Critical | Any signed-in administrator can bypass the second-factor check | Already fixed - confirmed in current code | Browser marker no longer trusted (AuthContext); central server gate 0069 covers data and routine calls; 86 backend functions gated. No account has the second check switched on, so it has not been exercised by a real sign-in. |
| 54242188 | Critical | Any signed-in user can read staff-only guidance | Already fixed - confirmed in current code | Staff chapters served only by the staff-checked user-manual function. |
| 6095db58 | Critical | Any signed-in user can send emails from your app | Already fixed - confirmed in current code | send-notification: direct email, dispatch and queue actions are trusted-server only (lines 208-213). |
| 6e774650 | Critical | Any signed-in user can send emails from your app | Already fixed - confirmed in current code | send-notification: direct email, dispatch and queue actions are trusted-server only (lines 208-213). |
| c0df4e21 | Critical | Any staff member can skip the extra sign-in check | Already fixed - confirmed in current code | Browser marker no longer trusted (AuthContext); central server gate 0069 covers data and routine calls; 86 backend functions gated. No account has the second check switched on, so it has not been exercised by a real sign-in. |
| e6357eb0 | Critical | Anyone can claim an invited account by email | Already fixed - confirmed in current code | Change 0065: confirmed email alone is not ownership; needs existing institution link/membership or a passed emailed code. |
| 0afd8ecf | Critical | Anyone with a password can skip the second sign-in check | Already fixed - confirmed in current code | Browser marker no longer trusted (AuthContext); central server gate 0069 covers data and routine calls; 86 backend functions gated. No account has the second check switched on, so it has not been exercised by a real sign-in. |
| 0c9e9832 | Critical | Anyone with a password can skip the second sign-in check | Already fixed - confirmed in current code | Browser marker no longer trusted (AuthContext); central server gate 0069 covers data and routine calls; 86 backend functions gated. No account has the second check switched on, so it has not been exercised by a real sign-in. |
| d95a66e9 | Critical | Extraction trusts a caller-writable storage path | Already fixed - confirmed in current code | document-extract: caller file-scope check and caller-rights signing. |
| 1f9f3e2c | Critical | Signed-in viewers can mark complaints as duplicates | Already fixed - confirmed in current code | Change 0068: confirm_complaint_duplicate uses complaint_duplicate_decision_allowed (triage + scope), read live. |
| c22167a1 | Critical | Any signed-in user can send complaint updates to anyone | Partly fixed today - residual stated | Recipient/wording overrides already stripped; record check added today. Residual: some payload selectors (institution id, step id, return selectors) still influence which configured recipients are chosen. Needs per-event server derivation. |
| 93c62de3 | Critical | Signed-in users can email arbitrary recipients | Partly fixed today - residual stated | Recipient/wording overrides already stripped; record check added today. Residual: some payload selectors (institution id, step id, return selectors) still influence which configured recipients are chosen. Needs per-event server derivation. |
| f57fdd8f | Warning | Any applicant can make application exports run formulas | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 2e898eb8 | Warning | Any rule editor can make exports run formulas | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 6194bc0c | Warning | Any signed-in user can add formulas to audit exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| f1802281 | Warning | Any signed-in user can add formulas to compliance exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| aad3a1dc | Warning | Any signed-in user can add formulas to event exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 3cd23169 | Warning | Any signed-in user can add formulas to override exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| b0e5fa43 | Warning | Any signed-in user can expire every overdue license | Already fixed - confirmed in current code | mark_expired_licenses: signed-in accounts cannot execute (read live). |
| d627a9ab | Warning | Any signed-in user can notify another user's inbox | Already fixed - confirmed in current code | send-notification: direct email, dispatch and queue actions are trusted-server only (lines 208-213). |
| 370ebec9 | Warning | Anyone can make warning exports run formulas | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 837eaaff | Warning | Anyone can place formulas in application exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| d00e50f9 | Warning | Anyone can place formulas in rule-test exports | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 86a53ecf | Warning | Signed-in callers can email arbitrary users with chosen subjects | Already fixed - confirmed in current code | send-notification: direct email, dispatch and queue actions are trusted-server only (lines 208-213). |
| 724519c5 | Warning | Signed-in users with register access can add formulas | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| 6619a503 | Warning | Signed-in users with register access can add formulas | Already fixed - confirmed in current code | All record exports use the formula-safe writer; guard test in csvSafe.test.ts passes. |
| c3ae389b | Warning | An email settings admin can send test mail to any address | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| f0bbe775 | Warning | Another user can run code through closure printouts | Fixed today - deployed, signed-in check pending | Closure memorandum printout escapes every record value; guard test printWindowSafe.test.ts. |
| 55c4716f | Warning | Any signed-in user can check another user's review access | Fixed today - deployed, signed-in check pending | Change 0074: _assert_review_action closed to client roles; six review routines keep using it. |
| b4370cc6 | Warning | Any signed-in user can send false application notices | Fixed today - deployed, signed-in check pending | Signed-in caller can raise an event only for an application, complaint, return, fit-and-proper assessment or licence they can read. |
| 137c6404 | Warning | Anyone with log access can see admin email addresses | Fixed today - deployed, signed-in check pending | Recipient addresses and subjects removed from logs. |
| 69ff0a38 | Warning | Anyone with report run access can run another's saved report | Fixed today - deployed, signed-in check pending | Schedules selected with the caller own access: owner, or administrator as the existing read rule allows. |
| 3a19cc2f | Warning | Anyone with report run access can run another's saved report | Fixed today - deployed, signed-in check pending | Schedules selected with the caller own access: owner, or administrator as the existing read rule allows. |
| 11be277e | Warning | Anyone with test-send permission can email any address | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| a43480c3 | Warning | Complaint staff can triage complaints outside their scope | Fixed today - deployed, signed-in check pending | Triage requires the complaint be readable by the caller; intake service call unchanged. |
| 97f1b1e7 | Warning | Connection testers can probe caller-configured destinations | Fixed today - deployed, signed-in check pending | Connection test refuses non-https, credentials in address, internal names and private/loopback/metadata addresses incl. via DNS (safeDestination.ts, 3 tests). |
| c8fd2a47 | Warning | Create permission can grant supervisor role | Fixed today - deployed, signed-in check pending | Built-in supervisor level granted only by someone the role rule allows to grant a supervisor role. |
| 77bc23fa | Warning | Create permission can grant supervisor role | Fixed today - deployed, signed-in check pending | Built-in supervisor level granted only by someone the role rule allows to grant a supervisor role. |
| 99e16b88 | Warning | Email job operators can expose recipients’ addresses | Fixed today - deployed, signed-in check pending | Recipient addresses and subjects removed from logs. |
| 02991627 | Warning | Notification managers can email anyone from your app | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| 9b011041 | Warning | Notification managers can email anyone from your app | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| 6ea16d32 | Warning | Registration email links trust the caller’s Origin header | Fixed today - deployed, signed-in check pending | Registration notice links use the configured site address; request Origin only if no address is configured and it is a known app host. |
| 4135386f | Warning | Report runners can execute schedules owned by others | Fixed today - deployed, signed-in check pending | Schedules selected with the caller own access: owner, or administrator as the existing read rule allows. |
| 5f77f1bf | Warning | SMTP test permission permits arbitrary recipients | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| e32ef12b | Warning | SMTP test permission permits arbitrary recipients | Fixed today - deployed, signed-in check pending | Test emails go only to the signed-in sender own account address; screen field made read-only. No email sent in testing. |
| 3401521e | Warning | Screening staff can add findings to another entity's assessment | Fixed today - deployed, signed-in check pending | Assessment must belong to the individual and be readable by the caller. |
| 5600a41b | Warning | Settings managers can send requests to arbitrary sites | Fixed today - deployed, signed-in check pending | Connection test refuses non-https, credentials in address, internal names and private/loopback/metadata addresses incl. via DNS (safeDestination.ts, 3 tests). |
| 8c0650ee | Warning | Signed-in users can trigger others’ notifications | Fixed today - deployed, signed-in check pending | Signed-in caller can raise an event only for an application, complaint, return, fit-and-proper assessment or licence they can read. |
| f0880a57 | Warning | Sufficiency reads any application by request ID | Fixed today - deployed, signed-in check pending | Sufficiency evaluation requires the application be readable by the caller. |
| a85ffdcc | Warning | Any signed-in license manager can change any license | Held with all-regulators item E | Licence actions limited to the caller regulator scope would refuse the 45 active staff who have no regulator assignment; same hold as item E. |
| 0eeae738 | Warning | Any signed-in user can manipulate notification recipients | Partly fixed today - residual stated | Filter injection closed (identifier check) and record check added. Residual: a caller can still name another valid sector/category for reviewer look-up on a record they can read. |
| f30535b0 | Warning | Any signed-in user can reroute workflow notifications | Partly fixed today - residual stated | Filter injection closed (identifier check) and record check added. Residual: a caller can still name another valid sector/category for reviewer look-up on a record they can read. |
| 88557b34 | Warning | Anyone who can view applications can change another's assessment | Partly fixed today - residual stated | Application and assessment must now be readable by the caller and belong together. Residual decision: whether view-only staff may start an assessment at all. |
| f22b925f | Warning | A correspondence participant can fake another user's attachment | Pending your approval (package v13) | P10 |
| b389789e | Warning | A deactivated committee member can still read committee votes | Pending your approval (package v13) | P07 |
| 61c24b4f | Warning | A deactivated committee member can still read committee votes | Pending your approval (package v13) | P07 |
| 9af11e37 | Warning | Address proposers can link another entity's address | Pending your approval (package v13) | P09 |
| 9957626b | Warning | Address staff can attach links outside their scope | Pending your approval (package v13) | P09 |
| f3418283 | Warning | Any membership manager can grant themselves entity access | Pending your approval (package v13) | P05 |
| 5bedaeeb | Warning | Any report creator can mark their own AI insights accepted | Pending your approval (package v13) | P04 |
| cdcd607e | Warning | Any signed-in user can mark their documents approved | Pending your approval (package v13) | P03 |
| 0475e93b | Warning | Anyone can view complaint updates with a known email | Pending your approval (package v13) | P11 (a prepared; b to draft with it) |
| a31cf381 | Warning | Anyone can view other complainants’ case histories | Pending your approval (package v13) | P11 (a prepared; b to draft with it) |
| 1f4c2dd8 | Warning | Anyone with apply permission can add address links anywhere | Pending your approval (package v13) | P09 |
| 68e1cd99 | Warning | Applicants can skip required information requests | Pending your approval (package v13) | P06 |
| 26d548c6 | Warning | Examination viewers can read other domains' cases | Pending your approval (package v13) | P12 - draft only, columns and AML read impact not yet verified |
| cc0ad5bb | Warning | Former entity members can still read return review comments | Pending your approval (package v13) | P08 |
| e6fb6b8f | Warning | Staff who propose addresses can attach out-of-scope records | Pending your approval (package v13) | P09 |
| c8459a2a | Warning | Staff with complaint viewing access can force escalations | Pending your approval (package v13) | P01 |
| 7c4bdb04 | Warning | Supervisory staff can read findings from other domains | Pending your approval (package v13) | P12 - draft only, columns and AML read impact not yet verified |
| c590ecbb | Warning | Workflow staff can falsely complete legal review | Pending your approval (package v13) | P02 |
| 26ffc3d2 | Warning | Anyone can check whether an email is already in use | Your decision needed (changes how a feature works) | Signed-out registration codes: closing these fully means changing or pausing public registration (request-bound challenge instead of email alone). |
| d4c9fb7f | Warning | Anyone can check which addresses completed verification | Your decision needed (changes how a feature works) | Signed-out registration codes: closing these fully means changing or pausing public registration (request-bound challenge instead of email alone). |
| 731d5178 | Warning | Anyone can exhaust another person's email verification attempts | Your decision needed (changes how a feature works) | Signed-out registration codes: closing these fully means changing or pausing public registration (request-bound challenge instead of email alone). |
| 62bb3469 | Warning | Anyone can learn when an address hit the code limit | Your decision needed (changes how a feature works) | Signed-out registration codes: closing these fully means changing or pausing public registration (request-bound challenge instead of email alone). |
| 91ad99ab | Warning | Anyone can send verification emails to other people | Your decision needed (changes how a feature works) | Signed-out registration codes: closing these fully means changing or pausing public registration (request-bound challenge instead of email alone). |
| ef76c042 | Warning | Anyone who can manage users can send credentials to any mailbox | Your decision needed (changes how a feature works) | Credential email on account creation goes to the address the creator typed for the new account; closing it means an invitation flow instead of emailed passwords. |
| 4b1b88e1 | Warning | Read access permits acknowledgement creation | Your decision needed (changes how a feature works) | Opening the acknowledgement panel with read access creates/reconciles the acknowledgement; needs moving creation into submission. |
| 7c10712a | Warning | Read-only application access can change delivery state | Your decision needed (changes how a feature works) | Opening the acknowledgement panel with read access creates/reconciles the acknowledgement; needs moving creation into submission. |
| ad62be65 | Warning | Someone with the link can download files after revocation | Your decision needed (changes how a feature works) | A file link issued just before revocation stays usable for up to 5 minutes (the standard link life). |
| 2555c406 | Warning | Workflow actors can override per-action notification content | Your decision needed (changes how a feature works) | Staff can edit the notice wording at a workflow step (the confirmation you use at final approval). Closing it removes that editing. |
| 709db8ae | Warning | Workflow callers can write recipient notification emails | Your decision needed (changes how a feature works) | Staff can edit the notice wording at a workflow step (the confirmation you use at final approval). Closing it removes that editing. |

## Database scan (67: 38 Warning, 29 informational, 0 Critical)

| Level | Finding | Status |
|---|---|---|
| warn | Caller input shapes the commands rule_inventory_search runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands config_retire runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands a database function runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands a database function runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands config_save runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands a database function runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands a database function runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Caller input shapes the commands config_delete runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Stored data decides which commands accept_review_suggestion runs | Pending approval - package v12 item W-DYN (dynamic statements in 9 routines) |
| warn | Whoever signs up can read every record in party_kinds | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| warn | Whoever signs up can read every record in this table | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| warn | Whoever signs up can read every record in this table | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| warn | Whoever signs up can read every record in fee_configurations | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Anyone can read every record in regulated_activity_catalogue | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| warn | Anyone can read every record in complaint_public_intake_config | Justified - needed by the signed-out complaint form / public register |
| warn | Whoever signs up can read every record in field_conditions | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in fee_rules | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in report_option_sets | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in regulators | Justified - public reference list or public file bucket by design |
| warn | Anyone can read every record in complaint_intake_rules | Justified - needed by the signed-out complaint form / public register |
| warn | Whoever signs up can read every record in forms | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in sub_sectors | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in currencies | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in return_configurations | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in form_versions | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in categories | Justified - public reference list or public file bucket by design |
| info | Anyone can read every record in sectors | Justified - public reference list or public file bucket by design |
| warn | Anyone can read every record in registry_publication_policies | Justified - needed by the signed-out complaint form / public register |
| info | Whoever signs up can read every record in document_categories | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in form_fields | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in countries | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in sector_alias_map | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in return_templates | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in this table | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| warn | Whoever signs up can read every record in late_fee_penalty_tiers | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in prudential_thresholds | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| info | Anyone can read every record in common_sector_families | Justified - public reference list or public file bucket by design |
| info | Anyone can read every record in classification_business_types | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in return_types | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in this table | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in this table | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| info | Whoever signs up can read every record in states | Justified - public reference list or public file bucket by design |
| warn | Anyone can read every record in complaint_status_catalogue | Justified - needed by the signed-out complaint form / public register |
| warn | Whoever signs up can read every record in this table | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| warn | Whoever signs up can read every record in late_fee_structures | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in document_types | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in classification_aliases | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in complaint_types | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in fee_types | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in fx_rates | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in report_status_options | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in return_cutoff_config | Pending approval - package v12 item W-CFG (internal settings readable by any signed-in account) |
| info | Whoever signs up can read every record in monetary_configs | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in master_data_types | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | Whoever signs up can read every record in this table | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in services | Justified - public reference list or public file bucket by design |
| info | Whoever signs up can read every record in ownership_types | Justified - public reference list or public file bucket by design |
| warn | Whoever signs up can read every record in master_data_items | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | A rule lets anyone list files in branding-assets | Justified - public reference list or public file bucket by design |
| warn | A file storage rule does not tie files to who uploaded them | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |
| info | A rule lets anyone list files in avatars | Justified - public reference list or public file bucket by design |
| warn | A rule lets anyone add files to secure-documents | Justified - form, fee and return definitions every applicant must read to file; contains no personal or case data |

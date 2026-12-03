# Warning-by-warning assessment (scan of 3 Dec 2026 12:07 UTC)

VP = verification pending (fresh scan and signed-in check). Nothing is suppressed or downgraded.

## Code warnings (61)

| Ref | Finding | Assessment |
|---|---|---|
| bb3469 | Anyone can learn when an address hit the code limit | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| cd607e | Any signed-in user can mark their documents approved | Open - High: needs a database change (approval package v12, group W-DB) |
| 418283 | Any membership manager can grant themselves entity access | Open - High: needs a database change (approval package v12, group W-DB) |
| eae738 | Any signed-in user can manipulate notification recipients | Fixed - VP: caller-chosen recipients stripped (DEF-E4-60) |
| 0ebec9 | Anyone can make warning exports run formulas | Fixed - VP: formula-safe export (DEF-E4-66) |
| fd2a47 | Create permission can grant supervisor role | Open - High: backend function scope/authority check (package v12, group W-FN) |
| a53ecf | Signed-in callers can email arbitrary users with chosen subjects | Fixed - VP: queue actions server-only (DEF-E4-65) |
| 7c6404 | Anyone with log access can see admin email addresses | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| f1b1e7 | Connection testers can probe caller-configured destinations | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| d3a1dc | Any signed-in user can add formulas to event exports | Fixed - VP: formula-safe export (DEF-E4-66) |
| 459a2a | Staff with complaint viewing access can force escalations | Open - High: needs a database change (approval package v12, group W-DB) |
| 35386f | Report runners can execute schedules owned by others | Open - High: backend function scope/authority check (package v12, group W-FN) |
| c9fb7f | Anyone can check which addresses completed verification | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 89789e | A deactivated committee member can still read committee votes | Open - High: needs a database change (approval package v12, group W-DB) |
| 55c406 | Workflow actors can override per-action notification content | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 76c042 | Anyone who can manage users can send credentials to any mailbox | Open - High: backend function scope/authority check (package v12, group W-FN) |
| ff0a38 | Anyone with report run access can run another's saved report | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 557b34 | Anyone who can view applications can change another's assessment | Open - High: backend function scope/authority check (package v12, group W-FN) |
| fb6b8f | Staff who propose addresses can attach out-of-scope records | Open - High: needs a database change (approval package v12, group W-DB) |
| 880a57 | Sufficiency reads any application by request ID | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 7fdd8f | Any applicant can make application exports run formulas | Fixed - VP: formula-safe export (DEF-E4-66) |
| 7eaaff | Anyone can place formulas in application exports | Fixed - VP: formula-safe export (DEF-E4-66) |
| 4c2dd8 | Signed-in users with apply access can add address links anywhere | Open - High: needs a database change (approval package v12, group W-DB) |
| 370cc6 | Any signed-in user can send false application notices | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 62be65 | Someone with the link can download files after revocation | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| ae389b | An email settings admin can send test mail to any address | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 4bdb04 | Supervisory staff can read findings from other domains | Open - High: backend function scope/authority check (package v12, group W-FN) |
| e1cd99 | Applicants can skip required information requests | Open - High: needs a database change (approval package v12, group W-DB) |
| 27a9ab | Any signed-in user can notify another user's inbox | Fixed - VP: queue actions server-only (DEF-E4-65) |
| 57626b | Address staff can attach links outside their scope | Open - High: needs a database change (approval package v12, group W-DB) |
| f11e37 | Signed-in proposal users can attach addresses across records | Open - High: needs a database change (approval package v12, group W-DB) |
| 2b925f | A correspondence participant can fake another user's attachment | Open - High: needs a database change (approval package v12, group W-DB) |
| 00a41b | Settings managers can send requests to arbitrary sites | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 1b88e1 | Read access permits acknowledgement creation | Open - High: backend function scope/authority check (package v12, group W-FN) |
| c24b4f | A deactivated committee member can still read committee votes | Open - High: needs a database change (approval package v12, group W-DB) |
| 0e50f9 | Anyone can place formulas in rule-test exports | Fixed - VP: formula-safe export (DEF-E4-66) |
| 0ad5bb | Former entity members can still read return review comments | Open - High: needs a database change (approval package v12, group W-DB) |
| edaeeb | Any report creator can mark their own AI insights accepted | Open - High: needs a database change (approval package v12, group W-DB) |
| 1d5178 | Anyone can exhaust another person's email verification attempts | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| e16b88 | Email job operators can expose recipients’ addresses | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| e5fa43 | Any signed-in user can expire every overdue license | Fixed - VP: routine closed to signed-in sessions (0070) |
| 774650 | Signed-in users can send arbitrary notifications to others | Fixed - VP: queue actions server-only (DEF-E4-65) |
| ad99ab | Anyone can send verification emails to other people | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 802281 | Any signed-in user can add formulas to compliance exports | Fixed - VP: formula-safe export (DEF-E4-66) |
| 898eb8 | Any rule editor can make exports run formulas | Fixed - VP: formula-safe export (DEF-E4-66) |
| 01521e | Screening staff can add findings to another entity's assessment | Open - High: backend function scope/authority check (package v12, group W-FN) |
| bbe775 | Another user can run code through closure printouts | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 10712a | Read-only application access can change delivery state | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 75e93b | Anyone can view complaint updates with a known email | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 1cf381 | Anyone can view other complainants’ case histories | Open - High: backend function scope/authority check (package v12, group W-FN) |
| c4716f | Any signed-in user can check another user's review access | Open - High: needs a database change (approval package v12, group W-DB) |
| 9db8ae | Workflow callers can write recipient notification emails | Open - High: backend function scope/authority check (package v12, group W-FN) |
| d23169 | Any signed-in user can add formulas to override exports | Fixed - VP: formula-safe export (DEF-E4-66) |
| a16d32 | Registration email links trust the caller’s Origin header | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| be277e | Anyone with test-send permission can email any address | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 77f1bf | SMTP test permission permits arbitrary recipients | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 011041 | Notification managers can email anyone from your app | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| 0535b0 | Any signed-in user can alert unrelated reviewers | Open - High: backend function scope/authority check (package v12, group W-FN) |
| 5ffdcc | Any signed-in license manager can change any license | Open - High: backend function scope/authority check (package v12, group W-FN) |
| ffc3d2 | Anyone can check which addresses already have an account | Open - Medium: backend function change (package v12, group W-FN); no data-rule change |
| d548c6 | Examination viewers can read other domains' cases | Open - High: backend function scope/authority check (package v12, group W-FN) |

Totals: Open - Medium 15, Open - High 33, Fixed - VP 13

## Database warnings (38) and informational (29)

| Finding | Object | Assessment |
|---|---|---|
| Caller input shapes the commands rule_inventory_search runs | public|rule_inventory_search|text,text,text,text,text,text,text,text,t | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands config_retire runs | public|config_retire|text,uuid,text,bool | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands a database function runs | public|rdm_retire_metadata|text,uuid,uuid | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands a database function runs | public|rdm_save_metadata|text,jsonb,uuid | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands config_save runs | public|config_save|text,jsonb,uuid,text | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands a database function runs | public|rdm_delete_metadata|text,uuid,uuid | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands a database function runs | public|rdm_promote_default_policy|text,uuid | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Caller input shapes the commands config_delete runs | public|config_delete|text,uuid,text | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Stored data decides which commands accept_review_suggestion runs | public|accept_review_suggestion|uuid | Open - Medium: owner-rights routine builds commands; caller already permission-checked; rewrite to fixed look-ups proposed (package v12, group W-DYN). accept_review_suggestion is allow-listed since 0062. |
| Whoever signs up can read every record in party_kinds | public|party_kinds | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|supervisory_policy_component_type | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|supervisory_policy_domain_component_requirement | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in fee_configurations | public|fee_configurations | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Anyone can read every record in regulated_activity_catalogue | public|regulated_activity_catalogue | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in this table | public|application_workflow_vocabulary | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in complaint_public_intake_config | public|complaint_public_intake_config | Assessed - intended: public-intake configuration read by signed-out pages; no personal data. |
| Whoever signs up can read every record in field_conditions | public|field_conditions | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in fee_rules | public|fee_rules | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in report_option_sets | public|report_option_sets | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in regulators | public|regulators | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in complaint_intake_rules | public|complaint_intake_rules | Assessed - intended: public-intake configuration read by signed-out pages; no personal data. |
| Whoever signs up can read every record in forms | public|forms | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in sub_sectors | public|sub_sectors | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in this table | public|onboarding_stage_catalogue | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in currencies | public|currencies | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in return_configurations | public|return_configurations | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in form_versions | public|form_versions | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in categories | public|categories | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in sectors | public|sectors | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in registry_publication_policies | public|registry_publication_policies | Assessed - intended: public-intake configuration read by signed-out pages; no personal data. |
| Whoever signs up can read every record in document_categories | public|document_categories | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in form_fields | public|form_fields | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in countries | public|countries | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in sector_alias_map | public|sector_alias_map | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in return_templates | public|return_templates | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|complaint_duplicate_scoring_config | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in late_fee_penalty_tiers | public|late_fee_penalty_tiers | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|business_calendar_profiles | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in prudential_thresholds | public|prudential_thresholds | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|business_calendar_holidays | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in common_sector_families | public|common_sector_families | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in classification_business_types | public|classification_business_types | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in return_types | public|return_types | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|system_subscription_package | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|return_notification_templates | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in states | public|states | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Anyone can read every record in complaint_status_catalogue | public|complaint_status_catalogue | Assessed - intended: public-intake configuration read by signed-out pages; no personal data. |
| Whoever signs up can read every record in this table | public|form_field_dependencies | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in late_fee_structures | public|late_fee_structures | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|regulatory_request_types | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in document_types | public|document_types | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in classification_aliases | public|classification_aliases | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in complaint_types | public|complaint_types | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in fee_types | public|fee_types | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in fx_rates | public|fx_rates | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in report_status_options | public|report_status_options | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in return_cutoff_config | public|return_cutoff_config | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in monetary_configs | public|monetary_configs | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in master_data_types | public|master_data_types | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| Whoever signs up can read every record in this table | public|entity_membership_status_catalogue | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in services | public|services | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in ownership_types | public|ownership_types | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| Whoever signs up can read every record in master_data_items | public|master_data_items | Assessed - Low: configuration readable by any signed-in account, no personal data; restricting to staff proposed where no applicant screen reads it (package v12, group W-CFG). |
| A rule lets anyone list files in branding-assets | storage|objects|Anyone can read branding assets | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| A rule lets whoever signs up add files to secure-documents | storage|objects|Authenticated registration uploads | Open - Medium: registration upload rule is broad; narrowing to the registration capability proposed (package v12, group W-ST). |
| A rule lets anyone list files in avatars | storage|objects|Avatars are publicly readable | Assessed - intended: reference list needed by forms and public pages; holds no personal or supervisory data. |
| A rule lets anyone add files to secure-documents | storage|objects|Allow anon registration uploads | Open - Medium: registration upload rule is broad; narrowing to the registration capability proposed (package v12, group W-ST). |

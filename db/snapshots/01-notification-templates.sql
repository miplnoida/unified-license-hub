-- Draft-only configuration snapshot (01-notification-templates). Apply after db/seed.sql, in file-name order, in one transaction.
-- notification_templates (430 rows)
INSERT INTO public.notification_templates ("id","variables","is_active","regulator_id","created_by","created_at","updated_at","severity","version","published_version","updated_by","archived_at","name","event_type","channel","subject","body","template_code","module","event_key","status") VALUES
('00521588-d19e-467c-9f7c-c396f9176f17','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Examination team assignment (email)','prudential.examination_assigned','email','Examination assigned: {{entity_name}}','You have been assigned to the {{examination_type}} examination of {{entity_name}} starting {{start_date}}.','PRUDENTIAL_EXAMINATION_ASSIGNED_EMAIL','prudential','prudential.examination_assigned','active'),
('0054010a-80cd-43b0-9a47-aec484b639ff','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Personal questionnaire submitted (email)','fp.pq_submitted','email','Questionnaire submitted: {{individual_name}}','The personal questionnaire for {{individual_name}} has been submitted and is ready for assessment.','FP_PQ_SUBMITTED_EMAIL','fit_and_proper','fp.pq_submitted','active'),
('016437fa-746b-4d5c-a56b-2bf698f73069','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a decision is recorded on an enforcement case. (in_app)','enforcement.decision_recorded','in_app','Enforcement decision issued | {{enforcement_case_number}}','A decision has been issued in enforcement case {{enforcement_case_number}}. Please sign in to review the decision and any obligation arising from it.','ENFORCEMENT_DECISION_RECORDED_IN_APP','enforcement','enforcement.decision_recorded','active'),
('0199896d-8043-4a2c-8e80-f970b82011f5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Scheduled job failures detected (in_app)','system_health.scheduler_failure','in_app','Scheduler failures detected','{{failure_count}} scheduled jobs failed in the last {{window_label}}. Latest: {{job_label}} — {{error_message}}.','SYSTEM_HEALTH_SCHEDULER_FAILURE_IN_APP','system','system_health.scheduler_failure','active'),
('030b4d73-247c-4321-9357-7e42ff2b9c2f','["workflow_name","step_name","entity_name","sla_hours","elapsed_percent","remaining_hours","app_url"]',true,NULL,NULL,'2026-06-18T07:51:23.397337+00:00','2026-06-18T07:51:23.397337+00:00','medium',1,1,NULL,NULL,'SLA Warning (Email)','sla.warning','email','Action needed soon: {{step_name}} for {{entity_name}}','Hello,

The approval step "{{step_name}}" in workflow "{{workflow_name}}" has reached {{elapsed_percent}}% of its {{sla_hours}}-hour SLA.

Entity: {{entity_name}}
Due in: {{remaining_hours}} hours

Please take action: {{app_url}}

This is an automated SLA warning.','SLA_WARNING_EMAIL_030b4d','sla','sla.warning','active'),
('04211184-52a8-4d21-bd01-3bc2567107f6','["registration_reference","applicant_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Received (Applicant)','registration.received','in_app','Registration received | {{registration_reference}}','Your registration request {{registration_reference}} has been received and is awaiting review. No action is required at this time.','REGISTRATION_RECEIVED_IN_APP_042111','registration','registration.received','active'),
('0518d1ac-940f-485b-b1e3-8c0b95a2b15a','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application More Info Requested','application.more_info_requested','in_app','More info requested on {{application_number}}','Additional information requested by reviewer on application {{application_number}}.','APPLICATION_MORE_INFO_REQUESTED_IN_APP_0518d1','application','application.more_info_requested','active'),
('058f82df-4217-4dcf-8628-8a37af1f6939','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Screening run completed with results (in_app)','fp.screening_completed','in_app','Screening completed: {{individual_name}}','Screening for {{individual_name}} completed with result {{screening_result}} ({{hit_count}} potential matches).','FP_SCREENING_COMPLETED_IN_APP','fit_and_proper','fp.screening_completed','active'),
('06050f7d-a0d3-4259-8d23-018e79a6f4b1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Pattern detected across complaints (in_app)','conduct.pattern_alert','in_app','Complaint pattern alert: {{pattern_label}}','A pattern was detected across {{complaint_count}} complaints ({{pattern_label}}). Review for possible systemic issues.','CONDUCT_PATTERN_ALERT_IN_APP','conduct','conduct.pattern_alert','active'),
('063fbf24-0021-4f10-bbed-34e1fc962d8a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Reviewer saved a comment on a compliance return without changing workflow state. (in_app)','return.comment_saved','in_app','Remark recorded | {{return_reference}}','{{reviewer_name}} recorded a remark on return {{return_reference}}. Please sign in to review it.','RETURN_COMMENT_SAVED_IN_APP','return','return.comment_saved','active'),
('0694756f-368e-4469-81ba-164781fae241','["license_number","new_valid_until"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'License Renewal Approved','license.renewal_approved','email','Licence renewal approved | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has considered your renewal request and the renewal has been approved. The licence is now valid until {{new_valid_until}}.

Action required
Please sign in to the Regulatory Portal to review the updated licence record and to download the renewed certificate once it is available.

What happens next
The conditions attaching to the licence continue to apply. Please continue to meet the applicable reporting obligations and to notify the Authority of any material change to your particulars. A further renewal reminder will be issued in advance of the next renewal date.

Regards,
{{app_name}}','LICENSE_RENEWAL_APPROVED_EMAIL_069475','license','license.renewal_approved','active'),
('06a7cefd-2ff5-4425-b1df-2d06ab0d8a2c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Repeated dispatch failure for the same event (in_app)','system_health.dispatch_failure_repeated','in_app','Repeated dispatch failure: {{event_key}}','Event {{event_key}} has failed to dispatch {{failure_count}} times. Latest error: {{error_message}}.','SYSTEM_HEALTH_DISPATCH_FAILURE_REPEATED_IN_APP','system','system_health.dispatch_failure_repeated','active'),
('06b45bc2-6f1e-404c-938e-1645117e3316','["license_number","old_status","new_status","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'License Status Changed (Email)','license.status_changed','email','Regulatory decision concerning licence {{license_number}}','We are writing regarding licence number {{license_number}}.

A regulatory decision concerning the licence has been issued and recorded by the Authority. The status of the licence has changed from {{old_status}} to {{new_status}}.

{{#comments}}Remarks recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal communication in full, together with any requirement, condition or timeframe applying to you as a result of the decision.

What happens next
The obligations arising from the decision, and any right of review or appeal available under the governing legislation, are set out in the formal communication. Please quote licence number {{license_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','LICENSE_STATUS_CHANGED_EMAIL_06b45b','license','license.status_changed','active'),
('073f693f-c609-4b53-830e-362981883095','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Complaint outcome released (in_app)','complaint.outcome_released','in_app','Complaint outcome issued | {{complaint_number}}','The outcome of complaint {{complaint_number}} has been issued: {{outcome}}. Please sign in to review the communication in full.','COMPLAINT_OUTCOME_RELEASED_IN_APP','conduct','complaint.outcome_released','active'),
('0789f674-b1af-4ad8-b4b3-e036bc4b2cf5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Screening run completed with results (email)','fp.screening_completed','email','Screening completed: {{individual_name}}','Screening for {{individual_name}} completed with result {{screening_result}} ({{hit_count}} potential matches).','FP_SCREENING_COMPLETED_EMAIL','fit_and_proper','fp.screening_completed','active'),
('07ba5074-c721-457e-a176-c798bcaa94ae','[]',true,NULL,NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00','high',1,1,NULL,NULL,'RFI returned for rework (email)','complaint.rfi_rejected','email','Information request returned for complaint {{complaint_number}}','The information request drafted on complaint {{complaint_number}} was returned for rework. Reason: {{rejection_reason}}',NULL,'complaint','complaint.rfi_rejected','active'),
('085a113f-3258-4523-908e-ecca48ed090a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Examination team assignment (in_app)','prudential.examination_assigned','in_app','Examination assigned: {{entity_name}}','You have been assigned to the {{examination_type}} examination of {{entity_name}} starting {{start_date}}.','PRUDENTIAL_EXAMINATION_ASSIGNED_IN_APP','prudential','prudential.examination_assigned','active'),
('08994b56-fd4f-4900-8e31-bbba1f9a842c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A thread response deadline is approaching (in_app)','correspondence.sla_near_breach','in_app','Response deadline approaching — {{reference}}','{{subject}} is due by {{due_at}}','CORRESPONDENCE_SLA_NEAR_BREACH_IN_APP','communications','correspondence.sla_near_breach','active'),
('0964751e-9bc8-40b9-b41f-d48a0dc0953b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Case ready for committee consideration (in_app)','fp.committee_ready','in_app','Committee ready: {{individual_name}}','The fit and proper case for {{individual_name}} is ready for committee consideration on {{meeting_date}}.','FP_COMMITTEE_READY_IN_APP','fit_and_proper','fp.committee_ready','active'),
('097b994d-607c-42a4-ac1b-c2d830a62a24','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Return overdue (in_app)','return.overdue','in_app','Return overdue | {{return_name}}','The return {{return_name}} for {{return_period}} {{return_year}} was due by {{due_date}} and has not been received. Please file it without further delay.','RETURN_OVERDUE_IN_APP','return','return.overdue','active'),
('0a353def-f5aa-4e20-98ec-35a18f57dcb1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Personal questionnaire invitation issued (email)','fp.pq_invitation','email','Fit and proper questionnaire required | {{source_reference}}','We are writing in connection with the fit and proper assessment of {{individual_name}}, undertaken by the Authority in relation to reference {{source_reference}}.

To enable the assessment to proceed, a personal questionnaire and the accompanying declarations are required.

Action required
Please sign in to the Regulatory Portal, complete each section of the fit and proper questionnaire and upload the supporting documents requested. The information provided must be complete and accurate, and any matter that may be relevant to the assessment should be disclosed.

Deadline
Please submit the completed questionnaire by {{due_date}}. If you are unable to meet that date, please advise the Authority through the portal, stating the reason.

What happens next
Once the questionnaire and supporting documents are received, the Authority will carry out its assessment and will contact you if any clarification is required. The determination will be communicated to you in due course.

Regards,
{{app_name}}','FP_PQ_INVITATION_EMAIL','fit_and_proper','fp.pq_invitation','active'),
('0ab7d4f3-1b90-46a2-980e-ba931b20f103','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Application escalated to supervisor (email)','application.escalated_to_supervisor','email','Application escalated for senior review | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer.

Action required
Please review the application file in the Regulatory Portal and progress the matter in accordance with the applicable assessment procedure.

Regards,
{{app_name}}','APPLICATION_ESCALATED_TO_SUPERVISOR_EMAIL','licensing','application.escalated_to_supervisor','active'),
('0c6b8d60-29b8-4434-8ebe-91694c7e1991','[]',true,NULL,NULL,'2026-08-06T10:27:14.083424+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Complaint information request dispatched (email)','complaint.rfi_issued','email','Information required | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}, which is currently under consideration by the Authority.

In order to progress the matter, the Authority requires further information.{{#question_count}} A total of {{question_count}} item(s) have been raised for response.{{/question_count}}

Action required
Please sign in to the Regulatory Portal, open the information request recorded against complaint {{complaint_number}} and provide a response to each item together with any supporting documents.

Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its consideration of the matter and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}',NULL,'complaint','complaint.rfi_issued','active'),
('0c8ce55c-0622-43d5-a0a1-d32f6703c243','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Fired when a complaint is closed. (email)','complaint.closed','email','Complaint closed | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has completed its handling of this matter and the complaint has now been closed.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No action is required from you. Please sign in to the Regulatory Portal if you wish to review the record of the matter.

What happens next
The matter will remain on the Authority''s records and may inform its ongoing supervision of the entity concerned. Should you wish to raise a new matter, a fresh complaint may be submitted through the portal.

Regards,
{{app_name}}','COMPLAINT_CLOSED_EMAIL','complaint','complaint.closed','active'),
('0d62c322-999d-4327-a7c3-95b271ed4e82','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A prudential remediation action has been assigned. (in_app)','prudential_action_assigned','in_app','Action assigned: {{action_title}}','You have been assigned prudential action "{{action_title}}" for {{entity_name}}.','PRUDENTIAL_ACTION_ASSIGNED_IN_APP','prudential_action_assigned','prudential_action_assigned','active'),
('0dde150c-d275-4774-bb1b-46f4c6919281','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Prudential threshold breach detected. (email)','prudential_breach_detected','email','[Prudential] {{severity}} threshold breach for {{entity_name}}','A {{severity}} prudential breach on metric {{metric_key}} was detected for {{entity_name}} (value {{value}} vs threshold {{threshold_value}}).','PRUDENTIAL_BREACH_DETECTED_EMAIL','prudential_breach_detected','prudential_breach_detected','active'),
('0e377272-fdea-4ce1-8f5a-a5aa41916578','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration enters a new workflow step (in_app)','registration.step_entered','in_app','Registration {{registration_reference}} reached step {{step_name}}','Registration {{registration_reference}} is now at step {{step_name}}.','REGISTRATION_STEP_ENTERED_IN_APP','registration','registration.step_entered','active'),
('0e5d53ec-ff43-468f-a0ec-a223a7f7d0f6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'An internal note was posted on a thread (in_app)','correspondence.internal_message_posted','in_app','Internal note on {{reference}}','{{actor}} posted an internal note on: {{subject}}','CORRESPONDENCE_INTERNAL_MESSAGE_POSTED_IN_APP','communications','correspondence.internal_message_posted','active'),
('0e7a3785-7d6d-4949-8e25-da90127104cb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Complaint investigation past its SLA (email)','complaint.investigation_overdue','email','Overdue investigation: {{complaint_number}}','The investigation of complaint {{complaint_number}} is overdue (SLA {{sla_due_at}}).','COMPLAINT_INVESTIGATION_OVERDUE_EMAIL','conduct','complaint.investigation_overdue','active'),
('0f58519b-3fb3-43e7-9fb4-ec435b5e4b5d','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Registration Escalated','registration.escalated','in_app','Registration {{registration_number}} escalated','Registration {{registration_number}} was escalated at step {{step_name}}.','REGISTRATION_ESCALATED_IN_APP_0f5851','registration','registration.escalated','active'),
('0ff14ce0-961a-4f71-91ac-fe2a9ac8843d','["return_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Reviewed (Email)','compliance.return_reviewed','email','Return review completed | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

The Authority has completed its review of the return.

{{#comments}}Remarks recorded by the reviewer
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded against the return, together with any remarks and any follow-up requirement noted by the reviewer.

What happens next
Where the return has been accepted, no further action is required in respect of this reporting period. Where a correction or clarification is required, a separate request will be issued to you through the portal.

Regards,
{{app_name}}','COMPLIANCE_RETURN_REVIEWED_EMAIL_0ff14c','compliance','compliance.return_reviewed','active'),
('101fb449-0510-4f4b-aecc-747e41021564','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Resubmission Requested','application.resubmission_requested','in_app','Resubmission required | {{application_number}}','Application {{application_number}} requires resubmission. Please review the matters raised in the Regulatory Portal, correct the application and resubmit it.','APPLICATION_RESUBMISSION_REQUESTED_IN_APP_101fb4','application','application.resubmission_requested','active'),
('10b4f3ef-c375-40a4-abfe-771e35c32407','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Workflow Action Taken on Return','return.workflow_action_taken','in_app','Action on return {{return_name}}','{{action_label}} performed on return {{return_name}}.','RETURN_WORKFLOW_ACTION_TAKEN_IN_APP_10b4f3','return','return.workflow_action_taken','active'),
('10d7adb9-49b1-4f59-b237-0d1e2d5938f8','["workflow_name","step_name","entity_name","sla_hours","overdue_hours","escalation_role","app_url"]',true,NULL,NULL,'2026-06-18T07:51:23.397337+00:00','2026-06-18T07:51:23.397337+00:00','medium',1,1,NULL,NULL,'SLA Breached (Email)','sla.breach','email','SLA breached: {{step_name}} for {{entity_name}}','Hello,

The approval step "{{step_name}}" in workflow "{{workflow_name}}" has breached its {{sla_hours}}-hour SLA.

Entity: {{entity_name}}
Overdue by: {{overdue_hours}} hours
Escalation recipient: {{escalation_role}}

Please take action immediately: {{app_url}}

This is an automated SLA breach notification.','SLA_BREACH_EMAIL_10d7ad','sla','sla.breach','active'),
('10e695f5-11c3-47ab-b02b-cd794a459c17','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'A thread response deadline has been breached (email)','correspondence.sla_breached','email','Response deadline breached — {{reference}}','{{subject}} passed its response deadline on {{due_at}}','CORRESPONDENCE_SLA_BREACHED_EMAIL','communications','correspondence.sla_breached','active'),
('1138d3d7-6138-40cd-9b1d-fdf479e2c98e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Determination dispatched to the individual/entity (in_app)','fp.determination_dispatched','in_app','Fit and proper determination issued | {{individual_name}}','The Authority has issued its fit and proper determination in respect of {{individual_name}}. Outcome: {{outcome}}. Please sign in to review the formal communication securely.','FP_DETERMINATION_DISPATCHED_IN_APP','fit_and_proper','fp.determination_dispatched','active'),
('12f8ec63-e931-4291-b4be-6ac5949f5e08','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Committee decision recorded (email)','fp.committee_decision','email','Committee decision: {{individual_name}}','The committee recorded the decision "{{decision}}" for {{individual_name}}.','FP_COMMITTEE_DECISION_EMAIL','fit_and_proper','fp.committee_decision','active'),
('13b83e9e-4ca8-4de7-8bba-0f8fbc5132c5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration step is assigned to a reviewer (email)','registration.step_assigned','email','New registration assigned: {{registration_reference}}','You have been assigned to review registration {{registration_reference}} at step {{step_name}} (workflow {{workflow_name}} v{{workflow_version}}).','REGISTRATION_STEP_ASSIGNED_EMAIL','registration','registration.step_assigned','active'),
('13ca8200-67d4-4a4b-b4ae-0ebb6b51a815','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration More Info Requested (Email)','registration.more_info_requested','email','Information required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

As part of that review, additional information is required before the request can be progressed.

{{#reviewer_comments}}Information required
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal and provide the information and supporting documents requested{{#reviewer_name}}, as set out by {{reviewer_name}}{{/reviewer_name}}.

What happens next
Once your response is received, the Authority will continue its review of your registration request.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','REGISTRATION_MORE_INFO_REQUESTED_EMAIL_13ca82','registration','registration.more_info_requested','active'),
('1400f70c-d69f-43d1-a522-654db43f971e','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Sent Back (Email)','return.send_back','email','Return returned for correction | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been returned to you for correction at the {{workflow_step_name}} stage so that the matters identified during review may be addressed.

{{#action_comments}}Matters to be addressed
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, correct the return as indicated, ensure the reported figures reconcile and resubmit the return.

What happens next
Once your resubmission is received, the review will resume from the stage at which the return was returned.

Regards,
{{app_name}}','RETURN_SEND_BACK_EMAIL_1400f7','return','return.send_back','active'),
('15050c44-d0b6-41cd-b80a-cbc19226d44a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Complaint outcome released (email)','complaint.outcome_released','email','Complaint outcome issued | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the outcome communication in full, together with any explanation of the basis on which the Authority reached its conclusion.

What happens next
Where further steps are available to you, these are set out in the outcome communication. The Authority may be limited in the information it can disclose concerning a regulated entity. Please quote reference {{complaint_number}} in any further communication on this matter.

Regards,
{{app_name}}','COMPLAINT_OUTCOME_RELEASED_EMAIL','conduct','complaint.outcome_released','active'),
('151b1742-2590-4193-998e-c829b27d3d57','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Escalation resolved with narrative (email)','escalation.resolved','email','Escalation resolved: {{escalation_ref}}','Escalation {{escalation_ref}} was resolved by {{actor_name}}. {{resolution_narrative}}','ESCALATION_RESOLVED_EMAIL','system','escalation.resolved','active'),
('1554f820-f947-4727-a439-66d3a79c6908','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Internal user role assignment changed (email)','user.role_changed','email','Role change: {{target_user_name}}','Roles for {{target_user_name}} were changed ({{change_summary}}) by {{actor_name}}.','USER_ROLE_CHANGED_EMAIL','administration','user.role_changed','active'),
('15dcb632-d1c4-491d-acdd-b7806c240bdd','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Complaint priority or severity changed (email)','complaint.priority_changed','email','Priority changed: {{complaint_number}}','Complaint {{complaint_number}} priority changed from {{old_priority}} to {{new_priority}} by {{actor_name}}.','COMPLAINT_PRIORITY_CHANGED_EMAIL','conduct','complaint.priority_changed','active'),
('15e9cdf2-c3cb-42fa-a2e5-10bf975d3fb9','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return More Information Requested (Email)','return.more_info_requested','email','More information requested for return {{return_name}}','Dear {{entity_name}},

Reviewer {{reviewer_name}} has requested more information for your return "{{return_name}}" ({{period}} {{year}}).

Details:
{{comments}}

Portal: {{portal_link}}','RETURN_MORE_INFO_REQUESTED_EMAIL_15e9cd','return','return.more_info_requested','active'),
('16899368-1263-4c3d-bffa-868b901410a9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct action is overdue (email)','conduct_action_overdue','email','Action overdue: {{title}}','Action {{title}} is overdue since {{due_date}}.','CONDUCT_ACTION_OVERDUE_EMAIL','conduct_action_overdue','conduct_action_overdue','active'),
('168e7669-03ab-477c-afe9-418f88d0739e','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Workflow Action Taken on Registration (Email)','registration.workflow_action_taken','email','Update on registration {{registration_number}}: {{action_label}}','Dear {{applicant_name}},

Action "{{action_label}}" was performed on your registration {{registration_number}} by {{actor_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_url}}','REGISTRATION_WORKFLOW_ACTION_TAKEN_EMAIL_168e76','registration','registration.workflow_action_taken','active'),
('16e39cfc-1a9b-4d0d-b0ac-7fdae2b99954','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct action was completed (email)','conduct_action_completed','email','[Market Conduct] Action completed — {{title}}','Hello,

A supervisory action has been marked completed.

Action: {{title}}
Outcome: {{outcome}}

Completion notes:
{{completion_notes}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','CONDUCT_ACTION_COMPLETED_EMAIL','conduct_action_completed','conduct_action_completed','active'),
('17cde4b4-8293-410f-971b-80cc18dfb6d1','["license_number","initiated_by_name","new_valid_until"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-06-19T07:53:14.065373+00:00','medium',1,1,NULL,NULL,'License Renewal Requested (In-App)','license.renewal_requested','in_app','Renewal requested for {{license_number}}','{{initiated_by_name}} requested renewal of {{license_number}} until {{new_valid_until}}.','LICENSE_RENEWAL_REQUESTED_IN_APP_17cde4','license','license.renewal_requested','active'),
('1850d5ed-058c-4075-8ebc-440d038834b0','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation rule created, updated or deactivated (email)','escalation_rule.changed','email','Escalation rule {{change_type}}: {{rule_name}}','Escalation rule "{{rule_name}}" was {{change_type}} by {{actor_name}}.','ESCALATION_RULE_CHANGED_EMAIL','administration','escalation_rule.changed','active'),
('185a0154-e101-4a17-b596-6cb910145a66','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'An internal note was posted on a thread (email)','correspondence.internal_message_posted','email','Internal note on {{reference}}','{{actor}} posted an internal note on: {{subject}}','CORRESPONDENCE_INTERNAL_MESSAGE_POSTED_EMAIL','communications','correspondence.internal_message_posted','active'),
('1860d584-1bd5-42b1-b8d2-57ea20fca161','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notify reviewers and admins when a return is resubmitted after edits. (email)','return.resubmitted','email','Return Resubmitted for Review - {{return_unique_id}}','Return ID: {{return_unique_id}}
Return: {{return_name}}
Entity: {{entity_name}}
Resubmitted by: {{actor_name}} ({{actor_email}})
Previous status: {{previous_status}}
New status: {{new_status}}
Edit reason: {{edit_reason}}
Resubmitted at: {{resubmitted_at}}','RETURN_RESUBMITTED_EMAIL','return','return.resubmitted','active'),
('191f933a-3262-4d52-8049-1d49b93ecd17','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'First successful delivery of a new schedule (in_app)','report.first_delivery_success','in_app','Schedule confirmed: {{report_name}}','The schedule for "{{report_name}}" delivered successfully for the first time. Future runs will follow {{schedule_summary}}.','REPORT_FIRST_DELIVERY_SUCCESS_IN_APP','reporting','report.first_delivery_success','active'),
('199cd816-de6d-48f8-8e11-02897c05899d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Licence certificate issued (in_app)','license.certificate_issued','in_app','Licence certificate available | {{license_number}}','The certificate for licence {{license_number}} is now available in the Regulatory Portal for download.','LICENSE_CERTIFICATE_ISSUED_IN_APP','licensing','license.certificate_issued','active'),
('19a261c0-0c27-40ca-a35f-932a8ff89af6','["receipt_number","amount","currency","application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Received (Email)','payment.received','email','Payment received | {{application_number}}','We are writing to confirm that a payment of {{currency}} {{amount}} has been received in connection with application {{application_number}}{{#receipt_number}} and recorded under receipt number {{receipt_number}}{{/receipt_number}}.

Please note that receipt of the payment is recorded; verification and reconciliation by the Authority may follow separately. You will be notified once the payment has been verified.

Action required
No action is required from you at this time. Please retain this confirmation and the receipt number for your records.

What happens next
Once the payment is verified, the application will continue through the assessment process and you will be notified of any further requirements.

Regards,
{{app_name}}','PAYMENT_RECEIVED_EMAIL_19a261','payment','payment.received','active'),
('19bdd5b9-be98-4f8f-bbe3-e0ee6992d3a4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Entity responded to a complaint information request (email)','complaint.rfi_responded','email','Response received: complaint {{complaint_number}}','{{entity_name}} responded to the information request on complaint {{complaint_number}}.','COMPLAINT_RFI_RESPONDED_EMAIL','conduct','complaint.rfi_responded','active'),
('1a493177-f3ae-4521-b048-7d70d0269d49','["full_name","email","entity_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Secondary User Created (Email)','entity.secondary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

Your access permits you to work on regulatory filings and correspondence for the entity in accordance with the permissions assigned to you by the entity''s primary user.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

If you were not expecting this notification, please contact the Authority or the primary user of your organisation without delay.

Regards,
{{app_name}}','ENTITY_SECONDARY_USER_CREATED_EMAIL_1a4931','entity','entity.secondary_user_created','active'),
('1ace7d1c-a6b5-4a8a-901e-1f75377679e3','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'License expiring soon reminder (in_app)','license.expiring_soon','in_app','License {{license_number}} expires in {{days_until_expiry}} day(s)','Your license {{license_number}} expires on {{valid_until}} ({{days_until_expiry}} days remaining). Please initiate renewal.','LICENSE_EXPIRING_SOON_IN_APP','license','license.expiring_soon','active'),
('1aee58cf-d38c-48de-b7b2-962a029ce13c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notify reviewers and admins when a return is submitted for review. (email)','return.submitted','email','Return Submitted for Review - {{return_unique_id}}','Return ID: {{return_unique_id}}
Return: {{return_name}}
Period: {{return_period}} {{return_year}}
Entity: {{entity_name}}
Submitted by: {{submitted_by_name}} ({{submitted_by_email}})
Status: {{new_status}}','RETURN_SUBMITTED_EMAIL','return','return.submitted','active'),
('1baa554f-4494-4d19-9cdc-0b3e40fb8528','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Integration failure threshold breached (in_app)','system_health.integration_failure','in_app','Integration failing: {{integration_key}}','Integration {{integration_key}} recorded {{failure_count}} failures in {{window_label}}. Latest error: {{error_message}}.','SYSTEM_HEALTH_INTEGRATION_FAILURE_IN_APP','system','system_health.integration_failure','active'),
('1ddcb543-e714-4bc6-aa0d-fd0109b48d46','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'AI processing failure (email)','ai.processing_failed','email','AI processing failed: {{job_label}}','AI processing for {{job_label}} failed: {{error_message}}.','AI_PROCESSING_FAILED_EMAIL','reporting','ai.processing_failed','active'),
('20286196-395a-4f58-89da-5d229c740dab','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Prudential assessment approved. (email)','prudential_assessment_approved','email','[Prudential] Assessment approved for {{entity_name}}','Prudential assessment for {{entity_name}} was approved with overall rating {{overall_rating}}.','PRUDENTIAL_ASSESSMENT_APPROVED_EMAIL','prudential_assessment_approved','prudential_assessment_approved','active'),
('20a6d3ed-a9ca-48be-ba0b-8ebb0f591082','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'An entity replied on a communication thread (email)','correspondence.external_response_received','email','Response received on {{reference}}','{{actor}} replied on: {{subject}}','CORRESPONDENCE_EXTERNAL_RESPONSE_RECEIVED_EMAIL','communications','correspondence.external_response_received','active'),
('223b04f0-4667-4eb1-9664-e583fb52f873','["application_number","license_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Final Approved','application.final_approved','in_app','Application approved | {{application_number}}','Application {{application_number}} has been approved and licence {{license_number}} has been issued. Please sign in to the Regulatory Portal to review your licence details.','APPLICATION_FINAL_APPROVED_IN_APP_223b04','application','application.final_approved','active'),
('22a8abae-d5e7-454c-ac7c-abc3e2a01abc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Prudential escalation created. (email)','prudential_escalation_created','email','[Prudential] Escalation raised for {{entity_name}}','A prudential escalation has been raised for {{entity_name}}. Reason: {{reason}}','PRUDENTIAL_ESCALATION_CREATED_EMAIL','prudential_escalation_created','prudential_escalation_created','active'),
('23659bef-689c-4aff-8324-9be3a2456c00','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Reviewer saved a comment on a registration without changing workflow state. (in_app)','registration.comment_saved','in_app','Reviewer remark | {{registration_reference}}','A reviewer has recorded a remark on registration {{registration_reference}}. Please sign in to review it.','REGISTRATION_COMMENT_SAVED_IN_APP','registration','registration.comment_saved','active'),
('23e6ff58-6b01-4416-9cfb-53f2223e6377','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Remediation action due soon (email)','prudential.remediation_due','email','Remediation action due | {{entity_name}}','We are writing in connection with the remediation actions agreed or required in respect of {{entity_name}}.

The action "{{action_title}}" falls due on {{due_date}}.

Action required
Please sign in to the Regulatory Portal, record the progress made on the action and upload the evidence of completion required. Where the action cannot be completed by the date stated, please record the reason and the revised timeframe proposed.

Deadline
A response is required by {{due_date}}.

What happens next
The Authority will review the evidence submitted and will confirm whether the action can be closed. Outstanding remediation actions remain subject to supervisory follow-up.

Regards,
{{app_name}}','PRUDENTIAL_REMEDIATION_DUE_EMAIL','prudential','prudential.remediation_due','active'),
('2423d3ff-ad98-4178-9beb-082f629fa465','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'License has been suspended (email)','license.suspended','email','License {{license_number}} suspended','Hello,

License {{license_number}} ({{license_type}}) has been suspended.
Reason: {{reason}}

Please log in to {{app_url}}/licenses/{{license_id}} for details.

If you have questions, contact support.','LICENSE_SUSPENDED_EMAIL','license','license.suspended','active'),
('2426213c-d08c-453f-bf22-669c00bbfd72','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Decision package ready for issue (email)','application.decision_ready','email','Decision ready: {{application_number}}','The decision package for application {{application_number}} is ready for dispatch.','APPLICATION_DECISION_READY_EMAIL','licensing','application.decision_ready','active'),
('250ac927-0a0e-432e-9c28-a5364c37e221','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Examination notice issued to entity (in_app)','prudential.examination_notice_issued','in_app','Examination notice issued | {{entity_name}}','The Authority has issued an examination notice for {{entity_name}}, commencing {{start_date}}. Please sign in to review the notice and the information requested.','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_IN_APP','prudential','prudential.examination_notice_issued','active'),
('25572a65-6952-4de6-826f-e17ed855b800','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Analyst has overridden or escalated an AI assessment recommendation (email)','application.ai_overridden','email','AI recommendation {{decision}}','Analyst {{decision}} the AI recommendation on application {{application_reference}}. Justification: {{justification}}','APPLICATION_AI_OVERRIDDEN_EMAIL','application','application.ai_overridden','active'),
('25c40152-589e-4eae-9583-f7e09b76065d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Legal review completed (email)','application.legal_review_completed','email','Legal review completed: {{application_number}}','Legal review for application {{application_number}} is complete. Outcome: {{outcome}}.','APPLICATION_LEGAL_REVIEW_COMPLETED_EMAIL','licensing','application.legal_review_completed','active'),
('25fefc7b-2e75-41bf-b9e7-5128ae63e993','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_cancelled (email)','conduct_action_cancelled','email','[Market Conduct] Action cancelled — {{title}}','Hello,

A supervisory action has been cancelled.

Action: {{title}}

Cancellation reason:
{{cancellation_reason}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','CONDUCT_ACTION_CANCELLED_EMAIL','conduct_action_cancelled','conduct_action_cancelled','active'),
('263d19e7-2ac3-43c5-b697-6abc0434994c','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Resubmission Requested','registration.resubmission_requested','in_app','Resubmission required | {{registration_reference}}','Registration {{registration_reference}} requires resubmission. Please review the matters raised and resubmit through the portal.{{#portal_url}} {{portal_url}}{{/portal_url}}','REGISTRATION_RESUBMISSION_REQUESTED_IN_APP_263d19','registration','registration.resubmission_requested','active'),
('26fd0af5-5b73-4c2f-9104-44cf466e00e4','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',true,NULL,NULL,'2026-06-19T07:36:35.898546+00:00','2026-06-19T07:36:35.898546+00:00','medium',1,1,NULL,NULL,'Application Assigned (Post-Submission)','application.assigned_post_submission','email','Application {{unique_id}} assigned to you for review','Hello {{recipient_name}},

The submitted application "{{entity_name}}" ({{unique_id}}) has been assigned to you by {{assigned_by}} for review and action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','APPLICATION_ASSIGNED_POST_SUBMISSION_EMAIL_26fd0a','application','application.assigned_post_submission','active'),
('27a0238b-62e6-4b24-823d-f07e59e0018a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'A thread is awaiting a response (in_app)','correspondence.awaiting_response','in_app','Response required | {{reference}}','A response is awaited on correspondence {{reference}} regarding {{subject}}. Please sign in to reply.','CORRESPONDENCE_AWAITING_RESPONSE_IN_APP','communications','correspondence.awaiting_response','active'),
('27fde0ba-4fad-4356-b44f-85870a97b66b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notifies admins of a new registration submission (in_app)','registration.new_submission','in_app','New registration submitted: {{registration_reference}}','A new registration {{registration_reference}} was submitted by {{applicant_name}}.','REGISTRATION_NEW_SUBMISSION_IN_APP','registration','registration.new_submission','active'),
('28006e5a-f1da-463f-85fc-0051734058be','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct action is overdue (in_app)','conduct_action_overdue','in_app','Action overdue: {{title}}','Action {{title}} is overdue since {{due_date}}.','CONDUCT_ACTION_OVERDUE_IN_APP','conduct_action_overdue','conduct_action_overdue','active'),
('2836167c-0e72-42d3-ba59-c1f85f830a26','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Admin-triggered notice that a new form version is available to licensees/PPOC users (email)','form_version.published','email','Form version update: {{form_name}} (v{{semantic_version}})','Hello,

Version v{{semantic_version}} of the form "{{form_name}}" is now available.{{effective_line}}

Please sign in to review the updated form: {{app_url}}

Regards,
Regulatory Portal','FORM_VERSION_PUBLISHED_EMAIL','form_version','form_version.published','active'),
('28841d8e-4b76-4f13-b210-9c2587afea54','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Sent to the applicant when correction is required (in_app)','registration.correction_required','in_app','Correction required | {{registration_reference}}','Registration {{registration_reference}} requires correction before it can proceed. Please sign in, address the matters raised and resubmit.{{#portal_url}} {{portal_url}}{{/portal_url}}','REGISTRATION_CORRECTION_REQUIRED_IN_APP','registration','registration.correction_required','active'),
('29258641-2055-4bfc-b50f-0df151aaa69b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'License has been suspended (in_app)','license.suspended','in_app','License {{license_number}} suspended','Your license {{license_number}} has been suspended. Reason: {{reason}}','LICENSE_SUSPENDED_IN_APP','license','license.suspended','active'),
('2931afbe-45bd-4318-b1bd-21ad24f6e996','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Licence variation approved (in_app)','license.varied','in_app','Licence varied | {{license_number}}','A variation has been recorded on licence {{license_number}}. Please sign in to review the amended licence particulars.','LICENSE_VARIED_IN_APP','licensing','license.varied','active'),
('29df7b32-ac5d-488e-beba-e92ff6aee012','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A high or critical severity complaint was recorded (in_app)','conduct_high_severity_complaint','in_app','High-severity complaint: {{complaint_number}}','Complaint {{complaint_number}} was classified as {{severity}}.','CONDUCT_HIGH_SEVERITY_COMPLAINT_IN_APP','conduct_high_severity_complaint','conduct_high_severity_complaint','active'),
('29e0c75a-515a-4c5c-b1aa-adf2fecd2fe7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Examination finding recorded (in_app)','prudential.examination_finding_recorded','in_app','Examination finding recorded | {{entity_name}}','A {{severity_label}} examination finding has been recorded for {{entity_name}}: {{finding_title}}. Please sign in to review the finding and provide your response.','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_IN_APP','prudential','prudential.examination_finding_recorded','active'),
('2a16a060-8f89-48b8-bc88-58553124c853','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a complaint is escalated to an enforcement case. (in_app)','complaint.escalated_to_enforcement','in_app','Complaint referred to enforcement | {{complaint_number}}','Complaint {{complaint_number}} has been referred for enforcement consideration under case {{enforcement_case_number}}. Please sign in for details.','COMPLAINT_ESCALATED_TO_ENFORCEMENT_IN_APP','complaint','complaint.escalated_to_enforcement','active'),
('2ae359fb-b61c-46dd-8785-2b9a3d144d9c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A new complaint was created (email)','conduct_complaint_created','email','New complaint: {{subject}}','Complaint {{complaint_number}} created for {{entity_name}}.','CONDUCT_COMPLAINT_CREATED_EMAIL','conduct_complaint_created','conduct_complaint_created','active'),
('2b15efca-e977-4719-a1f3-3eef4784f405','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal panel assigned (email)','license_appeal.panel_assigned','email','Appeal {{appeal_reference}} referred to panel','Your appeal {{appeal_reference}} has been referred to an appeal panel. {{hearing_line}}','LICENSE_APPEAL_PANEL_ASSIGNED_EMAIL','license_appeal','license_appeal.panel_assigned','active'),
('2b9311f6-0aba-4558-adca-2584580e12a6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Notification queue backlog above threshold (email)','system_health.notification_queue_backlog','email','Notification backlog: {{backlog_count}} pending','{{backlog_count}} notifications are pending delivery (oldest {{oldest_age}}). Investigate the delivery workers.','SYSTEM_HEALTH_NOTIFICATION_QUEUE_BACKLOG_EMAIL','system','system_health.notification_queue_backlog','active'),
('2c2837e2-bb1d-4bf3-a8dc-d94f412e92e4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A new user was invited (in_app)','user.invited','in_app','Welcome to {{app_name}}','You have been invited to {{app_name}}. Use {{invite_link}} to set your password.','USER_INVITED_IN_APP','user','user.invited','active'),
('2cb4d30e-5c8a-4f56-934b-cf6c9c204afb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A high or critical severity complaint was recorded (email)','conduct_high_severity_complaint','email','High-severity complaint: {{complaint_number}}','Complaint {{complaint_number}} was classified as {{severity}}.','CONDUCT_HIGH_SEVERITY_COMPLAINT_EMAIL','conduct_high_severity_complaint','conduct_high_severity_complaint','active'),
('2d8b571d-818e-407c-aab0-b3930c4ac5d5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct investigation was opened (email)','conduct_investigation_opened','email','Investigation opened: {{allegation}}','Investigation opened for {{entity_name}}.','CONDUCT_INVESTIGATION_OPENED_EMAIL','conduct_investigation_opened','conduct_investigation_opened','active'),
('2e47882b-452a-492e-b9c1-6ff0491a9235','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration workflow starts (email)','registration.workflow_started','email','Registration {{registration_reference}} — workflow started','Hello,

Workflow {{workflow_name}} (v{{workflow_version}}) has been started for registration {{registration_reference}}.

Applicant: {{applicant_name}}
Current step: {{step_name}}
','REGISTRATION_WORKFLOW_STARTED_EMAIL','registration','registration.workflow_started','active'),
('2f7cf850-986a-41ad-bc39-27fc7afe3304','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct alert was raised (email)','conduct_alert_created','email','New conduct alert: {{title}}','Conduct alert raised for {{entity_name}}: {{title}}.','CONDUCT_ALERT_CREATED_EMAIL','conduct_alert_created','conduct_alert_created','active'),
('31d6f0c3-4e33-4f7e-ae1f-3108ab84d2b7','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',true,NULL,NULL,'2026-06-19T07:36:35.898546+00:00','2026-06-19T07:36:35.898546+00:00','medium',1,1,NULL,NULL,'Application Assigned (Pre-Submission)','application.assigned_pre_submission','email','Application {{unique_id}} assigned to you for pre-submission review','Hello {{recipient_name}},

The application "{{entity_name}}" ({{unique_id}}) has been assigned to you for pre-submission review by {{assigned_by}}.

Please review the draft and take the necessary action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','APPLICATION_ASSIGNED_PRE_SUBMISSION_EMAIL_31d6f0','application','application.assigned_pre_submission','active'),
('31f70344-0acc-43b1-a00e-075e0fed3481','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing officer assigned to an application (email)','application.officer_assigned','email','Application {{application_number}} assigned to you','You have been assigned as licensing officer for application {{application_number}} ({{applicant_name}}).','APPLICATION_OFFICER_ASSIGNED_EMAIL','licensing','application.officer_assigned','active'),
('32028b42-72e5-4e92-a3c7-b4f0e870a7f5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'An internal colleague was added to a thread (in_app)','correspondence.internal_participant_added','in_app','You were added to a communication thread','{{actor}} added you to {{reference}} — {{subject}}','CORRESPONDENCE_INTERNAL_PARTICIPANT_ADDED_IN_APP','communications','correspondence.internal_participant_added','active'),
('341e5352-bdb5-4a2a-a1b2-ea63ae4419ac','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'A regulator message was sent on a communication thread (in_app)','correspondence.external_message_sent','in_app','New correspondence | {{reference}}','The Authority has sent you a communication regarding {{subject}} under reference {{reference}}. Please sign in to read it.','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_IN_APP','communications','correspondence.external_message_sent','active'),
('34ab68d6-5995-47bd-823e-08726c91f45c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Critical prudential risks detected — supervisor attention required (in_app)','return.supervisor_escalation','in_app','ESCALATION: {{return_name}} — {{risk_level}}','{{return_name}} for {{entity_name}} has triggered a supervisor escalation. Reason: {{escalation_reason}}.','RETURN_SUPERVISOR_ESCALATION_IN_APP','return','return.supervisor_escalation','active'),
('34af6307-5419-4037-8f44-05cbb41752ab','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A thematic review was created (in_app)','conduct_thematic_review_created','in_app','Thematic review created: {{title}}','Thematic review {{title}} created.','CONDUCT_THEMATIC_REVIEW_CREATED_IN_APP','conduct_thematic_review_created','conduct_thematic_review_created','active'),
('34b95f54-7dda-4e49-8199-91e793bc25e2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Complaint priority or severity changed (in_app)','complaint.priority_changed','in_app','Priority changed: {{complaint_number}}','Complaint {{complaint_number}} priority changed from {{old_priority}} to {{new_priority}} by {{actor_name}}.','COMPLAINT_PRIORITY_CHANGED_IN_APP','conduct','complaint.priority_changed','active'),
('3519e82a-1f02-4841-8aef-b3df7176365e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirm to the submitter that a return was resubmitted successfully. (in_app)','return.resubmitted.confirmation','in_app','Return resubmitted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) was resubmitted on {{resubmitted_at}} and is now awaiting review.','RETURN_RESUBMITTED_CONFIRMATION_IN_APP','return','return.resubmitted.confirmation','active'),
('353097a4-9186-4298-bf80-f7bb31ba7e50','["application_number","amount","currency"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Required (Email)','payment.required','email','Payment required | {{application_number}}','We are writing regarding application {{application_number}}.

A prescribed fee of {{currency}} {{amount}} is payable in connection with this application. The application cannot proceed to assessment until the fee has been paid and the payment recorded.

Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment using one of the methods available to you. Where payment is made outside the portal, please upload the payment evidence against the application so that it can be verified.

What happens next
Once the payment has been received and verified by the Authority, the application will proceed to assessment and you will be notified of any further requirements.

Regards,
{{app_name}}','PAYMENT_REQUIRED_EMAIL_353097','payment','payment.required','active'),
('354ab6d8-51d9-4b3e-93a9-50fbd7965edc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Return validation failed during prudential evaluation. (email)','prudential_return_validation_failed','email','[Prudential] Return validation failed for {{entity_name}}','Return {{return_id}} for {{entity_name}} failed prudential validation with {{error_count}} error(s) and {{warning_count}} warning(s).','PRUDENTIAL_RETURN_VALIDATION_FAILED_EMAIL','prudential_return_validation_failed','prudential_return_validation_failed','active'),
('354bdaf3-e08a-473e-8844-c027ff05b6c9','["application_number","license_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Final Approved (Email)','application.final_approved','email','Application approved | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application and the application has been approved. Licence number {{license_number}} has been issued in consequence of that decision.

Action required
Please sign in to the Regulatory Portal to review the licence record, the licence certificate once available, and any conditions or ongoing obligations attaching to the licence.

What happens next
You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations. Any material change to the information provided in your application must be notified to the Authority.

Regards,
{{app_name}}','APPLICATION_FINAL_APPROVED_EMAIL_354bda','application','application.final_approved','active'),
('3772a9d5-6def-4be8-9d3b-197bcc7421df','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'The cycle scheduler opened a new Fit & Proper reassessment. (in_app)','fp_cycle_assessment_opened','in_app','Cycle reassessment opened','A new cycle-based reassessment was opened automatically.','FP_CYCLE_ASSESSMENT_OPENED_IN_APP','fp_cycle_assessment_opened','fp_cycle_assessment_opened','active'),
('37c57fa6-3e05-4778-9303-ce3c7514cc9d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirmation email to the applicant after successful application submission. (email)','application.submitted.applicant','email','Application received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm receipt of the application submitted on behalf of {{company_name}} for authorisation as {{license_type}}. The application was submitted on {{submitted_at}} and has been recorded under reference {{application_number}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}

The application will first be reviewed for completeness against the applicable licensing requirements. If any document or particular is outstanding, the Authority will issue a formal information request through the Regulatory Portal.

No action is required from you at this time. Please quote {{application_number}} in any communication with the Authority concerning this matter.

What happens next
Following the completeness review, the application will be allocated for assessment. You will be notified of any further requirements, and of the determination, through the Regulatory Portal and by email.

Regards,
{{app_name}}','APPLICATION_SUBMITTED_APPLICANT_EMAIL','application','application.submitted.applicant','active'),
('37d9dfd9-4186-4b51-a8a0-fe593d8b4f31','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Information request raised on a return (in_app)','return.rfi_raised','in_app','Information required | {{return_name}}','Additional information is required in respect of the return {{return_name}} for {{period}}. Please respond by {{due_date}}.','RETURN_RFI_RAISED_IN_APP','prudential','return.rfi_raised','active'),
('387938f6-c612-4d4b-ba0c-43d793838098','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration is resubmitted (in_app)','registration.resubmitted','in_app','Registration {{registration_reference}} resubmitted','Registration {{registration_reference}} was resubmitted by {{applicant_name}}.','REGISTRATION_RESUBMITTED_IN_APP','registration','registration.resubmitted','active'),
('38fe0abb-243c-4bd8-ac5d-0b178c4f429f','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',true,NULL,NULL,'2026-06-19T07:36:35.898546+00:00','2026-06-19T07:36:35.898546+00:00','medium',1,1,NULL,NULL,'Return Submission Assigned','return.submission_assigned','email','Return {{unique_id}} assigned to you for review','Hello {{recipient_name}},

The return submission "{{entity_name}}" ({{unique_id}}) has been assigned to you by {{assigned_by}}.

Please review and take the necessary action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','RETURN_SUBMISSION_ASSIGNED_EMAIL_38fe0a','return','return.submission_assigned','active'),
('39a53136-df6b-4de7-869f-44f381f1004b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a formal notice is issued on an enforcement case. (email)','enforcement.notice_issued','email','Formal notice issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued a formal notice in connection with enforcement case {{enforcement_case_number}}.

The notice sets out the matters of concern to the Authority, the basis on which it is issued and the action or representations required of you. For reasons of confidentiality, the notice itself is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the notice in full and to comply with the requirements and timeframes stated in it. You are advised to consider whether you wish to obtain independent professional advice.

What happens next
The Authority will consider any response or representations received within the period stated in the notice before determining the matter. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','ENFORCEMENT_NOTICE_ISSUED_EMAIL','enforcement','enforcement.notice_issued','active'),
('39e21861-81e2-4ddf-be2b-f6d88a07c1c6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation raised on the shared spine (email)','escalation.created','email','Escalation raised: {{escalation_ref}}','A {{severity}} escalation ({{escalation_type}}) was raised for {{source_reference}}. Acknowledgement due {{acknowledgement_deadline}}.','ESCALATION_CREATED_EMAIL','system','escalation.created','active'),
('3a441633-d8a6-4752-b853-0e98967d4485','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Supervisory plan created for a licensee (email)','supervisory_plan.created','email','Supervisory plan created: {{entity_name}}','A supervisory plan has been created for {{entity_name}} for cycle {{cycle}}.','SUPERVISORY_PLAN_CREATED_EMAIL','prudential','supervisory_plan.created','active'),
('3a51dfb7-a433-44e9-b159-c1c2488b99b9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation raised on the shared spine (in_app)','escalation.created','in_app','Escalation raised: {{escalation_ref}}','A {{severity}} escalation ({{escalation_type}}) was raised for {{source_reference}}. Acknowledgement due {{acknowledgement_deadline}}.','ESCALATION_CREATED_IN_APP','system','escalation.created','active'),
('3a9300fa-98d4-407a-afa9-dc2588f1963f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct investigation was closed (in_app)','conduct_investigation_closed','in_app','Investigation closed','Investigation {{investigation_id}} closed. Outcome: {{outcome}}.','CONDUCT_INVESTIGATION_CLOSED_IN_APP','conduct_investigation_closed','conduct_investigation_closed','active'),
('3bc49f80-ace9-43df-9c51-7c73ad18ae4a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Prudential breach (email)','return.breach_critical','email','Supervisory attention: reported indicator outside threshold','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, which is outside the applicable threshold of {{threshold_value}}. The matter has been recorded for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded, confirm the accuracy of the reported figures and record any explanation available to you.

What happens next
The Authority will consider the matter and may issue a formal information request, a supervisory communication or a remediation requirement. Detailed supervisory analysis is not reproduced in this email and, where applicable, is made available securely in the portal.

Regards,
{{app_name}}','RETURN_BREACH_CRITICAL_EMAIL','return','return.breach_critical','active'),
('3beb607c-90a7-430a-bcf3-8534500636fd','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Personal questionnaire invitation issued (in_app)','fp.pq_invitation','in_app','Fit and proper questionnaire required | {{source_reference}}','A fit and proper questionnaire is required for {{individual_name}} in connection with {{source_reference}}. Please complete it by {{due_date}}.','FP_PQ_INVITATION_IN_APP','fit_and_proper','fp.pq_invitation','active'),
('3c7bd23a-b433-43ae-bc24-e483867cd539','["application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Cancelled','application.cancelled','in_app','Application cancelled | {{application_number}}','Application {{application_number}} has been cancelled and is no longer under assessment. Please sign in to the Regulatory Portal if you wish to review the record.','APPLICATION_CANCELLED_IN_APP_3c7bd2','application','application.cancelled','active'),
('3ce7b2d5-e81b-41f7-96b3-f24925980813','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Case ready for committee consideration (email)','fp.committee_ready','email','Committee ready: {{individual_name}}','The fit and proper case for {{individual_name}} is ready for committee consideration on {{meeting_date}}.','FP_COMMITTEE_READY_EMAIL','fit_and_proper','fp.committee_ready','active'),
('3d61c92d-170a-4bda-95e0-d58edb918939','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Email delivery failure threshold breached (in_app)','system_health.smtp_failure_threshold','in_app','Email delivery failures: {{failure_count}} in {{window_label}}','{{failure_count}} email deliveries failed in the last {{window_label}}. Latest error: {{error_message}}.','SYSTEM_HEALTH_SMTP_FAILURE_THRESHOLD_IN_APP','system','system_health.smtp_failure_threshold','active'),
('3d8780de-6b78-41e0-a156-c921a1761aa1','["registration_reference","applicant_name","sector_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-05-11T06:29:00.474967+00:00','medium',1,1,NULL,NULL,'New Registration (Regulators)','registration.submitted','in_app','New Registration Submitted','A new registration {{registration_reference}} from {{applicant_name}} has been submitted.','REGISTRATION_SUBMITTED_IN_APP_3d8780','registration','registration.submitted','active'),
('3d8eac18-ba55-4db0-a44a-492b8cc90166','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'RFI response is due within 48 hours. (in_app)','application.rfi_near_due','in_app','Information request due shortly | {{application_number}}','The information request on application {{application_number}} is due by {{due_date}}. Please submit your response through the Regulatory Portal.','APPLICATION_RFI_NEAR_DUE_IN_APP','application','application.rfi_near_due','active'),
('3dfda524-a271-48af-bb32-b22970ef7ed2','["application_number","action_type"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Regulator Action on Application','regulator.action_taken_on_application','in_app','Assessment update | {{application_number}}','The Authority has recorded the action "{{action_type}}" on application {{application_number}}. Please sign in to the Regulatory Portal for details.','REGULATOR_ACTION_TAKEN_ON_APPLICATION_IN_APP_3dfda5','regulator','regulator.action_taken_on_application','active'),
('3e1663b7-fa98-4454-b029-955cc7faeec8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Triggered when a registration is finally rejected (email)','registration.final_rejected','email','Registration outcome | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding registration request {{registration_reference}}.

The Authority has concluded its review of the request and the registration has not been approved.

{{#reviewer_comments}}Reasons recorded by the Authority
{{reviewer_comments}}

{{/reviewer_comments}}Action required
No action is required from you in respect of this request. You may submit a fresh registration request once the matters recorded above have been addressed.

What happens next
Where you consider that the outcome should be reconsidered, please contact the Authority quoting reference {{registration_reference}}.

Regards,
{{app_name}}','REGISTRATION_FINAL_REJECTED_EMAIL','registration','registration.final_rejected','active'),
('3e38203d-0665-4230-944e-33b14d6296e8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirmation email to the applicant after successful application submission. (in_app)','application.submitted.applicant','in_app','Application submitted | {{application_number}}','Your {{license_type}} application {{application_number}} was submitted on {{submitted_at}} and is now under review. No action is required at this time.','APPLICATION_SUBMITTED_APPLICANT_IN_APP','application','application.submitted.applicant','active'),
('3fe6b842-70ed-4cd8-8235-1adafb55983f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Triggered when a registration is finally approved (email)','registration.final_approved','email','Your registration {{registration_reference}} has been approved','Congratulations {{applicant_name}},

Your registration {{registration_reference}} has been approved.
You can now access the portal at {{portal_url}}.','REGISTRATION_FINAL_APPROVED_EMAIL','registration','registration.final_approved','active'),
('40fe5a9c-281d-41e1-a668-520b1d9be5f0','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Returned for Correction','registration.returned_for_correction','in_app','Registration returned for correction | {{registration_reference}}','Registration {{registration_reference}} has been returned to you for correction at the {{step_name}} stage. Please review the remarks and resubmit.{{#portal_url}} {{portal_url}}{{/portal_url}}','REGISTRATION_RETURNED_FOR_CORRECTION_IN_APP_40fe5a','registration','registration.returned_for_correction','active'),
('41bb6a31-af12-4643-bcb2-52ba81e37f69','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when an enforcement case is closed. (email)','enforcement.case_closed','email','Enforcement case closed | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been closed by the Authority.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case, save for any continuing obligation previously imposed on you and recorded in the Regulatory Portal.

What happens next
The matter and its outcome will remain on the Authority''s records and may inform its ongoing supervision. Please quote enforcement case {{enforcement_case_number}} in any further correspondence concerning this matter.

Regards,
{{app_name}}','ENFORCEMENT_CASE_CLOSED_EMAIL','enforcement','enforcement.case_closed','active'),
('41bf2e82-8e06-48d0-8b4d-40feeddfbc9c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'A Fit & Proper determination condition is due soon. (in_app)','fp_condition_reminder','in_app','Fit and proper condition due shortly','A condition arising from a fit and proper determination is due by {{due_date}}. Please sign in to review the requirement and record your evidence of compliance.','FP_CONDITION_REMINDER_IN_APP','fp_condition_reminder','fp_condition_reminder','active'),
('41ea74f9-9102-462f-9e6b-1ff3c5550ba2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Group-wide contagion risk alert (email)','prudential.group_contagion_alert','email','Group contagion alert: {{group_name}}','Contagion risk detected across the {{group_name}} group: {{summary}}. Affected entities: {{affected_entities}}.','PRUDENTIAL_GROUP_CONTAGION_ALERT_EMAIL','prudential','prudential.group_contagion_alert','active'),
('4338fa84-b631-4fc5-9ad2-506a34168936','["step_name","entity_name","sla_hours","elapsed_percent"]',true,NULL,NULL,'2026-06-18T07:51:23.397337+00:00','2026-06-18T07:51:23.397337+00:00','medium',1,1,NULL,NULL,'SLA Warning','sla.warning','in_app','SLA warning: {{step_name}}','Step "{{step_name}}" for {{entity_name}} has used {{elapsed_percent}}% of its {{sla_hours}}h SLA.','SLA_WARNING_IN_APP_4338fa','sla','sla.warning','active'),
('43985ea7-b5bc-4788-98a5-c88a82688fb8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Triggered when any workflow action is taken on a registration (in_app)','registration.action_taken','in_app','Registration update | {{registration_reference}}','{{reviewer_name}} recorded the action "{{action_name}}" on registration {{registration_reference}} at the {{step_name}} stage.{{#reviewer_comments}} Remarks: {{reviewer_comments}}{{/reviewer_comments}}','REGISTRATION_ACTION_TAKEN_IN_APP','registration','registration.action_taken','active'),
('4438a584-a52c-406c-8390-5f34d6fc9e1e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation ownership taken or assigned (email)','escalation.ownership_assigned','email','Escalation {{escalation_ref}} assigned to you','You now own escalation {{escalation_ref}} ({{escalation_type}}). Resolution due {{resolution_deadline}}.','ESCALATION_OWNERSHIP_ASSIGNED_EMAIL','system','escalation.ownership_assigned','active'),
('448565ee-27cb-463a-b692-b2366a460253','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Triggered when a registration is finally rejected (in_app)','registration.final_rejected','in_app','Registration not approved | {{registration_reference}}','The Authority has concluded its review of registration {{registration_reference}}. The request has not been approved. Please sign in to review the reasons recorded.','REGISTRATION_FINAL_REJECTED_IN_APP','registration','registration.final_rejected','active'),
('449368e8-8c0a-4932-83a0-f371b9bee306','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notification to workflow reviewers when a new application is assigned for review. (email)','application.submitted.reviewer','email','New Application Assigned for Review - {{application_number}}','A new application has been submitted and assigned to your queue for review.

Application Number: {{application_number}}
Applicant: {{applicant_name}} ({{applicant_email}})
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Submitted On: {{submitted_at}}
Current Step: {{current_workflow_step}}

Please open the portal to review the submitted forms, supporting documents and take action.','APPLICATION_SUBMITTED_REVIEWER_EMAIL','application','application.submitted.reviewer','active'),
('459ebc2d-e0e1-47ce-b2ab-49c3d569551d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct investigation was assigned (email)','conduct_investigation_assigned','email','Investigation assigned to you','You have been assigned to investigation {{investigation_id}}.','CONDUCT_INVESTIGATION_ASSIGNED_EMAIL','conduct_investigation_assigned','conduct_investigation_assigned','active'),
('45b17be6-9486-499e-a403-e8a6fa541735','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Information request issued to the entity (email)','complaint.rfi_raised','email','Information requested on complaint {{complaint_number}}','Information has been requested from {{entity_name}} on complaint {{complaint_number}}. Response due {{due_date}}.','COMPLAINT_RFI_RAISED_EMAIL','conduct','complaint.rfi_raised','active'),
('45df650b-4317-4e29-871c-3172870f9709','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Escalation advanced to the next tier (in_app)','escalation.tier_advanced','in_app','Escalation {{escalation_ref}} now at tier {{current_tier}}','Escalation {{escalation_ref}} advanced to tier {{current_tier}} without acknowledgement. Source: {{source_reference}}.','ESCALATION_TIER_ADVANCED_IN_APP','system','escalation.tier_advanced','active'),
('45e9b555-eaeb-47d6-b081-6efc8e38c1b9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration workflow completes (in_app)','registration.workflow_completed','in_app','Registration workflow completed: {{registration_reference}}','Workflow {{workflow_name}} (v{{workflow_version}}) completed for registration {{registration_reference}} with status {{status}}.','REGISTRATION_WORKFLOW_COMPLETED_IN_APP','registration','registration.workflow_completed','active'),
('472239a9-4123-4673-98a0-2cb099ad3330','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notify reviewers and admins when a return is submitted for review. (in_app)','return.submitted','in_app','Return submitted for review: {{return_unique_id}}','Return {{return_unique_id}} for {{entity_name}} ({{return_name}} {{return_period}} {{return_year}}) was submitted by {{submitted_by_name}} and is awaiting review.','RETURN_SUBMITTED_IN_APP','return','return.submitted','active'),
('4741df7f-f0e3-4eb4-bce4-c0dcd1400e7c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Approval workflow version published (email)','workflow.published','email','Workflow published: {{workflow_name}}','The approval workflow "{{workflow_name}}" version {{version}} was published by {{actor_name}} and now governs new cases.','WORKFLOW_PUBLISHED_EMAIL','administration','workflow.published','active'),
('480bcb96-8201-41b4-af60-e825da2e9b4f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A prudential remediation action has been assigned. (email)','prudential_action_assigned','email','[Prudential] Action assigned: {{action_title}}','You have been assigned prudential action "{{action_title}}" for {{entity_name}}. Severity: {{severity}}.','PRUDENTIAL_ACTION_ASSIGNED_EMAIL','prudential_action_assigned','prudential_action_assigned','active'),
('48243db2-5f19-4d83-b37a-8b7720089337','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirm to the submitter that a return was submitted successfully. (in_app)','return.submitted.confirmation','in_app','Return submitted | {{return_unique_id}}','Return {{return_name}} for {{return_period}} {{return_year}} was submitted as {{return_unique_id}} and is now awaiting review. No action is required at this time.','RETURN_SUBMITTED_CONFIRMATION_IN_APP','return','return.submitted.confirmation','active'),
('48aa58bf-05ca-47a2-a0fc-c453ade94750','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A prudential stress indicator has been triggered. (in_app)','prudential_stress_indicator_triggered','in_app','Stress indicator triggered: {{label}}','Stress indicator "{{label}}" ({{severity}}) triggered for {{entity_name}} at value {{observed_value}} (threshold {{threshold_value}}).','PRUDENTIAL_STRESS_INDICATOR_TRIGGERED_IN_APP','prudential_stress_indicator_triggered','prudential_stress_indicator_triggered','active'),
('48f1754c-91a5-4601-9ce9-e4c4f260206b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Sent to assigned workflow reviewers / sector regulators when an applicant resubmits. (email)','application.resubmitted.reviewer','email','Application Resubmitted for Review - {{application_number}}','Hello {{reviewer_name}},

The applicant has resubmitted an application that requires your review.

Applicant: {{applicant_name}} ({{applicant_email}})
Application Number: {{application_number}}
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Resubmitted At: {{resubmitted_at}}
Current Step: {{current_workflow_step}}
Previous Status: {{previous_status}}

Applicant Comments: {{resubmission_comments}}

Please open the application to continue the review.

Regards,
{{company_name}}','APPLICATION_RESUBMITTED_REVIEWER_EMAIL','application','application.resubmitted.reviewer','active'),
('48f644da-14c3-433c-9538-17471c072727','["license_number","application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'License Issued','license.created','in_app','Licence issued | {{license_number}}','Licence {{license_number}} has been issued following approval of application {{application_number}}. Please sign in to review the licence record and its conditions.','LICENSE_CREATED_IN_APP_48f644','license','license.created','active'),
('48fdeb6d-aaa8-4c17-8731-7511b6cdc4df','[]',true,NULL,NULL,'2026-07-10T06:38:46.967288+00:00','2026-07-10T06:38:46.967288+00:00','medium',1,1,NULL,NULL,'Complaint Filed','complaint.filed','in_app','Complaint {{complaint_number}} received','Your complaint "{{subject}}" was received. SLA due {{sla_due_at}}.','COMPLAINT_FILED_IN_APP_48fdeb','complaint','complaint.filed','active'),
('4bddb1d6-c9ce-4e3d-8379-e88d3618de42','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct investigation was opened (in_app)','conduct_investigation_opened','in_app','Investigation opened: {{allegation}}','Investigation opened for {{entity_name}}.','CONDUCT_INVESTIGATION_OPENED_IN_APP','conduct_investigation_opened','conduct_investigation_opened','active'),
('4c50883b-a55e-4e0c-aab0-cd69c912b00d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal decided (in_app)','license_appeal.decided','in_app','Decision on appeal {{appeal_reference}}','A decision has been made on your appeal {{appeal_reference}}: {{decision_label}}.','LICENSE_APPEAL_DECIDED_IN_APP','license_appeal','license_appeal.decided','active'),
('4c5baf50-4a67-4063-9f40-7f5f07874eb1','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration More Info Requested','registration.more_info_requested','in_app','Information required | {{registration_reference}}','Additional information is required to continue the review of registration {{registration_reference}}. Please sign in to respond.{{#portal_url}} {{portal_url}}{{/portal_url}}','REGISTRATION_MORE_INFO_REQUESTED_IN_APP_4c5baf','registration','registration.more_info_requested','active'),
('4c854a71-2540-4c93-a6aa-48f1fe8b27a8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A prudential stress indicator has been triggered. (email)','prudential_stress_indicator_triggered','email','[Prudential] Stress indicator {{label}} triggered for {{entity_name}}','Stress indicator "{{label}}" ({{severity}}) was triggered for {{entity_name}}. Observed value {{observed_value}} vs threshold {{threshold_value}} on metric {{metric_key}}.','PRUDENTIAL_STRESS_INDICATOR_TRIGGERED_EMAIL','prudential_stress_indicator_triggered','prudential_stress_indicator_triggered','active'),
('4c8c8429-2fc3-450b-b355-79c1a9a205f6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A conduct alert was raised (in_app)','conduct_alert_created','in_app','New conduct alert: {{title}}','Conduct alert raised for {{entity_name}}: {{title}}.','CONDUCT_ALERT_CREATED_IN_APP','conduct_alert_created','conduct_alert_created','active'),
('4ca335bf-4dbf-458a-b0c0-babb84c6f893','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration workflow completes (email)','registration.workflow_completed','email','Registration workflow completed: {{registration_reference}}','Workflow {{workflow_name}} v{{workflow_version}} for registration {{registration_reference}} completed with status {{status}}.','REGISTRATION_WORKFLOW_COMPLETED_EMAIL','registration','registration.workflow_completed','active'),
('4db95e45-a130-4245-8c77-93e4d1ecc5f3','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application Returned for Correction (Email)','application.returned_for_correction','email','Action required: Application {{application_number}} returned for correction','Dear {{applicant_name}},

Your application {{application_number}} has been returned for correction by {{actor_name}} at step "{{step_name}}".

Reviewer remarks:
{{comments}}

Please log in, update the requested details, and resubmit.

Portal: {{portal_url}}','APPLICATION_RETURNED_FOR_CORRECTION_EMAIL_4db95e','application','application.returned_for_correction','active'),
('4e9aa7da-48c0-472a-8751-cda1ca752dd7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Fired by the SLA escalation sweep when a workflow instance passes its SLA deadline and a new escalation tier becomes due. (email)','workflow.sla_escalation','email','[SLA Escalation Tier {{tier}}] {{process_type}} overdue by {{overdue_days}} day(s)','<p>An open workflow instance is past its SLA deadline.</p><ul><li><strong>Process:</strong> {{process_type}}</li><li><strong>Tier:</strong> {{tier}}</li><li><strong>Overdue by:</strong> {{overdue_days}} day(s)</li><li><strong>SLA deadline:</strong> {{sla_deadline}}</li></ul>','WORKFLOW_SLA_ESCALATION_EMAIL','workflow','workflow.sla_escalation','active'),
('4ee1f445-355a-4431-8bee-72609f3434ce','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Escalation advanced to the next tier (email)','escalation.tier_advanced','email','Escalation {{escalation_ref}} now at tier {{current_tier}}','Escalation {{escalation_ref}} advanced to tier {{current_tier}} without acknowledgement. Source: {{source_reference}}.','ESCALATION_TIER_ADVANCED_EMAIL','system','escalation.tier_advanced','active'),
('4f133463-04d3-485a-859d-22db194a13de','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Information request issued to the entity (in_app)','complaint.rfi_raised','in_app','Information requested on complaint {{complaint_number}}','Information has been requested from {{entity_name}} on complaint {{complaint_number}}. Response due {{due_date}}.','COMPLAINT_RFI_RAISED_IN_APP','conduct','complaint.rfi_raised','active'),
('4fbb2a68-a9c6-4a97-b782-2cdd92b507d5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'SLA / escalation configuration changed — notifies only team leads mapped to the affected process_type. (in_app)','sla.configuration_updated','in_app','SLA updated: {{process_type}}','SLA for "{{process_type}}" was updated by {{updated_by_email}}. {{change_summary}}','SLA_CONFIGURATION_UPDATED_IN_APP','sla','sla.configuration_updated','active'),
('4fc1843a-e67b-4ff6-ad23-a692a2abd425','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A prudential remediation action is overdue. (in_app)','prudential_action_overdue','in_app','Action overdue: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} is overdue.','PRUDENTIAL_ACTION_OVERDUE_IN_APP','prudential_action_overdue','prudential_action_overdue','active'),
('507b5281-4920-4b0e-b41a-7dd9902cb0bc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Prudential action completed. (in_app)','prudential_action_completed','in_app','Action completed: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} has been completed.','PRUDENTIAL_ACTION_COMPLETED_IN_APP','prudential_action_completed','prudential_action_completed','active'),
('52c6704f-2787-4177-983a-62361f9f7400','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return Returned for Correction','return.returned_for_correction','in_app','Corrections requested for {{return_name}}','Corrections requested for return {{return_name}}.','RETURN_RETURNED_FOR_CORRECTION_IN_APP_52c670','return','return.returned_for_correction','active'),
('55333a56-5236-40d0-a81a-b9df80bed0ab','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Prudential assessment approved. (in_app)','prudential_assessment_approved','in_app','Assessment approved: {{entity_name}} · {{overall_rating}}','Assessment for {{entity_name}} approved with rating {{overall_rating}}.','PRUDENTIAL_ASSESSMENT_APPROVED_IN_APP','prudential_assessment_approved','prudential_assessment_approved','active'),
('559dcb28-95ea-4087-ab0c-d16ad0485073','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Return overdue (email)','return.overdue','email','Overdue regulatory return | {{return_name}}','We are writing regarding the regulatory reporting obligations of {{entity_name}}.

Our records indicate that the return {{return_name}} for the reporting period {{return_period}} {{return_year}} has not been received by the applicable due date of {{due_date}}.

Action required
Please sign in to the Regulatory Portal and file the outstanding return without further delay. If the return has already been filed, or if there is a reason for the delay, please advise the Authority through the portal so that the position can be reconciled.

What happens next
The return will be reviewed on receipt. Continued failure to file may attract the consequences provided for under the applicable reporting requirements, including late filing charges or supervisory follow-up.

Regards,
{{app_name}}','RETURN_OVERDUE_EMAIL','return','return.overdue','active'),
('5662385e-d776-4a84-93e1-7dc7c8368fcf','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Scheduled report delivery failed (in_app)','report.delivery_failed','in_app','Report delivery failed: {{report_name}}','Delivery of the scheduled report "{{report_name}}" failed: {{error_message}}. The run will be retried.','REPORT_DELIVERY_FAILED_IN_APP','reporting','report.delivery_failed','active'),
('56727bd8-735a-46aa-82d7-840814c51307','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Prudential warning (email)','return.breach_warning','email','Supervisory review of a reported indicator','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, against an applicable threshold of {{threshold_value}}. This has been noted for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded and to confirm the accuracy of the reported figures. Where the reported position is accurate, please be prepared to explain the circumstances and any measures being taken.

What happens next
The Authority may issue a further information request or supervisory communication in respect of this matter. Detailed supervisory analysis is not reproduced in this email and is available securely in the portal where applicable.

Regards,
{{app_name}}','RETURN_BREACH_WARNING_EMAIL','return','return.breach_warning','active'),
('56b76918-261f-489b-8ab2-368c7696fa30','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a formal notice is issued on an enforcement case. (in_app)','enforcement.notice_issued','in_app','Enforcement notice issued | {{enforcement_case_number}}','A formal notice has been issued under enforcement case {{enforcement_case_number}}. Please sign in to review the notice and the action required of you.','ENFORCEMENT_NOTICE_ISSUED_IN_APP','enforcement','enforcement.notice_issued','active'),
('5701607c-a39c-4a15-8de7-e226e7bb2cc7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Evidence was uploaded (in_app)','conduct_evidence_uploaded','in_app','Evidence uploaded: {{title}}','Evidence uploaded to {{context}}.','CONDUCT_EVIDENCE_UPLOADED_IN_APP','conduct_evidence_uploaded','conduct_evidence_uploaded','active'),
('5740d5e9-3140-497d-af04-4c95b8c8fb55','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Prudential assessment submitted for review. (in_app)','prudential_assessment_submitted','in_app','Assessment submitted: {{entity_name}}','A prudential assessment for {{entity_name}} has been submitted for review.','PRUDENTIAL_ASSESSMENT_SUBMITTED_IN_APP','prudential_assessment_submitted','prudential_assessment_submitted','active'),
('58ad541e-c999-4d45-8b7c-b22d99a700fd','["return_reference","reviewer_name","comments"]',true,NULL,NULL,'2026-07-23T13:27:23.54131+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Comment Saved (Email)','return.comment_saved','email','Remark recorded on return | {{return_reference}}','We are writing regarding the regulatory return recorded under reference {{return_reference}}.

A remark has been recorded on the return file by {{reviewer_name}} in the course of review.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','RETURN_COMMENT_SAVED_EMAIL_58ad54','return','return.comment_saved','active'),
('58e66735-4115-46b1-8b19-d72c0abd4cc4','["registration_reference","applicant_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Received (Applicant Email)','registration.received','email','Registration received | {{registration_reference}}','Dear {{applicant_name}},

We are writing to confirm that your registration request has been received by the Authority and recorded under reference {{registration_reference}}.

Your request will be reviewed to confirm that the particulars and supporting documents provided are complete and consistent with the Authority''s requirements. Should anything further be required, we will contact you with a formal request.

No action is required from you at this time. Please quote {{registration_reference}} in any communication with the Authority concerning this request.

What happens next
Once the review is concluded you will be notified of the outcome, or of any further information required, by email and through the portal.

Regards,
{{app_name}}','REGISTRATION_RECEIVED_EMAIL_58e667','registration','registration.received','active'),
('5b206710-57e4-4f83-910a-b68f98915f14','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A Fit & Proper screening finding was assigned for manual review. (in_app)','fp_finding_assigned','in_app','F&P finding assigned to you','A screening finding was assigned to you for manual review.','FP_FINDING_ASSIGNED_IN_APP','fp_finding_assigned','fp_finding_assigned','active'),
('5b87a1a6-03d5-4295-a0da-7c95042a57f5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A regulator response was sent on a correspondence thread (in_app)','correspondence.response_sent','in_app','Response on {{reference}}','A response has been sent on correspondence {{reference}} — {{subject}}.','CORRESPONDENCE_RESPONSE_SENT_IN_APP','correspondence','correspondence.response_sent','active'),
('5b988c5f-01e4-4a16-a0fd-eb1530c4e154','["registration_reference","applicant_name","login_url"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',4,4,NULL,NULL,'Registration Approved (Email)','registration.approved','email','Registration approved | {{registration_reference}}','Dear {{applicant_name}},

We are pleased to confirm that your registration request {{registration_reference}} has been approved by the Authority.

Your portal account is now active. You may sign in using the email address provided during registration. Where a temporary password was issued to you, you will be required to set a new password when you first sign in.

Action required
Please sign in to the Regulatory Portal to complete your profile and to proceed with the regulatory service you require.

{{#login_url}}Sign in at: {{login_url}}

{{/login_url}}What happens next
From the portal you can submit applications, respond to requests from the Authority, file regulatory returns where applicable and track the progress of each matter under its reference number.

Regards,
{{app_name}}','REGISTRATION_APPROVED_EMAIL_5b988c','registration','registration.approved','active'),
('5bb6bceb-ed00-49ca-bf0d-b2f089ce480a','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Registration Escalated (Email)','registration.escalated','email','Registration {{registration_number}} escalated','Dear {{applicant_name}},

Your registration {{registration_number}} has been escalated to a senior reviewer at step "{{step_name}}" by {{actor_name}}.

Remarks: {{comments}}

Portal: {{portal_url}}','REGISTRATION_ESCALATED_EMAIL_5bb6bc','registration','registration.escalated','active'),
('5befb95e-6f30-4565-9d25-77a96662e47a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when an enforcement case is closed. (in_app)','enforcement.case_closed','in_app','Enforcement case closed | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been closed. Please sign in to review the record and any continuing obligation.','ENFORCEMENT_CASE_CLOSED_IN_APP','enforcement','enforcement.case_closed','active'),
('5c5ef5a9-149b-4424-8e42-b94053d8cf77','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Notification queue backlog above threshold (in_app)','system_health.notification_queue_backlog','in_app','Notification backlog: {{backlog_count}} pending','{{backlog_count}} notifications are pending delivery (oldest {{oldest_age}}). Investigate the delivery workers.','SYSTEM_HEALTH_NOTIFICATION_QUEUE_BACKLOG_IN_APP','system','system_health.notification_queue_backlog','active'),
('5c657f96-c7b1-4a5b-8cf1-6f31481c24c3','["licensee_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-05-11T06:14:50.160872+00:00','medium',1,1,NULL,NULL,'Licensee Created','licensee.created','in_app','Licensee Created: {{licensee_name}}','Licensee {{licensee_name}} has been created.','LICENSEE_CREATED_IN_APP_5c657f','licensee','licensee.created','active'),
('5d67ec95-76f0-4aa1-85d5-e24218eaad5d','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Sent Back (Email)','registration.send_back','email','Registration returned for further action | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}, which has been returned at the {{step_name}} stage{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}.

{{#reviewer_comments}}Remarks recorded
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal to review the remarks recorded and to take the action indicated.

What happens next
The review of the registration request will continue once the matters identified have been addressed.

Regards,
{{app_name}}','REGISTRATION_SEND_BACK_EMAIL_5d67ec','registration','registration.send_back','active'),
('5e31b4e5-f0b7-40ce-b302-8bd76f6e3648','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'License has been reinstated (in_app)','license.reinstated','in_app','License {{license_number}} reinstated','Your license {{license_number}} has been reinstated and is now active.','LICENSE_REINSTATED_IN_APP','license','license.reinstated','active'),
('5ed62281-e901-4d60-a944-dbe4d9728c82','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Resubmission Requested (Email)','application.resubmission_requested','email','Resubmission required | {{application_number}}','We are writing regarding application {{application_number}}, which has been considered by the Authority.

The application cannot be determined in its current form. It has therefore been made available to you again so that the matters identified may be addressed and the application resubmitted.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, revise the application to address each matter identified, attach any further supporting documents required, and resubmit the application.

What happens next
Assessment of the application will resume once a complete resubmission has been received.

Regards,
{{app_name}}','APPLICATION_RESUBMISSION_REQUESTED_EMAIL_5ed622','application','application.resubmission_requested','active'),
('5f998e71-f058-4971-8779-359156a9cbcc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','low',3,3,NULL,NULL,'Triggered when a registration is finally approved (in_app)','registration.final_approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved and your portal access is now active. Please sign in to continue.{{#portal_url}} {{portal_url}}{{/portal_url}}','REGISTRATION_FINAL_APPROVED_IN_APP','registration','registration.final_approved','active'),
('6051b4d6-5c69-41b0-8490-ec82d30fec2d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Escalation resolved with narrative (in_app)','escalation.resolved','in_app','Escalation resolved: {{escalation_ref}}','Escalation {{escalation_ref}} was resolved by {{actor_name}}. {{resolution_narrative}}','ESCALATION_RESOLVED_IN_APP','system','escalation.resolved','active'),
('61e7a82f-b6b7-4ab7-9674-44de732d4f8b','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Rejected (Email)','application.rejected','email','Determination issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application. Following that assessment, the application has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal determination and any accompanying documentation in full.

What happens next
Where the governing legislation provides a right of review or appeal, the formal determination sets out how and within what period such a request may be made. A fresh application may also be submitted where the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','APPLICATION_REJECTED_EMAIL_61e7a8','application','application.rejected','active'),
('623bcb6e-700f-430e-9016-781e2ad9eba1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A complaint completed triage (in_app)','conduct_complaint_triaged','in_app','Complaint triaged: {{complaint_number}}','Complaint {{complaint_number}} triaged with severity {{severity}}.','CONDUCT_COMPLAINT_TRIAGED_IN_APP','conduct_complaint_triaged','conduct_complaint_triaged','active'),
('6341d290-7a83-427a-8234-fcb38f4a5291','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'A regulator message was sent on a communication thread (email)','correspondence.external_message_sent','email','Correspondence issued | {{reference}}','We are writing to advise that the Authority has issued a communication to you under reference {{reference}}.

Subject: {{subject}}

For reasons of confidentiality, the content of the communication is available securely in the Regulatory Portal rather than in this email.

Action required
Please sign in to the Regulatory Portal and open the correspondence thread bearing reference {{reference}} to read the communication in full and to note any action or deadline stated in it.

What happens next
Where a response is required, it should be submitted through the same correspondence thread so that the Authority''s records remain complete.

Regards,
{{app_name}}','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_EMAIL','communications','correspondence.external_message_sent','active'),
('65bd0134-aa29-4a15-871a-3003ad9d9635','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Application routed to legal review (in_app)','application.routed_to_legal','in_app','Legal review required: {{application_number}}','Application {{application_number}} has been routed to legal/compliance review by {{actor_name}}.','APPLICATION_ROUTED_TO_LEGAL_IN_APP','licensing','application.routed_to_legal','active'),
('65f86c41-4ea7-4675-8333-875959b8d653','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Scheduled report delivered (in_app)','report.scheduled_delivered','in_app','Report delivered: {{report_name}}','Your scheduled report "{{report_name}}" for {{period}} has been delivered ({{record_count}} rows, {{export_format}}).','REPORT_SCHEDULED_DELIVERED_IN_APP','reporting','report.scheduled_delivered','active'),
('6656416b-0fea-40f9-80a7-6b915a0654d7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration enters a new workflow step (email)','registration.step_entered','email','Registration {{registration_reference}} — step {{step_name}}','Registration {{registration_reference}} entered step {{step_name}} of workflow {{workflow_name}} (v{{workflow_version}}).','REGISTRATION_STEP_ENTERED_EMAIL','registration','registration.step_entered','active'),
('66d1a9c7-06b5-4893-8232-5a2342b60490','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a licensee response is recorded on an enforcement case. (in_app)','enforcement.response_received','in_app','Response received | {{enforcement_case_number}}','Your response in enforcement case {{enforcement_case_number}} has been received and recorded. No action is required at this time.','ENFORCEMENT_RESPONSE_RECEIVED_IN_APP','enforcement','enforcement.response_received','active'),
('6721c747-989e-4343-be54-c103bb5c1a72','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Analyst assigned to an application (in_app)','application.analyst_assigned','in_app','Analyst assignment: {{application_number}}','You have been assigned as analyst for application {{application_number}} ({{applicant_name}}).','APPLICATION_ANALYST_ASSIGNED_IN_APP','licensing','application.analyst_assigned','active'),
('672fcf39-bc39-40f1-9df9-06bf5a14112d','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application Escalated','application.escalated','in_app','Application {{application_number}} escalated','Application {{application_number}} was escalated at step {{step_name}}.','APPLICATION_ESCALATED_IN_APP_672fcf','application','application.escalated','active'),
('68728c2a-cca2-4e9a-8dae-eaf7f2373592','["application_number","action_type","comments","actor_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Workflow Action Taken','application.workflow_action_taken','in_app','Assessment update | {{application_number}}','{{actor_name}} recorded the action "{{action_type}}" on application {{application_number}}.{{#comments}} Remarks: {{comments}}{{/comments}}','APPLICATION_WORKFLOW_ACTION_TAKEN_IN_APP_68728c','application','application.workflow_action_taken','active'),
('688a27fa-fb56-4fb8-aac9-2f35a76e58cb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal lodged (in_app)','license_appeal.filed','in_app','Appeal lodged: {{appeal_reference}}','An appeal has been lodged against refused application {{application_number}}.','LICENSE_APPEAL_FILED_IN_APP','license_appeal','license_appeal.filed','active'),
('6ace3917-a745-4374-bdb2-903cd2b559d7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Prudential escalation resolved. (email)','prudential_escalation_resolved','email','[Prudential] Escalation resolved for {{entity_name}}','Prudential escalation for {{entity_name}} resolved. Decision: {{decision}}','PRUDENTIAL_ESCALATION_RESOLVED_EMAIL','prudential_escalation_resolved','prudential_escalation_resolved','active'),
('6ccda032-4ef9-4d0c-82ce-1cfefe06ea40','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Rejected','return.rejected','in_app','Return not accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has not been accepted. Please sign in to review the reasons recorded and to file a corrected return.','RETURN_REJECTED_IN_APP_6ccda0','return','return.rejected','active'),
('6cdfde28-6684-4f29-8b4c-e9fc241dc948','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Edit Requested (Email)','return.edit_requested','email','Return reopened for amendment | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been reopened so that amendments may be made. Its status has changed from {{previous_status}} to {{new_status}}.

{{#edit_reason}}Reason recorded
{{edit_reason}}

{{/edit_reason}}Action required
Please sign in to the Regulatory Portal, make the necessary amendments to the return and resubmit it so that the review may continue.

What happens next
The amended return will be reviewed on receipt and you will be notified of the outcome or of any further requirement.

Regards,
{{app_name}}','RETURN_EDIT_REQUESTED_EMAIL_6cdfde','return','return.edit_requested','active'),
('6ce75a5c-18ba-468c-be61-c17d3aba8ebd','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application Returned for Correction','application.returned_for_correction','in_app','Application {{application_number}} returned for correction','Reviewer requested corrections on application {{application_number}}. Please update and resubmit.','APPLICATION_RETURNED_FOR_CORRECTION_IN_APP_6ce75a','application','application.returned_for_correction','active'),
('6d9cbb84-d11d-4e2e-8b64-cc9521d18824','["return_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Changes Requested','compliance.return_rejected_or_changes_requested','in_app','Correction required | {{return_name}}','Corrections are required to the regulatory return {{return_name}}. Please sign in, address the matters raised and resubmit the return.','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_IN_APP_6d9cbb','compliance','compliance.return_rejected_or_changes_requested','active'),
('6e27738e-8ab5-413d-b60f-e98c4a4553cf','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A regulator response was sent on a correspondence thread (email)','correspondence.response_sent','email','Response to your correspondence {{reference}}','Hello,

A response has been issued on correspondence {{reference}} ("{{subject}}").

{{body}}

You can view the full thread here: {{app_url}}

Regards,
Regulatory Portal','CORRESPONDENCE_RESPONSE_SENT_EMAIL','correspondence','correspondence.response_sent','active'),
('6e791d73-e8fd-4c3d-8e3c-94bccc04c39c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Repeated email delivery failures (in_app)','notification.admin_failure_alert','in_app','⚠ Email delivery failures detected','{{failure_count}} email notifications have failed in the last hour. Latest event: {{latest_event_key}}','NOTIFICATION_ADMIN_FAILURE_ALERT_IN_APP','notification','notification.admin_failure_alert','active'),
('6eed056d-c208-406e-b83c-790d8e3b595d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'License has been revoked (in_app)','license.revoked','in_app','License {{license_number}} revoked','License {{license_number}} has been revoked. Reason: {{reason}}','LICENSE_REVOKED_IN_APP','license','license.revoked','active'),
('6f2710ef-7c61-4e48-8681-729e7206a85a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct alert was acknowledged (in_app)','conduct_alert_acknowledged','in_app','Alert acknowledged: {{title}}','Alert {{alert_id}} acknowledged.','CONDUCT_ALERT_ACKNOWLEDGED_IN_APP','conduct_alert_acknowledged','conduct_alert_acknowledged','active'),
('6f9a5bed-4c71-43a7-9f55-9dfe3b79f577','["return_name","due_date"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Due Reminder','compliance.return_due','in_app','Regulatory return due | {{return_name}}','The regulatory return {{return_name}} is due by {{due_date}}. Please complete and submit it through the portal.','COMPLIANCE_RETURN_DUE_IN_APP_6f9a5b','compliance','compliance.return_due','active'),
('708e4d08-4065-4b21-bbba-2c933d369382','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A Fit & Proper screening finding was resolved (cleared or confirmed adverse). (in_app)','fp_finding_resolved','in_app','F&P finding resolved','A screening finding was resolved: {{outcome}}.','FP_FINDING_RESOLVED_IN_APP','fp_finding_resolved','fp_finding_resolved','active'),
('713f5c7f-ede7-46a3-942f-cf04b1ab7c55','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A prudential remediation action is overdue. (email)','prudential_action_overdue','email','[Prudential] Overdue action: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} is overdue.','PRUDENTIAL_ACTION_OVERDUE_EMAIL','prudential_action_overdue','prudential_action_overdue','active'),
('7151bff2-751b-4ee5-954c-2bb480895885','["registration_reference","applicant_name","applicant_email","sector_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-05-11T06:29:00.474967+00:00','medium',1,1,NULL,NULL,'New Registration (Regulators Email)','registration.submitted','email','New Registration: {{registration_reference}}','A new registration ({{registration_reference}}) was submitted by {{applicant_name}} ({{applicant_email}}). Sector: {{sector_name}}.','REGISTRATION_SUBMITTED_EMAIL_7151bf','registration','registration.submitted','active'),
('71f1ef9c-c700-4a5f-a635-dfdde607cc21','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Database cron job failure (email)','system_health.cron_failure','email','Cron job failed: {{job_label}}','The cron job {{job_label}} failed at {{occurred_at}}: {{error_message}}.','SYSTEM_HEALTH_CRON_FAILURE_EMAIL','system','system_health.cron_failure','active'),
('72152c69-5b57-4db9-9fa4-baefc15744f8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when an enforcement case is withdrawn. (in_app)','enforcement.case_withdrawn','in_app','Enforcement case withdrawn | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been withdrawn. No further action is required from you in respect of this case.','ENFORCEMENT_CASE_WITHDRAWN_IN_APP','enforcement','enforcement.case_withdrawn','active'),
('72a8ee45-5c7f-4f12-bfae-80161247a8bb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'An entity replied on a communication thread (in_app)','correspondence.external_response_received','in_app','Response received on {{reference}}','{{actor}} replied on: {{subject}}','CORRESPONDENCE_EXTERNAL_RESPONSE_RECEIVED_IN_APP','communications','correspondence.external_response_received','active'),
('730d7381-e508-465f-8ee3-9447f43f0ccc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Sent to the applicant after a resubmission is accepted by the server. (email)','application.resubmitted.applicant','email','Resubmission received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm that your resubmission of application {{application_number}}, submitted on behalf of {{company_name}} for authorisation as {{license_type}}, was received on {{resubmitted_at}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}{{#current_workflow_step}}
Current assessment stage: {{current_workflow_step}}{{/current_workflow_step}}

The resubmitted application will be reviewed to confirm that the matters previously raised have been addressed. Should any item remain outstanding, a further request will be issued through the Regulatory Portal.

No action is required from you at this time.

What happens next
The Authority will resume its assessment and will notify you of any further requirements, or of the determination, in due course.

Regards,
{{app_name}}','APPLICATION_RESUBMITTED_APPLICANT_EMAIL','application','application.resubmitted.applicant','active'),
('75ee9e28-721c-4641-bd28-a003d9018579','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A thread response deadline is approaching (email)','correspondence.sla_near_breach','email','Response deadline approaching — {{reference}}','{{subject}} is due by {{due_at}}','CORRESPONDENCE_SLA_NEAR_BREACH_EMAIL','communications','correspondence.sla_near_breach','active'),
('760406ff-6c45-4235-90c7-3e203d1f8411','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Return validation failed (in_app)','return.validation_failed','in_app','Validation issues found | Return {{return_id}}','The submitted return did not pass validation: {{error_count}} issue(s) require attention. Please sign in to review and correct the entries concerned.','RETURN_VALIDATION_FAILED_IN_APP','return','return.validation_failed','active'),
('76acf213-1e74-4132-91a0-f49cd7bc610f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Decision dispatched to applicant (email)','application.decision_dispatched','email','Decision issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has concluded its assessment and a formal decision has now been issued in respect of the application. The outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the formal decision communication and any accompanying documents, together with any conditions or further steps stated in it.

What happens next
Any requirement, condition or timeframe applying to you is set out in the formal decision. Where a right of review or appeal is available, the decision communication explains how it may be exercised.

Regards,
{{app_name}}','APPLICATION_DECISION_DISPATCHED_EMAIL','licensing','application.decision_dispatched','active'),
('76d4963a-bdfd-41f0-80d1-55126847a935','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Supervisory plan created for a licensee (in_app)','supervisory_plan.created','in_app','Supervisory plan created: {{entity_name}}','A supervisory plan has been created for {{entity_name}} for cycle {{cycle}}.','SUPERVISORY_PLAN_CREATED_IN_APP','prudential','supervisory_plan.created','active'),
('77ae1483-bc52-4e43-aabb-76411d3ed9d4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation ownership taken or assigned (in_app)','escalation.ownership_assigned','in_app','Escalation {{escalation_ref}} assigned to you','You now own escalation {{escalation_ref}} ({{escalation_type}}). Resolution due {{resolution_deadline}}.','ESCALATION_OWNERSHIP_ASSIGNED_IN_APP','system','escalation.ownership_assigned','active'),
('77f4bf5e-a610-406c-8028-e3bf2cf9fc00','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Information request raised on a return (email)','return.rfi_raised','email','Information required | {{return_name}} ({{period}})','We are writing regarding the regulatory return {{return_name}} for the reporting period {{period}}.

As part of its review, the Authority requires additional information before the return can be concluded.

Action required
Please sign in to the Regulatory Portal, open the information request recorded against the return and provide a response to each item together with any supporting analysis or documents.

Deadline
Please provide your response by {{due_date}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its review of the return and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}','RETURN_RFI_RAISED_EMAIL','prudential','return.rfi_raised','active'),
('784ce4cf-dd12-466c-be45-76839bcd22cd','[]',true,NULL,NULL,'2026-07-10T06:38:46.967288+00:00','2026-07-10T06:38:46.967288+00:00','medium',1,1,NULL,NULL,'Complaint Assigned (Email)','complaint.assigned','email','Complaint {{complaint_number}} assigned to you','Complaint {{complaint_number}} — "{{subject}}" has been assigned. SLA due {{sla_due_at}}.','COMPLAINT_ASSIGNED_EMAIL_784ce4','complaint','complaint.assigned','active'),
('786a5dcf-0c09-4c5d-80e3-59a02f1071c3','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Workflow Action Taken on Application (Email)','application.workflow_action_taken','email','Update on application {{application_number}}: {{action_label}}','Dear {{applicant_name}},

Action "{{action_label}}" was performed on your application {{application_number}} by {{actor_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_url}}','APPLICATION_WORKFLOW_ACTION_TAKEN_EMAIL_786a5d','application','application.workflow_action_taken','active'),
('79757d3c-652f-4909-bcfe-77880bb36e47','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Scheduled report delivery failed (email)','report.delivery_failed','email','Report delivery failed: {{report_name}}','Delivery of the scheduled report "{{report_name}}" failed: {{error_message}}. The run will be retried.','REPORT_DELIVERY_FAILED_EMAIL','reporting','report.delivery_failed','active'),
('7a95eeab-bd2d-40d9-bd45-df2e4b3f6a21','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Failed','payment.failed','in_app','Payment not accepted | {{application_number}}','A payment recorded against application {{application_number}} was not accepted. Please sign in to review the reason and to complete the payment.','PAYMENT_FAILED_IN_APP_7a95ee','payment','payment.failed','active'),
('7a997112-ff6c-4fc9-9da9-d9ddad1547d4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'Scheduled report delivered (email)','report.scheduled_delivered','email','Report delivered: {{report_name}}','Your scheduled report "{{report_name}}" for {{period}} has been delivered ({{record_count}} rows, {{export_format}}).','REPORT_SCHEDULED_DELIVERED_EMAIL','reporting','report.scheduled_delivered','active'),
('7abc260a-3b3d-4431-820e-71e92ee971ca','[]',true,NULL,NULL,'2026-07-10T06:38:46.967288+00:00','2026-07-10T06:38:46.967288+00:00','medium',1,1,NULL,NULL,'Complaint Filed (Email)','complaint.filed','email','We received your complaint {{complaint_number}}','Hello,

We have received your complaint {{complaint_number}} — "{{subject}}".
Our team will review it and respond by {{sla_due_at}}.

Regards,
Regulator','COMPLAINT_FILED_EMAIL_7abc26','complaint','complaint.filed','active'),
('7ac14e36-3008-40e9-a4df-59600866410a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Integration failure threshold breached (email)','system_health.integration_failure','email','Integration failing: {{integration_key}}','Integration {{integration_key}} recorded {{failure_count}} failures in {{window_label}}. Latest error: {{error_message}}.','SYSTEM_HEALTH_INTEGRATION_FAILURE_EMAIL','system','system_health.integration_failure','active'),
('7ccf8191-7116-44fc-a917-4c230fe692c9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Automation/business rule activated (email)','rule.activated','email','Rule activated: {{rule_name}}','The {{rule_type}} rule "{{rule_name}}" was activated by {{actor_name}}.','RULE_ACTIVATED_EMAIL','administration','rule.activated','active'),
('7e9ccae5-dfd4-4c67-991d-cc172a157c37','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a decision is recorded on an enforcement case. (email)','enforcement.decision_recorded','email','Decision issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued its decision in connection with enforcement case {{enforcement_case_number}}.

The decision sets out the Authority''s determination, the reasons for it and any sanction, obligation or requirement imposed. For reasons of confidentiality, the decision is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the decision in full and to comply with any requirement and timeframe stated in it.

What happens next
Any right of review or appeal available under the governing legislation, and the period within which it may be exercised, are set out in the decision. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','ENFORCEMENT_DECISION_RECORDED_EMAIL','enforcement','enforcement.decision_recorded','active'),
('8165cea3-32fc-49e1-829c-7444097ce10c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Complaint flagged as systemic (in_app)','conduct.systemic_flag_raised','in_app','Systemic issue flagged: {{entity_name}}','Complaint {{complaint_number}} for {{entity_name}} has been flagged as a systemic issue by {{actor_name}}.','CONDUCT_SYSTEMIC_FLAG_RAISED_IN_APP','conduct','conduct.systemic_flag_raised','active'),
('8232cf98-2e24-4806-a540-a60116fb54e2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'A Fit & Proper determination condition is overdue. (in_app)','fp_condition_overdue','in_app','Fit and proper condition overdue','A condition arising from a fit and proper determination is overdue by {{days_overdue}} day(s). Please sign in to record compliance or advise the Authority without further delay.','FP_CONDITION_OVERDUE_IN_APP','fp_condition_overdue','fp_condition_overdue','active'),
('824105c4-2c52-4eea-bf07-c9bf4c1d2558','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct investigation was assigned (in_app)','conduct_investigation_assigned','in_app','Investigation assigned to you','You have been assigned to investigation {{investigation_id}}.','CONDUCT_INVESTIGATION_ASSIGNED_IN_APP','conduct_investigation_assigned','conduct_investigation_assigned','active'),
('8285598a-a094-4265-ade7-91a1079c07e5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notify reviewers and admins when a return is resubmitted after edits. (in_app)','return.resubmitted','in_app','Return resubmitted: {{return_unique_id}}','Return {{return_unique_id}} was resubmitted by {{actor_name}} after edits and is ready for review again.','RETURN_RESUBMITTED_IN_APP','return','return.resubmitted','active'),
('82d60578-0a0f-4734-9e68-172f43fbbd14','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration is pending review (email)','registration.pending_review','email','Registration {{registration_reference}} pending your review','Registration {{registration_reference}} from {{applicant_name}} is pending your review at step {{step_name}}.','REGISTRATION_PENDING_REVIEW_EMAIL','registration','registration.pending_review','active'),
('831a8a94-0728-420a-8578-7ec6e8911f82','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal decided (email)','license_appeal.decided','email','Decision on appeal {{appeal_reference}}','A decision has been made on your appeal {{appeal_reference}}: {{decision_label}}. {{decision_rationale}}','LICENSE_APPEAL_DECIDED_EMAIL','license_appeal','license_appeal.decided','active'),
('83714b5a-85c8-4af0-9e4c-f0aeef2a45d1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'A thread response deadline has been breached (in_app)','correspondence.sla_breached','in_app','Response deadline breached — {{reference}}','{{subject}} passed its response deadline on {{due_at}}','CORRESPONDENCE_SLA_BREACHED_IN_APP','communications','correspondence.sla_breached','active'),
('83931a1c-5ab6-4853-af19-0a16c3f638dc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Approval workflow version published (in_app)','workflow.published','in_app','Workflow published: {{workflow_name}}','The approval workflow "{{workflow_name}}" version {{version}} was published by {{actor_name}} and now governs new cases.','WORKFLOW_PUBLISHED_IN_APP','administration','workflow.published','active'),
('8474400d-f277-4565-8d13-95c8d0aa9a68','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Fired when a complaint enters investigation. (in_app)','complaint.investigation_started','in_app','Complaint under investigation | {{complaint_number}}','Complaint {{complaint_number}} is now under investigation by the Authority. No action is required from you at this time.','COMPLAINT_INVESTIGATION_STARTED_IN_APP','complaint','complaint.investigation_started','active'),
('848908fe-1112-47e6-a026-d305c3829680','[]',true,NULL,NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'conduct_investigation.monitoring_review_due (in_app)','conduct_investigation.monitoring_review_due','in_app','Monitoring review due | {{investigation_code}}','A monitoring review under {{investigation_code}} is due by {{due_date}}. Focus areas: {{focus_areas}}. Please sign in to provide the required information.','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_IN_APP','conduct_investigation','conduct_investigation.monitoring_review_due','active'),
('84c7c0a3-2191-4677-b510-ee6e19d132e6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Early warning indicator triggered (in_app)','prudential.early_warning_triggered','in_app','Early warning: {{entity_name}}','Early warning indicator {{indicator_name}} triggered for {{entity_name}} (value {{value}}, threshold {{threshold}}).','PRUDENTIAL_EARLY_WARNING_TRIGGERED_IN_APP','prudential','prudential.early_warning_triggered','active'),
('852e4388-339d-4b6f-81cc-e720a76c7a95','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Analyst assigned to an application (email)','application.analyst_assigned','email','Analyst assignment: {{application_number}}','You have been assigned as analyst for application {{application_number}} ({{applicant_name}}).','APPLICATION_ANALYST_ASSIGNED_EMAIL','licensing','application.analyst_assigned','active'),
('87e6330c-6175-4d33-8147-e5535a7dbbac','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Complaint flagged as systemic (email)','conduct.systemic_flag_raised','email','Systemic issue flagged: {{entity_name}}','Complaint {{complaint_number}} for {{entity_name}} has been flagged as a systemic issue by {{actor_name}}.','CONDUCT_SYSTEMIC_FLAG_RAISED_EMAIL','conduct','conduct.systemic_flag_raised','active'),
('880e6273-e5b0-4b9d-aa8f-338825cd4e49','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Licence certificate issued (email)','license.certificate_issued','email','Licence certificate available | {{license_number}}','We are writing to advise that the licence certificate for licence number {{license_number}} has been issued and is now available to you.

Action required
Please sign in to the Regulatory Portal to download and retain a copy of the certificate for your records.

What happens next
The certificate confirms the licence number, its effective date and its period of validity. Where the licence is subject to renewal, the Authority will notify you in advance of the applicable renewal date. Please continue to observe the conditions of the licence and the applicable reporting obligations.

Regards,
{{app_name}}','LICENSE_CERTIFICATE_ISSUED_EMAIL','licensing','license.certificate_issued','active'),
('882d20ae-2015-4f93-8ceb-b66f62777e11','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notice that a scheduled form version will become effective on a future date (in_app)','form_version.upcoming','in_app','Upcoming form version: {{form_name}}','A new version (v{{semantic_version}}) of "{{form_name}}" becomes effective on {{effective_date}}. Please review before the activation date.','FORM_VERSION_UPCOMING_IN_APP','form_version','form_version.upcoming','active'),
('8838deee-3ad7-4660-8ff1-ee4a799a6afd','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Internal user role assignment changed (in_app)','user.role_changed','in_app','Role change: {{target_user_name}}','Roles for {{target_user_name}} were changed ({{change_summary}}) by {{actor_name}}.','USER_ROLE_CHANGED_IN_APP','administration','user.role_changed','active'),
('8884a5c3-5808-456a-9100-6f8f769afaed','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'AI insight generated (in_app)','ai.insight_generated','in_app','New AI insight: {{insight_title}}','A new AI insight is available: {{insight_title}}. {{insight_summary}}','AI_INSIGHT_GENERATED_IN_APP','reporting','ai.insight_generated','active'),
('8886a944-3c21-436b-be85-069cdd74eb81','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A thematic review was closed (in_app)','conduct_thematic_review_closed','in_app','Thematic review closed: {{title}}','Thematic review {{title}} closed.','CONDUCT_THEMATIC_REVIEW_CLOSED_IN_APP','conduct_thematic_review_closed','conduct_thematic_review_closed','active'),
('8899372b-95fd-4e9e-b0d4-d214a95c8cb0','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Escalation rule created, updated or deactivated (in_app)','escalation_rule.changed','in_app','Escalation rule {{change_type}}: {{rule_name}}','Escalation rule "{{rule_name}}" was {{change_type}} by {{actor_name}}.','ESCALATION_RULE_CHANGED_IN_APP','administration','escalation_rule.changed','active'),
('88e7b331-ed3e-4aa7-9dcc-08aa816c2f6d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Prudential escalation resolved. (in_app)','prudential_escalation_resolved','in_app','Escalation resolved: {{entity_name}}','Prudential escalation for {{entity_name}} resolved. Decision: {{decision}}','PRUDENTIAL_ESCALATION_RESOLVED_IN_APP','prudential_escalation_resolved','prudential_escalation_resolved','active'),
('89b0b722-915c-4e1b-aefe-b13cd24a107e','["license_number","application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'License Issued (Email)','license.created','email','Licence issued | {{license_number}}','We are writing to confirm that, following approval of application {{application_number}}, licence number {{license_number}} has been issued by the Authority.

Action required
Please sign in to the Regulatory Portal to review the licence record, including its effective date, period of validity and any conditions attaching to it.

What happens next
The licence certificate will be made available in the portal. You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations, and to notify the Authority of any material change to the particulars provided in your application.

Regards,
{{app_name}}','LICENSE_CREATED_EMAIL_89b0b7','license','license.created','active'),
('8a072649-4cea-4d47-9624-af4b20218d2a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'License has been renewed (in_app)','license.renewed','in_app','License {{license_number}} renewed','Your license {{license_number}} has been renewed. New validity until {{valid_until}}.','LICENSE_RENEWED_IN_APP','license','license.renewed','active'),
('8a376cbd-76fa-43b1-a68a-e7800bdb0be3','[]',true,NULL,NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00','high',1,1,NULL,NULL,'RFI awaiting supervisory approval (email)','complaint.rfi_approval_requested','email','Approval needed: information request on complaint {{complaint_number}}','An information request on complaint {{complaint_number}} is awaiting approval. {{question_count}} question(s) were drafted by {{drafter_name}}. Please review, modify if needed, and approve or reject the request.',NULL,'complaint','complaint.rfi_approval_requested','active'),
('8bcf5f69-9e8d-47e9-897c-0e56fce7804d','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return Escalated (Email)','return.escalated','email','Return {{return_name}} escalated','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was escalated by {{reviewer_name}} at step "{{step_name}}".

Remarks:
{{comments}}

Portal: {{portal_link}}','RETURN_ESCALATED_EMAIL_8bcf5f','return','return.escalated','active'),
('8d1f5911-ac73-470e-83b7-485f53c118b2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_waived (email)','conduct_action_waived','email','[Market Conduct] Action waived — {{title}}','Hello,

A supervisory action has been waived.

Action: {{title}}

Waiver reason:
{{waiver_reason}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','CONDUCT_ACTION_WAIVED_EMAIL','conduct_action_waived','conduct_action_waived','active'),
('8d82e06f-d2d2-481a-a048-faaaa38eddcb','["return_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Reviewed','compliance.return_reviewed','in_app','Return reviewed | {{return_name}}','The Authority has completed its review of the return {{return_name}}. Please sign in to review the outcome and any remarks recorded.','COMPLIANCE_RETURN_REVIEWED_IN_APP_8d82e0','compliance','compliance.return_reviewed','active'),
('8de492d5-e86d-44ea-97fa-57a030ef0401','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Prudential warning (in_app)','return.breach_warning','in_app','Prudential indicator outside expected range','A reported indicator ({{metric_key}}) is outside the expected range: reported {{value}} against a threshold of {{threshold_value}}. Please sign in to review the position.','RETURN_BREACH_WARNING_IN_APP','return','return.breach_warning','active'),
('8eaaf1b8-3c69-4934-ae1b-8681e24d1c65','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Admin-triggered notice that a new form version is available to licensees/PPOC users (in_app)','form_version.published','in_app','Form version update: {{form_name}}','Version v{{semantic_version}} of "{{form_name}}" is now available.{{effective_line}}','FORM_VERSION_PUBLISHED_IN_APP','form_version','form_version.published','active'),
('8ee138b5-41aa-4bdd-b452-acfc3377404c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'A reviewer requested more information on an application. (in_app)','application.rfi_raised','in_app','Information required | {{application_number}}','Additional information is required to continue the assessment of application {{application_number}}.{{#item_count}} Items outstanding: {{item_count}}.{{/item_count}}{{#due_at}} Please respond by {{due_at}}.{{/due_at}}','APPLICATION_RFI_RAISED_IN_APP','application','application.rfi_raised','active'),
('8f1ca7d6-eaa6-46dd-8f2f-eebbb651b7cb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Prudential assessment submitted for review. (email)','prudential_assessment_submitted','email','[Prudential] Assessment submitted for {{entity_name}}','Prudential assessment for {{entity_name}} was submitted for review. Rationale: {{rationale}}','PRUDENTIAL_ASSESSMENT_SUBMITTED_EMAIL','prudential_assessment_submitted','prudential_assessment_submitted','active'),
('8fc74bd5-3ae4-4355-ba6a-f4553cb29a0e','[]',true,NULL,NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'complaint.rfi_due_reminder (in_app)','complaint.rfi_due_reminder','in_app','Information request due | {{complaint_number}}','{{outstanding_count}} item(s) remain outstanding on complaint {{complaint_number}}, due by {{due_at}}. Please respond through the portal.','COMPLAINT_RFI_DUE_REMINDER_IN_APP','complaint','complaint.rfi_due_reminder','active'),
('90b69541-8426-4274-bfdb-3cd007b11516','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Edit Requested','return.edit_requested','in_app','Return reopened for editing | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been reopened for editing. Please sign in to make the required amendments and resubmit.','RETURN_EDIT_REQUESTED_IN_APP_90b695','return','return.edit_requested','active'),
('94ebb0b9-9bf3-45fb-981d-d1dc69a0718c','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Fully Approved (Email)','return.approved','email','Return accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The Authority has completed its review and the return has been accepted{{#approved_at}} with effect from {{approved_at}}{{/approved_at}}.

{{#action_comments}}Remarks recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
No further action is required from you in respect of this reporting period. Please retain this confirmation for your records.

What happens next
The accepted return forms part of the Authority''s supervisory record for {{entity_name}}. Subsequent reporting obligations continue to apply in accordance with your reporting calendar.

Regards,
{{app_name}}','RETURN_APPROVED_EMAIL_94ebb0','return','return.approved','active'),
('96f9e15d-5948-4f9c-883c-7440566385b4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Fired by the SLA escalation sweep when a workflow instance passes its SLA deadline and a new escalation tier becomes due. (in_app)','workflow.sla_escalation','in_app','SLA Escalation — Tier {{tier}} ({{process_type}})','Workflow {{workflow_instance_id}} is {{overdue_days}} day(s) past its SLA deadline. Escalation tier {{tier}} has been triggered.','WORKFLOW_SLA_ESCALATION_IN_APP','workflow','workflow.sla_escalation','active'),
('971480d7-7d54-4a77-bcc0-fde3ef419723','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Examination notice issued to entity (email)','prudential.examination_notice_issued','email','Examination notice issued | {{entity_name}}','We are writing to advise that the Authority has issued a notice of examination in respect of {{entity_name}}. The examination is scheduled to commence on {{start_date}}.

The purpose of the examination, its scope and the information required from the entity are set out in the formal notice available to you in the Regulatory Portal.

Action required
Please sign in to the Regulatory Portal to review the examination notice, note the information and documents requested, and confirm the arrangements proposed. Where a nominated contact is required, please record those details in the portal.

What happens next
The Authority''s examination team will engage with your nominated contact on the arrangements for the examination. Findings arising from the examination, if any, will be communicated to the entity for response in accordance with the Authority''s procedures.

Regards,
{{app_name}}','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_EMAIL','prudential','prudential.examination_notice_issued','active'),
('98784736-2971-4c52-b085-c41a326e0013','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'License has been cancelled (email)','license.cancelled','email','License {{license_number}} cancelled','Hello,

License {{license_number}} ({{license_type}}) has been cancelled.
Reason: {{reason}}

View: {{app_url}}/licenses/{{license_id}}','LICENSE_CANCELLED_EMAIL','license','license.cancelled','active'),
('98aed8fc-c4e2-4612-955d-83a770ed69fa','["step_name","entity_name","sla_hours","overdue_hours"]',true,NULL,NULL,'2026-06-18T07:51:23.397337+00:00','2026-06-18T07:51:23.397337+00:00','medium',1,1,NULL,NULL,'SLA Breached','sla.breach','in_app','SLA breached: {{step_name}}','Step "{{step_name}}" for {{entity_name}} has breached its {{sla_hours}}h SLA (overdue by {{overdue_hours}}h).','SLA_BREACH_IN_APP_98aed8','sla','sla.breach','active'),
('98cfcbce-f897-4241-9cf4-a184ac7f1acf','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'License has expired (in_app)','license.expired','in_app','License {{license_number}} expired','Your license {{license_number}} expired on {{valid_until}}.','LICENSE_EXPIRED_IN_APP','license','license.expired','active'),
('9935e17f-1792-49ec-b3bc-9e81120d0646','[]',true,NULL,NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'conduct_investigation.monitoring_review_due (email)','conduct_investigation.monitoring_review_due','email','Monitoring review due | {{investigation_code}}','We are writing in connection with the monitoring arrangements in place under investigation reference {{investigation_code}}.

A scheduled monitoring review falls due on {{due_date}}.

Focus areas
{{focus_areas}}

Action required
Please sign in to the Regulatory Portal and provide the information and evidence required for the review in respect of each focus area stated above.

Deadline
The information is required by {{due_date}}. If you are unable to provide it by that date, please advise the Authority through the portal, stating the reason.

What happens next
The Authority will consider the information provided and will advise you of any matter arising or of any change to the monitoring arrangements.

Regards,
{{app_name}}','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_EMAIL','conduct_investigation','conduct_investigation.monitoring_review_due','active'),
('9b93e78c-9aa8-4f2c-a000-5eb32cfc425c','["return_name","due_date"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Due Reminder (Email)','compliance.return_due','email','Regulatory return due | {{return_name}}','We are writing to remind you of a regulatory reporting obligation falling due.

The return {{return_name}} is required to be submitted to the Authority by {{due_date}}.

Action required
Please sign in to the Regulatory Portal, complete each schedule of the return and submit it together with any supporting documents required. Please ensure that the figures reported are complete, reconciled and consistent with your accounting records before submission.

Deadline
The return must be submitted by {{due_date}}.

What happens next
Once submitted, the return will be validated and reviewed by the Authority. You will be notified if any correction or clarification is required. Late submission may attract the consequences provided for under the applicable reporting requirements.

Regards,
{{app_name}}','COMPLIANCE_RETURN_DUE_EMAIL_9b93e7','compliance','compliance.return_due','active'),
('9ba79165-2f7c-4357-8fbe-49151870429c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Progress update issued to the complainant (email)','complaint.complainant_update','email','Complaint update | {{complaint_number}}','We are writing to provide an update on complaint reference {{complaint_number}}.

Update
{{update_summary}}

Action required
No action is required from you unless specifically requested above. Where a response is required, please provide it through the Regulatory Portal.

What happens next
The Authority will continue its consideration of the matter and will advise you of any further development or of the outcome in due course. Please quote reference {{complaint_number}} in any communication concerning this matter.

Regards,
{{app_name}}','COMPLAINT_COMPLAINANT_UPDATE_EMAIL','conduct','complaint.complainant_update','active'),
('9d1f999c-e287-4dc1-b30b-8ddd209679cf','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_cancelled (in_app)','conduct_action_cancelled','in_app','Action cancelled: {{title}}','Action {{title}} has been cancelled. Reason: {{cancellation_reason}}.','CONDUCT_ACTION_CANCELLED_IN_APP','conduct_action_cancelled','conduct_action_cancelled','active'),
('9e12435f-7576-4844-8a89-66b88c414741','["application_number","step_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Sent Back (Email)','application.send_back','email','Application returned for correction | {{application_number}}','We are writing regarding application {{application_number}}, which has been reviewed by the Authority at the {{step_name}} stage.

The application cannot proceed in its current form and has been returned to you so that the matters identified during review may be addressed.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, and resubmit the application together with any revised or additional supporting documents.

What happens next
Once your resubmission is received, the Authority will resume its assessment from the point at which the application was returned.

Regards,
{{app_name}}','APPLICATION_SEND_BACK_EMAIL_9e1243','application','application.send_back','active'),
('9fc29a83-0cb3-4382-b70d-d16ce4df0ea6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'A reviewer requested more information on an application. (email)','application.rfi_raised','email','Information required | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under assessment by the Authority.

As part of our review, additional information is required before the assessment can continue.{{#item_count}} A total of {{item_count}} item(s) have been raised for your attention.{{/item_count}}

{{#summary}}Summary of the request
{{summary}}

{{/summary}}Action required
Please sign in to the Regulatory Portal, open the information request recorded against application {{application_number}}, and provide a response to each item together with any supporting documents.

{{#due_at}}Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

{{/due_at}}What happens next
Once your response is received it will be reviewed and, where the information provided is sufficient, the assessment of your application will continue.

Regards,
{{app_name}}','APPLICATION_RFI_RAISED_EMAIL','application','application.rfi_raised','active'),
('9fc7f21b-3f30-488c-8520-eba46513f013','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A monitoring rule fired (in_app)','conduct_monitoring_rule_triggered','in_app','Monitoring rule triggered: {{rule_name}}','Monitoring rule {{rule_name}} triggered for {{entity_name}}.','CONDUCT_MONITORING_RULE_TRIGGERED_IN_APP','conduct_monitoring_rule_triggered','conduct_monitoring_rule_triggered','active'),
('a0190041-1edc-4f40-a995-35824563bc17','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Early warning indicator triggered (email)','prudential.early_warning_triggered','email','Early warning: {{entity_name}}','Early warning indicator {{indicator_name}} triggered for {{entity_name}} (value {{value}}, threshold {{threshold}}).','PRUDENTIAL_EARLY_WARNING_TRIGGERED_EMAIL','prudential','prudential.early_warning_triggered','active'),
('a20ece9d-bc30-4592-91bb-37977aafbb9a','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return More Information Requested','return.more_info_requested','in_app','More information requested for {{return_name}}','More information requested for return {{return_name}}.','RETURN_MORE_INFO_REQUESTED_IN_APP_a20ece','return','return.more_info_requested','active'),
('a32f4b0e-a014-40b1-9be0-ca5b53f31559','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Regulator Comment / Query (Email)','regulator.comment_added_or_query_raised','email','Query raised | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A query has been raised by the reviewing officer in the course of the assessment.

Query
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the query in full and to provide the clarification or documents requested.

What happens next
Once your response is received, the Authority will continue its assessment of the application.

Regards,
{{app_name}}','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_EMAIL_a32f4b','regulator','regulator.comment_added_or_query_raised','active'),
('a406b190-7b52-447a-9bff-944765c950a5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','low',3,3,NULL,NULL,'Fired when a complaint is marked resolved. (in_app)','complaint.resolved','in_app','Complaint resolved | {{complaint_number}}','Complaint {{complaint_number}} has been resolved. Please sign in to review the outcome recorded by the Authority.','COMPLAINT_RESOLVED_IN_APP','complaint','complaint.resolved','active'),
('a4382545-3602-4a03-838f-82c4a755eeb4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Rule fired for the first time after activation (in_app)','rule.first_fired','in_app','Rule "{{rule_name}}" fired for the first time','The {{rule_type}} rule "{{rule_name}}" matched a record for the first time ({{source_reference}}). Review the outcome to confirm the configuration behaves as intended.','RULE_FIRST_FIRED_IN_APP','administration','rule.first_fired','active'),
('a499e138-a6bd-4502-a022-f0906e925ff3','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A new user was invited (email)','user.invited','email','You have been invited to {{app_name}}','Hello {{full_name}},

You have been invited to {{app_name}}.

Click the link below to set your password and sign in:
{{invite_link}}

If you did not expect this email, please ignore it.','USER_INVITED_EMAIL','user','user.invited','active'),
('a5b02246-9787-4c34-9d7b-5fd2f78e2bf6','[]',true,NULL,NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'complaint.rfi_due_reminder (email)','complaint.rfi_due_reminder','email','Reminder: information required | {{complaint_number}}','We are writing further to the information request issued in connection with complaint reference {{complaint_number}}.

Our records indicate that {{outstanding_count}} item(s) remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide a response to each outstanding item, together with any supporting documents.

Deadline
A response is required by {{due_at}}.

What happens next
Once your response is received, the Authority will continue its consideration of the matter. Where information remains outstanding, the Authority may proceed on the basis of the information available to it. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','COMPLAINT_RFI_DUE_REMINDER_EMAIL','complaint','complaint.rfi_due_reminder','active'),
('a5d235ed-a152-47ae-9f0e-047640693ee5','["full_name","entity_name","email"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Secondary User Created','entity.secondary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','ENTITY_SECONDARY_USER_CREATED_IN_APP_a5d235','entity','entity.secondary_user_created','active'),
('a60edd43-3fd9-4731-ab20-a766c9bd0f81','["full_name","email","entity_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Primary User Created (Email)','entity.primary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted primary portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

As the primary user, you are able to submit and manage regulatory filings for the entity, respond to requests from the Authority and administer access for additional users of your organisation.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

What happens next
Once signed in, please review the entity particulars held by the Authority and confirm that the contact details recorded are correct.

If you were not expecting this notification, please contact the Authority without delay.

Regards,
{{app_name}}','ENTITY_PRIMARY_USER_CREATED_EMAIL_a60edd','entity','entity.primary_user_created','active'),
('a6538060-def1-4eca-8335-544c2e3ad728','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','low',3,3,NULL,NULL,'Fired when a complaint is marked resolved. (email)','complaint.resolved','email','Complaint resolved | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the complaint has been recorded as resolved.

{{#note}}Outcome recorded
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded in full. No further action is required from you at this time.

What happens next
Where you consider that material information was not taken into account, you may contact the Authority quoting reference {{complaint_number}}. Please note that the Authority may be limited in the information it can disclose concerning a regulated entity.

Regards,
{{app_name}}','COMPLAINT_RESOLVED_EMAIL','complaint','complaint.resolved','active'),
('a693d102-1d84-4850-956b-cd618b1484df','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Restricted evidence access was denied (in_app)','conduct_evidence_access_denied','in_app','Access denied to restricted evidence','Access to restricted evidence {{evidence_id}} was denied.','CONDUCT_EVIDENCE_ACCESS_DENIED_IN_APP','conduct_evidence_access_denied','conduct_evidence_access_denied','active'),
('a6e0c375-f1a8-4f68-8add-759597e0d9db','["application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Submitted (Email)','application.submitted','email','Application received | {{application_number}}','We are writing to confirm that your application {{application_number}} has been received by the Authority and has been entered into the licensing assessment process.

Your submission is now queued for an initial completeness review. Should any information be missing or require clarification, we will contact you through the Regulatory Portal with a formal request.

No action is required from you at this time. Please retain the application number above; it is the reference for all correspondence relating to this matter.

What happens next
Once the completeness review is concluded, the application will be allocated for assessment and you will be notified of any further requirements or of the determination in due course.

Regards,
{{app_name}}','APPLICATION_SUBMITTED_EMAIL_a6e0c3','application','application.submitted','active'),
('a6f88ea1-06a7-41fa-9e5a-d61ddeaefcab','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Sent to assigned workflow reviewers / sector regulators when an applicant resubmits. (in_app)','application.resubmitted.reviewer','in_app','Application Resubmitted for Review - {{application_number}}','{{applicant_name}} has resubmitted application {{application_number}}. It is awaiting your review at step "{{current_workflow_step}}".','APPLICATION_RESUBMITTED_REVIEWER_IN_APP','application','application.resubmitted.reviewer','active'),
('a793024b-1459-4357-ac4a-0ad8524d7a52','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'SMS provider unavailable or failing (in_app)','system_health.sms_provider_failure','in_app','SMS provider failure','SMS delivery is failing ({{failure_count}} failures in {{window_label}}). Latest error: {{error_message}}.','SYSTEM_HEALTH_SMS_PROVIDER_FAILURE_IN_APP','system','system_health.sms_provider_failure','active'),
('a837fd3f-f926-4936-a3a7-3c9cfaf97720','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notification to workflow reviewers when a new application is assigned for review. (in_app)','application.submitted.reviewer','in_app','New Application Assigned for Review','New application {{application_number}} from {{applicant_name}} is awaiting review at step "{{current_workflow_step}}".','APPLICATION_SUBMITTED_REVIEWER_IN_APP','application','application.submitted.reviewer','active'),
('a842ea5e-7117-4743-8b25-330e8c35e6f7','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Failed (Email)','payment.failed','email','Payment not accepted | {{application_number}}','We are writing regarding the payment recorded against application {{application_number}}.

The payment has not been accepted and the prescribed fee therefore remains outstanding. The application cannot proceed until a valid payment has been received and verified.

{{#comments}}Reason recorded
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment again, or upload valid payment evidence where payment was made outside the portal.

What happens next
Once a valid payment has been received and verified, the application will proceed to assessment. If you believe the payment was made correctly, please contact the Authority quoting application number {{application_number}}.

Regards,
{{app_name}}','PAYMENT_FAILED_EMAIL_a842ea','payment','payment.failed','active'),
('a9041f9b-a5ae-4439-8ed5-38d814a33981','["registration_reference"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',4,4,NULL,NULL,'Registration Approved','registration.approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved. You may now sign in to the portal to continue.','REGISTRATION_APPROVED_IN_APP_a9041f','registration','registration.approved','active'),
('a92aa157-d9b7-4241-b056-09b933f83fe8','["license_number","license_type","initiated_by_name","new_valid_until","notes"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-06-19T07:53:14.065373+00:00','medium',1,1,NULL,NULL,'License Renewal Requested','license.renewal_requested','email','Renewal requested: License {{license_number}}','A renewal request has been submitted for license {{license_number}} ({{license_type}}) by {{initiated_by_name}}.

New proposed validity: {{new_valid_until}}.

Notes: {{notes}}

Please review in the portal.','LICENSE_RENEWAL_REQUESTED_EMAIL_a92aa1','license','license.renewal_requested','active'),
('aa3e99d1-baff-4e19-b626-0ebbbfee6914','["application_number","amount","currency"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Required','payment.required','in_app','Payment required | {{application_number}}','A payment of {{currency}} {{amount}} is required before application {{application_number}} can be submitted for assessment.','PAYMENT_REQUIRED_IN_APP_aa3e99','payment','payment.required','active'),
('ab094387-ec14-43c3-9afc-6bff5b276280','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration is resubmitted (email)','registration.resubmitted','email','Registration {{registration_reference}} resubmitted','Registration {{registration_reference}} was resubmitted by {{applicant_name}} on {{submitted_date}}.','REGISTRATION_RESUBMITTED_EMAIL','registration','registration.resubmitted','active'),
('ab27c324-11f3-4c01-a2c0-3f73d66366ed','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Prudential assessment reviewed. (in_app)','prudential_assessment_reviewed','in_app','Assessment reviewed: {{entity_name}}','Assessment for {{entity_name}} has been reviewed. Notes: {{review_notes}}','PRUDENTIAL_ASSESSMENT_REVIEWED_IN_APP','prudential_assessment_reviewed','prudential_assessment_reviewed','active'),
('ab6a4720-deb0-4cb5-af28-837bf6451e0a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A new complaint was created (in_app)','conduct_complaint_created','in_app','New complaint: {{subject}}','Complaint {{complaint_number}} created for {{entity_name}}.','CONDUCT_COMPLAINT_CREATED_IN_APP','conduct_complaint_created','conduct_complaint_created','active'),
('ad274628-aa5b-41fe-836a-77ae2f38b80a','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Rejected (Email)','return.rejected','email','Return not accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

Following review, the return has not been accepted{{#rejected_at}} as at {{rejected_at}}{{/rejected_at}}. The reporting obligation for the period therefore remains outstanding.

{{#action_comments}}Reasons recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters recorded and file a corrected return for the period.

What happens next
The corrected return will be reviewed on receipt. Where the reporting obligation remains unmet, the consequences provided for under the applicable reporting requirements may apply.

Regards,
{{app_name}}','RETURN_REJECTED_EMAIL_ad2746','return','return.rejected','active'),
('ae2db0bd-08f8-490c-ac60-72ed7e43b924','["entity_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Access Revoked','entity.user_access_revoked','in_app','Portal access withdrawn | {{entity_name}}','Your portal access for {{entity_name}} has been withdrawn. Please contact the primary user of your organisation if this was unexpected.','ENTITY_USER_ACCESS_REVOKED_IN_APP_ae2db0','entity','entity.user_access_revoked','active'),
('ae56205f-2248-4f04-9b32-2683961ed1f6','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Workflow Action Taken on Registration','registration.workflow_action_taken','in_app','Action on registration {{registration_number}}','{{action_label}} performed on registration {{registration_number}}.','REGISTRATION_WORKFLOW_ACTION_TAKEN_IN_APP_ae5620','registration','registration.workflow_action_taken','active'),
('aea72b91-1468-4ba7-a220-e5c7aaf6fc93','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Return validation failed (email)','return.validation_failed','email','Validation issues identified on your return','We are writing regarding a regulatory return submitted through the Regulatory Portal.

Automated validation of the return identified {{error_count}} issue(s) that require attention before the return can be processed further.

Action required
Please sign in to the Regulatory Portal, open the return and review the validation messages recorded against the affected entries. Please correct the entries concerned, confirm that the reported figures reconcile, and resubmit the return.

What happens next
Once the corrected return is submitted, validation will run again and the return will proceed to review where no further issues are identified.

Regards,
{{app_name}}','RETURN_VALIDATION_FAILED_EMAIL','return','return.validation_failed','active'),
('aed04941-7a1b-4e01-b0ed-3838a0a1976f','[]',true,NULL,NULL,'2026-06-15T14:05:04.891952+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Resubmission Requested','return.resubmission_requested','in_app','Resubmission required | {{unique_id}}','Resubmission of return {{unique_id}} is required. Please sign in to review the matters raised and file the corrected return.','RETURN_RESUBMISSION_REQUESTED_IN_APP_aed049','return','return.resubmission_requested','active'),
('af697367-1095-4adc-b554-ac61a4b2809b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Determination dispatched to the individual/entity (email)','fp.determination_dispatched','email','Fit and proper determination issued | {{individual_name}}','We are writing in connection with the fit and proper assessment undertaken by the Authority in respect of {{individual_name}}.

The Authority has concluded its assessment and a formal determination has been issued. The outcome recorded is: {{outcome}}.

For reasons of confidentiality, the determination and the material considered by the Authority are not reproduced in this email.

Action required
Please sign in to the Regulatory Portal to review the determination securely, together with any conditions, requirements or timeframes stated in it.

What happens next
Any obligation arising from the determination, and any right of review or representation available, are set out in the formal communication. Please quote reference {{individual_name}} and the associated case reference in any correspondence with the Authority on this matter.

Regards,
{{app_name}}','FP_DETERMINATION_DISPATCHED_EMAIL','fit_and_proper','fp.determination_dispatched','active'),
('af9de172-2a21-497c-91d3-4e64e3b8595a','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Rejected','application.rejected','in_app','Determination issued | {{application_number}}','A determination has been issued on application {{application_number}}: the application has not been approved. Please sign in to the Regulatory Portal to review the formal communication.','APPLICATION_REJECTED_IN_APP_af9de1','application','application.rejected','active'),
('b0f56cb4-2a21-40bf-9116-a87e1c24c867','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Fired when a complaint enters investigation. (email)','complaint.investigation_started','email','Complaint under investigation | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its initial assessment, the Authority has commenced an investigation into the matters raised.

Action required
No action is required from you at this time. Should any further information or document be required in order to progress the investigation, we will contact you with a specific request.

What happens next
The investigation will consider the matters raised together with any information obtained from the parties concerned. You will be advised of the outcome once the investigation has been concluded. The Authority may be limited in the detail it can disclose while the matter remains under investigation.

Regards,
{{app_name}}','COMPLAINT_INVESTIGATION_STARTED_EMAIL','complaint','complaint.investigation_started','active'),
('b104c3d2-6755-4449-bd81-ff05db698de7','["registration_reference","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Rejected','registration.rejected','in_app','Registration not approved | {{registration_reference}}','Registration {{registration_reference}} has not been approved. Please sign in to review the reasons recorded by the Authority.','REGISTRATION_REJECTED_IN_APP_b104c3','registration','registration.rejected','active'),
('b25fc8dd-00ec-45be-9b03-22bc58a28460','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Sent to the applicant after a resubmission is accepted by the server. (in_app)','application.resubmitted.applicant','in_app','Resubmission received | {{application_number}}','Your resubmission of application {{application_number}} was received on {{resubmitted_at}} and is now under review. No action is required at this time.','APPLICATION_RESUBMITTED_APPLICANT_IN_APP','application','application.resubmitted.applicant','active'),
('b2e4f4d0-c8d6-4090-8373-a072ef32edc7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirm to the submitter that a return was resubmitted successfully. (email)','return.resubmitted.confirmation','email','Resubmitted return received | {{return_unique_id}}','We are writing to confirm that the resubmitted regulatory return {{return_name}}, reference {{return_unique_id}}, was received by the Authority on {{resubmitted_at}}{{#actor_name}} following submission by {{actor_name}}{{/actor_name}}.

The return will be reviewed to confirm that the matters previously raised have been addressed.

Action required
No action is required from you at this time.

What happens next
The Authority will resume its review of the return and will notify you if any further correction or clarification is required.

Regards,
{{app_name}}','RETURN_RESUBMITTED_CONFIRMATION_EMAIL','return','return.resubmitted.confirmation','active'),
('b36ab030-5f48-4e7b-afd2-0095a0c417d5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Complaint acknowledgement to complainant (in_app)','complaint.acknowledged','in_app','Complaint acknowledged | {{complaint_number}}','Your complaint has been received and registered under reference {{complaint_number}}. No action is required at this time.','COMPLAINT_ACKNOWLEDGED_IN_APP','conduct','complaint.acknowledged','active'),
('b3ffea84-3117-4e1a-a03d-8c3bc859c241','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct action was assigned (email)','conduct_action_assigned','email','[Market Conduct] Action assigned — {{title}}','Hello,

You have been assigned a supervisory action.

Action: {{title}}
Type: {{action_type}}
Due date: {{due_date}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','CONDUCT_ACTION_ASSIGNED_EMAIL','conduct_action_assigned','conduct_action_assigned','active'),
('b43155e7-1667-4651-898f-9b0a2ca8df68','["entity_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Access Revoked (Email)','entity.user_access_revoked','email','Portal access withdrawn | {{entity_name}}','We are writing to advise that your portal access in respect of {{entity_name}} has been withdrawn. You will no longer be able to sign in to the Regulatory Portal on behalf of that entity.

Action required
No action is required from you if this change was expected. If the change was not expected, please contact the primary user of your organisation, or the Authority, without delay so that the position can be confirmed.

What happens next
Any filings or correspondence you had in progress remain available to the other authorised users of the entity. Access may be restored by the entity''s primary user where appropriate.

Regards,
{{app_name}}','ENTITY_USER_ACCESS_REVOKED_EMAIL_b43155','entity','entity.user_access_revoked','active'),
('b635160a-9c8f-490f-8ab3-72967fb64c1e','[]',true,NULL,NULL,'2026-06-15T14:05:04.891952+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Resubmission Requested (Email)','return.resubmission_requested','email','Resubmission required | {{unique_id}}','We are writing regarding the regulatory return recorded under reference {{unique_id}}.

Following review, a resubmission of the return is required before it can be accepted by the Authority.

{{#reason}}Matters to be addressed
{{reason}}

{{/reason}}Action required
Please sign in to the Regulatory Portal, address the matters identified and resubmit the return for the period.

What happens next
The resubmitted return will be reviewed on receipt. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','RETURN_RESUBMISSION_REQUESTED_EMAIL_b63516','return','return.resubmission_requested','active'),
('b67cf3c7-f5e7-4929-86c3-374ae7d92f9d','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Registration Step Approved','registration.approved_step','in_app','Registration {{registration_number}} approved at {{step_name}}','Registration {{registration_number}} approved at step {{step_name}}.','REGISTRATION_APPROVED_STEP_IN_APP_b67cf3','registration','registration.approved_step','active'),
('b8d51f39-11a6-4a1f-a9bf-f85e4c3b778e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Return validation failed during prudential evaluation. (in_app)','prudential_return_validation_failed','in_app','Return validation failed: {{entity_name}}','Return {{return_id}} failed validation ({{error_count}} errors).','PRUDENTIAL_RETURN_VALIDATION_FAILED_IN_APP','prudential_return_validation_failed','prudential_return_validation_failed','active'),
('bab9a950-e6b8-4209-8c6c-4b20de1af7ce','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_created (in_app)','conduct_action_created','in_app','Supervisory action issued: {{title}}','A {{action_type}} has been issued: {{title}}. Rationale: {{rationale}}. Due: {{due_date}}.','CONDUCT_ACTION_CREATED_IN_APP','conduct_action_created','conduct_action_created','active'),
('bba3d6fb-c816-4dc9-9a3e-94b656fbe823','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct alert was closed (in_app)','conduct_alert_closed','in_app','Alert closed: {{title}}','Alert {{alert_id}} closed. Reason: {{closure_reason}}.','CONDUCT_ALERT_CLOSED_IN_APP','conduct_alert_closed','conduct_alert_closed','active'),
('bc29400f-e6e1-43f2-94f3-3ed60decbe64','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a complaint is escalated to an enforcement case. (email)','complaint.escalated_to_enforcement','email','Complaint referred for enforcement consideration | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its consideration of the matters raised, the Authority has referred the matter for enforcement consideration. The matter is now recorded under enforcement case {{enforcement_case_number}}.

{{#note}}Basis for referral
{{note}}

{{/note}}Action required
No action is required from you at this stage unless the Authority issues a specific request. Any such request will be made through the Regulatory Portal.

What happens next
The enforcement process will be conducted in accordance with the Authority''s procedures and the governing legislation. You will be advised of any development that concerns you. Please quote enforcement case {{enforcement_case_number}} in future correspondence on this matter.

Regards,
{{app_name}}','COMPLAINT_ESCALATED_TO_ENFORCEMENT_EMAIL','complaint','complaint.escalated_to_enforcement','active'),
('bc91038b-68a5-427f-bf9e-8dd0e4a81252','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Consolidated prudential analysis has been generated for a return (email)','return.analysis_complete','email','Consolidated analysis ready — {{return_name}} ({{period}})','<p>Dear {{user_name}},</p><p>The consolidated prudential analysis for <b>{{return_name}}</b> (period {{period}}) has been generated.</p><p>Health score: <b>{{health_score}}</b><br/>Risk classification: <b>{{risk_level}}</b></p><p>Review it in the supervisor console.</p>','RETURN_ANALYSIS_COMPLETE_EMAIL','return','return.analysis_complete','active'),
('bd36be97-54ca-40e6-8ccd-27de9ae61b31','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'License has been reinstated (email)','license.reinstated','email','License {{license_number}} reinstated','Hello,

License {{license_number}} ({{license_type}}) has been reinstated and is now active.

View: {{app_url}}/licenses/{{license_id}}','LICENSE_REINSTATED_EMAIL','license','license.reinstated','active'),
('bd507c3a-3ba4-4f9e-8d28-9ebfec19d277','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Complaint investigation past its SLA (in_app)','complaint.investigation_overdue','in_app','Overdue investigation: {{complaint_number}}','The investigation of complaint {{complaint_number}} is overdue (SLA {{sla_due_at}}).','COMPLAINT_INVESTIGATION_OVERDUE_IN_APP','conduct','complaint.investigation_overdue','active'),
('bd565169-db57-464c-9ca6-ad420387e384','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Reviewer saved a comment on an application without changing workflow state. (in_app)','application.comment_saved','in_app','Query raised | {{application_number}}','A reviewer has added a query or remark to application {{application_number}}. Please sign in to the Regulatory Portal to review it.','APPLICATION_COMMENT_SAVED_IN_APP','application','application.comment_saved','active'),
('bdb241d2-e711-4e88-9ce7-5e13ced11fc5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Decision package ready for issue (in_app)','application.decision_ready','in_app','Decision ready: {{application_number}}','The decision package for application {{application_number}} is ready for dispatch.','APPLICATION_DECISION_READY_IN_APP','licensing','application.decision_ready','active'),
('be930629-e802-40a3-a481-adce12198128','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Application escalated to supervisor (in_app)','application.escalated_to_supervisor','in_app','Application escalated | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer for attention.','APPLICATION_ESCALATED_TO_SUPERVISOR_IN_APP','licensing','application.escalated_to_supervisor','active'),
('bea3f056-4c87-4241-ac44-42a51f0d2ac4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Critical prudential risks detected — supervisor attention required (email)','return.supervisor_escalation','email','[ESCALATION] {{return_name}} — {{risk_level}} risk','<p>Dear {{user_name}},</p><p>An escalation has been raised for <b>{{return_name}}</b> filed by <b>{{entity_name}}</b>.</p><p><b>Health score:</b> {{health_score}}<br/><b>Risk level:</b> {{risk_level}}<br/><b>Reason:</b> {{escalation_reason}}</p><p>Please review immediately in the supervisor console.</p>','RETURN_SUPERVISOR_ESCALATION_EMAIL','return','return.supervisor_escalation','active'),
('bfe2c4ef-6ae1-40a2-9c3f-4659b1f4e822','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration workflow starts (in_app)','registration.workflow_started','in_app','Registration {{registration_reference}} workflow started','Workflow {{workflow_name}} (v{{workflow_version}}) started for registration {{registration_reference}}.','REGISTRATION_WORKFLOW_STARTED_IN_APP','registration','registration.workflow_started','active'),
('c0e8f468-bb56-410d-b69d-3dd207f243e3','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Database cron job failure (in_app)','system_health.cron_failure','in_app','Cron job failed: {{job_label}}','The cron job {{job_label}} failed at {{occurred_at}}: {{error_message}}.','SYSTEM_HEALTH_CRON_FAILURE_IN_APP','system','system_health.cron_failure','active'),
('c1383509-f011-4625-828b-d844934e6d82','[]',true,NULL,NULL,'2026-08-06T10:27:14.083424+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Complaint information request dispatched (in_app)','complaint.rfi_issued','in_app','Information required | {{complaint_number}}','Additional information is required in respect of complaint {{complaint_number}}{{#question_count}} ({{question_count}} item(s)){{/question_count}}. Please respond by {{due_at}}.',NULL,'complaint','complaint.rfi_issued','active'),
('c20c14c7-49cd-4793-93bd-b014f7e58bf9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Consolidated prudential analysis has been generated for a return (in_app)','return.analysis_complete','in_app','Analysis ready for {{return_name}} ({{period}})','Consolidated analysis for {{return_name}} for period {{period}} is now available. Health score: {{health_score}}.','RETURN_ANALYSIS_COMPLETE_IN_APP','return','return.analysis_complete','active'),
('c2962e2a-47e2-456b-8c14-6f624c858b37','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notice that a scheduled form version will become effective on a future date (email)','form_version.upcoming','email','Upcoming form version: {{form_name}} (v{{semantic_version}})','Hello,

A new version (v{{semantic_version}}) of the form "{{form_name}}" becomes effective on {{effective_date}}.

Please review the changes before the activation date: {{app_url}}

Regards,
Regulatory Portal','FORM_VERSION_UPCOMING_EMAIL','form_version','form_version.upcoming','active'),
('c29ef2d3-f213-49ac-bf99-e356fee3de4f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'An applicant submitted responses to an RFI. (in_app)','application.rfi_responded','in_app','RFI response submitted','Applicant has responded to the RFI on application {{application_number}}.','APPLICATION_RFI_RESPONDED_IN_APP','application','application.rfi_responded','active'),
('c359684e-bf1c-4e49-9b8e-6ff564737470','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Pattern detected across complaints (email)','conduct.pattern_alert','email','Complaint pattern alert: {{pattern_label}}','A pattern was detected across {{complaint_count}} complaints ({{pattern_label}}). Review for possible systemic issues.','CONDUCT_PATTERN_ALERT_EMAIL','conduct','conduct.pattern_alert','active'),
('c38ae0ad-df02-4c96-ac2f-f2dd09f29413','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','low',3,3,NULL,NULL,'License renewal approved (in_app)','license.renewal_approved','in_app','Licence renewal approved | {{license_number}}','The renewal of licence {{license_number}} has been approved. The licence is now valid until {{new_valid_until}}.','LICENSE_RENEWAL_APPROVED_IN_APP','license','license.renewal_approved','active'),
('c39a3ec2-ceaf-4421-a3ad-f7bdbb5bb884','["license_number","license_type","entity_name","valid_until","days_until_expiry","app_name"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-06-19T07:53:14.065373+00:00','medium',1,1,NULL,NULL,'License Expiring (Officer)','license.expiring_soon_officer','email','License {{license_number}} expiring in {{days_until_expiry}} days','Dear Officer,

License {{license_number}} ({{license_type}}) for {{entity_name}} is expiring on {{valid_until}} ({{days_until_expiry}} days remaining).

Please coordinate renewal proceedings if applicable.

Regards,
{{app_name}}','LICENSE_EXPIRING_SOON_OFFICER_EMAIL_c39a3e','license','license.expiring_soon_officer','active'),
('c41f0814-0455-45f6-a2c8-ab2faac69466','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application Escalated (Email)','application.escalated','email','Application {{application_number}} escalated to senior reviewer','Dear {{applicant_name}},

Your application {{application_number}} has been escalated to a senior reviewer at step "{{step_name}}" by {{actor_name}}.

Remarks: {{comments}}

You will be notified of the next update.

Portal: {{portal_url}}','APPLICATION_ESCALATED_EMAIL_c41f08','application','application.escalated','active'),
('c4795acd-6cb4-43ec-856b-5a88e17e3fd7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Application routed to legal review (email)','application.routed_to_legal','email','Legal review required: {{application_number}}','Application {{application_number}} has been routed to legal/compliance review by {{actor_name}}.','APPLICATION_ROUTED_TO_LEGAL_EMAIL','licensing','application.routed_to_legal','active'),
('c4884c8c-259c-4b45-91d7-2311771696ef','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'License has been cancelled (in_app)','license.cancelled','in_app','License {{license_number}} cancelled','License {{license_number}} has been cancelled. Reason: {{reason}}','LICENSE_CANCELLED_IN_APP','license','license.cancelled','active'),
('c544166e-9dcb-426b-8bec-a93ec65fa35e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'RFI item has passed its due date without response (in_app)','application.rfi_overdue','in_app','Information request overdue | {{application_reference}}','The information request on application {{application_reference}} was due by {{due_at}} and remains outstanding. Please respond through the Regulatory Portal without further delay.','APPLICATION_RFI_OVERDUE_IN_APP','application','application.rfi_overdue','active'),
('c5713c4c-af8b-44eb-a56f-69273f16eaf2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal panel assigned (in_app)','license_appeal.panel_assigned','in_app','Appeal {{appeal_reference}} referred to panel','Your appeal {{appeal_reference}} has been referred to an appeal panel.','LICENSE_APPEAL_PANEL_ASSIGNED_IN_APP','license_appeal','license_appeal.panel_assigned','active'),
('c5e7b5b0-7400-4128-a61c-9ab1b87edcb5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Licence variation approved (email)','license.varied','email','Licence variation recorded | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has recorded a variation to the licence. The variation takes effect as recorded in the licence record.

Summary of the variation
{{variation_summary}}

Action required
Please sign in to the Regulatory Portal to review the amended licence particulars, the formal communication and any conditions arising from the variation.

What happens next
The licence, as varied, continues in force subject to its conditions. Please ensure that your operations, records and reporting reflect the variation, and contact the Authority if any aspect requires clarification.

Regards,
{{app_name}}','LICENSE_VARIED_EMAIL','licensing','license.varied','active'),
('c646dc60-da15-4a45-b3de-fba873dde323','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Resubmission Requested (Email)','registration.resubmission_requested','email','Resubmission required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

Following review, the request cannot be determined in its current form and a resubmission is required.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, revise the registration request to address each matter identified{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}, and resubmit it with any further documents required.

What happens next
The Authority will resume its review once a complete resubmission has been received.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','REGISTRATION_RESUBMISSION_REQUESTED_EMAIL_c646dc','registration','registration.resubmission_requested','active'),
('c653c34b-18d8-4979-8706-2a486e53b994','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal lodged (email)','license_appeal.filed','email','Appeal lodged: {{appeal_reference}}','An appeal ({{appeal_reference}}) has been lodged against refused application {{application_number}}.','LICENSE_APPEAL_FILED_EMAIL','license_appeal','license_appeal.filed','active'),
('c6848fed-b6c4-4103-bc97-dd804565b199','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Entity responded to a complaint information request (in_app)','complaint.rfi_responded','in_app','Response received: complaint {{complaint_number}}','{{entity_name}} responded to the information request on complaint {{complaint_number}}.','COMPLAINT_RFI_RESPONDED_IN_APP','conduct','complaint.rfi_responded','active'),
('c69fa5aa-421d-4650-800d-1a7a383a4441','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A thematic review was assigned (email)','conduct_thematic_review_assigned','email','Thematic review assigned to you','You are the lead officer on thematic review {{title}}.','CONDUCT_THEMATIC_REVIEW_ASSIGNED_EMAIL','conduct_thematic_review_assigned','conduct_thematic_review_assigned','active'),
('c6e15337-a1ca-4653-ad6b-1970de50bae7','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Fully Approved','return.approved','in_app','Return accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been accepted by the Authority. No further action is required for this reporting period.','RETURN_APPROVED_IN_APP_c6e153','return','return.approved','active'),
('c6e97708-4aa8-4afc-bade-4c858df59061','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Prudential assessment reviewed. (email)','prudential_assessment_reviewed','email','[Prudential] Assessment reviewed for {{entity_name}}','Assessment for {{entity_name}} has been reviewed. Notes: {{review_notes}}','PRUDENTIAL_ASSESSMENT_REVIEWED_EMAIL','prudential_assessment_reviewed','prudential_assessment_reviewed','active'),
('c730790b-df56-4147-899f-a80b388d6fbe','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Fired when a complaint is closed. (in_app)','complaint.closed','in_app','Complaint closed | {{complaint_number}}','Complaint {{complaint_number}} has been closed. Please sign in to review the outcome recorded by the Authority.','COMPLAINT_CLOSED_IN_APP','complaint','complaint.closed','active'),
('c75afdc1-66bb-4ec3-8544-ca1af7c59e1f','["application_number","step_name","status","comments","recipient_name"]',true,NULL,NULL,'2026-06-02T10:20:05.159163+00:00','2026-06-02T10:20:05.159163+00:00','medium',1,1,NULL,NULL,'Application forwarded to next level (email)','application.approved_step','email','Your application {{application_number}} has moved to the next review level','Hello {{recipient_name}},

Your application {{application_number}} has been reviewed at "{{step_name}}" and forwarded to the next review level.

Current status: {{status}}
Remarks from reviewer: {{comments}}

We will notify you of further updates as the review progresses.

Thank you.','APPLICATION_APPROVED_STEP_EMAIL_c75afd','application','application.approved_step','active'),
('c7b344f8-20c7-4754-9adb-2f02181f6730','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A licensee replied on a correspondence thread (in_app)','correspondence.reply_received','in_app','New reply on {{reference}}','{{sender_name}} replied on correspondence {{reference}} — {{subject}}.','CORRESPONDENCE_REPLY_RECEIVED_IN_APP','correspondence','correspondence.reply_received','active'),
('c8a51962-eebe-4331-bfb3-f70ebf03540f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Repeated email delivery failures (email)','notification.admin_failure_alert','email','⚠ Email delivery failures detected on {{app_name}}','Multiple email notifications have failed to deliver in the last hour.

Failure count: {{failure_count}}
Latest event: {{latest_event_key}}
Latest error: {{latest_error}}

Review the notification log at {{app_url}}/admin/notification-logs','NOTIFICATION_ADMIN_FAILURE_ALERT_EMAIL','notification','notification.admin_failure_alert','active'),
('ca3f1448-616f-47b0-81b5-d346bf7ed08a','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Scheduled job failures detected (email)','system_health.scheduler_failure','email','Scheduler failures detected','{{failure_count}} scheduled jobs failed in the last {{window_label}}. Latest: {{job_label}} — {{error_message}}.','SYSTEM_HEALTH_SCHEDULER_FAILURE_EMAIL','system','system_health.scheduler_failure','active'),
('caf71d50-5197-406b-982a-f54b207497cc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'RFI response is due within 48 hours. (email)','application.rfi_near_due','email','Reminder: information required | {{application_number}}','We are writing further to the information request issued in connection with application {{application_number}}.

Our records indicate that a response to the outstanding items has not yet been received.

Action required
Please sign in to the Regulatory Portal and provide the requested information and supporting documents against each outstanding item.

Deadline
A response is required by {{due_date}}.

What happens next
Once your response is received, the Authority will continue its assessment. If a response is not received by the date stated, the application may be delayed or determined on the information currently available.

If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','APPLICATION_RFI_NEAR_DUE_EMAIL','application','application.rfi_near_due','active'),
('ccd6e8d2-f815-4285-b562-929136bdd3bf','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notification template version published (in_app)','notification_template.published','in_app','Template published: {{template_name}}','Notification template "{{template_name}}" version {{version}} was published by {{actor_name}}.','NOTIFICATION_TEMPLATE_PUBLISHED_IN_APP','administration','notification_template.published','active'),
('cd7e5566-270d-415b-92af-c6b9ace1aef4','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Committee decision recorded (in_app)','fp.committee_decision','in_app','Committee decision: {{individual_name}}','The committee recorded the decision "{{decision}}" for {{individual_name}}.','FP_COMMITTEE_DECISION_IN_APP','fit_and_proper','fp.committee_decision','active'),
('ce7e0663-a3ee-4005-a3f1-c8f211e768c4','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Sent Back','registration.send_back','in_app','Registration returned | {{registration_reference}}','Registration {{registration_reference}} has been returned at the {{step_name}} stage for further action. Please sign in to review the remarks recorded.','REGISTRATION_SEND_BACK_IN_APP_ce7e06','registration','registration.send_back','active'),
('cea78ff5-2f4b-4e80-a60e-6b772eda7d5e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Complaint acknowledgement to complainant (email)','complaint.acknowledged','email','Complaint acknowledged | {{complaint_number}}','We are writing to acknowledge receipt of your complaint, which has been registered by the Authority under reference {{complaint_number}}.

Your complaint will be assessed to determine the appropriate course of action, which may include seeking further information from you or from the regulated entity concerned.

Action required
No action is required from you at this time. Please quote reference {{complaint_number}} in any communication with the Authority concerning this matter.

What happens next
We will contact you if further information is required in order to progress the matter, and will advise you of the outcome once the assessment has been concluded. Please note that the Authority may be limited in the information it can disclose about a regulated entity while a matter remains under consideration.

Regards,
{{app_name}}','COMPLAINT_ACKNOWLEDGED_EMAIL','conduct','complaint.acknowledged','active'),
('cef39bfa-bd8e-4394-b5c0-fb09421d41ad','["full_name","entity_name","email"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Primary User Created','entity.primary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted primary portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','ENTITY_PRIMARY_USER_CREATED_IN_APP_cef39b','entity','entity.primary_user_created','active'),
('cf60c0c7-8a2a-43d7-8fd4-a182c30a3b4f','["entity_name","new_role"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'User Role Changed','entity.user_role_changed','in_app','Portal permissions updated | {{entity_name}}','Your portal role for {{entity_name}} has been updated to {{new_role}}. Please sign in to review the actions now available to you.','ENTITY_USER_ROLE_CHANGED_IN_APP_cf60c0','entity','entity.user_role_changed','active'),
('d009f830-8890-43f0-866b-7c97df65cea9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Analyst has overridden or escalated an AI assessment recommendation (in_app)','application.ai_overridden','in_app','AI recommendation {{decision}}','Analyst {{decision}} the AI recommendation on application {{application_reference}}. Justification: {{justification}}','APPLICATION_AI_OVERRIDDEN_IN_APP','application','application.ai_overridden','active'),
('d088d37b-e182-4ba7-a046-8b003dbbc212','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return Returned for Correction (Email)','return.returned_for_correction','email','Corrections requested for return {{return_name}}','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was returned for correction by {{reviewer_name}}.

Remarks:
{{comments}}

Portal: {{portal_link}}','RETURN_RETURNED_FOR_CORRECTION_EMAIL_d088d3','return','return.returned_for_correction','active'),
('d261d9bd-ffbe-41ac-9131-7d1a6a054b1e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Progress update issued to the complainant (in_app)','complaint.complainant_update','in_app','Complaint update | {{complaint_number}}','There is an update on complaint {{complaint_number}}: {{update_summary}}','COMPLAINT_COMPLAINANT_UPDATE_IN_APP','conduct','complaint.complainant_update','active'),
('d368b134-d9df-4b20-a59e-547cdafad561','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'A thread is awaiting a response (email)','correspondence.awaiting_response','email','Response required | {{reference}}','We are writing further to the Authority''s communication issued under reference {{reference}}.

Subject: {{subject}}

Our records indicate that a response has not yet been received.

Action required
Please sign in to the Regulatory Portal, open the correspondence thread bearing reference {{reference}} and provide your response together with any documents requested.

What happens next
Once your response is received the Authority will consider it and will advise you of any further steps. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','CORRESPONDENCE_AWAITING_RESPONSE_EMAIL','communications','correspondence.awaiting_response','active'),
('d3b46eee-6ed1-49a8-ae5b-d34b6f79d901','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Notify the opposite party when a new return comment is added. (email)','return.comment_added','email','Remark recorded on return | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}.

A remark has been recorded on the return file by {{actor_name}} in the course of review.

{{#action_comments}}Remark
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review of the return once any clarification requested has been received.

Regards,
{{app_name}}','RETURN_COMMENT_ADDED_EMAIL','return','return.comment_added','active'),
('d3c6f613-c177-48f4-9068-2b391b127a74','["application_number","step_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Workflow Step Approved','application.approved_step','in_app','Assessment progressed | {{application_number}}','Application {{application_number}} has completed the {{step_name}} stage and has progressed to the next stage of assessment. No action is required from you at this time.','APPLICATION_APPROVED_STEP_IN_APP_d3c6f6','application','application.approved_step','active'),
('d424f4c7-f92f-43a4-bd32-b7b68c84a34a','[]',true,NULL,NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00','high',1,1,NULL,NULL,'RFI awaiting supervisory approval (in_app)','complaint.rfi_approval_requested','in_app','RFI approval needed: {{complaint_number}}','An information request on complaint {{complaint_number}} is awaiting your approval. {{question_count}} question(s) drafted by {{drafter_name}}.',NULL,'complaint','complaint.rfi_approval_requested','active'),
('d4b68716-67fc-448c-88f3-e7dbc68c4fc9','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Returned for Correction (Email)','registration.returned_for_correction','email','Registration returned for correction | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which has been considered by the Authority at the {{step_name}} stage.

The request has been returned to you so that the matters identified during review may be addressed.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, address each of the matters identified{{#reviewer_name}} raised by {{reviewer_name}}{{/reviewer_name}}, and resubmit the registration request.

What happens next
Once your resubmission is received, the review will resume from the stage at which the request was returned.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','REGISTRATION_RETURNED_FOR_CORRECTION_EMAIL_d4b687','registration','registration.returned_for_correction','active'),
('d4d61b5a-b189-4036-8bc9-d1685aa3044c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Confirm to the submitter that a return was submitted successfully. (email)','return.submitted.confirmation','email','Return received | {{return_unique_id}}','We are writing to confirm that the regulatory return {{return_name}} for the reporting period {{return_period}} {{return_year}}, submitted by {{entity_name}}, has been received by the Authority under reference {{return_unique_id}}.

{{#submitted_by_name}}The return was submitted by {{submitted_by_name}}.
{{/submitted_by_name}}{{#new_status}}The return is currently recorded as awaiting review by the Authority.
{{/new_status}}
Action required
No action is required from you at this time. Please retain reference {{return_unique_id}} for any correspondence concerning this filing.

What happens next
The return will be validated and reviewed by the Authority. Should any figure require correction or clarification, a request will be issued to you through the Regulatory Portal.

Regards,
{{app_name}}','RETURN_SUBMITTED_CONFIRMATION_EMAIL','return','return.submitted.confirmation','active'),
('d509186d-f97f-4de4-a8ea-e8798d87fc1f','["license_number","old_status","new_status","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'License Status Changed','license.status_changed','in_app','Licence status updated | {{license_number}}','The status of licence {{license_number}} has changed from {{old_status}} to {{new_status}}. Please sign in to review the formal communication and any action required.','LICENSE_STATUS_CHANGED_IN_APP_d50918','license','license.status_changed','active'),
('d5bcd523-376c-4a1e-97af-34c9c6b98f6f','["application_number","reviewer_name","comments"]',true,NULL,NULL,'2026-07-23T13:27:23.54131+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Comment Saved (Email)','application.comment_saved','email','Reviewer query recorded | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A remark has been recorded on the application file by {{reviewer_name}} as part of the assessment.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark in full and to provide any clarification requested. Where a formal information request accompanies the remark, the required response and supporting documents should be submitted through the portal.

What happens next
The Authority will continue its assessment once any clarification requested has been received.

Regards,
{{app_name}}','APPLICATION_COMMENT_SAVED_EMAIL_d5bcd5','application','application.comment_saved','active'),
('d5c96ca1-60bf-41a1-9ea9-c3dd41bcf9aa','[]',true,NULL,NULL,'2026-06-15T14:11:17.985886+00:00','2026-06-15T14:11:17.985886+00:00','medium',1,1,NULL,NULL,'Return Escalated','return.escalated','in_app','Return {{return_name}} escalated','Return {{return_name}} was escalated.','RETURN_ESCALATED_IN_APP_d5c96c','return','return.escalated','active'),
('d5d0e893-582e-48df-b63b-0d78452e90f4','[]',true,NULL,NULL,'2026-07-10T06:38:46.967288+00:00','2026-07-10T06:38:46.967288+00:00','medium',1,1,NULL,NULL,'Complaint Assigned','complaint.assigned','in_app','Complaint {{complaint_number}} assigned','Complaint "{{subject}}" assigned to you. SLA due {{sla_due_at}}.','COMPLAINT_ASSIGNED_IN_APP_d5d0e8','complaint','complaint.assigned','active'),
('d6a262b2-11f8-4aef-8eb8-68bdbc0ef77c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Fit and proper assessment assigned (in_app)','fp.assessment_assigned','in_app','F&P assessment assigned: {{individual_name}}','You have been assigned the fit and proper assessment for {{individual_name}}.','FP_ASSESSMENT_ASSIGNED_IN_APP','fit_and_proper','fp.assessment_assigned','active'),
('d771a2b8-8355-4b67-b6a4-0baf5ca2b34c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_created (email)','conduct_action_created','email','[Market Conduct] Supervisory action issued — {{title}}','Hello,

A new supervisory action has been issued.

Action: {{title}}
Type: {{action_type}}
Due date: {{due_date}}

Rationale:
{{rationale}}

Description:
{{description}}

Open the ledger: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','CONDUCT_ACTION_CREATED_EMAIL','conduct_action_created','conduct_action_created','active'),
('d78aa50d-b83e-44e0-aaa9-8d866b8b0dee','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'AI processing failure (in_app)','ai.processing_failed','in_app','AI processing failed: {{job_label}}','AI processing for {{job_label}} failed: {{error_message}}.','AI_PROCESSING_FAILED_IN_APP','reporting','ai.processing_failed','active'),
('d7962c7c-7402-42e2-abb0-f9e8192a5486','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A licensee replied on a correspondence thread (email)','correspondence.reply_received','email','New reply on correspondence {{reference}}','Hello,

{{sender_name}} has replied on correspondence {{reference}} ("{{subject}}").

{{body}}

Open the thread here: {{app_url}}

Regards,
Regulatory Portal','CORRESPONDENCE_REPLY_RECEIVED_EMAIL','correspondence','correspondence.reply_received','active'),
('d7fc17cd-42a6-4438-af93-df68281cad10','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Email delivery failure threshold breached (email)','system_health.smtp_failure_threshold','email','Email delivery failures: {{failure_count}} in {{window_label}}','{{failure_count}} email deliveries failed in the last {{window_label}}. Latest error: {{error_message}}.','SYSTEM_HEALTH_SMTP_FAILURE_THRESHOLD_EMAIL','system','system_health.smtp_failure_threshold','active'),
('d8c8398c-9437-46a6-bf02-ada851a0d574','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'First successful delivery of a new schedule (email)','report.first_delivery_success','email','Schedule confirmed: {{report_name}}','The schedule for "{{report_name}}" delivered successfully for the first time. Future runs will follow {{schedule_summary}}.','REPORT_FIRST_DELIVERY_SUCCESS_EMAIL','reporting','report.first_delivery_success','active'),
('d91ebfd0-d53c-439f-b9f3-d2991e8589b1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return validation passed (in_app)','return.validation_passed','in_app','Return validation passed','The submitted return has passed automated validation and is now awaiting review by the Authority. No action is required at this time.','RETURN_VALIDATION_PASSED_IN_APP','return','return.validation_passed','active'),
('d95c25b7-2f2c-4094-a73d-b353536784af','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Prudential breach (in_app)','return.breach_critical','in_app','Prudential threshold breach recorded','A reported indicator ({{metric_key}}) has breached its applicable threshold: reported {{value}} against {{threshold_value}}. Please sign in to review the position; a supervisory communication may follow.','RETURN_BREACH_CRITICAL_IN_APP','return','return.breach_critical','active'),
('d9a98c3c-5ce7-42e0-afcc-b46b34ae2000','["registration_reference","reviewer_name","comments"]',true,NULL,NULL,'2026-07-23T13:27:23.54131+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Comment Saved (Email)','registration.comment_saved','email','Reviewer remark recorded | {{registration_reference}}','We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

A remark has been recorded on the registration file by {{reviewer_name}} in the course of that review.

Remark
{{comments}}

Action required
Please sign in to the portal to review the remark in full and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','REGISTRATION_COMMENT_SAVED_EMAIL_d9a98c','registration','registration.comment_saved','active'),
('d9d0771e-d23e-49b7-83c0-a8902e16d361','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Critical AI insight requiring review (email)','ai.critical_insight','email','Critical AI insight: {{insight_title}}','A critical AI insight requires supervisory review: {{insight_title}}. {{insight_summary}}','AI_CRITICAL_INSIGHT_EMAIL','reporting','ai.critical_insight','active'),
('da58bad0-16ad-4a75-98d4-f0ef40553170','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when an enforcement case is withdrawn. (email)','enforcement.case_withdrawn','email','Enforcement case withdrawn | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been withdrawn by the Authority.

{{#note}}Basis recorded by the Authority
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case.

What happens next
The withdrawal concludes the enforcement process in relation to this case. The Authority''s ordinary supervisory engagement continues, and any separate matter previously notified to you is unaffected. Please quote enforcement case {{enforcement_case_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','ENFORCEMENT_CASE_WITHDRAWN_EMAIL','enforcement','enforcement.case_withdrawn','active'),
('dad2b772-3852-4080-831a-a26fb3d32809','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Workflow Action Taken on Return (Email)','return.workflow_action_taken','email','Update on return {{return_name}}: {{action_label}}','Dear {{entity_name}},

Action "{{action_label}}" was performed on your return "{{return_name}}" ({{period}} {{year}}) by {{reviewer_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_link}}','RETURN_WORKFLOW_ACTION_TAKEN_EMAIL_dad2b7','return','return.workflow_action_taken','active'),
('db06a601-6de1-4efe-9a70-e1128ca966b1','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Return Approved at Step','return.approved_step','in_app','Return {{return_name}} approved at {{step_name}}','Return {{return_name}} approved at step {{step_name}}.','RETURN_APPROVED_STEP_IN_APP_db06a6','return','return.approved_step','active'),
('db388263-a7c1-4193-a0ff-0c09f66f2bbd','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct action was completed (in_app)','conduct_action_completed','in_app','Action completed: {{title}}','Action {{title}} completed. Outcome: {{outcome}}.','CONDUCT_ACTION_COMPLETED_IN_APP','conduct_action_completed','conduct_action_completed','active'),
('dcb12637-7ff1-494b-8d6c-f428dfa99d2e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'An internal colleague was added to a thread (email)','correspondence.internal_participant_added','email','You were added to a communication thread','{{actor}} added you to {{reference}} — {{subject}}','CORRESPONDENCE_INTERNAL_PARTICIPANT_ADDED_EMAIL','communications','correspondence.internal_participant_added','active'),
('dd2a5f3b-315f-4222-be1f-323f4d0239f5','["license_number","license_type","reason"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-06-19T07:53:14.065373+00:00','medium',1,1,NULL,NULL,'License Revoked (Detailed)','license.revoked','email','License {{license_number}} revoked','License {{license_number}} ({{license_type}}) has been revoked.

Justification: {{reason}}

Effective immediately.','LICENSE_REVOKED_EMAIL_dd2a5f','license','license.revoked','active'),
('ddf4bd16-c414-46dc-9d09-f0b2b51b59b8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Notifies admins of a new registration submission (email)','registration.new_submission','email','New registration submitted: {{registration_reference}}','A new registration {{registration_reference}} was submitted by {{applicant_name}} ({{email}}) on {{submitted_date}}.','REGISTRATION_NEW_SUBMISSION_EMAIL','registration','registration.new_submission','active'),
('df646f80-0c21-47a4-b6fd-bfcd5aab51c1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'License expiring soon reminder (email)','license.expiring_soon','email','Reminder: License {{license_number}} expires in {{days_until_expiry}} day(s)','Hello,

This is a reminder that license {{license_number}} ({{license_type}}) will expire on {{valid_until}} — {{days_until_expiry}} day(s) from now.

Please log in to {{app_url}}/licenses/{{license_id}} to initiate renewal.

If you have already renewed, you can ignore this message.','LICENSE_EXPIRING_SOON_EMAIL','license','license.expiring_soon','active'),
('df9e1716-4eb7-4c09-a6b1-5d6b1f45f0e8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A high-severity Fit & Proper screening finding was raised. (in_app)','fp_high_severity_finding','in_app','High-severity F&P finding','{{high_count}} high-severity finding(s) raised for {{individual_name}}. Review in the Manual Review Queue.','FP_HIGH_SEVERITY_FINDING_IN_APP','fp_high_severity_finding','fp_high_severity_finding','active'),
('e03821d0-0acb-493f-ad06-567bce6ddce7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Personal questionnaire submitted (in_app)','fp.pq_submitted','in_app','Questionnaire submitted: {{individual_name}}','The personal questionnaire for {{individual_name}} has been submitted and is ready for assessment.','FP_PQ_SUBMITTED_IN_APP','fit_and_proper','fp.pq_submitted','active'),
('e260e93f-5d33-4d44-8d48-97f985894c79','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Rule fired for the first time after activation (email)','rule.first_fired','email','Rule "{{rule_name}}" fired for the first time','The {{rule_type}} rule "{{rule_name}}" matched a record for the first time ({{source_reference}}). Review the outcome to confirm the configuration behaves as intended.','RULE_FIRST_FIRED_EMAIL','administration','rule.first_fired','active'),
('e287b194-7338-4a62-afef-bb62daab3f7f','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'SMS provider unavailable or failing (email)','system_health.sms_provider_failure','email','SMS provider failure','SMS delivery is failing ({{failure_count}} failures in {{window_label}}). Latest error: {{error_message}}.','SYSTEM_HEALTH_SMS_PROVIDER_FAILURE_EMAIL','system','system_health.sms_provider_failure','active'),
('e2ec9fd9-6a85-4eb3-94b2-07f43556eeab','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'Prudential escalation created. (in_app)','prudential_escalation_created','in_app','Escalation raised: {{entity_name}}','A prudential escalation has been raised for {{entity_name}}. Reason: {{reason}}','PRUDENTIAL_ESCALATION_CREATED_IN_APP','prudential_escalation_created','prudential_escalation_created','active'),
('e34d15fd-82db-4a75-980c-25553b9a6183','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Legal review completed (in_app)','application.legal_review_completed','in_app','Legal review completed: {{application_number}}','Legal review for application {{application_number}} is complete. Outcome: {{outcome}}.','APPLICATION_LEGAL_REVIEW_COMPLETED_IN_APP','licensing','application.legal_review_completed','active'),
('e387d393-bc21-472d-9491-d7759d5b77d1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'conduct_action_waived (in_app)','conduct_action_waived','in_app','Action waived: {{title}}','Action {{title}} has been waived. Reason: {{waiver_reason}}.','CONDUCT_ACTION_WAIVED_IN_APP','conduct_action_waived','conduct_action_waived','active'),
('e3a5a2fe-d8b5-4ec6-a308-e3615a0fa850','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration step is assigned to a reviewer (in_app)','registration.step_assigned','in_app','New registration assigned: {{registration_reference}}','You have a new registration {{registration_reference}} pending at step {{step_name}}.','REGISTRATION_STEP_ASSIGNED_IN_APP','registration','registration.step_assigned','active'),
('e448f0bc-84d7-4819-832f-480166351f94','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Triggered when a registration is pending review (in_app)','registration.pending_review','in_app','Registration {{registration_reference}} pending review','Registration {{registration_reference}} is pending review at {{step_name}}.','REGISTRATION_PENDING_REVIEW_IN_APP','registration','registration.pending_review','active'),
('e4cafbfc-67f8-44b3-9ba3-5a9a9e9d5580','["return_name","actor_name"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Submitted','compliance.return_submitted','in_app','Return submitted | {{return_name}}','{{actor_name}} submitted the regulatory return {{return_name}}. The return is now awaiting review by the Authority.','COMPLIANCE_RETURN_SUBMITTED_IN_APP_e4cafb','compliance','compliance.return_submitted','active'),
('e609b3f9-66b2-48c1-90d6-549c407e408c','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'A monitoring rule fired (email)','conduct_monitoring_rule_triggered','email','Monitoring rule triggered: {{rule_name}}','Monitoring rule {{rule_name}} triggered for {{entity_name}}.','CONDUCT_MONITORING_RULE_TRIGGERED_EMAIL','conduct_monitoring_rule_triggered','conduct_monitoring_rule_triggered','active'),
('e68c0b87-4b81-4356-8202-c704591e67e7','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'RFI item has passed its due date without response (email)','application.rfi_overdue','email','Overdue: information required | {{application_reference}}','We are writing regarding application {{application_reference}}.

Our records indicate that the information requested by the Authority was due by {{due_at}} and has not yet been received. The assessment of the application cannot continue while these items remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide the outstanding information and supporting documents without further delay. If there is a reason for the delay, please record it against the request so that it can be taken into account.

What happens next
Once your response is received the assessment will resume. Where information remains outstanding, the Authority may proceed to determine the application on the information available to it, or close the application in accordance with its procedures.

Regards,
{{app_name}}','APPLICATION_RFI_OVERDUE_EMAIL','application','application.rfi_overdue','active'),
('e68c25d6-31b9-4484-8359-5b24b69315d1','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'License has expired (email)','license.expired','email','License {{license_number}} has expired','Hello,

License {{license_number}} ({{license_type}}) expired on {{valid_until}}.

Please contact the regulator or log in to {{app_url}}/licenses/{{license_id}} for next steps.','LICENSE_EXPIRED_EMAIL','license','license.expired','active'),
('e74f1bd3-33e4-471c-9b11-35a8de56a7e0','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A conduct action was assigned (in_app)','conduct_action_assigned','in_app','Action assigned: {{title}}','You have been assigned a supervisory action: {{title}} (due {{due_date}}).','CONDUCT_ACTION_ASSIGNED_IN_APP','conduct_action_assigned','conduct_action_assigned','active'),
('e75f3412-9ee6-49e2-87b8-f1d23ea948a8','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','critical',3,3,NULL,NULL,'Fired when a licensee response is recorded on an enforcement case. (email)','enforcement.response_received','email','Response received | {{enforcement_case_number}}','We are writing to confirm that your response in connection with enforcement case {{enforcement_case_number}} has been received and recorded by the Authority.

{{#note}}Recorded particulars
{{note}}

{{/note}}Action required
No action is required from you at this time. Should any clarification or further document be required, the Authority will issue a specific request through the Regulatory Portal.

What happens next
The Authority will consider the response and any accompanying material before determining the matter, and will communicate its decision in accordance with its procedures. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','ENFORCEMENT_RESPONSE_RECEIVED_EMAIL','enforcement','enforcement.response_received','active'),
('e76a7079-0c47-496c-8b27-ef3ea4d8aabe','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Return Approved at Step (Email)','return.approved_step','email','Return {{return_name}} approved at step {{step_name}}','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was approved at step "{{step_name}}" by {{actor_name}} and forwarded to the next level.

Remarks: {{comments}}

Portal: {{portal_link}}','RETURN_APPROVED_STEP_EMAIL_e76a70','return','return.approved_step','active'),
('e8c014b7-7dcb-4359-9018-4f5d341b5676','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal acknowledged (in_app)','license_appeal.acknowledged','in_app','Appeal {{appeal_reference}} acknowledged','Your appeal {{appeal_reference}} has been acknowledged and is under review.','LICENSE_APPEAL_ACKNOWLEDGED_IN_APP','license_appeal','license_appeal.acknowledged','active'),
('e8c329fa-65b4-4c9a-96c4-427b9810162f','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Application More Info Requested (Email)','application.more_info_requested','email','More information needed for application {{application_number}}','Dear {{applicant_name}},

The reviewer of your application {{application_number}} has requested additional information at step "{{step_name}}".

Details requested:
{{comments}}

Please respond at your earliest convenience.

Portal: {{portal_url}}','APPLICATION_MORE_INFO_REQUESTED_EMAIL_e8c329','application','application.more_info_requested','active'),
('e90efe3e-b884-4fcd-94f7-ea9d0257f871','["license_number","entity_name","days_until_expiry"]',true,NULL,NULL,'2026-06-19T07:53:14.065373+00:00','2026-06-19T07:53:14.065373+00:00','medium',1,1,NULL,NULL,'License Expiring (Officer In-App)','license.expiring_soon_officer','in_app','License {{license_number}} expiring soon','License {{license_number}} for {{entity_name}} expires in {{days_until_expiry}} days.','LICENSE_EXPIRING_SOON_OFFICER_IN_APP_e90efe','license','license.expiring_soon_officer','active'),
('e9b16b31-c711-443b-885b-cf8e94f33e8e','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A Fit & Proper appeal decision was recorded. (in_app)','fp_appeal_decided','in_app','F&P appeal decided','Decision recorded on your appeal: {{decision}}.','FP_APPEAL_DECIDED_IN_APP','fp_appeal_decided','fp_appeal_decided','active'),
('eb1d5987-a251-437b-bbed-f3eb6c9016dc','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Sent to the applicant when correction is required (email)','registration.correction_required','email','Correction required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

The request cannot proceed in its current form. It has been made available to you again so that the matters identified during review may be corrected.

{{#reviewer_comments}}Matters to be corrected
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, correct each of the matters identified and resubmit the registration request together with any revised supporting documents.

What happens next
Review of your registration request will resume once a corrected submission has been received.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','REGISTRATION_CORRECTION_REQUIRED_EMAIL','registration','registration.correction_required','active'),
('eb478351-0748-44e1-9fd3-86230681ac61','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Remediation action due soon (in_app)','prudential.remediation_due','in_app','Remediation action due | {{entity_name}}','The remediation action "{{action_title}}" for {{entity_name}} is due by {{due_date}}. Please sign in to record progress or completion.','PRUDENTIAL_REMEDIATION_DUE_IN_APP','prudential','prudential.remediation_due','active'),
('eb5c49f3-0838-4e46-bb4a-b9dd869652e3','["application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-05-11T06:14:50.160872+00:00','medium',1,1,NULL,NULL,'Regulator Assignment Changed','regulator.assignment_changed','in_app','Application {{application_number}} reassigned','Application {{application_number}} was reassigned.','REGULATOR_ASSIGNMENT_CHANGED_IN_APP_eb5c49','regulator','regulator.assignment_changed','active'),
('ec39c41d-a4f8-4950-ae67-a69f2688f084','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Group-wide contagion risk alert (in_app)','prudential.group_contagion_alert','in_app','Group contagion alert: {{group_name}}','Contagion risk detected across the {{group_name}} group: {{summary}}. Affected entities: {{affected_entities}}.','PRUDENTIAL_GROUP_CONTAGION_ALERT_IN_APP','prudential','prudential.group_contagion_alert','active'),
('ec651aa9-99ee-446e-b11a-bf92db5362d9','["return_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Changes Requested (Email)','compliance.return_rejected_or_changes_requested','email','Correction required | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

Following review, the return cannot be accepted in its current form and corrections are required before it can be processed further.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, ensure that the reported figures are reconciled and resubmit the return with any supporting documents required.

What happens next
The Authority will resume its review once the corrected return has been received. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_EMAIL_ec651a','compliance','compliance.return_rejected_or_changes_requested','active'),
('ec790545-2127-4744-8d5d-f44af9fcb5ba','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing appeal acknowledged (email)','license_appeal.acknowledged','email','Appeal {{appeal_reference}} acknowledged','Your appeal {{appeal_reference}} has been acknowledged and is now under review.','LICENSE_APPEAL_ACKNOWLEDGED_EMAIL','license_appeal','license_appeal.acknowledged','active'),
('ed5d3483-fa10-4538-a19c-aed821d9facf','["registration_reference","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Registration Rejected (Email)','registration.rejected','email','Registration outcome | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}.

The Authority has completed its review of the request. Following that review, the registration request has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the portal to review the outcome in full. No further action is required in respect of this request unless you wish to submit a fresh request.

What happens next
A new registration request may be submitted once the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','REGISTRATION_REJECTED_EMAIL_ed5d34','registration','registration.rejected','active'),
('ed943039-9a70-4e36-8337-f2165e17839d','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'A thematic review was assigned (in_app)','conduct_thematic_review_assigned','in_app','Thematic review assigned to you','You are the lead officer on thematic review {{title}}.','CONDUCT_THEMATIC_REVIEW_ASSIGNED_IN_APP','conduct_thematic_review_assigned','conduct_thematic_review_assigned','active'),
('ef126e3f-0d87-4589-8f82-5e442d21b80b','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Repeated dispatch failure for the same event (email)','system_health.dispatch_failure_repeated','email','Repeated dispatch failure: {{event_key}}','Event {{event_key}} has failed to dispatch {{failure_count}} times. Latest error: {{error_message}}.','SYSTEM_HEALTH_DISPATCH_FAILURE_REPEATED_EMAIL','system','system_health.dispatch_failure_repeated','active'),
('f07e0536-fa25-47ad-83d6-62c83c66c731','["application_number","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Regulator Comment / Query','regulator.comment_added_or_query_raised','in_app','Query raised | {{application_number}}','The Authority has raised a query on application {{application_number}}. Please sign in to the Regulatory Portal to review and respond.','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_IN_APP_f07e05','regulator','regulator.comment_added_or_query_raised','active'),
('f114e508-e31c-4241-b75a-bee5d373e2fb','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','low',1,1,NULL,NULL,'License has been renewed (email)','license.renewed','email','License {{license_number}} renewed','Hello,

Good news — license {{license_number}} ({{license_type}}) has been renewed.
Valid until: {{valid_until}}

View: {{app_url}}/licenses/{{license_id}}','LICENSE_RENEWED_EMAIL','license','license.renewed','active'),
('f20a2fe8-3b14-41e0-b4ed-152818740bbf','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-06-15T13:50:03.270737+00:00','medium',1,1,NULL,NULL,'Registration Forwarded to Next Level (Email)','registration.approved_step','email','Registration {{registration_number}} approved at step {{step_name}}','Dear {{applicant_name}},

Your registration {{registration_number}} has been approved at step "{{step_name}}" by {{actor_name}} and forwarded to the next level.

Remarks: {{comments}}

Portal: {{portal_url}}','REGISTRATION_APPROVED_STEP_EMAIL_f20a2f','registration','registration.approved_step','active'),
('f3c3d968-4720-49b0-91f9-5e3beac26e89','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Fit and proper assessment assigned (email)','fp.assessment_assigned','email','F&P assessment assigned: {{individual_name}}','You have been assigned the fit and proper assessment for {{individual_name}}.','FP_ASSESSMENT_ASSIGNED_EMAIL','fit_and_proper','fp.assessment_assigned','active'),
('f42c76ab-4893-463c-a844-1c3496f1d05f','["receipt_number","amount","currency","application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Payment Received','payment.received','in_app','Payment received | {{application_number}}','A payment of {{currency}} {{amount}} has been received for application {{application_number}}{{#receipt_number}} under receipt {{receipt_number}}{{/receipt_number}}. Verification by the Authority is pending.','PAYMENT_RECEIVED_IN_APP_f42c76','payment','payment.received','active'),
('f5094bd2-4578-4cff-8876-d94fe1c8049e','["application_number"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Submitted','application.submitted','in_app','Application submitted | {{application_number}}','Application {{application_number}} has been submitted successfully and is now queued for review. No action is required from you at this time.','APPLICATION_SUBMITTED_IN_APP_f5094b','application','application.submitted','active'),
('f53595b0-7483-446c-9a7a-98824b5786e0','[]',true,NULL,NULL,'2026-06-15T13:50:03.270737+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Return Sent Back','return.send_back','in_app','Return returned for correction | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been returned for correction at the {{workflow_step_name}} stage. Please sign in to review the remarks and resubmit.','RETURN_SEND_BACK_IN_APP_f53595','return','return.send_back','active'),
('f58cd35c-718b-49c3-aadb-97ffca5bf091','[]',true,NULL,NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00','medium',1,1,NULL,NULL,'RFI approved and dispatched (in_app)','complaint.rfi_approved','in_app','RFI approved: {{complaint_number}}','The information request on complaint {{complaint_number}} was approved and dispatched to {{entity_name}}.',NULL,'complaint','complaint.rfi_approved','active'),
('f5b4a261-d846-4d37-a8f3-deff80a8c680','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Automation/business rule activated (in_app)','rule.activated','in_app','Rule activated: {{rule_name}}','The {{rule_type}} rule "{{rule_name}}" was activated by {{actor_name}}.','RULE_ACTIVATED_IN_APP','administration','rule.activated','active'),
('f74a45f2-c91f-4f47-aa00-bf013e7aa1e6','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Ongoing-monitoring recheck produced a medium/high severity finding. (in_app)','fp_monitoring_alert','in_app','F&P monitoring alert','A monitoring recheck raised a new finding requiring review.','FP_MONITORING_ALERT_IN_APP','fp_monitoring_alert','fp_monitoring_alert','active'),
('f79407a9-bf39-4ce9-822e-23787b4c19d0','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','high',1,1,NULL,NULL,'SLA / escalation configuration changed — notifies only team leads mapped to the affected process_type. (email)','sla.configuration_updated','email','SLA updated: {{process_type}}','Hi,

The SLA configuration for "{{process_type}}" was updated by {{updated_by_email}}.

Change: {{change_summary}}

Note: New SLA values apply only to new cases or newly entered workflow stages. In-progress timers are not recalculated.

Open the SLA Manager to review: {{app_url}}/admin/sla-manager','SLA_CONFIGURATION_UPDATED_EMAIL','sla','sla.configuration_updated','active'),
('f80de2cb-05ff-4b2b-ae9f-0746162ec8a5','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Notify the opposite party when a new return comment is added. (in_app)','return.comment_added','in_app','Remark recorded | {{return_unique_id}}','{{actor_name}} recorded a remark on return {{return_name}} ({{return_unique_id}}). Please sign in to review it.','RETURN_COMMENT_ADDED_IN_APP','return','return.comment_added','active'),
('f8655b1c-1d06-4835-bfdb-5c47bef92f50','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Critical AI insight requiring review (in_app)','ai.critical_insight','in_app','Critical AI insight: {{insight_title}}','A critical AI insight requires supervisory review: {{insight_title}}. {{insight_summary}}','AI_CRITICAL_INSIGHT_IN_APP','reporting','ai.critical_insight','active'),
('f9aec361-c1ed-4c23-a4ef-761148e3c795','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Examination finding recorded (email)','prudential.examination_finding_recorded','email','Examination finding recorded | {{entity_name}}','We are writing in connection with the examination undertaken by the Authority in respect of {{entity_name}}.

A finding has been recorded and made available to the entity for response. The finding is titled "{{finding_title}}" and has been assessed as {{severity_label}}.

Action required
Please sign in to the Regulatory Portal to review the finding in full and to provide the entity''s response, including any remedial action taken or proposed and the timeframe for its completion.

What happens next
The Authority will consider the entity''s response and will advise whether further action, including a remediation requirement, is necessary. The supporting examination material is not reproduced in this email and remains available securely in the portal.

Regards,
{{app_name}}','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_EMAIL','prudential','prudential.examination_finding_recorded','active'),
('fab404e6-8c08-4bc1-9323-d9177b3995c9','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-24T10:38:21.940999+00:00','high',3,3,NULL,NULL,'Decision dispatched to applicant (in_app)','application.decision_dispatched','in_app','Decision issued | {{application_number}}','The decision on application {{application_number}} has been issued. Outcome: {{outcome}}. Please sign in to the Regulatory Portal to review the formal decision.','APPLICATION_DECISION_DISPATCHED_IN_APP','licensing','application.decision_dispatched','active'),
('fdbf86fc-3160-4870-9f8a-635af23748f2','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','critical',1,1,NULL,NULL,'Prudential threshold breach detected. (in_app)','prudential_breach_detected','in_app','Threshold breach: {{entity_name}} · {{metric_key}}','{{severity}} breach on {{metric_key}} (value {{value}} vs {{threshold_value}}).','PRUDENTIAL_BREACH_DETECTED_IN_APP','prudential_breach_detected','prudential_breach_detected','active'),
('fdd81904-0550-407f-ae47-3bb16c662430','[]',true,NULL,NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00','high',1,1,NULL,NULL,'RFI returned for rework (in_app)','complaint.rfi_rejected','in_app','RFI returned: {{complaint_number}}','The information request drafted on complaint {{complaint_number}} was returned for rework. Reason: {{rejection_reason}}',NULL,'complaint','complaint.rfi_rejected','active'),
('ff26fef7-0361-42e4-9646-72ce2d1a8f3b','["application_number","step_name","comments"]',true,NULL,NULL,'2026-05-11T04:58:51.693507+00:00','2026-08-24T10:38:21.940999+00:00','medium',3,3,NULL,NULL,'Application Sent Back','application.send_back','in_app','Application returned for correction | {{application_number}}','Application {{application_number}} has been returned to you for correction at the {{step_name}} stage. Please review the reviewer''s remarks in the Regulatory Portal and resubmit.','APPLICATION_SEND_BACK_IN_APP_ff26fe','application','application.send_back','active'),
('ff3e2d0b-cff7-4b02-a49d-e43463e5d110','[]',true,NULL,NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','medium',1,1,NULL,NULL,'Licensing officer assigned to an application (in_app)','application.officer_assigned','in_app','Application {{application_number}} assigned to you','You have been assigned as licensing officer for application {{application_number}} ({{applicant_name}}).','APPLICATION_OFFICER_ASSIGNED_IN_APP','licensing','application.officer_assigned','active')
ON CONFLICT DO NOTHING;
-- notification_template_versions (750 rows)
INSERT INTO public.notification_template_versions ("id","template_id","version","severity","variables","published_by","published_at","created_at","template_code","name","module","event_key","channel","subject","body","content_hash") VALUES
('0006ecd7-ee66-4009-9aa5-21bb6d4a3c1e','6cdfde28-6684-4f29-8b4c-e9fc241dc948',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_EDIT_REQUESTED_EMAIL_6cdfde','Return Edit Requested (Email)','return','return.edit_requested','email','Edits requested on return {{return_name}}','Dear {{entity_name}},

Reviewer {{reviewer_name}} has requested edits on your return "{{return_name}}" ({{period}} {{year}}).

Remarks:
{{comments}}

Portal: {{portal_link}}','46962303ad20eb92426a918f495dbff8'),
('00312b9d-56c6-460e-97a8-9f9137d4cdad','00521588-d19e-467c-9f7c-c396f9176f17',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_ASSIGNED_EMAIL','Examination team assignment (email)','prudential','prudential.examination_assigned','email','Examination assigned: {{entity_name}}','You have been assigned to the {{examination_type}} examination of {{entity_name}} starting {{start_date}}.','ced74b443599bd419f5ebdaea50006bd'),
('011096b7-7675-4240-bbbe-d061af4df634','56727bd8-735a-46aa-82d7-840814c51307',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_BREACH_WARNING_EMAIL','Prudential warning (email)','return','return.breach_warning','email','Supervisory review of a reported indicator','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, against an applicable threshold of {{threshold_value}}. This has been noted for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded and to confirm the accuracy of the reported figures. Where the reported position is accurate, please be prepared to explain the circumstances and any measures being taken.

What happens next
The Authority may issue a further information request or supervisory communication in respect of this matter. Detailed supervisory analysis is not reproduced in this email and is available securely in the portal where applicable.

Regards,
{{app_name}}','396c0bf8cad2107677bb4cb799d2f211'),
('01f93c81-3241-4564-91d4-0ab122033476','48243db2-5f19-4d83-b37a-8b7720089337',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_SUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was submitted successfully. (in_app)','return','return.submitted.confirmation','in_app','Return submitted | {{return_unique_id}}','Return {{return_name}} for {{return_period}} {{return_year}} was submitted as {{return_unique_id}} and is now awaiting review. No action is required at this time.','25a87d4ea7b124dc96468ccd6617d390'),
('023b3609-b239-4a2b-a14f-bc29127708b8','cf60c0c7-8a2a-43d7-8fd4-a182c30a3b4f',1,'medium','["entity_name","new_role"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_USER_ROLE_CHANGED_IN_APP_cf60c0','User Role Changed','entity','entity.user_role_changed','in_app','Your role was updated','Your role on {{entity_name}} was changed to {{new_role}}.','e7906f42792f3734cc4fc640035ab29c'),
('03609aa1-1d0d-4f17-aa8d-c99bfe51b099','28841d8e-4b76-4f13-b210-9c2587afea54',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_CORRECTION_REQUIRED_IN_APP','Sent to the applicant when correction is required (in_app)','registration','registration.correction_required','in_app','Correction required | {{registration_reference}}','Registration {{registration_reference}} requires correction before it can proceed. Please sign in, address the matters raised and resubmit.{{#portal_url}} {{portal_url}}{{/portal_url}}','175e83391d87ec20b2d6b52f78752120'),
('037d06a2-7db2-468f-8077-26005a426f27','8884a5c3-5808-456a-9100-6f8f769afaed',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','AI_INSIGHT_GENERATED_IN_APP','AI insight generated (in_app)','reporting','ai.insight_generated','in_app','New AI insight: {{insight_title}}','A new AI insight is available: {{insight_title}}. {{insight_summary}}','56d29220c9ab46e82ae5d0ad27ffd71f'),
('03fcff61-de11-40a6-84bf-12fd9343eea9','f42c76ab-4893-463c-a844-1c3496f1d05f',2,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_RECEIVED_IN_APP_f42c76','Payment Received','payment','payment.received','in_app','Payment received | {{application_number}}','A payment of {{currency}} {{amount}} has been received for application {{application_number}}{{#receipt_number}} under receipt {{receipt_number}}{{/receipt_number}}. Verification by the Authority is pending.','7f9aab587c746a4151c19b837dcba087'),
('063a04fc-7edc-4805-a7da-5e40fce29ff6','94ebb0b9-9bf3-45fb-981d-d1dc69a0718c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_APPROVED_EMAIL_94ebb0','Return Fully Approved (Email)','return','return.approved','email','Return accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The Authority has completed its review and the return has been accepted{{#approved_at}} with effect from {{approved_at}}{{/approved_at}}.

{{#action_comments}}Remarks recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
No further action is required from you in respect of this reporting period. Please retain this confirmation for your records.

What happens next
The accepted return forms part of the Authority''s supervisory record for {{entity_name}}. Subsequent reporting obligations continue to apply in accordance with your reporting calendar.

Regards,
{{app_name}}','3ded96f39ac8dc3974538aeec2456700'),
('06bd6535-be27-44ed-b41d-f9cebd49d56e','76d4963a-bdfd-41f0-80d1-55126847a935',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SUPERVISORY_PLAN_CREATED_IN_APP','Supervisory plan created for a licensee (in_app)','prudential','supervisory_plan.created','in_app','Supervisory plan created: {{entity_name}}','A supervisory plan has been created for {{entity_name}} for cycle {{cycle}}.','3a2c6d164dec85d39b201c309e913ef5'),
('06c37d10-9975-4f80-9e7c-24808179c7d8','d3c6f613-c177-48f4-9068-2b391b127a74',1,'medium','["application_number","step_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_APPROVED_STEP_IN_APP_d3c6f6','Workflow Step Approved','application','application.approved_step','in_app','Application {{application_number}}: step approved','Application {{application_number}} step "{{step_name}}" was approved. It is now at the next stage.','7bc818db3a44f56cddb5a6f84425a6e8'),
('07ebd0d4-4cd2-44d5-b021-eeceb96a0e53','a5b02246-9787-4c34-9d7b-5fd2f78e2bf6',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_RFI_DUE_REMINDER_EMAIL','complaint.rfi_due_reminder (email)','complaint','complaint.rfi_due_reminder','email','Reminder: information required | {{complaint_number}}','We are writing further to the information request issued in connection with complaint reference {{complaint_number}}.

Our records indicate that {{outstanding_count}} item(s) remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide a response to each outstanding item, together with any supporting documents.

Deadline
A response is required by {{due_at}}.

What happens next
Once your response is received, the Authority will continue its consideration of the matter. Where information remains outstanding, the Authority may proceed on the basis of the information available to it. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','2d4fdadcd226bccd9117c5765ace96d6'),
('0906223d-3eba-4c0b-9000-8b9697c4a0b2','3519e82a-1f02-4841-8aef-b3df7176365e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was resubmitted successfully. (in_app)','return','return.resubmitted.confirmation','in_app','Return resubmitted successfully: {{return_unique_id}}','Your return {{return_unique_id}} has been resubmitted successfully and is back under review.','55d267c7b1fa13897ccf7e3799d88520'),
('091c4e79-9d47-4228-b0ab-439bdcede51a','39a53136-df6b-4de7-869f-44f381f1004b',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_NOTICE_ISSUED_EMAIL','Fired when a formal notice is issued on an enforcement case. (email)','enforcement','enforcement.notice_issued','email','Enforcement notice — Case {{enforcement_case_number}}','A formal notice has been issued on enforcement case {{enforcement_case_number}}.

Details:
{{note}}','6055af4b92cee488f8288c1c7e24940a'),
('09667250-ce53-4dfa-9ce8-b0d55979ccc7','c544166e-9dcb-426b-8bec-a93ec65fa35e',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_OVERDUE_IN_APP','RFI item has passed its due date without response (in_app)','application','application.rfi_overdue','in_app','Information request overdue | {{application_reference}}','The information request on application {{application_reference}} was due by {{due_at}} and remains outstanding. Please respond through the Regulatory Portal without further delay.','5ac8c7637d8aa564428f4c480df021a2'),
('096b3aaa-87b8-4403-bae7-caef48d1201f','d95c25b7-2f2c-4094-a73d-b353536784af',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_BREACH_CRITICAL_IN_APP','Prudential breach (in_app)','return','return.breach_critical','in_app','Prudential threshold breach recorded','A reported indicator ({{metric_key}}) has breached its applicable threshold: reported {{value}} against {{threshold_value}}. Please sign in to review the position; a supervisory communication may follow.','993894cbf87ad3d48f3704415565408a'),
('0976c788-9a5c-4ae1-9a51-174b5323db22','a5d235ed-a152-47ae-9f0e-047640693ee5',3,'medium','["full_name","entity_name","email"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_SECONDARY_USER_CREATED_IN_APP_a5d235','Secondary User Created','entity','entity.secondary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','5f6bf3749093cc1a438b9cea6d5492d8'),
('09a9b0a7-5b7b-4289-a437-4337399e27ad','971480d7-7d54-4a77-bcc0-fde3ef419723',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_EMAIL','Examination notice issued to entity (email)','prudential','prudential.examination_notice_issued','email','Examination notice issued | {{entity_name}}','We are writing to advise that the Authority has issued a notice of examination in respect of {{entity_name}}. The examination is scheduled to commence on {{start_date}}.

The purpose of the examination, its scope and the information required from the entity are set out in the formal notice available to you in the Regulatory Portal.

Action required
Please sign in to the Regulatory Portal to review the examination notice, note the information and documents requested, and confirm the arrangements proposed. Where a nominated contact is required, please record those details in the portal.

What happens next
The Authority''s examination team will engage with your nominated contact on the arrangements for the examination. Findings arising from the examination, if any, will be communicated to the entity for response in accordance with the Authority''s procedures.

Regards,
{{app_name}}','661889f317d4e01cbfe5da0e8d1bdeec'),
('0a5329e6-5f6c-484d-b086-253f61b10af4','a6e0c375-f1a8-4f68-8add-759597e0d9db',1,'medium','["application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_EMAIL_a6e0c3','Application Submitted (Email)','application','application.submitted','email','Application Submitted: {{application_number}}','Your application ({{application_number}}) has been submitted and is now under review.','ce8be474dcd8d744bdda889263523d72'),
('0a9df174-0470-473b-b4ac-267fe13b0362','199cd816-de6d-48f8-8e11-02897c05899d',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_CERTIFICATE_ISSUED_IN_APP','Licence certificate issued (in_app)','licensing','license.certificate_issued','in_app','Licence certificate available | {{license_number}}','The certificate for licence {{license_number}} is now available in the Regulatory Portal for download.','6aeb021635ed4990272c4da44ca09067'),
('0ab67479-601f-487e-a158-7b4133357527','eb1d5987-a251-437b-bbed-f3eb6c9016dc',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_CORRECTION_REQUIRED_EMAIL','Sent to the applicant when correction is required (email)','registration','registration.correction_required','email','Correction required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

The request cannot proceed in its current form. It has been made available to you again so that the matters identified during review may be corrected.

{{#reviewer_comments}}Matters to be corrected
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, correct each of the matters identified and resubmit the registration request together with any revised supporting documents.

What happens next
Review of your registration request will resume once a corrected submission has been received.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','544737b5a2e2ef219a86984febafff19'),
('0ae3843b-f9de-4b7a-a9b3-ca20185f2366','9b93e78c-9aa8-4f2c-a000-5eb32cfc425c',2,'medium','["return_name","due_date"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_DUE_EMAIL_9b93e7','Return Due Reminder (Email)','compliance','compliance.return_due','email','Regulatory return due | {{return_name}}','We are writing to remind you of a regulatory reporting obligation falling due.

The return {{return_name}} is required to be submitted to the Authority by {{due_date}}.

Action required
Please sign in to the Regulatory Portal, complete each schedule of the return and submit it together with any supporting documents required. Please ensure that the figures reported are complete, reconciled and consistent with your accounting records before submission.

Deadline
The return must be submitted by {{due_date}}.

What happens next
Once submitted, the return will be validated and reviewed by the Authority. You will be notified if any correction or clarification is required. Late submission may attract the consequences provided for under the applicable reporting requirements.

Regards,
{{app_name}}','78cfe3a927928dba5df6510f7ce2824a'),
('0b134b48-3c9f-4ec2-b8e7-f75db6a7c8eb','bd565169-db57-464c-9ca6-ad420387e384',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on an application without changing workflow state. (in_app)','application','application.comment_saved','in_app','Query raised | {{application_number}}','A reviewer has added a query or remark to application {{application_number}}. Please sign in to the Regulatory Portal to review it.','26fdd43b8289cb4092c34d42f50940c3'),
('0b4fbbff-1768-458c-a40c-ab076388bc5c','e68c0b87-4b81-4356-8202-c704591e67e7',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_OVERDUE_EMAIL','RFI item has passed its due date without response (email)','application','application.rfi_overdue','email','RFI response overdue','The RFI on application {{application_reference}} was due on {{due_at}} and is now overdue.','c5669b078e9efa70f82bb4660afe803a'),
('0b5d17e1-7d38-48e7-9afe-267cbc13da4f','83931a1c-5ab6-4853-af19-0a16c3f638dc',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','WORKFLOW_PUBLISHED_IN_APP','Approval workflow version published (in_app)','administration','workflow.published','in_app','Workflow published: {{workflow_name}}','The approval workflow "{{workflow_name}}" version {{version}} was published by {{actor_name}} and now governs new cases.','57ca4a937cb1db9b4c0466b4a86d647b'),
('0b87838f-843d-4d0c-a482-89d4e3879871','d5bcd523-376c-4a1e-97af-34c9c6b98f6f',2,'medium','["application_number","reviewer_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_COMMENT_SAVED_EMAIL_d5bcd5','Application Comment Saved (Email)','application','application.comment_saved','email','Reviewer query recorded | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A remark has been recorded on the application file by {{reviewer_name}} as part of the assessment.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark in full and to provide any clarification requested. Where a formal information request accompanies the remark, the required response and supporting documents should be submitted through the portal.

What happens next
The Authority will continue its assessment once any clarification requested has been received.

Regards,
{{app_name}}','97221a0ba5b26ff6a083ff476faef7ca'),
('0bf6a6d1-4dff-4a60-8fef-b88a96c4fa7a','6ace3917-a745-4374-bdb2-903cd2b559d7',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ESCALATION_RESOLVED_EMAIL','Prudential escalation resolved. (email)','prudential_escalation_resolved','prudential_escalation_resolved','email','[Prudential] Escalation resolved for {{entity_name}}','Prudential escalation for {{entity_name}} resolved. Decision: {{decision}}','fd6549fa32c93f854350c3f9f734250a'),
('0c040cd6-9099-4431-8ba8-4f7c2c22f06e','75ee9e28-721c-4641-bd28-a003d9018579',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_SLA_NEAR_BREACH_EMAIL','A thread response deadline is approaching (email)','communications','correspondence.sla_near_breach','email','Response deadline approaching — {{reference}}','{{subject}} is due by {{due_at}}','5bbd3b4e2a3f3930411e9ecd13090814'),
('0c82809a-fd05-46f9-99a5-ab67d2f09e95','ec790545-2127-4744-8d5d-f44af9fcb5ba',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_ACKNOWLEDGED_EMAIL','Licensing appeal acknowledged (email)','license_appeal','license_appeal.acknowledged','email','Appeal {{appeal_reference}} acknowledged','Your appeal {{appeal_reference}} has been acknowledged and is now under review.','b6472e41a6a6aeebc668a2340b342f45'),
('0cc7b9e0-5cf6-4af1-b204-fa2395067034','e68c0b87-4b81-4356-8202-c704591e67e7',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_OVERDUE_EMAIL','RFI item has passed its due date without response (email)','application','application.rfi_overdue','email','Overdue: information required | {{application_reference}}','We are writing regarding application {{application_reference}}.

Our records indicate that the information requested by the Authority was due by {{due_at}} and has not yet been received. The assessment of the application cannot continue while these items remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide the outstanding information and supporting documents without further delay. If there is a reason for the delay, please record it against the request so that it can be taken into account.

What happens next
Once your response is received the assessment will resume. Where information remains outstanding, the Authority may proceed to determine the application on the information available to it, or close the application in accordance with its procedures.

Regards,
{{app_name}}','2313b28aeddd56d12d92693c7b2127c6'),
('0d186d43-e68e-42fe-a357-2e698d145202','c20c14c7-49cd-4793-93bd-b014f7e58bf9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_ANALYSIS_COMPLETE_IN_APP','Consolidated prudential analysis has been generated for a return (in_app)','return','return.analysis_complete','in_app','Analysis ready for {{return_name}} ({{period}})','Consolidated analysis for {{return_name}} for period {{period}} is now available. Health score: {{health_score}}.','f5e19f3af58a4ec184b26e178da1cbc8'),
('0da14e35-a060-4104-b731-0e98642d169e','d261d9bd-ffbe-41ac-9131-7d1a6a054b1e',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_COMPLAINANT_UPDATE_IN_APP','Progress update issued to the complainant (in_app)','conduct','complaint.complainant_update','in_app','Complaint update | {{complaint_number}}','There is an update on complaint {{complaint_number}}: {{update_summary}}','43593cfa03d5ee80ef44c808caf4e90e'),
('0dd8f7f2-73b1-41f7-a8f2-888b1321983a','559dcb28-95ea-4087-ab0c-d16ad0485073',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_OVERDUE_EMAIL','Return overdue (email)','return','return.overdue','email','Overdue regulatory return | {{return_name}}','We are writing regarding the regulatory reporting obligations of {{entity_name}}.

Our records indicate that the return {{return_name}} for the reporting period {{return_period}} {{return_year}} has not been received by the applicable due date of {{due_date}}.

Action required
Please sign in to the Regulatory Portal and file the outstanding return without further delay. If the return has already been filed, or if there is a reason for the delay, please advise the Authority through the portal so that the position can be reconciled.

What happens next
The return will be reviewed on receipt. Continued failure to file may attract the consequences provided for under the applicable reporting requirements, including late filing charges or supervisory follow-up.

Regards,
{{app_name}}','154f2477c960a185dc6d051c7467ab88'),
('0e2265cf-1292-4f99-ae18-91e8728e05ce','d368b134-d9df-4b20-a59e-547cdafad561',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_AWAITING_RESPONSE_EMAIL','A thread is awaiting a response (email)','communications','correspondence.awaiting_response','email','Awaiting response — {{reference}}','{{subject}} is awaiting a response','f2fdde79c89cc5e77d97f36c4a1a0a11'),
('0e299ba2-c5e5-42be-b33b-45ee78d59297','26fd0af5-5b73-4c2f-9104-44cf466e00e4',1,'medium','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ASSIGNED_POST_SUBMISSION_EMAIL_26fd0a','Application Assigned (Post-Submission)','application','application.assigned_post_submission','email','Application {{unique_id}} assigned to you for review','Hello {{recipient_name}},

The submitted application "{{entity_name}}" ({{unique_id}}) has been assigned to you by {{assigned_by}} for review and action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','7654048eeb47fdf2c077ed6f9f8cf987'),
('0e542fd4-5061-4bfb-8e4a-17968e506054','cea78ff5-2f4b-4e80-a60e-6b772eda7d5e',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_ACKNOWLEDGED_EMAIL','Complaint acknowledgement to complainant (email)','conduct','complaint.acknowledged','email','Complaint acknowledged | {{complaint_number}}','We are writing to acknowledge receipt of your complaint, which has been registered by the Authority under reference {{complaint_number}}.

Your complaint will be assessed to determine the appropriate course of action, which may include seeking further information from you or from the regulated entity concerned.

Action required
No action is required from you at this time. Please quote reference {{complaint_number}} in any communication with the Authority concerning this matter.

What happens next
We will contact you if further information is required in order to progress the matter, and will advise you of the outcome once the assessment has been concluded. Please note that the Authority may be limited in the information it can disclose about a regulated entity while a matter remains under consideration.

Regards,
{{app_name}}','6e92a8763385c1134f0710af119976ff'),
('0edb47ff-6a99-47fb-9558-ae8309f1792c','96f9e15d-5948-4f9c-883c-7440566385b4',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','WORKFLOW_SLA_ESCALATION_IN_APP','Fired by the SLA escalation sweep when a workflow instance passes its SLA deadline and a new escalation tier becomes due. (in_app)','workflow','workflow.sla_escalation','in_app','SLA Escalation — Tier {{tier}} ({{process_type}})','Workflow {{workflow_instance_id}} is {{overdue_days}} day(s) past its SLA deadline. Escalation tier {{tier}} has been triggered.','b746e1dddb04326f6b590cb39e9b6baf'),
('0ee13e00-6264-447d-8a20-222ca3869db7','31f70344-0acc-43b1-a00e-075e0fed3481',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_OFFICER_ASSIGNED_EMAIL','Licensing officer assigned to an application (email)','licensing','application.officer_assigned','email','Application {{application_number}} assigned to you','You have been assigned as licensing officer for application {{application_number}} ({{applicant_name}}).','33d863fadf37ebda4e5241d8eb24770b'),
('0f04322a-8ee0-40f2-aa22-57aca99e20be','ed5d3483-fa10-4538-a19c-aed821d9facf',1,'medium','["registration_reference","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_REJECTED_EMAIL_ed5d34','Registration Rejected (Email)','registration','registration.rejected','email','Registration Rejected: {{registration_reference}}','Your registration ({{registration_reference}}) has been rejected. Remarks: {{comments}}','af4b594b1fbbba94cf48ad5ae4541039'),
('0f0b8538-0916-4e1b-bc5a-fe78e9491091','4c50883b-a55e-4e0c-aab0-cd69c912b00d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_DECIDED_IN_APP','Licensing appeal decided (in_app)','license_appeal','license_appeal.decided','in_app','Decision on appeal {{appeal_reference}}','A decision has been made on your appeal {{appeal_reference}}: {{decision_label}}.','a70ed3b491f6c518980ece7d79f88b01'),
('0f9ea873-8102-4b88-9b9d-1392f1ddcedb','ddf4bd16-c414-46dc-9d09-f0b2b51b59b8',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_NEW_SUBMISSION_EMAIL','Notifies admins of a new registration submission (email)','registration','registration.new_submission','email','New registration submitted: {{registration_reference}}','A new registration {{registration_reference}} was submitted by {{applicant_name}} ({{email}}) on {{submitted_date}}.','079125a002a8d7b726d289244d6fed2a'),
('0fd91e22-cfeb-4af5-9ef5-21178c493519','af697367-1095-4adc-b554-ac61a4b2809b',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_DETERMINATION_DISPATCHED_EMAIL','Determination dispatched to the individual/entity (email)','fit_and_proper','fp.determination_dispatched','email','Fit and proper determination issued | {{individual_name}}','We are writing in connection with the fit and proper assessment undertaken by the Authority in respect of {{individual_name}}.

The Authority has concluded its assessment and a formal determination has been issued. The outcome recorded is: {{outcome}}.

For reasons of confidentiality, the determination and the material considered by the Authority are not reproduced in this email.

Action required
Please sign in to the Regulatory Portal to review the determination securely, together with any conditions, requirements or timeframes stated in it.

What happens next
Any obligation arising from the determination, and any right of review or representation available, are set out in the formal communication. Please quote reference {{individual_name}} and the associated case reference in any correspondence with the Authority on this matter.

Regards,
{{app_name}}','63e111964c5164dc7acc65625538be96'),
('0fe49801-1006-4369-ae3b-b55c842461fb','c359684e-bf1c-4e49-9b8e-6ff564737470',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_PATTERN_ALERT_EMAIL','Pattern detected across complaints (email)','conduct','conduct.pattern_alert','email','Complaint pattern alert: {{pattern_label}}','A pattern was detected across {{complaint_count}} complaints ({{pattern_label}}). Review for possible systemic issues.','3e2452734e6c9139c6f6f936f340e4af'),
('1077635c-96f5-46a7-8a38-b56d5863aaea','aa3e99d1-baff-4e19-b626-0ebbbfee6914',3,'medium','["application_number","amount","currency"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_REQUIRED_IN_APP_aa3e99','Payment Required','payment','payment.required','in_app','Payment required | {{application_number}}','A payment of {{currency}} {{amount}} is required before application {{application_number}} can be submitted for assessment.','6debb8a2a987b23bb2e670e38767c016'),
('10ad2b52-60b7-4108-9081-eb6d7ccba84d','9fc29a83-0cb3-4382-b70d-d16ce4df0ea6',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_RAISED_EMAIL','A reviewer requested more information on an application. (email)','application','application.rfi_raised','email','Information requested on your application {{application_number}}','Hello,\n\nA reviewer has requested {{item_count}} clarification(s) on your application {{application_number}}.\n\n{{#summary}}Summary: {{summary}}\n\n{{/summary}}{{#due_at}}Please respond by {{due_at}}.\n\n{{/due_at}}Open the RFI here: {{deep_link}}\n\nThank you.','2bfa4533af6380337bd4ddbfe655afa3'),
('10c7270a-c4b1-49d6-9bb9-9bbd120dd1c0','7e9ccae5-dfd4-4c67-991d-cc172a157c37',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_DECISION_RECORDED_EMAIL','Fired when a decision is recorded on an enforcement case. (email)','enforcement','enforcement.decision_recorded','email','Enforcement decision — Case {{enforcement_case_number}}','A decision has been recorded on enforcement case {{enforcement_case_number}}.

Rationale:
{{note}}','a2b185fd190ca65c05dba9f76c926826'),
('1129e04c-251e-46d3-883b-b3ca045c6bab','199cd816-de6d-48f8-8e11-02897c05899d',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_CERTIFICATE_ISSUED_IN_APP','Licence certificate issued (in_app)','licensing','license.certificate_issued','in_app','Licence certificate available | {{license_number}}','The certificate for licence {{license_number}} is now available in the Regulatory Portal for download.','6aeb021635ed4990272c4da44ca09067'),
('112be88e-cf88-41fc-9bde-c7cb2a1f8d06','8165cea3-32fc-49e1-829c-7444097ce10c',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_SYSTEMIC_FLAG_RAISED_IN_APP','Complaint flagged as systemic (in_app)','conduct','conduct.systemic_flag_raised','in_app','Systemic issue flagged: {{entity_name}}','Complaint {{complaint_number}} for {{entity_name}} has been flagged as a systemic issue by {{actor_name}}.','8de0debc2b30e471dbd481992e8b17a0'),
('11bd7f0a-3f25-4a96-a64b-cf46d405fdeb','c38ae0ad-df02-4c96-ac2f-f2dd09f29413',2,'low','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_RENEWAL_APPROVED_IN_APP','License renewal approved (in_app)','license','license.renewal_approved','in_app','Licence renewal approved | {{license_number}}','The renewal of licence {{license_number}} has been approved. The licence is now valid until {{new_valid_until}}.','8d53a0884404586cb1944f599d96938b'),
('1295923a-6388-47ba-acbf-0ab65cad3743','073f693f-c609-4b53-830e-362981883095',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_OUTCOME_RELEASED_IN_APP','Complaint outcome released (in_app)','conduct','complaint.outcome_released','in_app','Complaint outcome issued | {{complaint_number}}','The outcome of complaint {{complaint_number}} has been issued: {{outcome}}. Please sign in to review the communication in full.','c70eb2374c889bbff87df7539d04b8c5'),
('129b3620-9829-4e19-8c94-44df110f941c','0a353def-f5aa-4e20-98ec-35a18f57dcb1',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_PQ_INVITATION_EMAIL','Personal questionnaire invitation issued (email)','fit_and_proper','fp.pq_invitation','email','Fit and proper questionnaire required | {{source_reference}}','We are writing in connection with the fit and proper assessment of {{individual_name}}, undertaken by the Authority in relation to reference {{source_reference}}.

To enable the assessment to proceed, a personal questionnaire and the accompanying declarations are required.

Action required
Please sign in to the Regulatory Portal, complete each section of the fit and proper questionnaire and upload the supporting documents requested. The information provided must be complete and accurate, and any matter that may be relevant to the assessment should be disclosed.

Deadline
Please submit the completed questionnaire by {{due_date}}. If you are unable to meet that date, please advise the Authority through the portal, stating the reason.

What happens next
Once the questionnaire and supporting documents are received, the Authority will carry out its assessment and will contact you if any clarification is required. The determination will be communicated to you in due course.

Regards,
{{app_name}}','9cbc71a4e739c47f8885806f1763cb90'),
('13651e23-6958-43ef-9214-79fb53677cd2','7ccf8191-7116-44fc-a917-4c230fe692c9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RULE_ACTIVATED_EMAIL','Automation/business rule activated (email)','administration','rule.activated','email','Rule activated: {{rule_name}}','The {{rule_type}} rule "{{rule_name}}" was activated by {{actor_name}}.','b39c562927ad40b033dded46b68ca679'),
('139a5aad-dc4f-424a-ba9b-188ece21487f','c646dc60-da15-4a45-b3de-fba873dde323',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RESUBMISSION_REQUESTED_EMAIL_c646dc','Registration Resubmission Requested (Email)','registration','registration.resubmission_requested','email','Action required: Please resubmit registration {{registration_number}}','Dear {{applicant_name}},

Your registration {{registration_number}} requires resubmission. Reviewer {{actor_name}} at step "{{step_name}}" left the following remarks:

{{comments}}

Please log in to update and resubmit.

Portal: {{portal_url}}/update-registration-form?registration={{registration_id}}','ac5369065757e3777182f81af54a1663'),
('14164450-1106-46f0-8354-882e2c9384d4','0c8ce55c-0622-43d5-a0a1-d32f6703c243',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_CLOSED_EMAIL','Fired when a complaint is closed. (email)','complaint','complaint.closed','email','Complaint closed | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has completed its handling of this matter and the complaint has now been closed.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No action is required from you. Please sign in to the Regulatory Portal if you wish to review the record of the matter.

What happens next
The matter will remain on the Authority''s records and may inform its ongoing supervision of the entity concerned. Should you wish to raise a new matter, a fresh complaint may be submitted through the portal.

Regards,
{{app_name}}','ba9cae403ece19c9a9781bc5840eaa78'),
('1418c81b-5353-4938-80de-c1f19bb11072','8ee138b5-41aa-4bdd-b452-acfc3377404c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_RAISED_IN_APP','A reviewer requested more information on an application. (in_app)','application','application.rfi_raised','in_app','Information required | {{application_number}}','Additional information is required to continue the assessment of application {{application_number}}.{{#item_count}} Items outstanding: {{item_count}}.{{/item_count}}{{#due_at}} Please respond by {{due_at}}.{{/due_at}}','ef873caa51fd87822ebbd98fd948b3ef'),
('149e6315-65a6-4ea5-99ee-787b452c0aa4','27a0238b-62e6-4b24-823d-f07e59e0018a',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CORRESPONDENCE_AWAITING_RESPONSE_IN_APP','A thread is awaiting a response (in_app)','communications','correspondence.awaiting_response','in_app','Response required | {{reference}}','A response is awaited on correspondence {{reference}} regarding {{subject}}. Please sign in to reply.','41be7135acba7e3af5a683befe8bafb6'),
('14ea9488-639c-447b-acd2-223fe8363460','0ff14ce0-961a-4f71-91ac-fe2a9ac8843d',2,'medium','["return_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_REVIEWED_EMAIL_0ff14c','Return Reviewed (Email)','compliance','compliance.return_reviewed','email','Return review completed | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

The Authority has completed its review of the return.

{{#comments}}Remarks recorded by the reviewer
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded against the return, together with any remarks and any follow-up requirement noted by the reviewer.

What happens next
Where the return has been accepted, no further action is required in respect of this reporting period. Where a correction or clarification is required, a separate request will be issued to you through the portal.

Regards,
{{app_name}}','ccf30ad03a82fe230eaa3864e646ff53'),
('15100434-d610-4503-aea7-8ead9ce63051','37c57fa6-3e05-4778-9303-ce3c7514cc9d',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SUBMITTED_APPLICANT_EMAIL','Confirmation email to the applicant after successful application submission. (email)','application','application.submitted.applicant','email','Application received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm receipt of the application submitted on behalf of {{company_name}} for authorisation as {{license_type}}. The application was submitted on {{submitted_at}} and has been recorded under reference {{application_number}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}

The application will first be reviewed for completeness against the applicable licensing requirements. If any document or particular is outstanding, the Authority will issue a formal information request through the Regulatory Portal.

No action is required from you at this time. Please quote {{application_number}} in any communication with the Authority concerning this matter.

What happens next
Following the completeness review, the application will be allocated for assessment. You will be notified of any further requirements, and of the determination, through the Regulatory Portal and by email.

Regards,
{{app_name}}','281e56754f01515725f3459b260abff5'),
('1545a031-e863-4505-9178-7b24a1c3e4ae','19a261c0-0c27-40ca-a35f-932a8ff89af6',1,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_RECEIVED_EMAIL_19a261','Payment Received (Email)','payment','payment.received','email','Payment receipt: {{receipt_number}}','Your payment of {{amount}} {{currency}} for {{application_number}} has been received. Receipt: {{receipt_number}}.','79dffe65c708eb343437b380524e218b'),
('15693bc1-ea25-42a0-aa5f-f8ce34f3eecf','34b95f54-7dda-4e49-8199-91e793bc25e2',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_PRIORITY_CHANGED_IN_APP','Complaint priority or severity changed (in_app)','conduct','complaint.priority_changed','in_app','Priority changed: {{complaint_number}}','Complaint {{complaint_number}} priority changed from {{old_priority}} to {{new_priority}} by {{actor_name}}.','3897ab24a9b6642c0c5c8658a1caf7ca'),
('16c7ed62-11fc-4207-8e89-a5ba6ad76ec0','760406ff-6c45-4235-90c7-3e203d1f8411',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_VALIDATION_FAILED_IN_APP','Return validation failed (in_app)','return','return.validation_failed','in_app','Return validation failed','Your return {{return_id}} failed validation. Please review errors.','31e0ef360c100e796f8fcc2671586cd6'),
('17a08a6e-dd95-4970-995d-8d73d735fb4c','d368b134-d9df-4b20-a59e-547cdafad561',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CORRESPONDENCE_AWAITING_RESPONSE_EMAIL','A thread is awaiting a response (email)','communications','correspondence.awaiting_response','email','Response required | {{reference}}','We are writing further to the Authority''s communication issued under reference {{reference}}.

Subject: {{subject}}

Our records indicate that a response has not yet been received.

Action required
Please sign in to the Regulatory Portal, open the correspondence thread bearing reference {{reference}} and provide your response together with any documents requested.

What happens next
Once your response is received the Authority will consider it and will advise you of any further steps. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','a7515419a820edd50c5fe4400c95d28c'),
('17a81d7b-aa45-4a52-9e3c-b98dc5f7396b','c730790b-df56-4147-899f-a80b388d6fbe',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_CLOSED_IN_APP','Fired when a complaint is closed. (in_app)','complaint','complaint.closed','in_app','Complaint {{complaint_number}} closed','Complaint {{complaint_number}} has been closed. Reason: {{note}}','be605444641399bd0c041c98a33a726c'),
('17f69508-564c-4e78-9a87-9a7144c32669','e03821d0-0acb-493f-ad06-567bce6ddce7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_PQ_SUBMITTED_IN_APP','Personal questionnaire submitted (in_app)','fit_and_proper','fp.pq_submitted','in_app','Questionnaire submitted: {{individual_name}}','The personal questionnaire for {{individual_name}} has been submitted and is ready for assessment.','d847172839471f0bcc176e0b3f5ecec3'),
('17f6d847-1fbf-404e-8892-8adcf4a381b0','2e47882b-452a-492e-b9c1-6ff0491a9235',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_STARTED_EMAIL','Triggered when a registration workflow starts (email)','registration','registration.workflow_started','email','Registration {{registration_reference}} — workflow started','Hello,\n\nWorkflow {{workflow_name}} (v{{workflow_version}}) has been started for registration {{registration_reference}}.\n\nApplicant: {{applicant_name}}\nCurrent step: {{step_name}}\n','54281754ca9ae9c826782876eafe1c18'),
('182a4cfb-f600-4e0f-9e4c-7b528f477a85','2d8b571d-818e-407c-aab0-b3930c4ac5d5',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_INVESTIGATION_OPENED_EMAIL','A conduct investigation was opened (email)','conduct_investigation_opened','conduct_investigation_opened','email','Investigation opened: {{allegation}}','Investigation opened for {{entity_name}}.','4462dacacdcfec01c453f89922ee4c55'),
('187e9154-75d1-467b-80fb-42f7056f3ef7','5b87a1a6-03d5-4295-a0da-7c95042a57f5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_RESPONSE_SENT_IN_APP','A regulator response was sent on a correspondence thread (in_app)','correspondence','correspondence.response_sent','in_app','Response on {{reference}}','A response has been sent on correspondence {{reference}} — {{subject}}.','dbd68e5c461aafd2d382dad33e237a46'),
('1886c9dd-a3ca-4dc2-a6a1-9f2935d2f664','6ccda032-4ef9-4d0c-82ce-1cfefe06ea40',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_REJECTED_IN_APP_6ccda0','Return Rejected','return','return.rejected','in_app','Return {{return_name}} rejected','Return {{return_name}} was rejected.','4a32697a66188927fa26ebb38fbabf93'),
('18d2157d-9c39-4d5a-8158-b446c60c51b7','4c8c8429-2fc3-450b-b355-79c1a9a205f6',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ALERT_CREATED_IN_APP','A conduct alert was raised (in_app)','conduct_alert_created','conduct_alert_created','in_app','New conduct alert: {{title}}','Conduct alert raised for {{entity_name}}: {{title}}.','1e985d8eab551d8490bd867eee5bc006'),
('1905080f-7e3c-4b92-bac2-cd746caa4806','41bf2e82-8e06-48d0-8b4d-40feeddfbc9c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_CONDITION_REMINDER_IN_APP','A Fit & Proper determination condition is due soon. (in_app)','fp_condition_reminder','fp_condition_reminder','in_app','Fit and proper condition due shortly','A condition arising from a fit and proper determination is due by {{due_date}}. Please sign in to review the requirement and record your evidence of compliance.','9cdecf2c084f55a7082fd14f90fac256'),
('1906fd51-2048-465c-927f-4b7e67652f3f','bc29400f-e6e1-43f2-94f3-3ed60decbe64',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_EMAIL','Fired when a complaint is escalated to an enforcement case. (email)','complaint','complaint.escalated_to_enforcement','email','Complaint referred for enforcement consideration | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its consideration of the matters raised, the Authority has referred the matter for enforcement consideration. The matter is now recorded under enforcement case {{enforcement_case_number}}.

{{#note}}Basis for referral
{{note}}

{{/note}}Action required
No action is required from you at this stage unless the Authority issues a specific request. Any such request will be made through the Regulatory Portal.

What happens next
The enforcement process will be conducted in accordance with the Authority''s procedures and the governing legislation. You will be advised of any development that concerns you. Please quote enforcement case {{enforcement_case_number}} in future correspondence on this matter.

Regards,
{{app_name}}','7bf52c992f684101459b3acaf7f8f920'),
('1965dc21-5d4b-4681-bd2b-3fe6766b39e9','a32f4b0e-a014-40b1-9be0-ca5b53f31559',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_EMAIL_a32f4b','Regulator Comment / Query (Email)','regulator','regulator.comment_added_or_query_raised','email','Query raised | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A query has been raised by the reviewing officer in the course of the assessment.

Query
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the query in full and to provide the clarification or documents requested.

What happens next
Once your response is received, the Authority will continue its assessment of the application.

Regards,
{{app_name}}','1a1941e862d9322d423082cb50e5dcd5'),
('19ffd6e6-e210-47d7-a729-0edc6122d485','250ac927-0a0e-432e-9c28-a5364c37e221',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_IN_APP','Examination notice issued to entity (in_app)','prudential','prudential.examination_notice_issued','in_app','Examination notice issued | {{entity_name}}','The Authority has issued an examination notice for {{entity_name}}, commencing {{start_date}}. Please sign in to review the notice and the information requested.','09cff325e039c25390a67e1fc324ba8d'),
('1a1b8c6f-becd-46aa-bade-b973f4cd7aee','e4cafbfc-67f8-44b3-9ba3-5a9a9e9d5580',2,'medium','["return_name","actor_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_SUBMITTED_IN_APP_e4cafb','Return Submitted','compliance','compliance.return_submitted','in_app','Return submitted | {{return_name}}','{{actor_name}} submitted the regulatory return {{return_name}}. The return is now awaiting review by the Authority.','8f77b327a8b6bd794fd992a9312096dc'),
('1a5043e6-2acf-4336-92a6-8ce5bd2c3056','d4d61b5a-b189-4036-8bc9-d1685aa3044c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was submitted successfully. (email)','return','return.submitted.confirmation','email','Return Submitted Successfully - {{return_unique_id}}','Hello {{submitted_by_name}},\n\nYour return {{return_unique_id}} for {{return_name}} ({{return_period}} {{return_year}}) has been submitted successfully.\nEntity: {{entity_name}}\nCurrent status: {{new_status}}','7e9185b8a08ad1bd2b7213d3158fa41f'),
('1aacabbf-63ef-4e94-9c7d-5193ff79a15d','71f1ef9c-c700-4a5f-a635-dfdde607cc21',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_CRON_FAILURE_EMAIL','Database cron job failure (email)','system','system_health.cron_failure','email','Cron job failed: {{job_label}}','The cron job {{job_label}} failed at {{occurred_at}}: {{error_message}}.','bacd29c2309eb4d50175236bfac0b94e'),
('1b0af4fd-fd89-4e56-a798-a6ee35b12d7a','65bd0134-aa29-4a15-871a-3003ad9d9635',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ROUTED_TO_LEGAL_IN_APP','Application routed to legal review (in_app)','licensing','application.routed_to_legal','in_app','Legal review required: {{application_number}}','Application {{application_number}} has been routed to legal/compliance review by {{actor_name}}.','42e00e038eb59645fb5b3436d7da11fe'),
('1bab409c-e917-4dd3-9b3e-eceab76ab595','56b76918-261f-489b-8ab2-368c7696fa30',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_NOTICE_ISSUED_IN_APP','Fired when a formal notice is issued on an enforcement case. (in_app)','enforcement','enforcement.notice_issued','in_app','Enforcement notice issued | {{enforcement_case_number}}','A formal notice has been issued under enforcement case {{enforcement_case_number}}. Please sign in to review the notice and the action required of you.','db807c8b0e3607ce4eea6bd99adb6c17'),
('1beaf2ff-a8ec-40dd-be00-237a38026814','b104c3d2-6755-4449-bd81-ff05db698de7',2,'medium','["registration_reference","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_REJECTED_IN_APP_b104c3','Registration Rejected','registration','registration.rejected','in_app','Registration not approved | {{registration_reference}}','Registration {{registration_reference}} has not been approved. Please sign in to review the reasons recorded by the Authority.','624a377f13be782b0ee86d1a26614fa4'),
('1c5e5824-640a-46df-ac28-d43f0084c0f1','37d9dfd9-4186-4b51-a8a0-fe593d8b4f31',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RFI_RAISED_IN_APP','Information request raised on a return (in_app)','prudential','return.rfi_raised','in_app','Information required | {{return_name}}','Additional information is required in respect of the return {{return_name}} for {{period}}. Please respond by {{due_date}}.','233383b5baf18e71e5ed0c8a62223aec'),
('1c7dac9a-7921-471d-b689-65b0b502ef9d','bd507c3a-3ba4-4f9e-8d28-9ebfec19d277',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_INVESTIGATION_OVERDUE_IN_APP','Complaint investigation past its SLA (in_app)','conduct','complaint.investigation_overdue','in_app','Overdue investigation: {{complaint_number}}','The investigation of complaint {{complaint_number}} is overdue (SLA {{sla_due_at}}).','96714f2986313c7404fd92394f68aaae'),
('1ce0d63e-8a36-4f0a-9bac-89c0e6ec6293','ae2db0bd-08f8-490c-ac60-72ed7e43b924',1,'medium','["entity_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_USER_ACCESS_REVOKED_IN_APP_ae2db0','Access Revoked','entity','entity.user_access_revoked','in_app','Access revoked','Your access to {{entity_name}} has been revoked.','dd3da2f922e0820c51bd0876d46cc3ec'),
('1db203cf-bb5e-4b43-b673-a840b7b4ed5d','ae2db0bd-08f8-490c-ac60-72ed7e43b924',3,'medium','["entity_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_USER_ACCESS_REVOKED_IN_APP_ae2db0','Access Revoked','entity','entity.user_access_revoked','in_app','Portal access withdrawn | {{entity_name}}','Your portal access for {{entity_name}} has been withdrawn. Please contact the primary user of your organisation if this was unexpected.','6b2c56cf3b00aac9c2417e6cd3238b9b'),
('1dd4ce0c-ab75-4032-90af-3efd8af95cd5','1ace7d1c-a6b5-4a8a-901e-1f75377679e3',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRING_SOON_IN_APP','License expiring soon reminder (in_app)','license','license.expiring_soon','in_app','License {{license_number}} expires in {{days_until_expiry}} day(s)','Your license {{license_number}} expires on {{valid_until}} ({{days_until_expiry}} days remaining). Please initiate renewal.','2d9df74ba55009f38c8234af4d733df0'),
('1e0c352c-c101-4dfd-b749-8401687e9105','7a95eeab-bd2d-40d9-bd45-df2e4b3f6a21',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_FAILED_IN_APP_7a95ee','Payment Failed','payment','payment.failed','in_app','Payment not accepted | {{application_number}}','A payment recorded against application {{application_number}} was not accepted. Please sign in to review the reason and to complete the payment.','50dd68a9e5f4b35dc4c81e006b7c4b06'),
('1e11e288-95e6-43b9-b2af-5351a7f7e870','04211184-52a8-4d21-bd01-3bc2567107f6',1,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RECEIVED_IN_APP_042111','Registration Received (Applicant)','registration','registration.received','in_app','Registration Received','Your registration {{registration_reference}} has been received and is awaiting review.','58884b7ce6a692d3ab839ee7b02cfb2a'),
('1ebfeccd-d85e-4309-b807-b6787ba9f097','84c7c0a3-2191-4677-b510-ee6e19d132e6',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EARLY_WARNING_TRIGGERED_IN_APP','Early warning indicator triggered (in_app)','prudential','prudential.early_warning_triggered','in_app','Early warning: {{entity_name}}','Early warning indicator {{indicator_name}} triggered for {{entity_name}} (value {{value}}, threshold {{threshold}}).','9df490b67cce9e7b177445f5aa7be275'),
('1ec7228b-9de9-46bf-bf22-90016df7bd0d','3c7bd23a-b433-43ae-bc24-e483867cd539',2,'medium','["application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_CANCELLED_IN_APP_3c7bd2','Application Cancelled','application','application.cancelled','in_app','Application cancelled | {{application_number}}','Application {{application_number}} has been cancelled and is no longer under assessment. Please sign in to the Regulatory Portal if you wish to review the record.','94de91c9ca7d84a65363f3b9a4536b48'),
('1ef1fc06-8c1f-44d9-a6b5-7ef9d3837ad4','1400f70c-d69f-43d1-a522-654db43f971e',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_SEND_BACK_EMAIL_1400f7','Return Sent Back (Email)','return','return.send_back','email','Return returned for correction | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been returned to you for correction at the {{workflow_step_name}} stage so that the matters identified during review may be addressed.

{{#action_comments}}Matters to be addressed
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, correct the return as indicated, ensure the reported figures reconcile and resubmit the return.

What happens next
Once your resubmission is received, the review will resume from the stage at which the return was returned.

Regards,
{{app_name}}','9b330cf8a9669a4ca1b9d889204da28d'),
('1f1f7431-b45f-474d-a745-a469b6c50683','38fe0abb-243c-4bd8-ac5d-0b178c4f429f',1,'medium','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUBMISSION_ASSIGNED_EMAIL_38fe0a','Return Submission Assigned','return','return.submission_assigned','email','Return {{unique_id}} assigned to you for review','Hello {{recipient_name}},

The return submission "{{entity_name}}" ({{unique_id}}) has been assigned to you by {{assigned_by}}.

Please review and take the necessary action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','37245587a7d6ea7f89843a2f6156551a'),
('1f23f884-c407-43ec-9dea-a51bf06f2ad9','2a16a060-8f89-48b8-bc88-58553124c853',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_IN_APP','Fired when a complaint is escalated to an enforcement case. (in_app)','complaint','complaint.escalated_to_enforcement','in_app','Complaint {{complaint_number}} escalated to enforcement','Complaint {{complaint_number}} has been escalated to enforcement case {{enforcement_case_number}}.','2f2c282a2497d62c717847334aa2c522'),
('1f3d24df-6bd7-49fc-8563-f30d13ad1bae','ad274628-aa5b-41fe-836a-77ae2f38b80a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_REJECTED_EMAIL_ad2746','Return Rejected (Email)','return','return.rejected','email','Return {{return_name}} rejected','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was rejected by {{reviewer_name}}.

Remarks:
{{comments}}

Portal: {{portal_link}}','b472db8ae507c27031d758817dfcd4e8'),
('1f5f8a70-12e1-446f-abed-164316c5413b','f07e0536-fa25-47ad-83d6-62c83c66c731',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_IN_APP_f07e05','Regulator Comment / Query','regulator','regulator.comment_added_or_query_raised','in_app','Query raised | {{application_number}}','The Authority has raised a query on application {{application_number}}. Please sign in to the Regulatory Portal to review and respond.','878015a7b23495b9dc4df1e196fde307'),
('1f980228-4a6e-4a4c-af21-641a967aacdf','c6e15337-a1ca-4653-ad6b-1970de50bae7',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_APPROVED_IN_APP_c6e153','Return Fully Approved','return','return.approved','in_app','Return accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been accepted by the Authority. No further action is required for this reporting period.','9f53f2314f42120bcc10bf1ebef434d4'),
('1ff3bfaa-deb5-4332-89b4-115ca009452d','4c5baf50-4a67-4063-9f40-7f5f07874eb1',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_MORE_INFO_REQUESTED_IN_APP_4c5baf','Registration More Info Requested','registration','registration.more_info_requested','in_app','More info requested on {{registration_number}}','Additional information requested on registration {{registration_number}}.','81f0f3839eaac916147a7a171f678186'),
('201bc8fe-e0eb-4f0a-9937-afad2dde1268','b8d51f39-11a6-4a1f-a9bf-f85e4c3b778e',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_RETURN_VALIDATION_FAILED_IN_APP','Return validation failed during prudential evaluation. (in_app)','prudential_return_validation_failed','prudential_return_validation_failed','in_app','Return validation failed: {{entity_name}}','Return {{return_id}} failed validation ({{error_count}} errors).','3494270a2c9c93cfece9d0e37ea06401'),
('2060bf99-e88d-4fe3-825b-74e6fb823695','0d62c322-999d-4327-a7c3-95b271ed4e82',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ACTION_ASSIGNED_IN_APP','A prudential remediation action has been assigned. (in_app)','prudential_action_assigned','prudential_action_assigned','in_app','Action assigned: {{action_title}}','You have been assigned prudential action "{{action_title}}" for {{entity_name}}.','0fe876175a3cffab3c56c3eae11c1d7f'),
('20a66c9e-2fe0-40a4-bbf7-c9477cb3e69e','28841d8e-4b76-4f13-b210-9c2587afea54',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_CORRECTION_REQUIRED_IN_APP','Sent to the applicant when correction is required (in_app)','registration','registration.correction_required','in_app','Correction required | {{registration_reference}}','Registration {{registration_reference}} requires correction before it can proceed. Please sign in, address the matters raised and resubmit.','bb1d46f33d2cf802ab6f46bcbc621f36'),
('20d9e355-23d2-42c4-a93d-d234001a2db2','68728c2a-cca2-4e9a-8dae-eaf7f2373592',3,'medium','["application_number","action_type","comments","actor_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_WORKFLOW_ACTION_TAKEN_IN_APP_68728c','Workflow Action Taken','application','application.workflow_action_taken','in_app','Assessment update | {{application_number}}','{{actor_name}} recorded the action "{{action_type}}" on application {{application_number}}.{{#comments}} Remarks: {{comments}}{{/comments}}','abf59be18ec80cde84c0bac9772030dd'),
('2107f8c3-e736-45e7-9b28-714f38c1014b','22a8abae-d5e7-454c-ac7c-abc3e2a01abc',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ESCALATION_CREATED_EMAIL','Prudential escalation created. (email)','prudential_escalation_created','prudential_escalation_created','email','[Prudential] Escalation raised for {{entity_name}}','A prudential escalation has been raised for {{entity_name}}. Reason: {{reason}}','214bcd7bcd5cb9628f50acf257209cec'),
('210b2e34-0ead-4f38-ac1d-4c3a2dc2d19b','52c6704f-2787-4177-983a-62361f9f7400',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RETURNED_FOR_CORRECTION_IN_APP_52c670','Return Returned for Correction','return','return.returned_for_correction','in_app','Corrections requested for {{return_name}}','Corrections requested for return {{return_name}}.','8ccd801d45f0254c3464138ca7efce36'),
('2134f120-46ec-4dcc-a8f8-8314d761033d','e76a7079-0c47-496c-8b27-ef3ea4d8aabe',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_APPROVED_STEP_EMAIL_e76a70','Return Approved at Step (Email)','return','return.approved_step','email','Return {{return_name}} approved at step {{step_name}}','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was approved at step "{{step_name}}" by {{actor_name}} and forwarded to the next level.

Remarks: {{comments}}

Portal: {{portal_link}}','2772826cbcb34ffeb80be77fce636350'),
('21417fdd-8b71-44c7-8b49-44ff58b431fb','d95c25b7-2f2c-4094-a73d-b353536784af',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_BREACH_CRITICAL_IN_APP','Prudential breach (in_app)','return','return.breach_critical','in_app','Prudential breach: {{metric_key}}','Return {{return_id}} breached {{metric_key}} ({{value}} vs {{threshold_value}}).','44194b1cd569809b1b7e1e19e9c8d421'),
('21e4a10b-fa2d-4e71-9794-2387184ce12d','be930629-e802-40a3-a481-adce12198128',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_IN_APP','Application escalated to supervisor (in_app)','licensing','application.escalated_to_supervisor','in_app','Application escalated | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer for attention.','e51d3b91236f6bef517ea4da1b562f8a'),
('21f2ef55-65b9-4533-89cf-cfc7b758153e','d9d0771e-d23e-49b7-83c0-a8902e16d361',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','AI_CRITICAL_INSIGHT_EMAIL','Critical AI insight requiring review (email)','reporting','ai.critical_insight','email','Critical AI insight: {{insight_title}}','A critical AI insight requires supervisory review: {{insight_title}}. {{insight_summary}}','1c54c312b16159d7ff9b69e0387c4c50'),
('21f96190-a46d-45f8-9081-47e2f43e011d','5ed62281-e901-4d60-a944-dbe4d9728c82',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMISSION_REQUESTED_EMAIL_5ed622','Resubmission Requested (Email)','application','application.resubmission_requested','email','Resubmission Requested: {{application_number}}','Your application ({{application_number}}) requires revisions. Remarks: {{comments}}','e76e6a9a716707a97c3cde36b896ba1b'),
('2299ea5f-b20e-4798-87c1-aa3f8984b471','a842ea5e-7117-4743-8b25-330e8c35e6f7',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_FAILED_EMAIL_a842ea','Payment Failed (Email)','payment','payment.failed','email','Payment not accepted | {{application_number}}','We are writing regarding the payment recorded against application {{application_number}}.

The payment has not been accepted and the prescribed fee therefore remains outstanding. The application cannot proceed until a valid payment has been received and verified.

{{#comments}}Reason recorded
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment again, or upload valid payment evidence where payment was made outside the portal.

What happens next
Once a valid payment has been received and verified, the application will proceed to assessment. If you believe the payment was made correctly, please contact the Authority quoting application number {{application_number}}.

Regards,
{{app_name}}','4d7ef572d9a01f3312c43417c2e289b2'),
('22e7eca2-dbac-4be2-8866-efcdccc96db2','c4795acd-6cb4-43ec-856b-5a88e17e3fd7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ROUTED_TO_LEGAL_EMAIL','Application routed to legal review (email)','licensing','application.routed_to_legal','email','Legal review required: {{application_number}}','Application {{application_number}} has been routed to legal/compliance review by {{actor_name}}.','42e00e038eb59645fb5b3436d7da11fe'),
('231054a4-9471-42d4-857e-45163c3987b2','aea72b91-1468-4ba7-a220-e5c7aaf6fc93',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_VALIDATION_FAILED_EMAIL','Return validation failed (email)','return','return.validation_failed','email','Return validation failed','Your return {{return_id}} failed validation with {{error_count}} errors.','25ea70d711816c4320d9d12f7d238244'),
('2373726e-ab1e-4b6c-ac50-fdd30823ae96','a0190041-1edc-4f40-a995-35824563bc17',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EARLY_WARNING_TRIGGERED_EMAIL','Early warning indicator triggered (email)','prudential','prudential.early_warning_triggered','email','Early warning: {{entity_name}}','Early warning indicator {{indicator_name}} triggered for {{entity_name}} (value {{value}}, threshold {{threshold}}).','9df490b67cce9e7b177445f5aa7be275'),
('23d214f8-1901-4ec7-90d5-4a700302023c','56727bd8-735a-46aa-82d7-840814c51307',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_BREACH_WARNING_EMAIL','Prudential warning (email)','return','return.breach_warning','email','Supervisory review of a reported indicator','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, against an applicable threshold of {{threshold_value}}. This has been noted for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded and to confirm the accuracy of the reported figures. Where the reported position is accurate, please be prepared to explain the circumstances and any measures being taken.

What happens next
The Authority may issue a further information request or supervisory communication in respect of this matter. Detailed supervisory analysis is not reproduced in this email and is available securely in the portal where applicable.

Regards,
{{app_name}}','396c0bf8cad2107677bb4cb799d2f211'),
('23fdeb1b-46ed-4e8f-a85f-88a180c289b2','a20ece9d-bc30-4592-91bb-37977aafbb9a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_MORE_INFO_REQUESTED_IN_APP_a20ece','Return More Information Requested','return','return.more_info_requested','in_app','More information requested for {{return_name}}','More information requested for return {{return_name}}.','88dbdf193a10aef2916f9f1d4fbce023'),
('2498f431-8614-446e-99f9-fcf0300d4e64','90b69541-8426-4274-bfdb-3cd007b11516',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_EDIT_REQUESTED_IN_APP_90b695','Return Edit Requested','return','return.edit_requested','in_app','Edits requested on {{return_name}}','Edits requested on return {{return_name}}.','e04323493581fcb4a8f257b26ee23e72'),
('24e01e08-448b-4618-8136-c1f28073d1ea','8232cf98-2e24-4806-a540-a60116fb54e2',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_CONDITION_OVERDUE_IN_APP','A Fit & Proper determination condition is overdue. (in_app)','fp_condition_overdue','fp_condition_overdue','in_app','Fit and proper condition overdue','A condition arising from a fit and proper determination is overdue by {{days_overdue}} day(s). Please sign in to record compliance or advise the Authority without further delay.','568ced500c01d579892484af2c6c0254'),
('2559b710-c530-45e9-aa1b-0751ff6cbe32','eb478351-0748-44e1-9fd3-86230681ac61',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_REMEDIATION_DUE_IN_APP','Remediation action due soon (in_app)','prudential','prudential.remediation_due','in_app','Remediation due {{due_date}}: {{entity_name}}','Remediation action "{{action_title}}" for {{entity_name}} is due on {{due_date}}.','1773f0a6b295f81416902c958e120d04'),
('2577dcec-f772-457b-9843-c64a52397986','354bdaf3-e08a-473e-8844-c027ff05b6c9',3,'medium','["application_number","license_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_FINAL_APPROVED_EMAIL_354bda','Application Final Approved (Email)','application','application.final_approved','email','Application approved | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application and the application has been approved. Licence number {{license_number}} has been issued in consequence of that decision.

Action required
Please sign in to the Regulatory Portal to review the licence record, the licence certificate once available, and any conditions or ongoing obligations attaching to the licence.

What happens next
You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations. Any material change to the information provided in your application must be notified to the Authority.

Regards,
{{app_name}}','77e5e0d27a8d47d6d5fe47f1806903f4'),
('257891e8-78ad-45f0-9aa2-fff85853e8b6','c7b344f8-20c7-4754-9adb-2f02181f6730',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_REPLY_RECEIVED_IN_APP','A licensee replied on a correspondence thread (in_app)','correspondence','correspondence.reply_received','in_app','New reply on {{reference}}','{{sender_name}} replied on correspondence {{reference}} — {{subject}}.','e6f3240ce1c31e3dd931cf86c1b6336d'),
('25d21136-20da-49bd-a69a-172701ac708e','e448f0bc-84d7-4819-832f-480166351f94',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_PENDING_REVIEW_IN_APP','Triggered when a registration is pending review (in_app)','registration','registration.pending_review','in_app','Registration {{registration_reference}} pending review','Registration {{registration_reference}} is pending review at {{step_name}}.','0d9b9b64c1c3b72cead7184c1d2cc650'),
('262468b6-b2dc-4488-b8e1-0f0b572cc78a','5b988c5f-01e4-4a16-a0fd-eb1530c4e154',2,'medium','["registration_reference","applicant_name","login_url"]',NULL,'2026-08-22T10:00:22.17545+00:00','2026-08-22T10:00:22.17545+00:00','REGISTRATION_APPROVED_EMAIL_5b988c','Registration Approved (Email)','registration','registration.approved','email','Your registration {{registration_reference}} has been approved','Dear {{applicant_name}},

Your registration {{registration_reference}} has been approved.

You can now sign in to the portal using the link below:
{{login_url}}

Please sign in with the email address used during registration.

Regards,
Regulatory Licensing Portal','4e1660dc4931d4b242d96c1a0b473315'),
('26b0cee8-52f8-42c7-b704-37184dd8073c','10e695f5-11c3-47ab-b02b-cd794a459c17',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_SLA_BREACHED_EMAIL','A thread response deadline has been breached (email)','communications','correspondence.sla_breached','email','Response deadline breached — {{reference}}','{{subject}} passed its response deadline on {{due_at}}','8fe62b012d271f7a87e03f52ad324281'),
('26d04320-61db-4fbc-969c-bd1a985169e2','caf71d50-5197-406b-982a-f54b207497cc',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_NEAR_DUE_EMAIL','RFI response is due within 48 hours. (email)','application','application.rfi_near_due','email','Reminder: information required | {{application_number}}','We are writing further to the information request issued in connection with application {{application_number}}.

Our records indicate that a response to the outstanding items has not yet been received.

Action required
Please sign in to the Regulatory Portal and provide the requested information and supporting documents against each outstanding item.

Deadline
A response is required by {{due_date}}.

What happens next
Once your response is received, the Authority will continue its assessment. If a response is not received by the date stated, the application may be delayed or determined on the information currently available.

If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','23229d4a971cbb1c883b9921c5b48aab'),
('26eea3df-28fa-4dbb-b5cd-015ceaff1d9f','b43155e7-1667-4651-898f-9b0a2ca8df68',3,'medium','["entity_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_USER_ACCESS_REVOKED_EMAIL_b43155','Access Revoked (Email)','entity','entity.user_access_revoked','email','Portal access withdrawn | {{entity_name}}','We are writing to advise that your portal access in respect of {{entity_name}} has been withdrawn. You will no longer be able to sign in to the Regulatory Portal on behalf of that entity.

Action required
No action is required from you if this change was expected. If the change was not expected, please contact the primary user of your organisation, or the Authority, without delay so that the position can be confirmed.

What happens next
Any filings or correspondence you had in progress remain available to the other authorised users of the entity. Access may be restored by the entity''s primary user where appropriate.

Regards,
{{app_name}}','a47e2c239bb0038f8952dbbf008c5640'),
('273e3015-372b-4e09-a9b6-acdf2b67f771','0694756f-368e-4469-81ba-164781fae241',3,'medium','["license_number","new_valid_until"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_RENEWAL_APPROVED_EMAIL_069475','License Renewal Approved','license','license.renewal_approved','email','Licence renewal approved | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has considered your renewal request and the renewal has been approved. The licence is now valid until {{new_valid_until}}.

Action required
Please sign in to the Regulatory Portal to review the updated licence record and to download the renewed certificate once it is available.

What happens next
The conditions attaching to the licence continue to apply. Please continue to meet the applicable reporting obligations and to notify the Authority of any material change to your particulars. A further renewal reminder will be issued in advance of the next renewal date.

Regards,
{{app_name}}','679b207fb3face91a1a160c30efd7c5d'),
('2871bda0-c0d3-4f26-8804-29a844e20733','40fe5a9c-281d-41e1-a668-520b1d9be5f0',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_IN_APP_40fe5a','Registration Returned for Correction','registration','registration.returned_for_correction','in_app','Registration returned for correction | {{registration_reference}}','Registration {{registration_reference}} has been returned to you for correction at the {{step_name}} stage. Please review the remarks and resubmit.','50c50fcc9ff2fa0829cb1fb19c2b15fa'),
('28e26479-7ebd-45f8-af08-4af2a20ea553','e34d15fd-82db-4a75-980c-25553b9a6183',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_LEGAL_REVIEW_COMPLETED_IN_APP','Legal review completed (in_app)','licensing','application.legal_review_completed','in_app','Legal review completed: {{application_number}}','Legal review for application {{application_number}} is complete. Outcome: {{outcome}}.','9d6df6b84c9121ccf6bc3b1ac673a18a'),
('29279406-cf65-4107-8b19-1a67dcb8e240','55333a56-5236-40d0-a81a-b9df80bed0ab',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_APPROVED_IN_APP','Prudential assessment approved. (in_app)','prudential_assessment_approved','prudential_assessment_approved','in_app','Assessment approved: {{entity_name}} · {{overall_rating}}','Assessment for {{entity_name}} approved with rating {{overall_rating}}.','0bf01e3451c751c4f37706443caf3ed4'),
('293a9770-9f4d-4b0e-9ad2-2994d4e4939b','971480d7-7d54-4a77-bcc0-fde3ef419723',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_EMAIL','Examination notice issued to entity (email)','prudential','prudential.examination_notice_issued','email','Examination notice issued | {{entity_name}}','We are writing to advise that the Authority has issued a notice of examination in respect of {{entity_name}}. The examination is scheduled to commence on {{start_date}}.

The purpose of the examination, its scope and the information required from the entity are set out in the formal notice available to you in the Regulatory Portal.

Action required
Please sign in to the Regulatory Portal to review the examination notice, note the information and documents requested, and confirm the arrangements proposed. Where a nominated contact is required, please record those details in the portal.

What happens next
The Authority''s examination team will engage with your nominated contact on the arrangements for the examination. Findings arising from the examination, if any, will be communicated to the entity for response in accordance with the Authority''s procedures.

Regards,
{{app_name}}','661889f317d4e01cbfe5da0e8d1bdeec'),
('294e30dc-63c1-406c-b622-406a09369e0e','9d1f999c-e287-4dc1-b30b-8ddd209679cf',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_CANCELLED_IN_APP','conduct_action_cancelled (in_app)','conduct_action_cancelled','conduct_action_cancelled','in_app','Action cancelled: {{title}}','Action {{title}} has been cancelled. Reason: {{cancellation_reason}}.','0298e910c06bd972919e16687c489dd5'),
('29aeee81-e57b-4e33-9769-fd445e6f3589','c646dc60-da15-4a45-b3de-fba873dde323',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RESUBMISSION_REQUESTED_EMAIL_c646dc','Registration Resubmission Requested (Email)','registration','registration.resubmission_requested','email','Resubmission required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

Following review, the request cannot be determined in its current form and a resubmission is required.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, revise the registration request to address each matter identified{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}, and resubmit it with any further documents required.

What happens next
The Authority will resume its review once a complete resubmission has been received.

Regards,
{{app_name}}','6cfdef1d4a2fed163b17140a5528a87e'),
('29d84114-cef2-4fb2-b453-2147bb56cb27','250ac927-0a0e-432e-9c28-a5364c37e221',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_IN_APP','Examination notice issued to entity (in_app)','prudential','prudential.examination_notice_issued','in_app','Examination notice issued | {{entity_name}}','The Authority has issued an examination notice for {{entity_name}}, commencing {{start_date}}. Please sign in to review the notice and the information requested.','09cff325e039c25390a67e1fc324ba8d'),
('29ec6eeb-bec3-4778-ada3-439d93117667','d009f830-8890-43f0-866b-7c97df65cea9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_AI_OVERRIDDEN_IN_APP','Analyst has overridden or escalated an AI assessment recommendation (in_app)','application','application.ai_overridden','in_app','AI recommendation {{decision}}','Analyst {{decision}} the AI recommendation on application {{application_reference}}. Justification: {{justification}}','00a3c62aebef4e00238d19796a375c95'),
('2acb266c-9a0b-4880-a203-0d32aa6238f0','cd7e5566-270d-415b-92af-c6b9ace1aef4',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_COMMITTEE_DECISION_IN_APP','Committee decision recorded (in_app)','fit_and_proper','fp.committee_decision','in_app','Committee decision: {{individual_name}}','The committee recorded the decision "{{decision}}" for {{individual_name}}.','7fa2502a22c5a391d1039a4eff662f9e'),
('2b36e303-3cd0-4cb7-a69c-eb354add5dd0','a60edd43-3fd9-4731-ab20-a766c9bd0f81',1,'medium','["full_name","email","entity_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_PRIMARY_USER_CREATED_EMAIL_a60edd','Primary User Created (Email)','entity','entity.primary_user_created','email','New Primary User: {{full_name}}','A primary user ({{full_name}} <{{email}}>) was added to {{entity_name}}.','f366a6706b6d688dc1a0fb9df278ac08'),
('2bb945e7-1d08-4e6d-a2a3-1909722777bc','2a16a060-8f89-48b8-bc88-58553124c853',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_IN_APP','Fired when a complaint is escalated to an enforcement case. (in_app)','complaint','complaint.escalated_to_enforcement','in_app','Complaint referred to enforcement | {{complaint_number}}','Complaint {{complaint_number}} has been referred for enforcement consideration under case {{enforcement_case_number}}. Please sign in for details.','3d99834bae137e93b84a3a5a1a192df9'),
('2bf81301-b539-4b6e-9cd1-2007c2d28e01','b635160a-9c8f-490f-8ab3-72967fb64c1e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMISSION_REQUESTED_EMAIL_b63516','Return Resubmission Requested (Email)','return','return.resubmission_requested','email','Resubmission requested for return {{return_name}}','Dear {{entity_name}},

Reviewer {{reviewer_name}} has requested resubmission of your return "{{return_name}}" ({{period}} {{year}}).

Remarks:
{{comments}}

Portal: {{portal_link}}','f8de52d850d6f6d365a83a39dc977f50'),
('2c06c3e9-4ae1-4960-928b-442e1dc7f6bd','13b83e9e-4ca8-4de7-8bba-0f8fbc5132c5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_STEP_ASSIGNED_EMAIL','Triggered when a registration step is assigned to a reviewer (email)','registration','registration.step_assigned','email','New registration assigned: {{registration_reference}}','You have been assigned to review registration {{registration_reference}} at step {{step_name}} (workflow {{workflow_name}} v{{workflow_version}}).','7b99b3c3ead36681e5d97fa333fc98ec'),
('2c359e08-1550-4701-8f49-b9a547ca39da','d368b134-d9df-4b20-a59e-547cdafad561',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CORRESPONDENCE_AWAITING_RESPONSE_EMAIL','A thread is awaiting a response (email)','communications','correspondence.awaiting_response','email','Response required | {{reference}}','We are writing further to the Authority''s communication issued under reference {{reference}}.

Subject: {{subject}}

Our records indicate that a response has not yet been received.

Action required
Please sign in to the Regulatory Portal, open the correspondence thread bearing reference {{reference}} and provide your response together with any documents requested.

What happens next
Once your response is received the Authority will consider it and will advise you of any further steps. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','a7515419a820edd50c5fe4400c95d28c'),
('2c5f858a-761d-4387-9c16-91063932cb99','39a53136-df6b-4de7-869f-44f381f1004b',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_NOTICE_ISSUED_EMAIL','Fired when a formal notice is issued on an enforcement case. (email)','enforcement','enforcement.notice_issued','email','Formal notice issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued a formal notice in connection with enforcement case {{enforcement_case_number}}.

The notice sets out the matters of concern to the Authority, the basis on which it is issued and the action or representations required of you. For reasons of confidentiality, the notice itself is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the notice in full and to comply with the requirements and timeframes stated in it. You are advised to consider whether you wish to obtain independent professional advice.

What happens next
The Authority will consider any response or representations received within the period stated in the notice before determining the matter. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','54412eecb242b094f4d2be51c3e91605'),
('2d6c6562-c722-4d13-94ed-b5f49418bf64','98aed8fc-c4e2-4612-955d-83a770ed69fa',1,'medium','["step_name","entity_name","sla_hours","overdue_hours"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_BREACH_IN_APP_98aed8','SLA Breached','sla','sla.breach','in_app','SLA breached: {{step_name}}','Step "{{step_name}}" for {{entity_name}} has breached its {{sla_hours}}h SLA (overdue by {{overdue_hours}}h).','d4dc4c6884549fbf3a7f9d713f501a78'),
('2de25c39-a6f5-445f-a311-257a71f43111','353097a4-9186-4298-bf80-f7bb31ba7e50',2,'medium','["application_number","amount","currency"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_REQUIRED_EMAIL_353097','Payment Required (Email)','payment','payment.required','email','Payment required | {{application_number}}','We are writing regarding application {{application_number}}.

A prescribed fee of {{currency}} {{amount}} is payable in connection with this application. The application cannot proceed to assessment until the fee has been paid and the payment recorded.

Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment using one of the methods available to you. Where payment is made outside the portal, please upload the payment evidence against the application so that it can be verified.

What happens next
Once the payment has been received and verified by the Authority, the application will proceed to assessment and you will be notified of any further requirements.

Regards,
{{app_name}}','6b9998c3ff606ba2024b06c660a402c1'),
('2e576a4e-b532-4221-bbd6-9f14221b567e','e3a5a2fe-d8b5-4ec6-a308-e3615a0fa850',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_STEP_ASSIGNED_IN_APP','Triggered when a registration step is assigned to a reviewer (in_app)','registration','registration.step_assigned','in_app','New registration assigned: {{registration_reference}}','You have a new registration {{registration_reference}} pending at step {{step_name}}.','e71f2328cb13d9a2cee0a0a39011e096'),
('2e7acacc-105a-4186-9ec4-7b8a43cdb590','bc29400f-e6e1-43f2-94f3-3ed60decbe64',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_EMAIL','Fired when a complaint is escalated to an enforcement case. (email)','complaint','complaint.escalated_to_enforcement','email','Complaint referred for enforcement consideration | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its consideration of the matters raised, the Authority has referred the matter for enforcement consideration. The matter is now recorded under enforcement case {{enforcement_case_number}}.

{{#note}}Basis for referral
{{note}}

{{/note}}Action required
No action is required from you at this stage unless the Authority issues a specific request. Any such request will be made through the Regulatory Portal.

What happens next
The enforcement process will be conducted in accordance with the Authority''s procedures and the governing legislation. You will be advised of any development that concerns you. Please quote enforcement case {{enforcement_case_number}} in future correspondence on this matter.

Regards,
{{app_name}}','7bf52c992f684101459b3acaf7f8f920'),
('2e8bef51-3d26-4998-8112-d927f4295ffe','459ebc2d-e0e1-47ce-b2ab-49c3d569551d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_INVESTIGATION_ASSIGNED_EMAIL','A conduct investigation was assigned (email)','conduct_investigation_assigned','conduct_investigation_assigned','email','Investigation assigned to you','You have been assigned to investigation {{investigation_id}}.','6c1115014c600c1ef1529107d814e866'),
('2eaac462-dd56-4ba5-a2de-93eb6a6c6b82','058f82df-4217-4dcf-8628-8a37af1f6939',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_SCREENING_COMPLETED_IN_APP','Screening run completed with results (in_app)','fit_and_proper','fp.screening_completed','in_app','Screening completed: {{individual_name}}','Screening for {{individual_name}} completed with result {{screening_result}} ({{hit_count}} potential matches).','c673042fef653eb82dcde8b9ee6fa637'),
('2ecce986-6703-4d75-aa04-80bd723cd3d5','bab9a950-e6b8-4209-8c6c-4b20de1af7ce',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_CREATED_IN_APP','conduct_action_created (in_app)','conduct_action_created','conduct_action_created','in_app','Supervisory action issued: {{title}}','A {{action_type}} has been issued: {{title}}. Rationale: {{rationale}}. Due: {{due_date}}.','3e063d4738077f6531b9aa9f0c19c882'),
('2ed72700-2067-40cc-a0e5-a7c2a8d9ccc4','ad274628-aa5b-41fe-836a-77ae2f38b80a',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_REJECTED_EMAIL_ad2746','Return Rejected (Email)','return','return.rejected','email','Return not accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

Following review, the return has not been accepted{{#rejected_at}} as at {{rejected_at}}{{/rejected_at}}. The reporting obligation for the period therefore remains outstanding.

{{#action_comments}}Reasons recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters recorded and file a corrected return for the period.

What happens next
The corrected return will be reviewed on receipt. Where the reporting obligation remains unmet, the consequences provided for under the applicable reporting requirements may apply.

Regards,
{{app_name}}','c2acc9026306dc2dd5e805a9cbd32968'),
('2f63e120-671e-4af8-b518-e77937be39c9','223b04f0-4667-4eb1-9664-e583fb52f873',1,'medium','["application_number","license_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_FINAL_APPROVED_IN_APP_223b04','Application Final Approved','application','application.final_approved','in_app','Application Approved: {{application_number}}','Your application {{application_number}} has been approved. License Number: {{license_number}}.','ed46e5d7a37621e5fa5b6c0bbee5fcf4'),
('2f76f051-6fbc-4863-b75a-b3e85de9c00f','2931afbe-45bd-4318-b1bd-21ad24f6e996',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_VARIED_IN_APP','Licence variation approved (in_app)','licensing','license.varied','in_app','Licence varied | {{license_number}}','A variation has been recorded on licence {{license_number}}. Please sign in to review the amended licence particulars.','9ffa7f8a249710c42f62a9c1ad5df803'),
('2f818874-53b1-456b-bcf5-a4fb7c91080c','8474400d-f277-4565-8d13-95c8d0aa9a68',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_INVESTIGATION_STARTED_IN_APP','Fired when a complaint enters investigation. (in_app)','complaint','complaint.investigation_started','in_app','Complaint under investigation | {{complaint_number}}','Complaint {{complaint_number}} is now under investigation by the Authority. No action is required from you at this time.','9d9f4df1cb659647c7af40d276ebd633'),
('30a7508f-0cc6-48ba-b844-d2eaa1ca47ab','5f998e71-f058-4971-8779-359156a9cbcc',3,'low','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_FINAL_APPROVED_IN_APP','Triggered when a registration is finally approved (in_app)','registration','registration.final_approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved and your portal access is now active. Please sign in to continue.{{#portal_url}} {{portal_url}}{{/portal_url}}','a740890684d546a3237ba257eed48724'),
('3173ac46-9aea-4a4f-8994-f0b206d6235e','dad2b772-3852-4080-831a-a26fb3d32809',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_WORKFLOW_ACTION_TAKEN_EMAIL_dad2b7','Workflow Action Taken on Return (Email)','return','return.workflow_action_taken','email','Update on return {{return_name}}: {{action_label}}','Dear {{entity_name}},

Action "{{action_label}}" was performed on your return "{{return_name}}" ({{period}} {{year}}) by {{reviewer_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_link}}','36b6b95a1c7ea82583c82dd9766238c1'),
('319b48e8-246c-4056-989a-313ba879e665','68728c2a-cca2-4e9a-8dae-eaf7f2373592',1,'medium','["application_number","action_type","comments","actor_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_WORKFLOW_ACTION_TAKEN_IN_APP_68728c','Workflow Action Taken','application','application.workflow_action_taken','in_app','Update on application {{application_number}}','Action "{{action_type}}" was taken on application {{application_number}}. {{comments}}','0475d8fd42b9924c1d22285c993048ff'),
('336631f3-c3cc-4682-893b-446b1db12efa','d4d61b5a-b189-4036-8bc9-d1685aa3044c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_SUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was submitted successfully. (email)','return','return.submitted.confirmation','email','Return received | {{return_unique_id}}','We are writing to confirm that the regulatory return {{return_name}} for the reporting period {{return_period}} {{return_year}}, submitted by {{entity_name}}, has been received by the Authority under reference {{return_unique_id}}.

{{#submitted_by_name}}The return was submitted by {{submitted_by_name}}.
{{/submitted_by_name}}{{#new_status}}The return is currently recorded as awaiting review by the Authority.
{{/new_status}}
Action required
No action is required from you at this time. Please retain reference {{return_unique_id}} for any correspondence concerning this filing.

What happens next
The return will be validated and reviewed by the Authority. Should any figure require correction or clarification, a request will be issued to you through the Regulatory Portal.

Regards,
{{app_name}}','c9b8b5add535c091c5710f3f87b9bdb6'),
('33f5b0d2-83a0-44ea-9a2b-cf19f67a05eb','1138d3d7-6138-40cd-9b1d-fdf479e2c98e',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_DETERMINATION_DISPATCHED_IN_APP','Determination dispatched to the individual/entity (in_app)','fit_and_proper','fp.determination_dispatched','in_app','Fit and proper determination issued | {{individual_name}}','The Authority has issued its fit and proper determination in respect of {{individual_name}}. Outcome: {{outcome}}. Please sign in to review the formal communication securely.','35be83e5b0bde0b508907b7e932d5fb9'),
('3407a20d-bbf3-4b98-a8c3-8e337694ec94','15e9cdf2-c3cb-42fa-a2e5-10bf975d3fb9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_MORE_INFO_REQUESTED_EMAIL_15e9cd','Return More Information Requested (Email)','return','return.more_info_requested','email','More information requested for return {{return_name}}','Dear {{entity_name}},

Reviewer {{reviewer_name}} has requested more information for your return "{{return_name}}" ({{period}} {{year}}).

Details:
{{comments}}

Portal: {{portal_link}}','36464dacacf7723c30e1b5d7e18bd549'),
('340f1f31-915d-4cdd-96a9-b223e154c491','48f644da-14c3-433c-9538-17471c072727',1,'medium','["license_number","application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CREATED_IN_APP_48f644','License Issued','license','license.created','in_app','License Issued: {{license_number}}','License {{license_number}} has been issued.','58dce2db9825e151b15a550c043e038e'),
('34477c7a-176a-4ba5-82f0-e7b13dd9ae79','3d8eac18-ba55-4db0-a44a-492b8cc90166',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_NEAR_DUE_IN_APP','RFI response is due within 48 hours. (in_app)','application','application.rfi_near_due','in_app','Information request due shortly | {{application_number}}','The information request on application {{application_number}} is due by {{due_date}}. Please submit your response through the Regulatory Portal.','7cc77e74ac38edf014274a5e5a740b70'),
('3494e17f-3585-435d-b870-12b60bdd9eab','37c57fa6-3e05-4778-9303-ce3c7514cc9d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_APPLICANT_EMAIL','Confirmation email to the applicant after successful application submission. (email)','application','application.submitted.applicant','email','Application Submitted Successfully - {{application_number}}','Hi {{applicant_name}},

Your application has been submitted successfully and is now under review by the regulator.

Application Number: {{application_number}}
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Submitted On: {{submitted_at}}

You will be notified by email as your application moves through the review workflow. You can track its status any time from your portal dashboard.

Thank you for using {{company_name}}.','04a024b6e9473fbb279da0de185d7ffd'),
('34a9a233-ffcd-4337-b008-5dc9b8e35a7f','8de492d5-e86d-44ea-97fa-57a030ef0401',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_BREACH_WARNING_IN_APP','Prudential warning (in_app)','return','return.breach_warning','in_app','Prudential indicator outside expected range','A reported indicator ({{metric_key}}) is outside the expected range: reported {{value}} against a threshold of {{threshold_value}}. Please sign in to review the position.','d6e20b2a34fefacc59926aa0172cee8e'),
('34ab3ec3-7483-4121-9f5d-de7a8e6a1d90','a5b02246-9787-4c34-9d7b-5fd2f78e2bf6',1,'high','[]',NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-23T13:55:44.145854+00:00','COMPLAINT_RFI_DUE_REMINDER_EMAIL','complaint.rfi_due_reminder (email)','complaint','complaint.rfi_due_reminder','email','Reminder: information request due for complaint {{complaint_number}}','The information request on complaint {{complaint_number}} is due on {{due_at}}. {{outstanding_count}} question(s) remain outstanding.',NULL),
('34d4571e-62b7-48f1-a1dd-6bfbe4f53320','8d82e06f-d2d2-481a-a048-faaaa38eddcb',2,'medium','["return_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_REVIEWED_IN_APP_8d82e0','Return Reviewed','compliance','compliance.return_reviewed','in_app','Return reviewed | {{return_name}}','The Authority has completed its review of the return {{return_name}}. Please sign in to review the outcome and any remarks recorded.','ba52ad9bd96dae190ffc3fe6a4fc7226'),
('3515ec83-f380-4f62-b400-b353a04247ad','83714b5a-85c8-4af0-9e4c-f0aeef2a45d1',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_SLA_BREACHED_IN_APP','A thread response deadline has been breached (in_app)','communications','correspondence.sla_breached','in_app','Response deadline breached — {{reference}}','{{subject}} passed its response deadline on {{due_at}}','8fe62b012d271f7a87e03f52ad324281'),
('35660a53-cff7-464d-8625-045356fb69db','23e6ff58-6b01-4416-9cfb-53f2223e6377',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_REMEDIATION_DUE_EMAIL','Remediation action due soon (email)','prudential','prudential.remediation_due','email','Remediation action due | {{entity_name}}','We are writing in connection with the remediation actions agreed or required in respect of {{entity_name}}.

The action "{{action_title}}" falls due on {{due_date}}.

Action required
Please sign in to the Regulatory Portal, record the progress made on the action and upload the evidence of completion required. Where the action cannot be completed by the date stated, please record the reason and the revised timeframe proposed.

Deadline
A response is required by {{due_date}}.

What happens next
The Authority will review the evidence submitted and will confirm whether the action can be closed. Outstanding remediation actions remain subject to supervisory follow-up.

Regards,
{{app_name}}','1f38345e5e010f1545acaa62bec31d07'),
('357b6cff-52d8-41e8-8f0b-f968e1060ed3','5bb6bceb-ed00-49ca-bf0d-b2f089ce480a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_ESCALATED_EMAIL_5bb6bc','Registration Escalated (Email)','registration','registration.escalated','email','Registration {{registration_number}} escalated','Dear {{applicant_name}},

Your registration {{registration_number}} has been escalated to a senior reviewer at step "{{step_name}}" by {{actor_name}}.

Remarks: {{comments}}

Portal: {{portal_url}}','14e3a762de7e6dffcd96408893ef4d58'),
('359f7c4c-b9b5-4aa1-844c-dc384d969e8d','8899372b-95fd-4e9e-b0d4-d214a95c8cb0',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_RULE_CHANGED_IN_APP','Escalation rule created, updated or deactivated (in_app)','administration','escalation_rule.changed','in_app','Escalation rule {{change_type}}: {{rule_name}}','Escalation rule "{{rule_name}}" was {{change_type}} by {{actor_name}}.','55ab734b6a11bd0c96637bbed5c98f2a'),
('3636019f-53dc-4e27-897b-33505ad99d6a','b0f56cb4-2a21-40bf-9116-a87e1c24c867',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_INVESTIGATION_STARTED_EMAIL','Fired when a complaint enters investigation. (email)','complaint','complaint.investigation_started','email','Investigation started — Complaint {{complaint_number}}','Dear user,

The regulator has started investigating complaint {{complaint_number}}.

We will keep you updated as the case progresses.','56958ac1ffbb931b6970b2a39663f155'),
('3642491e-b9a9-41fe-bd87-e95e11044452','ed5d3483-fa10-4538-a19c-aed821d9facf',3,'medium','["registration_reference","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_REJECTED_EMAIL_ed5d34','Registration Rejected (Email)','registration','registration.rejected','email','Registration outcome | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}.

The Authority has completed its review of the request. Following that review, the registration request has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the portal to review the outcome in full. No further action is required in respect of this request unless you wish to submit a fresh request.

What happens next
A new registration request may be submitted once the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','fabed974c5cd05fca5fa6a1b6253f799'),
('3688f46c-6dc2-4e98-a253-dbf9294fd95b','c0e8f468-bb56-410d-b69d-3dd207f243e3',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_CRON_FAILURE_IN_APP','Database cron job failure (in_app)','system','system_health.cron_failure','in_app','Cron job failed: {{job_label}}','The cron job {{job_label}} failed at {{occurred_at}}: {{error_message}}.','bacd29c2309eb4d50175236bfac0b94e'),
('37065d13-95fa-4447-9f03-ddc54c87697d','449368e8-8c0a-4932-83a0-f371b9bee306',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_REVIEWER_EMAIL','Notification to workflow reviewers when a new application is assigned for review. (email)','application','application.submitted.reviewer','email','New Application Assigned for Review - {{application_number}}','A new application has been submitted and assigned to your queue for review.

Application Number: {{application_number}}
Applicant: {{applicant_name}} ({{applicant_email}})
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Submitted On: {{submitted_at}}
Current Step: {{current_workflow_step}}

Please open the portal to review the submitted forms, supporting documents and take action.','ba4cb39ce53c73a26bd85ad5d2a458ba'),
('3754e3a8-24ad-4491-99d8-20c1ac538504','bd565169-db57-464c-9ca6-ad420387e384',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on an application without changing workflow state. (in_app)','application','application.comment_saved','in_app','Comment added on application {{application_number}}','{{reviewer_name}} added a comment on application {{application_number}}: {{comments}}','86ecbf02d8d5793a087beb3945567b6d'),
('37789a70-6f53-4e6f-aeb1-8692de46ddfc','3beb607c-90a7-430a-bcf3-8534500636fd',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_PQ_INVITATION_IN_APP','Personal questionnaire invitation issued (in_app)','fit_and_proper','fp.pq_invitation','in_app','Fit and proper questionnaire required | {{source_reference}}','A fit and proper questionnaire is required for {{individual_name}} in connection with {{source_reference}}. Please complete it by {{due_date}}.','27a491d4f52b954606f48e9657dd61c6'),
('37d0dfc7-4ac1-49c3-bf3c-fb8b0d977324','4f133463-04d3-485a-859d-22db194a13de',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RFI_RAISED_IN_APP','Information request issued to the entity (in_app)','conduct','complaint.rfi_raised','in_app','Information requested on complaint {{complaint_number}}','Information has been requested from {{entity_name}} on complaint {{complaint_number}}. Response due {{due_date}}.','db7812c11a2360fd962fc4ec67706053'),
('37ef7223-0683-45c6-beb0-a69cfa6db1e3','480bcb96-8201-41b4-af60-e825da2e9b4f',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ACTION_ASSIGNED_EMAIL','A prudential remediation action has been assigned. (email)','prudential_action_assigned','prudential_action_assigned','email','[Prudential] Action assigned: {{action_title}}','You have been assigned prudential action "{{action_title}}" for {{entity_name}}. Severity: {{severity}}.','70c2ef9cf047113b87076f7246e9982a'),
('38277eb6-a4b3-4c61-8cdd-031d69d039c4','168e7669-03ab-477c-afe9-418f88d0739e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_ACTION_TAKEN_EMAIL_168e76','Workflow Action Taken on Registration (Email)','registration','registration.workflow_action_taken','email','Update on registration {{registration_number}}: {{action_label}}','Dear {{applicant_name}},

Action "{{action_label}}" was performed on your registration {{registration_number}} by {{actor_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_url}}','a09b5018d04d1e46cbdb11e4d706181c'),
('383b814e-65d1-4978-9c63-264336889914','a693d102-1d84-4850-956b-cd618b1484df',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_EVIDENCE_ACCESS_DENIED_IN_APP','Restricted evidence access was denied (in_app)','conduct_evidence_access_denied','conduct_evidence_access_denied','in_app','Access denied to restricted evidence','Access to restricted evidence {{evidence_id}} was denied.','c74dc7af9739d860b43d434d51a0c914'),
('3853f0fe-db9f-4d27-9f02-44f3de8bc32e','d5bcd523-376c-4a1e-97af-34c9c6b98f6f',1,'medium','["application_number","reviewer_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_COMMENT_SAVED_EMAIL_d5bcd5','Application Comment Saved (Email)','application','application.comment_saved','email','Comment added on application {{application_number}}','{{reviewer_name}} added a comment on application {{application_number}}:

{{comments}}

No action is required — this notification is informational.','3f314f3511882168ac2d6525a5e872b4'),
('38aeb998-a25c-4d84-8510-37629e779233','6e791d73-e8fd-4c3d-8e3c-94bccc04c39c',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','NOTIFICATION_ADMIN_FAILURE_ALERT_IN_APP','Repeated email delivery failures (in_app)','notification','notification.admin_failure_alert','in_app','⚠ Email delivery failures detected','{{failure_count}} email notifications have failed in the last hour. Latest event: {{latest_event_key}}','22827fddb4f30d158fec1a015f726576'),
('38e890b3-a8eb-4054-93a2-f06803e14100','df9e1716-4eb7-4c09-a6b1-5d6b1f45f0e8',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_HIGH_SEVERITY_FINDING_IN_APP','A high-severity Fit & Proper screening finding was raised. (in_app)','fp_high_severity_finding','fp_high_severity_finding','in_app','High-severity F&P finding','{{high_count}} high-severity finding(s) raised for {{individual_name}}. Review in the Manual Review Queue.','4e54efb1d8fafef0cc329bd327e39a3b'),
('390ca97a-5e03-4625-8b88-6e9700f3fb8d','da58bad0-16ad-4a75-98d4-f0ef40553170',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_CASE_WITHDRAWN_EMAIL','Fired when an enforcement case is withdrawn. (email)','enforcement','enforcement.case_withdrawn','email','Enforcement case withdrawn | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been withdrawn by the Authority.

{{#note}}Basis recorded by the Authority
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case.

What happens next
The withdrawal concludes the enforcement process in relation to this case. The Authority''s ordinary supervisory engagement continues, and any separate matter previously notified to you is unaffected. Please quote enforcement case {{enforcement_case_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','2e3b072eba82baa178fa659b2eded880'),
('390fa2af-0b3d-4858-bbe6-894da12a6809','5ed62281-e901-4d60-a944-dbe4d9728c82',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RESUBMISSION_REQUESTED_EMAIL_5ed622','Resubmission Requested (Email)','application','application.resubmission_requested','email','Resubmission required | {{application_number}}','We are writing regarding application {{application_number}}, which has been considered by the Authority.

The application cannot be determined in its current form. It has therefore been made available to you again so that the matters identified may be addressed and the application resubmitted.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, revise the application to address each matter identified, attach any further supporting documents required, and resubmit the application.

What happens next
Assessment of the application will resume once a complete resubmission has been received.

Regards,
{{app_name}}','c28e3f48231bf78694d9bca0a54e4505'),
('39e9b872-fc3a-48e4-8ce5-4a3679579e73','d3c6f613-c177-48f4-9068-2b391b127a74',3,'medium','["application_number","step_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_APPROVED_STEP_IN_APP_d3c6f6','Workflow Step Approved','application','application.approved_step','in_app','Assessment progressed | {{application_number}}','Application {{application_number}} has completed the {{step_name}} stage and has progressed to the next stage of assessment. No action is required from you at this time.','a2d001f43a8022fba0b17e2dfc32bff2'),
('3a8a8c8a-c601-4b19-a1cf-52d2e7fd63f2','be930629-e802-40a3-a481-adce12198128',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_IN_APP','Application escalated to supervisor (in_app)','licensing','application.escalated_to_supervisor','in_app','Application escalated | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer for attention.','e51d3b91236f6bef517ea4da1b562f8a'),
('3a96d552-5bb9-4f26-82af-fdf548e49b92','43985ea7-b5bc-4788-98a5-c88a82688fb8',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_ACTION_TAKEN_IN_APP','Triggered when any workflow action is taken on a registration (in_app)','registration','registration.action_taken','in_app','Action {{action_name}} on registration {{registration_reference}}','{{reviewer_name}} performed {{action_name}} on registration {{registration_reference}}.','34130672c33797f91c16a0423e793844'),
('3aac7b6b-c2d0-47e8-b249-08f8df341d44','880e6273-e5b0-4b9d-aa8f-338825cd4e49',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CERTIFICATE_ISSUED_EMAIL','Licence certificate issued (email)','licensing','license.certificate_issued','email','Licence certificate issued: {{license_number}}','The licence certificate for {{license_number}} has been issued and is available in your portal.','0cdab728277b2e520c14507a0ecff5d5'),
('3ac94d11-8717-41e1-b94e-fb7ed128a3c9','fdd81904-0550-407f-ae47-3bb16c662430',1,'high','[]',NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00',NULL,'RFI returned for rework (in_app)','complaint','complaint.rfi_rejected','in_app','RFI returned: {{complaint_number}}','The information request drafted on complaint {{complaint_number}} was returned for rework. Reason: {{rejection_reason}}',NULL),
('3ad93aed-4538-4a70-b8b7-44737c41949e','016437fa-746b-4d5c-a56b-2bf698f73069',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_DECISION_RECORDED_IN_APP','Fired when a decision is recorded on an enforcement case. (in_app)','enforcement','enforcement.decision_recorded','in_app','Enforcement decision issued | {{enforcement_case_number}}','A decision has been issued in enforcement case {{enforcement_case_number}}. Please sign in to review the decision and any obligation arising from it.','aabdf2b34e84aed94f1189b0dc69f5e0'),
('3b38fe93-6b31-4f21-8ff6-9f0b44b87585','f53595b0-7483-446c-9a7a-98824b5786e0',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SEND_BACK_IN_APP_f53595','Return Sent Back','return','return.send_back','in_app','Return {{return_name}} sent back','Return {{return_name}} was sent back at step {{step_name}}.','468818813079111ac1d76caae20a91dc'),
('3c114d80-4f71-48b2-af9c-b23a60de12d2','aed04941-7a1b-4e01-b0ed-3838a0a1976f',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RESUBMISSION_REQUESTED_IN_APP_aed049','Return Resubmission Requested','return','return.resubmission_requested','in_app','Resubmission required | {{unique_id}}','Resubmission of return {{unique_id}} is required. Please sign in to review the matters raised and file the corrected return.','949d81fb87132e23f31ee004a5348feb'),
('3c3a99eb-e588-463f-91e1-6f02edc31cab','e8c329fa-65b4-4c9a-96c4-427b9810162f',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_MORE_INFO_REQUESTED_EMAIL_e8c329','Application More Info Requested (Email)','application','application.more_info_requested','email','More information needed for application {{application_number}}','Dear {{applicant_name}},

The reviewer of your application {{application_number}} has requested additional information at step "{{step_name}}".

Details requested:
{{comments}}

Please respond at your earliest convenience.

Portal: {{portal_url}}','931b89950ef7dca11d8839ae440d89ca'),
('3cc7df0f-94cd-4ed6-a64c-80b80d7bc720','c6e15337-a1ca-4653-ad6b-1970de50bae7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_APPROVED_IN_APP_c6e153','Return Fully Approved','return','return.approved','in_app','Return {{return_name}} approved','Return {{return_name}} has been approved.','44fadfdefcce2239e0b754d5b6cd0fd0'),
('3cf45a8b-e300-422c-a3e6-7b4f69753cea','0199896d-8043-4a2c-8e80-f970b82011f5',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SCHEDULER_FAILURE_IN_APP','Scheduled job failures detected (in_app)','system','system_health.scheduler_failure','in_app','Scheduler failures detected','{{failure_count}} scheduled jobs failed in the last {{window_label}}. Latest: {{job_label}} — {{error_message}}.','6304306996b2f810f405128889764eae'),
('3d115067-b0e5-4071-a74e-212769b72a2a','94ebb0b9-9bf3-45fb-981d-d1dc69a0718c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_APPROVED_EMAIL_94ebb0','Return Fully Approved (Email)','return','return.approved','email','Return {{return_name}} approved','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) has been fully approved.

Remarks: {{comments}}

Portal: {{portal_link}}','466eb05e774f39f5d419b4d62f3a2f33'),
('3d2bda2f-49f6-4195-a6e9-102b666a4c6a','bd565169-db57-464c-9ca6-ad420387e384',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on an application without changing workflow state. (in_app)','application','application.comment_saved','in_app','Query raised | {{application_number}}','A reviewer has added a query or remark to application {{application_number}}. Please sign in to the Regulatory Portal to review it.','26fdd43b8289cb4092c34d42f50940c3'),
('3d473fde-7e54-4dc2-9276-d2ba04eb5c4e','4741df7f-f0e3-4eb4-bce4-c0dcd1400e7c',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','WORKFLOW_PUBLISHED_EMAIL','Approval workflow version published (email)','administration','workflow.published','email','Workflow published: {{workflow_name}}','The approval workflow "{{workflow_name}}" version {{version}} was published by {{actor_name}} and now governs new cases.','57ca4a937cb1db9b4c0466b4a86d647b'),
('3d7c216e-c4c5-4123-bc53-369fc7100e0e','016437fa-746b-4d5c-a56b-2bf698f73069',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_DECISION_RECORDED_IN_APP','Fired when a decision is recorded on an enforcement case. (in_app)','enforcement','enforcement.decision_recorded','in_app','Decision recorded — Case {{enforcement_case_number}}','A decision has been recorded on enforcement case {{enforcement_case_number}}.','8c8f2b37d94f408fc59c5e3ea4622771'),
('3deb0cb6-7fad-436f-9847-28cce889d233','b0f56cb4-2a21-40bf-9116-a87e1c24c867',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_INVESTIGATION_STARTED_EMAIL','Fired when a complaint enters investigation. (email)','complaint','complaint.investigation_started','email','Complaint under investigation | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its initial assessment, the Authority has commenced an investigation into the matters raised.

Action required
No action is required from you at this time. Should any further information or document be required in order to progress the investigation, we will contact you with a specific request.

What happens next
The investigation will consider the matters raised together with any information obtained from the parties concerned. You will be advised of the outcome once the investigation has been concluded. The Authority may be limited in the detail it can disclose while the matter remains under investigation.

Regards,
{{app_name}}','ba62b7b8e61aebf1d91dc28034365c31'),
('3e3c437e-b249-4fc3-a276-b7804a49f631','9b93e78c-9aa8-4f2c-a000-5eb32cfc425c',3,'medium','["return_name","due_date"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_DUE_EMAIL_9b93e7','Return Due Reminder (Email)','compliance','compliance.return_due','email','Regulatory return due | {{return_name}}','We are writing to remind you of a regulatory reporting obligation falling due.

The return {{return_name}} is required to be submitted to the Authority by {{due_date}}.

Action required
Please sign in to the Regulatory Portal, complete each schedule of the return and submit it together with any supporting documents required. Please ensure that the figures reported are complete, reconciled and consistent with your accounting records before submission.

Deadline
The return must be submitted by {{due_date}}.

What happens next
Once submitted, the return will be validated and reviewed by the Authority. You will be notified if any correction or clarification is required. Late submission may attract the consequences provided for under the applicable reporting requirements.

Regards,
{{app_name}}','78cfe3a927928dba5df6510f7ce2824a'),
('3e8bdf3a-0da5-491f-ac5b-43d06a76ae07','0c8ce55c-0622-43d5-a0a1-d32f6703c243',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_CLOSED_EMAIL','Fired when a complaint is closed. (email)','complaint','complaint.closed','email','Complaint {{complaint_number}} closed','Dear user,

Complaint {{complaint_number}} has been closed by the regulator.

Reason:
{{note}}','8ec63a3e8460ea3aa730080a70025b2f'),
('3ecbfc2a-9b6a-47f1-9832-83ddea19895e','ce7e0663-a3ee-4005-a3f1-c8f211e768c4',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_SEND_BACK_IN_APP_ce7e06','Registration Sent Back','registration','registration.send_back','in_app','Registration returned | {{registration_reference}}','Registration {{registration_reference}} has been returned at the {{step_name}} stage for further action. Please sign in to review the remarks recorded.','454c9a912dd150199b52461c0f5cd506'),
('3f887442-20cd-4eab-9c64-de284f91a3e3','f114e508-e31c-4241-b75a-bee5d373e2fb',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWED_EMAIL','License has been renewed (email)','license','license.renewed','email','License {{license_number}} renewed','Hello,

Good news — license {{license_number}} ({{license_type}}) has been renewed.
Valid until: {{valid_until}}

View: {{app_url}}/licenses/{{license_id}}','14e57cbb09704f36c3dd780596ed7f3b'),
('406633cd-58e0-4a75-8d1c-841024dc4fca','341e5352-bdb5-4a2a-a1b2-ea63ae4419ac',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_IN_APP','A regulator message was sent on a communication thread (in_app)','communications','correspondence.external_message_sent','in_app','New correspondence | {{reference}}','The Authority has sent you a communication regarding {{subject}} under reference {{reference}}. Please sign in to read it.','f66d25edd9e851dad82439a401f1b196'),
('40cb811e-434f-4050-9d5c-02e3c85f9d7c','eb5c49f3-0838-4e46-bb4a-b9dd869652e3',1,'medium','["application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGULATOR_ASSIGNMENT_CHANGED_IN_APP_eb5c49','Regulator Assignment Changed','regulator','regulator.assignment_changed','in_app','Application {{application_number}} reassigned','Application {{application_number}} was reassigned.','92eecd8ed2e30692608ce6ed486ede38'),
('4324f951-55c9-46ab-9f19-774309c13f2e','25c40152-589e-4eae-9583-f7e09b76065d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_LEGAL_REVIEW_COMPLETED_EMAIL','Legal review completed (email)','licensing','application.legal_review_completed','email','Legal review completed: {{application_number}}','Legal review for application {{application_number}} is complete. Outcome: {{outcome}}.','9d6df6b84c9121ccf6bc3b1ac673a18a'),
('436fcb20-8475-41ee-b84a-8427c118eeb8','250ac927-0a0e-432e-9c28-a5364c37e221',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_IN_APP','Examination notice issued to entity (in_app)','prudential','prudential.examination_notice_issued','in_app','Examination notice: {{entity_name}}','An examination notice has been issued to {{entity_name}} for the period commencing {{start_date}}.','160858b7052e8a92d3d821be94d23dc9'),
('437306de-accb-41a2-896e-6e56d24af0be','28006e5a-f1da-463f-85fc-0051734058be',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_OVERDUE_IN_APP','A conduct action is overdue (in_app)','conduct_action_overdue','conduct_action_overdue','in_app','Action overdue: {{title}}','Action {{title}} is overdue since {{due_date}}.','b8151bea82437aa753e981aaf27b9736'),
('441712ed-ed44-40e5-ab09-b09334b7a1bf','8838deee-3ad7-4660-8ff1-ee4a799a6afd',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','USER_ROLE_CHANGED_IN_APP','Internal user role assignment changed (in_app)','administration','user.role_changed','in_app','Role change: {{target_user_name}}','Roles for {{target_user_name}} were changed ({{change_summary}}) by {{actor_name}}.','5009f9086fac6ecb6b85180abed851d3'),
('4426a915-e4ea-4878-a256-f527fbf6ed74','8232cf98-2e24-4806-a540-a60116fb54e2',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_CONDITION_OVERDUE_IN_APP','A Fit & Proper determination condition is overdue. (in_app)','fp_condition_overdue','fp_condition_overdue','in_app','F&P condition overdue','A condition is {{days_overdue}} day(s) overdue.','4a2b2c4243fdc699732cf05fb57cc016'),
('44295389-4e10-418e-bc09-3f3b0a5b3180','063fbf24-0021-4f10-bbed-34e1fc962d8a',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a compliance return without changing workflow state. (in_app)','return','return.comment_saved','in_app','Remark recorded | {{return_reference}}','{{reviewer_name}} recorded a remark on return {{return_reference}}. Please sign in to review it.','e8b14e394fbd5c67bfe85c73b175b359'),
('44bba7ef-171b-4ce1-8639-8232f441367f','0ff14ce0-961a-4f71-91ac-fe2a9ac8843d',3,'medium','["return_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_REVIEWED_EMAIL_0ff14c','Return Reviewed (Email)','compliance','compliance.return_reviewed','email','Return review completed | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

The Authority has completed its review of the return.

{{#comments}}Remarks recorded by the reviewer
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded against the return, together with any remarks and any follow-up requirement noted by the reviewer.

What happens next
Where the return has been accepted, no further action is required in respect of this reporting period. Where a correction or clarification is required, a separate request will be issued to you through the portal.

Regards,
{{app_name}}','ccf30ad03a82fe230eaa3864e646ff53'),
('44dce7f3-8ba0-4211-8181-33d7b9029064','2ae359fb-b61c-46dd-8785-2b9a3d144d9c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_COMPLAINT_CREATED_EMAIL','A new complaint was created (email)','conduct_complaint_created','conduct_complaint_created','email','New complaint: {{subject}}','Complaint {{complaint_number}} created for {{entity_name}}.','45a60e54b8a03d04c6735101e251026c'),
('4540e443-a6bf-4263-a452-d8855d113d0d','6e27738e-8ab5-413d-b60f-e98c4a4553cf',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_RESPONSE_SENT_EMAIL','A regulator response was sent on a correspondence thread (email)','correspondence','correspondence.response_sent','email','Response to your correspondence {{reference}}','Hello,

A response has been issued on correspondence {{reference}} ("{{subject}}").

{{body}}

You can view the full thread here: {{app_url}}

Regards,
Regulatory Portal','3ab6c017f1c17f35db04558bf131258f'),
('45acc742-9359-4acd-bfb3-6819deb721bf','a9041f9b-a5ae-4439-8ed5-38d814a33981',1,'medium','["registration_reference"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_APPROVED_IN_APP_a9041f','Registration Approved','registration','registration.approved','in_app','Registration Approved','Your registration {{registration_reference}} has been approved.','5b347bfc3ea7fcf05c2623fdb1de939a'),
('460d8c03-ed5f-4479-a94e-40ca7f8310a5','b43155e7-1667-4651-898f-9b0a2ca8df68',2,'medium','["entity_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_USER_ACCESS_REVOKED_EMAIL_b43155','Access Revoked (Email)','entity','entity.user_access_revoked','email','Portal access withdrawn | {{entity_name}}','We are writing to advise that your portal access in respect of {{entity_name}} has been withdrawn. You will no longer be able to sign in to the Regulatory Portal on behalf of that entity.

Action required
No action is required from you if this change was expected. If the change was not expected, please contact the primary user of your organisation, or the Authority, without delay so that the position can be confirmed.

What happens next
Any filings or correspondence you had in progress remain available to the other authorised users of the entity. Access may be restored by the entity''s primary user where appropriate.

Regards,
{{app_name}}','a47e2c239bb0038f8952dbbf008c5640'),
('4628d1aa-60bc-4330-9c85-8de6dff953e7','23e6ff58-6b01-4416-9cfb-53f2223e6377',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_REMEDIATION_DUE_EMAIL','Remediation action due soon (email)','prudential','prudential.remediation_due','email','Remediation action due | {{entity_name}}','We are writing in connection with the remediation actions agreed or required in respect of {{entity_name}}.

The action "{{action_title}}" falls due on {{due_date}}.

Action required
Please sign in to the Regulatory Portal, record the progress made on the action and upload the evidence of completion required. Where the action cannot be completed by the date stated, please record the reason and the revised timeframe proposed.

Deadline
A response is required by {{due_date}}.

What happens next
The Authority will review the evidence submitted and will confirm whether the action can be closed. Outstanding remediation actions remain subject to supervisory follow-up.

Regards,
{{app_name}}','1f38345e5e010f1545acaa62bec31d07'),
('465e6f94-3184-4abb-826a-8f00280f70c4','a6538060-def1-4eca-8335-544c2e3ad728',3,'low','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_RESOLVED_EMAIL','Fired when a complaint is marked resolved. (email)','complaint','complaint.resolved','email','Complaint resolved | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the complaint has been recorded as resolved.

{{#note}}Outcome recorded
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded in full. No further action is required from you at this time.

What happens next
Where you consider that material information was not taken into account, you may contact the Authority quoting reference {{complaint_number}}. Please note that the Authority may be limited in the information it can disclose concerning a regulated entity.

Regards,
{{app_name}}','bb65e75a835163c52c53afcd9671c7aa'),
('4694327f-c50c-4d78-8f7c-1b7081724d0e','9935e17f-1792-49ec-b3bc-9e81120d0646',1,'medium','[]',NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-23T13:55:44.145854+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_EMAIL','conduct_investigation.monitoring_review_due (email)','conduct_investigation','conduct_investigation.monitoring_review_due','email','Monitoring review due: {{investigation_code}}','A post-closure monitoring review for investigation {{investigation_code}} is due on {{due_date}}. Focus areas: {{focus_areas}}',NULL),
('47124cd3-babf-4511-be5f-c702ca8c2377','77f4bf5e-a610-406c-8028-e3bf2cf9fc00',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RFI_RAISED_EMAIL','Information request raised on a return (email)','prudential','return.rfi_raised','email','Information required | {{return_name}} ({{period}})','We are writing regarding the regulatory return {{return_name}} for the reporting period {{period}}.

As part of its review, the Authority requires additional information before the return can be concluded.

Action required
Please sign in to the Regulatory Portal, open the information request recorded against the return and provide a response to each item together with any supporting analysis or documents.

Deadline
Please provide your response by {{due_date}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its review of the return and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}','4d21eca6d7c21f34c8eaf3b88956ed01'),
('473f5fdd-a294-45aa-81c1-3bd1636fe414','f5b4a261-d846-4d37-a8f3-deff80a8c680',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RULE_ACTIVATED_IN_APP','Automation/business rule activated (in_app)','administration','rule.activated','in_app','Rule activated: {{rule_name}}','The {{rule_type}} rule "{{rule_name}}" was activated by {{actor_name}}.','b39c562927ad40b033dded46b68ca679'),
('4741fcac-25b7-43fc-a652-a55cce9d28e2','3dfda524-a271-48af-bb32-b22970ef7ed2',2,'medium','["application_number","action_type"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGULATOR_ACTION_TAKEN_ON_APPLICATION_IN_APP_3dfda5','Regulator Action on Application','regulator','regulator.action_taken_on_application','in_app','Assessment update | {{application_number}}','The Authority has recorded the action "{{action_type}}" on application {{application_number}}. Please sign in to the Regulatory Portal for details.','402f5977506f49be3cfbaf0ac30159a6'),
('4789c565-5556-4a85-9a4a-c5a2bd70d46f','d78aa50d-b83e-44e0-aaa9-8d866b8b0dee',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','AI_PROCESSING_FAILED_IN_APP','AI processing failure (in_app)','reporting','ai.processing_failed','in_app','AI processing failed: {{job_label}}','AI processing for {{job_label}} failed: {{error_message}}.','b25615a0d74ca7e0cf90a2a1474a9398'),
('47ab1ac2-9f96-41c9-ac7b-8d929f183138','68728c2a-cca2-4e9a-8dae-eaf7f2373592',2,'medium','["application_number","action_type","comments","actor_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_WORKFLOW_ACTION_TAKEN_IN_APP_68728c','Workflow Action Taken','application','application.workflow_action_taken','in_app','Assessment update | {{application_number}}','{{actor_name}} recorded the action "{{action_type}}" on application {{application_number}}.{{#comments}} Remarks: {{comments}}{{/comments}}','abf59be18ec80cde84c0bac9772030dd'),
('47cb1a51-828f-48fb-ad51-ba921d33e687','a793024b-1459-4357-ac4a-0ad8524d7a52',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SMS_PROVIDER_FAILURE_IN_APP','SMS provider unavailable or failing (in_app)','system','system_health.sms_provider_failure','in_app','SMS provider failure','SMS delivery is failing ({{failure_count}} failures in {{window_label}}). Latest error: {{error_message}}.','7e2f0b708451e7182b0fa9e18e5dfae6'),
('48770066-8d63-4c1f-8706-a3827a979fd8','af697367-1095-4adc-b554-ac61a4b2809b',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_DETERMINATION_DISPATCHED_EMAIL','Determination dispatched to the individual/entity (email)','fit_and_proper','fp.determination_dispatched','email','Fit and proper determination issued | {{individual_name}}','We are writing in connection with the fit and proper assessment undertaken by the Authority in respect of {{individual_name}}.

The Authority has concluded its assessment and a formal determination has been issued. The outcome recorded is: {{outcome}}.

For reasons of confidentiality, the determination and the material considered by the Authority are not reproduced in this email.

Action required
Please sign in to the Regulatory Portal to review the determination securely, together with any conditions, requirements or timeframes stated in it.

What happens next
Any obligation arising from the determination, and any right of review or representation available, are set out in the formal communication. Please quote reference {{individual_name}} and the associated case reference in any correspondence with the Authority on this matter.

Regards,
{{app_name}}','63e111964c5164dc7acc65625538be96'),
('48b6bf22-84a6-4568-b779-a66f48649792','a6e0c375-f1a8-4f68-8add-759597e0d9db',2,'medium','["application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SUBMITTED_EMAIL_a6e0c3','Application Submitted (Email)','application','application.submitted','email','Application received | {{application_number}}','We are writing to confirm that your application {{application_number}} has been received by the Authority and has been entered into the licensing assessment process.

Your submission is now queued for an initial completeness review. Should any information be missing or require clarification, we will contact you through the Regulatory Portal with a formal request.

No action is required from you at this time. Please retain the application number above; it is the reference for all correspondence relating to this matter.

What happens next
Once the completeness review is concluded, the application will be allocated for assessment and you will be notified of any further requirements or of the determination in due course.

Regards,
{{app_name}}','2e5a16e11a306a279d2cae72014f128c'),
('48c33552-e322-4295-b259-0fbeebb35341','98784736-2971-4c52-b085-c41a326e0013',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CANCELLED_EMAIL','License has been cancelled (email)','license','license.cancelled','email','License {{license_number}} cancelled','Hello,

License {{license_number}} ({{license_type}}) has been cancelled.
Reason: {{reason}}

View: {{app_url}}/licenses/{{license_id}}','c21dbb901606a4768ddd30618f6b8db2'),
('48e8ac15-887c-448d-adfc-c8492450892c','cf60c0c7-8a2a-43d7-8fd4-a182c30a3b4f',3,'medium','["entity_name","new_role"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_USER_ROLE_CHANGED_IN_APP_cf60c0','User Role Changed','entity','entity.user_role_changed','in_app','Portal permissions updated | {{entity_name}}','Your portal role for {{entity_name}} has been updated to {{new_role}}. Please sign in to review the actions now available to you.','7646c8bd6cec55ff2918ba345b10b61e'),
('499d20b4-5fb2-4ec2-89ab-5c8c03851e9a','a5d235ed-a152-47ae-9f0e-047640693ee5',2,'medium','["full_name","entity_name","email"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_SECONDARY_USER_CREATED_IN_APP_a5d235','Secondary User Created','entity','entity.secondary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','5f6bf3749093cc1a438b9cea6d5492d8'),
('49aee404-d453-4584-8d99-80abbb4ca81c','a9041f9b-a5ae-4439-8ed5-38d814a33981',3,'medium','["registration_reference"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_APPROVED_IN_APP_a9041f','Registration Approved','registration','registration.approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved. You may now sign in to the portal to continue.','0adb1fbecd1531c99a6cb8d1389654f2'),
('49e5b874-8dcd-4ae0-adfa-5280b4bb9fd9','c544166e-9dcb-426b-8bec-a93ec65fa35e',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_OVERDUE_IN_APP','RFI item has passed its due date without response (in_app)','application','application.rfi_overdue','in_app','RFI response overdue','The RFI on application {{application_reference}} was due on {{due_at}} and is now overdue.','c5669b078e9efa70f82bb4660afe803a'),
('4a2124fa-db5e-4722-a900-a8a3f39a7f6b','bd36be97-54ca-40e6-8ccd-27de9ae61b31',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_REINSTATED_EMAIL','License has been reinstated (email)','license','license.reinstated','email','License {{license_number}} reinstated','Hello,

License {{license_number}} ({{license_type}}) has been reinstated and is now active.

View: {{app_url}}/licenses/{{license_id}}','de24bf8a777d4404dde3c7559122378d'),
('4ad12ab5-f9d0-4ee4-8717-9bea8b22ba9e','a6538060-def1-4eca-8335-544c2e3ad728',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RESOLVED_EMAIL','Fired when a complaint is marked resolved. (email)','complaint','complaint.resolved','email','Complaint {{complaint_number}} resolved','Dear user,

Complaint {{complaint_number}} has been marked resolved by the regulator.

Resolution notes:
{{note}}','621e44f2f58f33ddf3cc6490e47ace74'),
('4aefc35e-6b10-436b-b7f3-a6d3da7eaa68','6721c747-989e-4343-be54-c103bb5c1a72',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ANALYST_ASSIGNED_IN_APP','Analyst assigned to an application (in_app)','licensing','application.analyst_assigned','in_app','Analyst assignment: {{application_number}}','You have been assigned as analyst for application {{application_number}} ({{applicant_name}}).','35fdfaf831f4c70838bb9cde9e126784'),
('4b572808-e06a-48d8-a162-6ac6442d9659','db388263-a7c1-4193-a0ff-0c09f66f2bbd',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_COMPLETED_IN_APP','A conduct action was completed (in_app)','conduct_action_completed','conduct_action_completed','in_app','Action completed: {{title}}','Action {{title}} completed. Outcome: {{outcome}}.','52c14ead2a0e6a9f5e1a633f12c2d7d3'),
('4bb217a1-d589-4761-a1bc-0de90990e5e7','5befb95e-6f30-4565-9d25-77a96662e47a',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_CASE_CLOSED_IN_APP','Fired when an enforcement case is closed. (in_app)','enforcement','enforcement.case_closed','in_app','Enforcement case closed | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been closed. Please sign in to review the record and any continuing obligation.','44cdbf8e51f16edfabdb64befbb74b94'),
('4bc726d1-4a43-40c6-9f3d-02ffe38b42ad','48fdeb6d-aaa8-4c17-8731-7511b6cdc4df',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_FILED_IN_APP_48fdeb','Complaint Filed','complaint','complaint.filed','in_app','Complaint {{complaint_number}} received','Your complaint "{{subject}}" was received. SLA due {{sla_due_at}}.','99b8b92d085e802bf265ab8ab316244e'),
('4bd2358c-7779-46a2-a40d-713e3910696e','ab6a4720-deb0-4cb5-af28-837bf6451e0a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_COMPLAINT_CREATED_IN_APP','A new complaint was created (in_app)','conduct_complaint_created','conduct_complaint_created','in_app','New complaint: {{subject}}','Complaint {{complaint_number}} created for {{entity_name}}.','45a60e54b8a03d04c6735101e251026c'),
('4bebbc1a-687a-4fa2-a652-c0220e0143ae','3d61c92d-170a-4bda-95e0-d58edb918939',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SMTP_FAILURE_THRESHOLD_IN_APP','Email delivery failure threshold breached (in_app)','system','system_health.smtp_failure_threshold','in_app','Email delivery failures: {{failure_count}} in {{window_label}}','{{failure_count}} email deliveries failed in the last {{window_label}}. Latest error: {{error_message}}.','1a50799b70e9bacff42fae3dfa30b9fd'),
('4c12b179-941e-4957-aa59-47e63cf79558','d509186d-f97f-4de4-a8ea-e8798d87fc1f',2,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_STATUS_CHANGED_IN_APP_d50918','License Status Changed','license','license.status_changed','in_app','Licence status updated | {{license_number}}','The status of licence {{license_number}} has changed from {{old_status}} to {{new_status}}. Please sign in to review the formal communication and any action required.','97276f64334ce4b359fcd7e27b0386d7'),
('4c1cf0a6-ae7a-4da9-8f65-ab4ff1caa620','3beb607c-90a7-430a-bcf3-8534500636fd',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_PQ_INVITATION_IN_APP','Personal questionnaire invitation issued (in_app)','fit_and_proper','fp.pq_invitation','in_app','Personal questionnaire required: {{individual_name}}','A personal questionnaire has been issued for {{individual_name}} in relation to {{source_reference}}. Please complete it by {{due_date}}.','cdabde7c77cc97ec3a97354448c3e2e9'),
('4c3a7772-ebf1-4b17-a665-eaf35c01a273','c41f0814-0455-45f6-a2c8-ab2faac69466',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ESCALATED_EMAIL_c41f08','Application Escalated (Email)','application','application.escalated','email','Application {{application_number}} escalated to senior reviewer','Dear {{applicant_name}},

Your application {{application_number}} has been escalated to a senior reviewer at step "{{step_name}}" by {{actor_name}}.

Remarks: {{comments}}

You will be notified of the next update.

Portal: {{portal_url}}','8c597f99bf18c2ed2c4df4fa4883956b'),
('4c54f64c-f352-44e4-8e71-3fee47733a55','9935e17f-1792-49ec-b3bc-9e81120d0646',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_EMAIL','conduct_investigation.monitoring_review_due (email)','conduct_investigation','conduct_investigation.monitoring_review_due','email','Monitoring review due | {{investigation_code}}','We are writing in connection with the monitoring arrangements in place under investigation reference {{investigation_code}}.

A scheduled monitoring review falls due on {{due_date}}.

Focus areas
{{focus_areas}}

Action required
Please sign in to the Regulatory Portal and provide the information and evidence required for the review in respect of each focus area stated above.

Deadline
The information is required by {{due_date}}. If you are unable to provide it by that date, please advise the Authority through the portal, stating the reason.

What happens next
The Authority will consider the information provided and will advise you of any matter arising or of any change to the monitoring arrangements.

Regards,
{{app_name}}','ce1ff69e807ffeec4673262c5aaff88c'),
('4c7ccca8-55e9-4aee-a771-9ced854f8bb3','6ccda032-4ef9-4d0c-82ce-1cfefe06ea40',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_REJECTED_IN_APP_6ccda0','Return Rejected','return','return.rejected','in_app','Return not accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has not been accepted. Please sign in to review the reasons recorded and to file a corrected return.','a1a35d7184e1d48d8f5d2bec55e61363'),
('4dadb2b9-725f-493b-a507-213b355b0048','06b45bc2-6f1e-404c-938e-1645117e3316',2,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_STATUS_CHANGED_EMAIL_06b45b','License Status Changed (Email)','license','license.status_changed','email','Regulatory decision concerning licence {{license_number}}','We are writing regarding licence number {{license_number}}.

A regulatory decision concerning the licence has been issued and recorded by the Authority. The status of the licence has changed from {{old_status}} to {{new_status}}.

{{#comments}}Remarks recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal communication in full, together with any requirement, condition or timeframe applying to you as a result of the decision.

What happens next
The obligations arising from the decision, and any right of review or appeal available under the governing legislation, are set out in the formal communication. Please quote licence number {{license_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','923c2543d11e9b99812fdcddfdc2b395'),
('4dbd5131-2039-448a-a04c-6559445b2e56','27a0238b-62e6-4b24-823d-f07e59e0018a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_AWAITING_RESPONSE_IN_APP','A thread is awaiting a response (in_app)','communications','correspondence.awaiting_response','in_app','Awaiting response — {{reference}}','{{subject}} is awaiting a response','f2fdde79c89cc5e77d97f36c4a1a0a11'),
('4dccb9fa-2561-4c78-8212-a83bee53f061','4fc1843a-e67b-4ff6-ad23-a692a2abd425',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ACTION_OVERDUE_IN_APP','A prudential remediation action is overdue. (in_app)','prudential_action_overdue','prudential_action_overdue','in_app','Action overdue: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} is overdue.','3e0638cc3f6157166444f6de45ad3851'),
('4dcf69d9-6c75-49af-849d-61bb873014e2','6d9cbb84-d11d-4e2e-8b64-cc9521d18824',1,'medium','["return_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_IN_APP_6d9cbb','Return Changes Requested','compliance','compliance.return_rejected_or_changes_requested','in_app','Changes requested on {{return_name}}','Changes were requested on your return {{return_name}}. Remarks: {{comments}}','c9e177003df72e5033ea39a434e21d31'),
('4df8dab6-0912-47e1-accd-fb8c8930faa7','c5e7b5b0-7400-4128-a61c-9ab1b87edcb5',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_VARIED_EMAIL','Licence variation approved (email)','licensing','license.varied','email','Licence variation recorded | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has recorded a variation to the licence. The variation takes effect as recorded in the licence record.

Summary of the variation
{{variation_summary}}

Action required
Please sign in to the Regulatory Portal to review the amended licence particulars, the formal communication and any conditions arising from the variation.

What happens next
The licence, as varied, continues in force subject to its conditions. Please ensure that your operations, records and reporting reflect the variation, and contact the Authority if any aspect requires clarification.

Regards,
{{app_name}}','34114bef0fea06049cbbec1fe6109a39'),
('4e4c31cd-67b0-4b67-b249-e4a92a1b8946','da58bad0-16ad-4a75-98d4-f0ef40553170',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_CASE_WITHDRAWN_EMAIL','Fired when an enforcement case is withdrawn. (email)','enforcement','enforcement.case_withdrawn','email','Enforcement case {{enforcement_case_number}} withdrawn','Enforcement case {{enforcement_case_number}} has been withdrawn.

Reason:
{{note}}','41698e1a7a4974596c2c194f9d847d70'),
('4f13b4ea-cfe0-477a-93b3-0968c10b0ebc','f80de2cb-05ff-4b2b-ae9f-0746162ec8a5',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_COMMENT_ADDED_IN_APP','Notify the opposite party when a new return comment is added. (in_app)','return','return.comment_added','in_app','Remark recorded | {{return_unique_id}}','{{actor_name}} recorded a remark on return {{return_name}} ({{return_unique_id}}). Please sign in to review it.','0a97c46c7f78ebe6d567f02306d17f39'),
('4f4557b2-d7f6-4704-ad15-8694dff756b0','4438a584-a52c-406c-8390-5f34d6fc9e1e',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_OWNERSHIP_ASSIGNED_EMAIL','Escalation ownership taken or assigned (email)','system','escalation.ownership_assigned','email','Escalation {{escalation_ref}} assigned to you','You now own escalation {{escalation_ref}} ({{escalation_type}}). Resolution due {{resolution_deadline}}.','21524ccb2efdcfcdcbf85664e016ed11'),
('4f528112-5ce2-41a2-a3ef-1fcea3babebe','08994b56-fd4f-4900-8e31-bbba1f9a842c',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_SLA_NEAR_BREACH_IN_APP','A thread response deadline is approaching (in_app)','communications','correspondence.sla_near_breach','in_app','Response deadline approaching — {{reference}}','{{subject}} is due by {{due_at}}','5bbd3b4e2a3f3930411e9ecd13090814'),
('4f9201d3-59ff-43a8-a852-0c27e0b77875','4db95e45-a130-4245-8c77-93e4d1ecc5f3',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RETURNED_FOR_CORRECTION_EMAIL_4db95e','Application Returned for Correction (Email)','application','application.returned_for_correction','email','Action required: Application {{application_number}} returned for correction','Dear {{applicant_name}},

Your application {{application_number}} has been returned for correction by {{actor_name}} at step "{{step_name}}".

Reviewer remarks:
{{comments}}

Please log in, update the requested details, and resubmit.

Portal: {{portal_url}}','3b8ea0cd420d7bba6fb5f8fc94309d03'),
('4f96540a-e615-4066-8ccc-9344bf0b01bc','3fe6b842-70ed-4cd8-8235-1adafb55983f',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_FINAL_APPROVED_EMAIL','Triggered when a registration is finally approved (email)','registration','registration.final_approved','email','Your registration {{registration_reference}} has been approved','Congratulations {{applicant_name}},\n\nYour registration {{registration_reference}} has been approved.\nYou can now access the portal at {{portal_url}}.','f118cfb772928fdde338db5493ed2df0'),
('4fd7c6b5-bfe7-40f6-a8ec-c6dba1676d7c','672fcf39-bc39-40f1-9df9-06bf5a14112d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ESCALATED_IN_APP_672fcf','Application Escalated','application','application.escalated','in_app','Application {{application_number}} escalated','Application {{application_number}} was escalated at step {{step_name}}.','f12b281d33948e6a281de362327586a8'),
('5010b5cd-f03e-42e5-89f6-c41527726c73','8f1ca7d6-eaa6-46dd-8f2f-eebbb651b7cb',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_SUBMITTED_EMAIL','Prudential assessment submitted for review. (email)','prudential_assessment_submitted','prudential_assessment_submitted','email','[Prudential] Assessment submitted for {{entity_name}}','Prudential assessment for {{entity_name}} was submitted for review. Rationale: {{rationale}}','0733f0e6adf905c91d02c7ad6be99f05'),
('508f94e9-7d34-47ab-b2ac-1b77f2b1e84d','c646dc60-da15-4a45-b3de-fba873dde323',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RESUBMISSION_REQUESTED_EMAIL_c646dc','Registration Resubmission Requested (Email)','registration','registration.resubmission_requested','email','Resubmission required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

Following review, the request cannot be determined in its current form and a resubmission is required.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, revise the registration request to address each matter identified{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}, and resubmit it with any further documents required.

What happens next
The Authority will resume its review once a complete resubmission has been received.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','de1b648ce09a6c37465a8f5a5460ee7d'),
('509e41c3-241e-4ba0-b608-d432c3fcf14f','45e9b555-eaeb-47d6-b081-6efc8e38c1b9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_COMPLETED_IN_APP','Triggered when a registration workflow completes (in_app)','registration','registration.workflow_completed','in_app','Registration workflow completed: {{registration_reference}}','Workflow {{workflow_name}} (v{{workflow_version}}) completed for registration {{registration_reference}} with status {{status}}.','3047dc04d04d055430428b4e24371766'),
('50b78a7d-d576-4f7d-a6a9-3d91a1c153a9','8fc74bd5-3ae4-4355-ba6a-f4553cb29a0e',1,'high','[]',NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-23T13:55:44.145854+00:00','COMPLAINT_RFI_DUE_REMINDER_IN_APP','complaint.rfi_due_reminder (in_app)','complaint','complaint.rfi_due_reminder','in_app','Information request due soon: {{complaint_number}}','The information request on complaint {{complaint_number}} is due on {{due_at}}. {{outstanding_count}} question(s) remain outstanding.',NULL),
('50d8af44-ebf2-4e2a-920f-022e3dbb3ef2','d771a2b8-8355-4b67-b6a4-0baf5ca2b34c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_CREATED_EMAIL','conduct_action_created (email)','conduct_action_created','conduct_action_created','email','[Market Conduct] Supervisory action issued — {{title}}','Hello,

A new supervisory action has been issued.

Action: {{title}}
Type: {{action_type}}
Due date: {{due_date}}

Rationale:
{{rationale}}

Description:
{{description}}

Open the ledger: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','e143e74d8f7d7c24bfe3fe4c247b6eae'),
('5140858c-2bfa-416f-81a5-a826956e0133','a406b190-7b52-447a-9bff-944765c950a5',3,'low','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_RESOLVED_IN_APP','Fired when a complaint is marked resolved. (in_app)','complaint','complaint.resolved','in_app','Complaint resolved | {{complaint_number}}','Complaint {{complaint_number}} has been resolved. Please sign in to review the outcome recorded by the Authority.','d0b6632f7d66f49d79345591829dddeb'),
('5197c7fa-b92c-4b63-a183-4933f4b97573','6051b4d6-5c69-41b0-8490-ec82d30fec2d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_RESOLVED_IN_APP','Escalation resolved with narrative (in_app)','system','escalation.resolved','in_app','Escalation resolved: {{escalation_ref}}','Escalation {{escalation_ref}} was resolved by {{actor_name}}. {{resolution_narrative}}','40a2a77e942d5672cf72898df4469763'),
('5333bfc0-dcd4-4993-9be8-288a9b6c607a','5b206710-57e4-4f83-910a-b68f98915f14',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_FINDING_ASSIGNED_IN_APP','A Fit & Proper screening finding was assigned for manual review. (in_app)','fp_finding_assigned','fp_finding_assigned','in_app','F&P finding assigned to you','A screening finding was assigned to you for manual review.','1683e776a9eb434dc50c869a0a3fc7b4'),
('539cf7bd-5633-4c8a-92d7-bae507e244be','8d82e06f-d2d2-481a-a048-faaaa38eddcb',3,'medium','["return_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_REVIEWED_IN_APP_8d82e0','Return Reviewed','compliance','compliance.return_reviewed','in_app','Return reviewed | {{return_name}}','The Authority has completed its review of the return {{return_name}}. Please sign in to review the outcome and any remarks recorded.','ba52ad9bd96dae190ffc3fe6a4fc7226'),
('541e657d-4864-42c0-848f-6dfda51d602b','94ebb0b9-9bf3-45fb-981d-d1dc69a0718c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_APPROVED_EMAIL_94ebb0','Return Fully Approved (Email)','return','return.approved','email','Return accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The Authority has completed its review and the return has been accepted{{#approved_at}} with effect from {{approved_at}}{{/approved_at}}.

{{#action_comments}}Remarks recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
No further action is required from you in respect of this reporting period. Please retain this confirmation for your records.

What happens next
The accepted return forms part of the Authority''s supervisory record for {{entity_name}}. Subsequent reporting obligations continue to apply in accordance with your reporting calendar.

Regards,
{{app_name}}','3ded96f39ac8dc3974538aeec2456700'),
('5421698f-d62c-44dd-8aa5-bf34b4bc3507','1554f820-f947-4727-a439-66d3a79c6908',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','USER_ROLE_CHANGED_EMAIL','Internal user role assignment changed (email)','administration','user.role_changed','email','Role change: {{target_user_name}}','Roles for {{target_user_name}} were changed ({{change_summary}}) by {{actor_name}}.','5009f9086fac6ecb6b85180abed851d3'),
('544fb3d1-ff74-4956-a492-4c58e045adb8','c5e7b5b0-7400-4128-a61c-9ab1b87edcb5',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_VARIED_EMAIL','Licence variation approved (email)','licensing','license.varied','email','Licence varied: {{license_number}}','Licence {{license_number}} has been varied. {{variation_summary}}','25c6976190a16ccf49e8e590099349bc'),
('549b8f54-e77d-4dbb-ba47-cb78202b4a3d','a32f4b0e-a014-40b1-9be0-ca5b53f31559',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_EMAIL_a32f4b','Regulator Comment / Query (Email)','regulator','regulator.comment_added_or_query_raised','email','New comment on application {{application_number}}','A regulator added a comment on your application {{application_number}}: {{comments}}','93e0db3a10fa8b40a05fc45478a84eaa'),
('54fc9e2b-1abc-4df4-809f-97291e0b7f33','8ee138b5-41aa-4bdd-b452-acfc3377404c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_RAISED_IN_APP','A reviewer requested more information on an application. (in_app)','application','application.rfi_raised','in_app','Information required | {{application_number}}','Additional information is required to continue the assessment of application {{application_number}}.{{#item_count}} Items outstanding: {{item_count}}.{{/item_count}}{{#due_at}} Please respond by {{due_at}}.{{/due_at}}','ef873caa51fd87822ebbd98fd948b3ef'),
('55012274-700f-42a0-8c85-e4e8b7bfd4fb','ec651aa9-99ee-446e-b11a-bf92db5362d9',2,'medium','["return_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_EMAIL_ec651a','Return Changes Requested (Email)','compliance','compliance.return_rejected_or_changes_requested','email','Correction required | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

Following review, the return cannot be accepted in its current form and corrections are required before it can be processed further.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, ensure that the reported figures are reconciled and resubmit the return with any supporting documents required.

What happens next
The Authority will resume its review once the corrected return has been received. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','9990cc40c6a5f90a94414da02960f79a'),
('55745032-a759-40e1-96d6-242c96e27ae7','f07e0536-fa25-47ad-83d6-62c83c66c731',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_IN_APP_f07e05','Regulator Comment / Query','regulator','regulator.comment_added_or_query_raised','in_app','Query raised | {{application_number}}','The Authority has raised a query on application {{application_number}}. Please sign in to the Regulatory Portal to review and respond.','878015a7b23495b9dc4df1e196fde307'),
('55c36fef-3a47-4bd8-b717-503383f98d3e','3d8eac18-ba55-4db0-a44a-492b8cc90166',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_NEAR_DUE_IN_APP','RFI response is due within 48 hours. (in_app)','application','application.rfi_near_due','in_app','Information request due shortly | {{application_number}}','The information request on application {{application_number}} is due by {{due_date}}. Please submit your response through the Regulatory Portal.','7cc77e74ac38edf014274a5e5a740b70'),
('5604994a-fabc-4d62-972d-74b60f3fb442','10d7adb9-49b1-4f59-b237-0d1e2d5938f8',1,'medium','["workflow_name","step_name","entity_name","sla_hours","overdue_hours","escalation_role","app_url"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_BREACH_EMAIL_10d7ad','SLA Breached (Email)','sla','sla.breach','email','SLA breached: {{step_name}} for {{entity_name}}','Hello,

The approval step "{{step_name}}" in workflow "{{workflow_name}}" has breached its {{sla_hours}}-hour SLA.

Entity: {{entity_name}}
Overdue by: {{overdue_hours}} hours
Escalation recipient: {{escalation_role}}

Please take action immediately: {{app_url}}

This is an automated SLA breach notification.','dd014149ccd3a6f27bcef5852d76e7c2'),
('56b0ba12-dc1b-461f-8f7e-1f788887000a','387938f6-c612-4d4b-ba0c-43d793838098',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RESUBMITTED_IN_APP','Triggered when a registration is resubmitted (in_app)','registration','registration.resubmitted','in_app','Registration {{registration_reference}} resubmitted','Registration {{registration_reference}} was resubmitted by {{applicant_name}}.','a66ca7de33a3f88504b1a27eb9485b8c'),
('56c141cf-607f-4ce9-916c-5f047a8d442e','76acf213-1e74-4132-91a0-f49cd7bc610f',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_DECISION_DISPATCHED_EMAIL','Decision dispatched to applicant (email)','licensing','application.decision_dispatched','email','Decision issued: {{application_number}}','The decision for application {{application_number}} has been issued. Outcome: {{outcome}}.','f46bd8b0b6891bca9ea6e32f42c76234'),
('572f9c04-7a99-4eb6-817e-13e5ad46d726','1aee58cf-d38c-48de-b7b2-962a029ce13c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUBMITTED_EMAIL','Notify reviewers and admins when a return is submitted for review. (email)','return','return.submitted','email','Return Submitted for Review - {{return_unique_id}}','Return ID: {{return_unique_id}}\nReturn: {{return_name}}\nPeriod: {{return_period}} {{return_year}}\nEntity: {{entity_name}}\nSubmitted by: {{submitted_by_name}} ({{submitted_by_email}})\nStatus: {{new_status}}','6e08b33e250903f4a7d764335ad4fb2b'),
('574e1e15-ffb0-4dca-91c4-ec861a8c81c8','263d19e7-2ac3-43c5-b697-6abc0434994c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RESUBMISSION_REQUESTED_IN_APP_263d19','Registration Resubmission Requested','registration','registration.resubmission_requested','in_app','Resubmission required | {{registration_reference}}','Registration {{registration_reference}} requires resubmission. Please review the matters raised and resubmit through the portal.','cb9d57177a68f70e644ae404e92ed877'),
('57d09505-28d0-4935-8782-c88099f8425b','2931afbe-45bd-4318-b1bd-21ad24f6e996',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_VARIED_IN_APP','Licence variation approved (in_app)','licensing','license.varied','in_app','Licence varied | {{license_number}}','A variation has been recorded on licence {{license_number}}. Please sign in to review the amended licence particulars.','9ffa7f8a249710c42f62a9c1ad5df803'),
('57d23f8e-9602-4de1-baa1-7cb1596f0fec','66d1a9c7-06b5-4893-8232-5a2342b60490',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_RESPONSE_RECEIVED_IN_APP','Fired when a licensee response is recorded on an enforcement case. (in_app)','enforcement','enforcement.response_received','in_app','Response recorded — Case {{enforcement_case_number}}','A licensee response has been recorded on enforcement case {{enforcement_case_number}}.','113672989ad995c0d0361812bdf028ba'),
('57d5f441-76a4-4917-aa9e-5b9a8130c528','04211184-52a8-4d21-bd01-3bc2567107f6',2,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RECEIVED_IN_APP_042111','Registration Received (Applicant)','registration','registration.received','in_app','Registration received | {{registration_reference}}','Your registration request {{registration_reference}} has been received and is awaiting review. No action is required at this time.','490916ada63b50e1b828a0272de94313'),
('581a8d7c-1dde-409e-83a5-91c5a7f3630b','37c57fa6-3e05-4778-9303-ce3c7514cc9d',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SUBMITTED_APPLICANT_EMAIL','Confirmation email to the applicant after successful application submission. (email)','application','application.submitted.applicant','email','Application received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm receipt of the application submitted on behalf of {{company_name}} for authorisation as {{license_type}}. The application was submitted on {{submitted_at}} and has been recorded under reference {{application_number}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}

The application will first be reviewed for completeness against the applicable licensing requirements. If any document or particular is outstanding, the Authority will issue a formal information request through the Regulatory Portal.

No action is required from you at this time. Please quote {{application_number}} in any communication with the Authority concerning this matter.

What happens next
Following the completeness review, the application will be allocated for assessment. You will be notified of any further requirements, and of the determination, through the Regulatory Portal and by email.

Regards,
{{app_name}}','281e56754f01515725f3459b260abff5'),
('583cfdca-b6c7-4be0-856d-536d0b75805f','063fbf24-0021-4f10-bbed-34e1fc962d8a',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a compliance return without changing workflow state. (in_app)','return','return.comment_saved','in_app','Remark recorded | {{return_reference}}','{{reviewer_name}} recorded a remark on return {{return_reference}}. Please sign in to review it.','e8b14e394fbd5c67bfe85c73b175b359'),
('58bce003-668e-46ea-bf4e-f481c06dee7e','1a493177-f3ae-4521-b048-7d70d0269d49',3,'medium','["full_name","email","entity_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_SECONDARY_USER_CREATED_EMAIL_1a4931','Secondary User Created (Email)','entity','entity.secondary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

Your access permits you to work on regulatory filings and correspondence for the entity in accordance with the permissions assigned to you by the entity''s primary user.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

If you were not expecting this notification, please contact the Authority or the primary user of your organisation without delay.

Regards,
{{app_name}}','e7018772a3cd5cc6b809c3adfb7f5a6d'),
('5937f68a-ab88-45ff-a296-c0bf76aa76ca','559dcb28-95ea-4087-ab0c-d16ad0485073',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_OVERDUE_EMAIL','Return overdue (email)','return','return.overdue','email','Overdue regulatory return | {{return_name}}','We are writing regarding the regulatory reporting obligations of {{entity_name}}.

Our records indicate that the return {{return_name}} for the reporting period {{return_period}} {{return_year}} has not been received by the applicable due date of {{due_date}}.

Action required
Please sign in to the Regulatory Portal and file the outstanding return without further delay. If the return has already been filed, or if there is a reason for the delay, please advise the Authority through the portal so that the position can be reconciled.

What happens next
The return will be reviewed on receipt. Continued failure to file may attract the consequences provided for under the applicable reporting requirements, including late filing charges or supervisory follow-up.

Regards,
{{app_name}}','154f2477c960a185dc6d051c7467ab88'),
('59d5ab8e-3ff1-4bdb-99a6-b753d286981c','9935e17f-1792-49ec-b3bc-9e81120d0646',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_EMAIL','conduct_investigation.monitoring_review_due (email)','conduct_investigation','conduct_investigation.monitoring_review_due','email','Monitoring review due | {{investigation_code}}','We are writing in connection with the monitoring arrangements in place under investigation reference {{investigation_code}}.

A scheduled monitoring review falls due on {{due_date}}.

Focus areas
{{focus_areas}}

Action required
Please sign in to the Regulatory Portal and provide the information and evidence required for the review in respect of each focus area stated above.

Deadline
The information is required by {{due_date}}. If you are unable to provide it by that date, please advise the Authority through the portal, stating the reason.

What happens next
The Authority will consider the information provided and will advise you of any matter arising or of any change to the monitoring arrangements.

Regards,
{{app_name}}','ce1ff69e807ffeec4673262c5aaff88c'),
('59e6a874-0d61-44fc-991e-5f9cc2eefef3','32028b42-72e5-4e92-a3c7-b4f0e870a7f5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_INTERNAL_PARTICIPANT_ADDED_IN_APP','An internal colleague was added to a thread (in_app)','communications','correspondence.internal_participant_added','in_app','You were added to a communication thread','{{actor}} added you to {{reference}} — {{subject}}','a4f1b590271f8350733b498d0228f35c'),
('5ad98adc-faec-47d3-b0e9-e578b8a5df7b','d5d0e893-582e-48df-b63b-0d78452e90f4',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ASSIGNED_IN_APP_d5d0e8','Complaint Assigned','complaint','complaint.assigned','in_app','Complaint {{complaint_number}} assigned','Complaint "{{subject}}" assigned to you. SLA due {{sla_due_at}}.','2eec97324650ab909f12dcaa6bb518a9'),
('5b2d975e-9d97-46c4-b899-b9a750b5c321','bfe2c4ef-6ae1-40a2-9c3f-4659b1f4e822',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_STARTED_IN_APP','Triggered when a registration workflow starts (in_app)','registration','registration.workflow_started','in_app','Registration {{registration_reference}} workflow started','Workflow {{workflow_name}} (v{{workflow_version}}) started for registration {{registration_reference}}.','dfe6cfdc80d5e7688744b6df75f57a6b'),
('5b3c0976-c337-47b8-9f78-5e8a5be01d50','aea72b91-1468-4ba7-a220-e5c7aaf6fc93',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_VALIDATION_FAILED_EMAIL','Return validation failed (email)','return','return.validation_failed','email','Validation issues identified on your return','We are writing regarding a regulatory return submitted through the Regulatory Portal.

Automated validation of the return identified {{error_count}} issue(s) that require attention before the return can be processed further.

Action required
Please sign in to the Regulatory Portal, open the return and review the validation messages recorded against the affected entries. Please correct the entries concerned, confirm that the reported figures reconcile, and resubmit the return.

What happens next
Once the corrected return is submitted, validation will run again and the return will proceed to review where no further issues are identified.

Regards,
{{app_name}}','b776dc7c3dc6e2ba67b09a0e46f5c899'),
('5beb045d-d6fa-4561-a6d6-fa3d98731497','0ab7d4f3-1b90-46a2-980e-ba931b20f103',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_EMAIL','Application escalated to supervisor (email)','licensing','application.escalated_to_supervisor','email','Escalation: {{application_number}}','Application {{application_number}} has been escalated to supervisory review. Reason: {{reason}}.','f68ae9a8295295a5e76ce5249a65f4dc'),
('5c1bb738-caf0-403e-9ae5-cb36bf732cfb','6341d290-7a83-427a-8234-fcb38f4a5291',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_EMAIL','A regulator message was sent on a communication thread (email)','communications','correspondence.external_message_sent','email','Correspondence issued | {{reference}}','We are writing to advise that the Authority has issued a communication to you under reference {{reference}}.

Subject: {{subject}}

For reasons of confidentiality, the content of the communication is available securely in the Regulatory Portal rather than in this email.

Action required
Please sign in to the Regulatory Portal and open the correspondence thread bearing reference {{reference}} to read the communication in full and to note any action or deadline stated in it.

What happens next
Where a response is required, it should be submitted through the same correspondence thread so that the Authority''s records remain complete.

Regards,
{{app_name}}','0f82de8649d8e8297c35188ed5b651fd'),
('5c4b6cb4-0092-467b-a9c2-cda3c3396ff0','623bcb6e-700f-430e-9016-781e2ad9eba1',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_COMPLAINT_TRIAGED_IN_APP','A complaint completed triage (in_app)','conduct_complaint_triaged','conduct_complaint_triaged','in_app','Complaint triaged: {{complaint_number}}','Complaint {{complaint_number}} triaged with severity {{severity}}.','70deec3f8050faa1e9531f2bfaf5eaf0'),
('5c5eed51-75a1-4e7b-8013-da677e8b0b32','5d67ec95-76f0-4aa1-85d5-e24218eaad5d',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_SEND_BACK_EMAIL_5d67ec','Registration Sent Back (Email)','registration','registration.send_back','email','Registration returned for further action | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}, which has been returned at the {{step_name}} stage{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}.

{{#reviewer_comments}}Remarks recorded
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal to review the remarks recorded and to take the action indicated.

What happens next
The review of the registration request will continue once the matters identified have been addressed.

Regards,
{{app_name}}','d4e199f77b6329b37a0b393cc78a0583'),
('5c96496a-a345-4542-934f-4d7f9247734a','d9a98c3c-5ce7-42e0-afcc-b46b34ae2000',1,'medium','["registration_reference","reviewer_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_COMMENT_SAVED_EMAIL_d9a98c','Registration Comment Saved (Email)','registration','registration.comment_saved','email','Comment added on registration {{registration_reference}}','{{reviewer_name}} added a comment on registration {{registration_reference}}:

{{comments}}

No action is required — this notification is informational.','67eeee86e3111eb2b19ede26cde5ee98'),
('5cda80b6-601b-49a7-ae11-55842c04882f','3bc49f80-ace9-43df-9c51-7c73ad18ae4a',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_BREACH_CRITICAL_EMAIL','Prudential breach (email)','return','return.breach_critical','email','Supervisory attention: reported indicator outside threshold','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, which is outside the applicable threshold of {{threshold_value}}. The matter has been recorded for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded, confirm the accuracy of the reported figures and record any explanation available to you.

What happens next
The Authority will consider the matter and may issue a formal information request, a supervisory communication or a remediation requirement. Detailed supervisory analysis is not reproduced in this email and, where applicable, is made available securely in the portal.

Regards,
{{app_name}}','824a4cca5ec50857eb1fa9e1e96cc0da'),
('5e538589-a6fc-4274-a466-62c7d2e87c99','0a353def-f5aa-4e20-98ec-35a18f57dcb1',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_PQ_INVITATION_EMAIL','Personal questionnaire invitation issued (email)','fit_and_proper','fp.pq_invitation','email','Fit and proper questionnaire required | {{source_reference}}','We are writing in connection with the fit and proper assessment of {{individual_name}}, undertaken by the Authority in relation to reference {{source_reference}}.

To enable the assessment to proceed, a personal questionnaire and the accompanying declarations are required.

Action required
Please sign in to the Regulatory Portal, complete each section of the fit and proper questionnaire and upload the supporting documents requested. The information provided must be complete and accurate, and any matter that may be relevant to the assessment should be disclosed.

Deadline
Please submit the completed questionnaire by {{due_date}}. If you are unable to meet that date, please advise the Authority through the portal, stating the reason.

What happens next
Once the questionnaire and supporting documents are received, the Authority will carry out its assessment and will contact you if any clarification is required. The determination will be communicated to you in due course.

Regards,
{{app_name}}','9cbc71a4e739c47f8885806f1763cb90'),
('5e54482e-43a7-4f42-aa6c-7a38659e4701','48243db2-5f19-4d83-b37a-8b7720089337',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was submitted successfully. (in_app)','return','return.submitted.confirmation','in_app','Return submitted successfully: {{return_unique_id}}','Your return {{return_unique_id}} for {{return_name}} has been submitted successfully and is now under review.','0c852773987a1baa8ebea9301623cd41'),
('5e5e60cd-953c-470b-9b08-83fc806765b8','fab404e6-8c08-4bc1-9323-d9177b3995c9',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_DECISION_DISPATCHED_IN_APP','Decision dispatched to applicant (in_app)','licensing','application.decision_dispatched','in_app','Decision issued: {{application_number}}','The decision for application {{application_number}} has been issued. Outcome: {{outcome}}.','f46bd8b0b6891bca9ea6e32f42c76234'),
('5f555b24-0745-4e5a-a73c-76e6a7bfd0ab','3d8eac18-ba55-4db0-a44a-492b8cc90166',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_NEAR_DUE_IN_APP','RFI response is due within 48 hours. (in_app)','application','application.rfi_near_due','in_app','RFI response due soon','Your response to the RFI on application {{application_number}} is due on {{due_date}}.','9a415475b39dfd492febc98158061591'),
('6085ce92-c865-4510-803d-ebb171a139ad','58e66735-4115-46b1-8b19-d72c0abd4cc4',2,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RECEIVED_EMAIL_58e667','Registration Received (Applicant Email)','registration','registration.received','email','Registration received | {{registration_reference}}','Dear {{applicant_name}},

We are writing to confirm that your registration request has been received by the Authority and recorded under reference {{registration_reference}}.

Your request will be reviewed to confirm that the particulars and supporting documents provided are complete and consistent with the Authority''s requirements. Should anything further be required, we will contact you with a formal request.

No action is required from you at this time. Please quote {{registration_reference}} in any communication with the Authority concerning this request.

What happens next
Once the review is concluded you will be notified of the outcome, or of any further information required, by email and through the portal.

Regards,
{{app_name}}','e4f97b6617c7088ceee11dd2b93bdcc0'),
('60c7c9ab-65b7-4371-8e8c-c3af282cdc0e','61e7a82f-b6b7-4ab7-9674-44de732d4f8b',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_REJECTED_EMAIL_61e7a8','Application Rejected (Email)','application','application.rejected','email','Determination issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application. Following that assessment, the application has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal determination and any accompanying documentation in full.

What happens next
Where the governing legislation provides a right of review or appeal, the formal determination sets out how and within what period such a request may be made. A fresh application may also be submitted where the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','2f72e7e9df156482554c1d1f7f88271f'),
('60e2ffa3-0a2e-491e-a2cf-bc0707ba3ece','61e7a82f-b6b7-4ab7-9674-44de732d4f8b',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_REJECTED_EMAIL_61e7a8','Application Rejected (Email)','application','application.rejected','email','Application Rejected: {{application_number}}','Your application ({{application_number}}) has been rejected. Remarks: {{comments}}','0e75f9fd9edbfb73493b530a3c463094'),
('60e75f42-d08a-449c-b9de-9371c6568d07','41bb6a31-af12-4643-bcb2-52ba81e37f69',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_CASE_CLOSED_EMAIL','Fired when an enforcement case is closed. (email)','enforcement','enforcement.case_closed','email','Enforcement case {{enforcement_case_number}} closed','Enforcement case {{enforcement_case_number}} has been closed.

Closing note:
{{note}}','c6fc814b7a9c7ed1369641a25bf590cf'),
('612a51ee-cffb-461d-ab0b-7c7229487a20','8474400d-f277-4565-8d13-95c8d0aa9a68',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_INVESTIGATION_STARTED_IN_APP','Fired when a complaint enters investigation. (in_app)','complaint','complaint.investigation_started','in_app','Complaint under investigation | {{complaint_number}}','Complaint {{complaint_number}} is now under investigation by the Authority. No action is required from you at this time.','9d9f4df1cb659647c7af40d276ebd633'),
('6166827e-0f8b-4160-9645-2a6fa2e7422d','1138d3d7-6138-40cd-9b1d-fdf479e2c98e',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_DETERMINATION_DISPATCHED_IN_APP','Determination dispatched to the individual/entity (in_app)','fit_and_proper','fp.determination_dispatched','in_app','Fit and proper determination issued | {{individual_name}}','The Authority has issued its fit and proper determination in respect of {{individual_name}}. Outcome: {{outcome}}. Please sign in to review the formal communication securely.','35be83e5b0bde0b508907b7e932d5fb9'),
('61c5eed3-aad4-434c-b51b-8c8eda6d149b','af697367-1095-4adc-b554-ac61a4b2809b',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_DETERMINATION_DISPATCHED_EMAIL','Determination dispatched to the individual/entity (email)','fit_and_proper','fp.determination_dispatched','email','Determination issued: {{individual_name}}','The fit and proper determination for {{individual_name}} has been issued. Outcome: {{outcome}}.','3ab19f3b761bc91d1ff70faa8f8e2eb8'),
('6215464b-a1a5-4754-b291-9d568636bf9a','b2e4f4d0-c8d6-4090-8373-a072ef32edc7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was resubmitted successfully. (email)','return','return.resubmitted.confirmation','email','Return Resubmitted Successfully - {{return_unique_id}}','Hello {{actor_name}},\n\nYour return {{return_unique_id}} for {{return_name}} has been resubmitted successfully.\nPrevious status: {{previous_status}}\nNew status: {{new_status}}\nResubmitted at: {{resubmitted_at}}','a064e3ed9fd3ba72fb860e7bbab3da38'),
('621c9157-b727-4bc6-bfbe-48e932489956','263d19e7-2ac3-43c5-b697-6abc0434994c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RESUBMISSION_REQUESTED_IN_APP_263d19','Registration Resubmission Requested','registration','registration.resubmission_requested','in_app','Resubmission required | {{registration_reference}}','Registration {{registration_reference}} requires resubmission. Please review the matters raised and resubmit through the portal.{{#portal_url}} {{portal_url}}{{/portal_url}}','5a9ead9c7a9a57e085fc9f76fce3dec6'),
('63259c53-f653-47cc-8014-f4ff7263c19e','d088d37b-e182-4ba7-a046-8b003dbbc212',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RETURNED_FOR_CORRECTION_EMAIL_d088d3','Return Returned for Correction (Email)','return','return.returned_for_correction','email','Corrections requested for return {{return_name}}','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was returned for correction by {{reviewer_name}}.

Remarks:
{{comments}}

Portal: {{portal_link}}','56dd1d745495f9be7a203c0aa2faacde'),
('632f9aa4-b7ca-4bca-bc36-8e07205c4dee','3e1663b7-fa98-4454-b029-955cc7faeec8',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_FINAL_REJECTED_EMAIL','Triggered when a registration is finally rejected (email)','registration','registration.final_rejected','email','Registration outcome | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding registration request {{registration_reference}}.

The Authority has concluded its review of the request and the registration has not been approved.

{{#reviewer_comments}}Reasons recorded by the Authority
{{reviewer_comments}}

{{/reviewer_comments}}Action required
No action is required from you in respect of this request. You may submit a fresh registration request once the matters recorded above have been addressed.

What happens next
Where you consider that the outcome should be reconsidered, please contact the Authority quoting reference {{registration_reference}}.

Regards,
{{app_name}}','79c3d5a96907032cb95148729d050bf7'),
('639ec278-5bbe-4811-b636-131b82ec7891','d261d9bd-ffbe-41ac-9131-7d1a6a054b1e',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_COMPLAINANT_UPDATE_IN_APP','Progress update issued to the complainant (in_app)','conduct','complaint.complainant_update','in_app','Complaint update | {{complaint_number}}','There is an update on complaint {{complaint_number}}: {{update_summary}}','43593cfa03d5ee80ef44c808caf4e90e'),
('64ed92d5-921c-4431-9111-3265d610d771','c653c34b-18d8-4979-8706-2a486e53b994',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_FILED_EMAIL','Licensing appeal lodged (email)','license_appeal','license_appeal.filed','email','Appeal lodged: {{appeal_reference}}','An appeal ({{appeal_reference}}) has been lodged against refused application {{application_number}}.','793f28842d38025ca880fd9fa855b151'),
('65404b8c-02a5-4859-bc9d-24fc5d4082fc','58ad541e-c999-4d45-8b7c-b22d99a700fd',2,'medium','["return_reference","reviewer_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_COMMENT_SAVED_EMAIL_58ad54','Return Comment Saved (Email)','return','return.comment_saved','email','Remark recorded on return | {{return_reference}}','We are writing regarding the regulatory return recorded under reference {{return_reference}}.

A remark has been recorded on the return file by {{reviewer_name}} in the course of review.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','4f8f060ae1b6747a72f3770f0024a82d'),
('65c79d82-21d6-44c2-8d02-799ef877e5b2','7ac14e36-3008-40e9-a4df-59600866410a',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_INTEGRATION_FAILURE_EMAIL','Integration failure threshold breached (email)','system','system_health.integration_failure','email','Integration failing: {{integration_key}}','Integration {{integration_key}} recorded {{failure_count}} failures in {{window_label}}. Latest error: {{error_message}}.','516ba58dbce660e810da1d93210361d3'),
('65fe4dcc-4176-4cf5-a57b-3d35f8726b62','79757d3c-652f-4909-bcfe-77880bb36e47',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_DELIVERY_FAILED_EMAIL','Scheduled report delivery failed (email)','reporting','report.delivery_failed','email','Report delivery failed: {{report_name}}','Delivery of the scheduled report "{{report_name}}" failed: {{error_message}}. The run will be retried.','e75d437a53dc07ffd05c332a24fc1ea8'),
('660d458f-3f70-4b77-9c53-175dc47c89f5','a6e0c375-f1a8-4f68-8add-759597e0d9db',3,'medium','["application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SUBMITTED_EMAIL_a6e0c3','Application Submitted (Email)','application','application.submitted','email','Application received | {{application_number}}','We are writing to confirm that your application {{application_number}} has been received by the Authority and has been entered into the licensing assessment process.

Your submission is now queued for an initial completeness review. Should any information be missing or require clarification, we will contact you through the Regulatory Portal with a formal request.

No action is required from you at this time. Please retain the application number above; it is the reference for all correspondence relating to this matter.

What happens next
Once the completeness review is concluded, the application will be allocated for assessment and you will be notified of any further requirements or of the determination in due course.

Regards,
{{app_name}}','2e5a16e11a306a279d2cae72014f128c'),
('66188a4c-9234-4401-a346-2e06e061d8e3','c5713c4c-af8b-44eb-a56f-69273f16eaf2',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_PANEL_ASSIGNED_IN_APP','Licensing appeal panel assigned (in_app)','license_appeal','license_appeal.panel_assigned','in_app','Appeal {{appeal_reference}} referred to panel','Your appeal {{appeal_reference}} has been referred to an appeal panel.','fd1ebd59ffbfeccb85be3c565d9dccc2'),
('669da98f-bc30-4561-8bd4-6d915d5ac9a8','58ad541e-c999-4d45-8b7c-b22d99a700fd',1,'medium','["return_reference","reviewer_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_COMMENT_SAVED_EMAIL_58ad54','Return Comment Saved (Email)','return','return.comment_saved','email','Comment added on return {{return_reference}}','{{reviewer_name}} added a comment on return {{return_reference}}:

{{comments}}

No action is required — this notification is informational.','d91f6c533b56530edfea562939509e74'),
('66d92ac2-5051-4fbc-b850-3ef3c9aa8b5a','8eaaf1b8-3c69-4934-ae1b-8681e24d1c65',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FORM_VERSION_PUBLISHED_IN_APP','Admin-triggered notice that a new form version is available to licensees/PPOC users (in_app)','form_version','form_version.published','in_app','Form version update: {{form_name}}','Version v{{semantic_version}} of "{{form_name}}" is now available.{{effective_line}}','9fac5097e1e5a3fe81df04263ce2d4b9'),
('66e5f283-ad51-4a95-b376-9f8f1ba34f8c','cea78ff5-2f4b-4e80-a60e-6b772eda7d5e',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_ACKNOWLEDGED_EMAIL','Complaint acknowledgement to complainant (email)','conduct','complaint.acknowledged','email','Complaint acknowledged | {{complaint_number}}','We are writing to acknowledge receipt of your complaint, which has been registered by the Authority under reference {{complaint_number}}.

Your complaint will be assessed to determine the appropriate course of action, which may include seeking further information from you or from the regulated entity concerned.

Action required
No action is required from you at this time. Please quote reference {{complaint_number}} in any communication with the Authority concerning this matter.

What happens next
We will contact you if further information is required in order to progress the matter, and will advise you of the outcome once the assessment has been concluded. Please note that the Authority may be limited in the information it can disclose about a regulated entity while a matter remains under consideration.

Regards,
{{app_name}}','6e92a8763385c1134f0710af119976ff'),
('67f5b048-ca4a-4bac-ae24-ffdd29fce7ad','ed943039-9a70-4e36-8337-f2165e17839d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_THEMATIC_REVIEW_ASSIGNED_IN_APP','A thematic review was assigned (in_app)','conduct_thematic_review_assigned','conduct_thematic_review_assigned','in_app','Thematic review assigned to you','You are the lead officer on thematic review {{title}}.','d0ee43c4f46b623acf5c2773438424e7'),
('684b33ca-cfc3-40ba-810e-1715790db9d8','eb478351-0748-44e1-9fd3-86230681ac61',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_REMEDIATION_DUE_IN_APP','Remediation action due soon (in_app)','prudential','prudential.remediation_due','in_app','Remediation action due | {{entity_name}}','The remediation action "{{action_title}}" for {{entity_name}} is due by {{due_date}}. Please sign in to record progress or completion.','89bcedf4188b7e5fd0b5b26b885eccc3'),
('6930770e-dc14-4c19-b8b0-676efc85ff7b','786a5dcf-0c09-4c5d-80e3-59a02f1071c3',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_WORKFLOW_ACTION_TAKEN_EMAIL_786a5d','Workflow Action Taken on Application (Email)','application','application.workflow_action_taken','email','Update on application {{application_number}}: {{action_label}}','Dear {{applicant_name}},

Action "{{action_label}}" was performed on your application {{application_number}} by {{actor_name}} at step "{{step_name}}".

Remarks: {{comments}}

Portal: {{portal_url}}','6da20e3358871944a4e6ee2f64dd6602'),
('693ce410-8215-4a89-b29f-394ca63a03f3','ec39c41d-a4f8-4950-ae67-a69f2688f084',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_GROUP_CONTAGION_ALERT_IN_APP','Group-wide contagion risk alert (in_app)','prudential','prudential.group_contagion_alert','in_app','Group contagion alert: {{group_name}}','Contagion risk detected across the {{group_name}} group: {{summary}}. Affected entities: {{affected_entities}}.','9b1e84de12fa8932a0b98b478116edb5'),
('69703163-507c-4153-a4d4-312ad6658823','c544166e-9dcb-426b-8bec-a93ec65fa35e',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_OVERDUE_IN_APP','RFI item has passed its due date without response (in_app)','application','application.rfi_overdue','in_app','Information request overdue | {{application_reference}}','The information request on application {{application_reference}} was due by {{due_at}} and remains outstanding. Please respond through the Regulatory Portal without further delay.','5ac8c7637d8aa564428f4c480df021a2'),
('69eb8cec-01af-4193-84d1-cd7a8bdc200b','19a261c0-0c27-40ca-a35f-932a8ff89af6',2,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_RECEIVED_EMAIL_19a261','Payment Received (Email)','payment','payment.received','email','Payment received | {{application_number}}','We are writing to confirm that a payment of {{currency}} {{amount}} has been received in connection with application {{application_number}}{{#receipt_number}} and recorded under receipt number {{receipt_number}}{{/receipt_number}}.

Please note that receipt of the payment is recorded; verification and reconciliation by the Authority may follow separately. You will be notified once the payment has been verified.

Action required
No action is required from you at this time. Please retain this confirmation and the receipt number for your records.

What happens next
Once the payment is verified, the application will continue through the assessment process and you will be notified of any further requirements.

Regards,
{{app_name}}','010b6710f2f324f8fb2e2c2291cdb680'),
('6a032405-834f-4dfe-94c3-883303d1026d','353097a4-9186-4298-bf80-f7bb31ba7e50',3,'medium','["application_number","amount","currency"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_REQUIRED_EMAIL_353097','Payment Required (Email)','payment','payment.required','email','Payment required | {{application_number}}','We are writing regarding application {{application_number}}.

A prescribed fee of {{currency}} {{amount}} is payable in connection with this application. The application cannot proceed to assessment until the fee has been paid and the payment recorded.

Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment using one of the methods available to you. Where payment is made outside the portal, please upload the payment evidence against the application so that it can be verified.

What happens next
Once the payment has been received and verified by the Authority, the application will proceed to assessment and you will be notified of any further requirements.

Regards,
{{app_name}}','6b9998c3ff606ba2024b06c660a402c1'),
('6ae429e1-1ba6-4d08-a1cf-1bbbe8b31bba','0ab7d4f3-1b90-46a2-980e-ba931b20f103',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_EMAIL','Application escalated to supervisor (email)','licensing','application.escalated_to_supervisor','email','Application escalated for senior review | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer.

Action required
Please review the application file in the Regulatory Portal and progress the matter in accordance with the applicable assessment procedure.

Regards,
{{app_name}}','8813947ac25a2e2df8f9922ea3160b91'),
('6b613aea-a052-4836-8b97-54118fef1f29','d3b46eee-6ed1-49a8-ae5b-d34b6f79d901',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_COMMENT_ADDED_EMAIL','Notify the opposite party when a new return comment is added. (email)','return','return.comment_added','email','New Comment on Return {{return_unique_id}}','Return ID: {{return_unique_id}}\nReturn: {{return_name}}\nComment by: {{actor_name}} ({{actor_email}})\nComment: {{action_comments}}','6b1103e42464c3576e0c0195e045ea0d'),
('6c137551-517d-40c3-b37e-3f7ea3eea034','507b5281-4920-4b0e-b41a-7dd9902cb0bc',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ACTION_COMPLETED_IN_APP','Prudential action completed. (in_app)','prudential_action_completed','prudential_action_completed','in_app','Action completed: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} has been completed.','59408bb8f8f9d145cfa5e0e1950746be'),
('6c5d8f50-c135-4d67-838c-6fe013b5fe5b','2c2837e2-bb1d-4bf3-a8dc-d94f412e92e4',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','USER_INVITED_IN_APP','A new user was invited (in_app)','user','user.invited','in_app','Welcome to {{app_name}}','You have been invited to {{app_name}}. Use {{invite_link}} to set your password.','adef29c351dd5ef353e4500e544082d6'),
('6ca8ddc5-06fd-4eca-86e4-c5f0678414af','7e9ccae5-dfd4-4c67-991d-cc172a157c37',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_DECISION_RECORDED_EMAIL','Fired when a decision is recorded on an enforcement case. (email)','enforcement','enforcement.decision_recorded','email','Decision issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued its decision in connection with enforcement case {{enforcement_case_number}}.

The decision sets out the Authority''s determination, the reasons for it and any sanction, obligation or requirement imposed. For reasons of confidentiality, the decision is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the decision in full and to comply with any requirement and timeframe stated in it.

What happens next
Any right of review or appeal available under the governing legislation, and the period within which it may be exercised, are set out in the decision. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','2ec3c0b3921701232dc2d97e571f3ecb'),
('6d38ab9a-9b97-4620-b8a5-5ed2ebdefcda','3c7bd23a-b433-43ae-bc24-e483867cd539',3,'medium','["application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_CANCELLED_IN_APP_3c7bd2','Application Cancelled','application','application.cancelled','in_app','Application cancelled | {{application_number}}','Application {{application_number}} has been cancelled and is no longer under assessment. Please sign in to the Regulatory Portal if you wish to review the record.','94de91c9ca7d84a65363f3b9a4536b48'),
('6d3b2236-d96b-427c-949a-be395e391e4f','d6a262b2-11f8-4aef-8eb8-68bdbc0ef77c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_ASSESSMENT_ASSIGNED_IN_APP','Fit and proper assessment assigned (in_app)','fit_and_proper','fp.assessment_assigned','in_app','F&P assessment assigned: {{individual_name}}','You have been assigned the fit and proper assessment for {{individual_name}}.','96065f18fc0a79e4572ba2387b762035'),
('6db8a7b4-7dbc-432a-9a1f-2556edb4d33e','3c7bd23a-b433-43ae-bc24-e483867cd539',1,'medium','["application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_CANCELLED_IN_APP_3c7bd2','Application Cancelled','application','application.cancelled','in_app','Application Cancelled: {{application_number}}','Application {{application_number}} has been cancelled.','14a960fa1edf646b018eed10768f8338'),
('6e2669ea-4086-4cf0-bd73-0ebdf74e045c','0ab7d4f3-1b90-46a2-980e-ba931b20f103',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_EMAIL','Application escalated to supervisor (email)','licensing','application.escalated_to_supervisor','email','Application escalated for senior review | {{application_number}}','Application {{application_number}} has been escalated to a senior reviewer.

Action required
Please review the application file in the Regulatory Portal and progress the matter in accordance with the applicable assessment procedure.

Regards,
{{app_name}}','8813947ac25a2e2df8f9922ea3160b91'),
('6e945c5c-3d5b-4c80-a4db-3e45d97b0abd','8d82e06f-d2d2-481a-a048-faaaa38eddcb',1,'medium','["return_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_REVIEWED_IN_APP_8d82e0','Return Reviewed','compliance','compliance.return_reviewed','in_app','Return reviewed: {{return_name}}','Your return {{return_name}} has been reviewed.','593d718a9201c6060019d09fe3b98391'),
('6f92bbe3-3231-4bef-82df-e12e1913471e','d91ebfd0-d53c-439f-b9f3-d2991e8589b1',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_VALIDATION_PASSED_IN_APP','Return validation passed (in_app)','return','return.validation_passed','in_app','Return validation passed','Your return {{return_id}} passed validation.','5bfe6960af3fc5ab7fb727f852791bdf'),
('6ff246f1-f188-4155-8c53-691253c5e817','831a8a94-0728-420a-8578-7ec6e8911f82',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_DECIDED_EMAIL','Licensing appeal decided (email)','license_appeal','license_appeal.decided','email','Decision on appeal {{appeal_reference}}','A decision has been made on your appeal {{appeal_reference}}: {{decision_label}}. {{decision_rationale}}','d78cffb8dfffbe7bf486b803852f0d11'),
('70d953c2-23aa-437f-942d-5a4bcc27aca3','6ccda032-4ef9-4d0c-82ce-1cfefe06ea40',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_REJECTED_IN_APP_6ccda0','Return Rejected','return','return.rejected','in_app','Return not accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has not been accepted. Please sign in to review the reasons recorded and to file a corrected return.','a1a35d7184e1d48d8f5d2bec55e61363'),
('710dfd14-4ca7-444f-8381-20f47629f2a7','5b988c5f-01e4-4a16-a0fd-eb1530c4e154',3,'medium','["registration_reference","applicant_name","login_url"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_APPROVED_EMAIL_5b988c','Registration Approved (Email)','registration','registration.approved','email','Registration approved | {{registration_reference}}','Dear {{applicant_name}},

We are pleased to confirm that your registration request {{registration_reference}} has been approved by the Authority.

Your portal account is now active. You may sign in using the email address provided during registration. Where a temporary password was issued to you, you will be required to set a new password when you first sign in.

Action required
Please sign in to the Regulatory Portal to complete your profile and to proceed with the regulatory service you require.

{{#login_url}}Sign in at: {{login_url}}

{{/login_url}}What happens next
From the portal you can submit applications, respond to requests from the Authority, file regulatory returns where applicable and track the progress of each matter under its reference number.

Regards,
{{app_name}}','cc3e27180dfee9d79a6bd20f88c1f07f'),
('7182c046-a22b-4743-9db2-f38485e5ee68','ff26fef7-0361-42e4-9646-72ce2d1a8f3b',1,'medium','["application_number","step_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SEND_BACK_IN_APP_ff26fe','Application Sent Back','application','application.send_back','in_app','Application {{application_number}}: sent back','Application {{application_number}} was sent back from "{{step_name}}". Remarks: {{comments}}','408ce1f83a572fcc6e327b33f9c18e19'),
('71a378c2-10c9-4dc1-a7ee-6956e6e39918','0f58519b-3fb3-43e7-9fb4-ec435b5e4b5d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_ESCALATED_IN_APP_0f5851','Registration Escalated','registration','registration.escalated','in_app','Registration {{registration_number}} escalated','Registration {{registration_number}} was escalated at step {{step_name}}.','eb6506d63d917dcf13342a089ca79fb0'),
('71a86521-fd3b-4535-af49-6f5908ef6680','e90efe3e-b884-4fcd-94f7-ea9d0257f871',1,'medium','["license_number","entity_name","days_until_expiry"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRING_SOON_OFFICER_IN_APP_e90efe','License Expiring (Officer In-App)','license','license.expiring_soon_officer','in_app','License {{license_number}} expiring soon','License {{license_number}} for {{entity_name}} expires in {{days_until_expiry}} days.','d65b79eff03fa973c8619089c941760e'),
('72372cef-0496-48b6-bc29-1a0d8323902a','3bc49f80-ace9-43df-9c51-7c73ad18ae4a',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_BREACH_CRITICAL_EMAIL','Prudential breach (email)','return','return.breach_critical','email','Supervisory attention: reported indicator outside threshold','We are writing in connection with a regulatory return recently submitted to the Authority.

On review of the reported data, the indicator {{metric_key}} has been recorded at {{value}}, which is outside the applicable threshold of {{threshold_value}}. The matter has been recorded for supervisory attention.

Action required
Please sign in to the Regulatory Portal to review the position recorded, confirm the accuracy of the reported figures and record any explanation available to you.

What happens next
The Authority will consider the matter and may issue a formal information request, a supervisory communication or a remediation requirement. Detailed supervisory analysis is not reproduced in this email and, where applicable, is made available securely in the portal.

Regards,
{{app_name}}','824a4cca5ec50857eb1fa9e1e96cc0da'),
('7285459d-b1a5-463e-9e36-53d18fee91c8','48f644da-14c3-433c-9538-17471c072727',2,'medium','["license_number","application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_CREATED_IN_APP_48f644','License Issued','license','license.created','in_app','Licence issued | {{license_number}}','Licence {{license_number}} has been issued following approval of application {{application_number}}. Please sign in to review the licence record and its conditions.','8c1c66c0a7e62bb86f14262ab859e304'),
('72cd2529-66e0-4bda-bec6-e7e9bf36ef2f','5befb95e-6f30-4565-9d25-77a96662e47a',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_CASE_CLOSED_IN_APP','Fired when an enforcement case is closed. (in_app)','enforcement','enforcement.case_closed','in_app','Case {{enforcement_case_number}} closed','Enforcement case {{enforcement_case_number}} has been closed.','da39b34fa79bcaa8f5db34c93437e3d8'),
('72e17f79-40cb-424d-b285-c6fddd5f51b9','34ab68d6-5995-47bd-823e-08726c91f45c',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUPERVISOR_ESCALATION_IN_APP','Critical prudential risks detected — supervisor attention required (in_app)','return','return.supervisor_escalation','in_app','ESCALATION: {{return_name}} — {{risk_level}}','{{return_name}} for {{entity_name}} has triggered a supervisor escalation. Reason: {{escalation_reason}}.','71720453c5101dcbcdfbb98e019ab7c2'),
('72f23ec2-6eb1-4c54-aa97-4075ce39bdda','3d8780de-6b78-41e0-a156-c921a1761aa1',1,'medium','["registration_reference","applicant_name","sector_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_SUBMITTED_IN_APP_3d8780','New Registration (Regulators)','registration','registration.submitted','in_app','New Registration Submitted','A new registration {{registration_reference}} from {{applicant_name}} has been submitted.','07d2927a85ac4981fc26988d6b2101f4'),
('72f9d719-620c-4b8e-bc20-a8b9bd3f5a07','8474400d-f277-4565-8d13-95c8d0aa9a68',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_INVESTIGATION_STARTED_IN_APP','Fired when a complaint enters investigation. (in_app)','complaint','complaint.investigation_started','in_app','Complaint {{complaint_number}} — investigation started','The regulator has started investigating your complaint {{complaint_number}}. You will be notified as it progresses.','0d16f35aea480c291703edf0df2ac655'),
('731af96c-98cd-4e02-b89f-5585fc1b19e7','e75f3412-9ee6-49e2-87b8-f1d23ea948a8',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_RESPONSE_RECEIVED_EMAIL','Fired when a licensee response is recorded on an enforcement case. (email)','enforcement','enforcement.response_received','email','Response recorded — Case {{enforcement_case_number}}','A licensee response has been recorded on enforcement case {{enforcement_case_number}}.

Summary:
{{note}}','a269acc4dc0eb4b9c53cbb5c0f393981'),
('7331e4d7-fa49-414d-a9ad-9097c4ee4371','882d20ae-2015-4f93-8ceb-b66f62777e11',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FORM_VERSION_UPCOMING_IN_APP','Notice that a scheduled form version will become effective on a future date (in_app)','form_version','form_version.upcoming','in_app','Upcoming form version: {{form_name}}','A new version (v{{semantic_version}}) of "{{form_name}}" becomes effective on {{effective_date}}. Please review before the activation date.','6f4109cec3100d2ad69d94a18c7ae48d'),
('737fa2db-64c1-49f5-9bdb-d4536d56e433','6f2710ef-7c61-4e48-8681-729e7206a85a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ALERT_ACKNOWLEDGED_IN_APP','A conduct alert was acknowledged (in_app)','conduct_alert_acknowledged','conduct_alert_acknowledged','in_app','Alert acknowledged: {{title}}','Alert {{alert_id}} acknowledged.','bac09c0121aef89e245f9a582595e51c'),
('738e55f9-1b63-4a23-9eb8-ea22f5e73a4f','c2962e2a-47e2-456b-8c14-6f624c858b37',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FORM_VERSION_UPCOMING_EMAIL','Notice that a scheduled form version will become effective on a future date (email)','form_version','form_version.upcoming','email','Upcoming form version: {{form_name}} (v{{semantic_version}})','Hello,

A new version (v{{semantic_version}}) of the form "{{form_name}}" becomes effective on {{effective_date}}.

Please review the changes before the activation date: {{app_url}}

Regards,
Regulatory Portal','373544338d7d841f9b9346e9069f1ee7'),
('73bb4c89-8b7a-4dd9-ae23-60463d87d7c5','7a95eeab-bd2d-40d9-bd45-df2e4b3f6a21',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_FAILED_IN_APP_7a95ee','Payment Failed','payment','payment.failed','in_app','Payment failed: {{application_number}}','Your payment for {{application_number}} failed. Please try again. {{comments}}','7defe6086793498945835b32b5c102e6'),
('74a06e0c-7918-4618-a577-ddd2d3f3e4a5','f74a45f2-c91f-4f47-aa00-bf013e7aa1e6',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_MONITORING_ALERT_IN_APP','Ongoing-monitoring recheck produced a medium/high severity finding. (in_app)','fp_monitoring_alert','fp_monitoring_alert','in_app','F&P monitoring alert','A monitoring recheck raised a new finding requiring review.','e91537dc81d952fde09d1e13848c2748'),
('74ab0b9f-5bd1-407e-9544-5adbb25bccbe','e68c0b87-4b81-4356-8202-c704591e67e7',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_OVERDUE_EMAIL','RFI item has passed its due date without response (email)','application','application.rfi_overdue','email','Overdue: information required | {{application_reference}}','We are writing regarding application {{application_reference}}.

Our records indicate that the information requested by the Authority was due by {{due_at}} and has not yet been received. The assessment of the application cannot continue while these items remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide the outstanding information and supporting documents without further delay. If there is a reason for the delay, please record it against the request so that it can be taken into account.

What happens next
Once your response is received the assessment will resume. Where information remains outstanding, the Authority may proceed to determine the application on the information available to it, or close the application in accordance with its procedures.

Regards,
{{app_name}}','2313b28aeddd56d12d92693c7b2127c6'),
('74bba294-4870-4be7-886d-876785f15ddc','56727bd8-735a-46aa-82d7-840814c51307',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_BREACH_WARNING_EMAIL','Prudential warning (email)','return','return.breach_warning','email','Prudential warning: {{metric_key}}','Return {{return_id}} triggered a warning threshold on {{metric_key}}. Value: {{value}}, threshold: {{threshold_value}}.','a72d7c9dcc2720db79daa88493fac8a2'),
('74e469a4-5c6b-4f7a-9370-f998e86406d2','ce7e0663-a3ee-4005-a3f1-c8f211e768c4',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_SEND_BACK_IN_APP_ce7e06','Registration Sent Back','registration','registration.send_back','in_app','Registration returned | {{registration_reference}}','Registration {{registration_reference}} has been returned at the {{step_name}} stage for further action. Please sign in to review the remarks recorded.','454c9a912dd150199b52461c0f5cd506'),
('75864dbb-f9c9-4aad-b2fc-4993d690c822','a60edd43-3fd9-4731-ab20-a766c9bd0f81',2,'medium','["full_name","email","entity_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_PRIMARY_USER_CREATED_EMAIL_a60edd','Primary User Created (Email)','entity','entity.primary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted primary portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

As the primary user, you are able to submit and manage regulatory filings for the entity, respond to requests from the Authority and administer access for additional users of your organisation.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

What happens next
Once signed in, please review the entity particulars held by the Authority and confirm that the contact details recorded are correct.

If you were not expecting this notification, please contact the Authority without delay.

Regards,
{{app_name}}','8f19e60f9c763088babd0ea7365ffd69'),
('761511d9-3deb-438e-ae97-cd888186d5f1','ca3f1448-616f-47b0-81b5-d346bf7ed08a',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SCHEDULER_FAILURE_EMAIL','Scheduled job failures detected (email)','system','system_health.scheduler_failure','email','Scheduler failures detected','{{failure_count}} scheduled jobs failed in the last {{window_label}}. Latest: {{job_label}} — {{error_message}}.','6304306996b2f810f405128889764eae'),
('7636c0f2-3116-4582-9f27-e79306d90446','caf71d50-5197-406b-982a-f54b207497cc',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_NEAR_DUE_EMAIL','RFI response is due within 48 hours. (email)','application','application.rfi_near_due','email','RFI response due soon','Your response to the RFI on application {{application_number}} is due on {{due_date}}.','9a415475b39dfd492febc98158061591'),
('7702878e-2e34-4c22-ac0b-4ebe3f35ea06','4c5baf50-4a67-4063-9f40-7f5f07874eb1',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_MORE_INFO_REQUESTED_IN_APP_4c5baf','Registration More Info Requested','registration','registration.more_info_requested','in_app','Information required | {{registration_reference}}','Additional information is required to continue the review of registration {{registration_reference}}. Please sign in to respond.{{#portal_url}} {{portal_url}}{{/portal_url}}','3a84eb52ebc433bec1bb0eed57269788'),
('7755165c-9f67-4888-972c-891b7cc482d1','d5c96ca1-60bf-41a1-9ea9-c3dd41bcf9aa',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_ESCALATED_IN_APP_d5c96c','Return Escalated','return','return.escalated','in_app','Return {{return_name}} escalated','Return {{return_name}} was escalated.','ff777545221a21a51d3cc7a3adcce02c'),
('7826d406-9d6e-4afe-9f73-f3fc35187a61','d7962c7c-7402-42e2-abb0-f9e8192a5486',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_REPLY_RECEIVED_EMAIL','A licensee replied on a correspondence thread (email)','correspondence','correspondence.reply_received','email','New reply on correspondence {{reference}}','Hello,

{{sender_name}} has replied on correspondence {{reference}} ("{{subject}}").

{{body}}

Open the thread here: {{app_url}}

Regards,
Regulatory Portal','80783de929c7f9a76b90e3b3b555d586'),
('7884f5e7-b693-45f2-8432-0fe24f0ef89d','8ee138b5-41aa-4bdd-b452-acfc3377404c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_RAISED_IN_APP','A reviewer requested more information on an application. (in_app)','application','application.rfi_raised','in_app','Information requested on {{application_number}}','A reviewer has requested {{item_count}} clarification(s) on your application {{application_number}}. Please respond{{#due_at}} by {{due_at}}{{/due_at}}.','c8be6f56d7e971de3a202d90e45c04da'),
('78a00937-aee2-425e-87f8-b5e3c1e11298','d4d61b5a-b189-4036-8bc9-d1685aa3044c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_SUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was submitted successfully. (email)','return','return.submitted.confirmation','email','Return received | {{return_unique_id}}','We are writing to confirm that the regulatory return {{return_name}} for the reporting period {{return_period}} {{return_year}}, submitted by {{entity_name}}, has been received by the Authority under reference {{return_unique_id}}.

{{#submitted_by_name}}The return was submitted by {{submitted_by_name}}.
{{/submitted_by_name}}{{#new_status}}The return is currently recorded as awaiting review by the Authority.
{{/new_status}}
Action required
No action is required from you at this time. Please retain reference {{return_unique_id}} for any correspondence concerning this filing.

What happens next
The return will be validated and reviewed by the Authority. Should any figure require correction or clarification, a request will be issued to you through the Regulatory Portal.

Regards,
{{app_name}}','c9b8b5add535c091c5710f3f87b9bdb6'),
('78ab3428-269b-492a-b396-d15fed410fd0','5befb95e-6f30-4565-9d25-77a96662e47a',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_CASE_CLOSED_IN_APP','Fired when an enforcement case is closed. (in_app)','enforcement','enforcement.case_closed','in_app','Enforcement case closed | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been closed. Please sign in to review the record and any continuing obligation.','44cdbf8e51f16edfabdb64befbb74b94'),
('78af051b-e132-4807-a4bc-4d9613f5c376','199cd816-de6d-48f8-8e11-02897c05899d',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CERTIFICATE_ISSUED_IN_APP','Licence certificate issued (in_app)','licensing','license.certificate_issued','in_app','Licence certificate issued: {{license_number}}','The licence certificate for {{license_number}} has been issued and is available in your portal.','0cdab728277b2e520c14507a0ecff5d5'),
('78cf3ecc-47d6-4b44-93fa-2f4b275ee092','ae2db0bd-08f8-490c-ac60-72ed7e43b924',2,'medium','["entity_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_USER_ACCESS_REVOKED_IN_APP_ae2db0','Access Revoked','entity','entity.user_access_revoked','in_app','Portal access withdrawn | {{entity_name}}','Your portal access for {{entity_name}} has been withdrawn. Please contact the primary user of your organisation if this was unexpected.','6b2c56cf3b00aac9c2417e6cd3238b9b'),
('7935856e-e6c2-468a-bb51-a18cf0f59e84','b3ffea84-3117-4e1a-a03d-8c3bc859c241',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_ASSIGNED_EMAIL','A conduct action was assigned (email)','conduct_action_assigned','conduct_action_assigned','email','[Market Conduct] Action assigned — {{title}}','Hello,

You have been assigned a supervisory action.

Action: {{title}}
Type: {{action_type}}
Due date: {{due_date}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','e4d6bd3973085c792adbc16dcaf43f9e'),
('79ab7acf-f1b0-4311-b9f4-1466859dc9d5','a406b190-7b52-447a-9bff-944765c950a5',2,'low','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_RESOLVED_IN_APP','Fired when a complaint is marked resolved. (in_app)','complaint','complaint.resolved','in_app','Complaint resolved | {{complaint_number}}','Complaint {{complaint_number}} has been resolved. Please sign in to review the outcome recorded by the Authority.','d0b6632f7d66f49d79345591829dddeb'),
('7a97ef75-e2b1-475b-8a77-8383cdf2549c','da58bad0-16ad-4a75-98d4-f0ef40553170',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_CASE_WITHDRAWN_EMAIL','Fired when an enforcement case is withdrawn. (email)','enforcement','enforcement.case_withdrawn','email','Enforcement case withdrawn | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been withdrawn by the Authority.

{{#note}}Basis recorded by the Authority
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case.

What happens next
The withdrawal concludes the enforcement process in relation to this case. The Authority''s ordinary supervisory engagement continues, and any separate matter previously notified to you is unaffected. Please quote enforcement case {{enforcement_case_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','2e3b072eba82baa178fa659b2eded880'),
('7c83f925-e791-4a0c-8b44-1dbfeabc3545','bea3f056-4c87-4241-ac44-42a51f0d2ac4',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUPERVISOR_ESCALATION_EMAIL','Critical prudential risks detected — supervisor attention required (email)','return','return.supervisor_escalation','email','[ESCALATION] {{return_name}} — {{risk_level}} risk','<p>Dear {{user_name}},</p><p>An escalation has been raised for <b>{{return_name}}</b> filed by <b>{{entity_name}}</b>.</p><p><b>Health score:</b> {{health_score}}<br/><b>Risk level:</b> {{risk_level}}<br/><b>Reason:</b> {{escalation_reason}}</p><p>Please review immediately in the supervisor console.</p>','c8ae6543f9093d2462f38401dfe1aa6c'),
('7d2e0cda-0120-44df-b769-a1286f14e0a8','9ba79165-2f7c-4357-8fbe-49151870429c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_COMPLAINANT_UPDATE_EMAIL','Progress update issued to the complainant (email)','conduct','complaint.complainant_update','email','Update on complaint {{complaint_number}}','There is an update on your complaint {{complaint_number}}: {{update_summary}}','8c97d2aabb0407ab3883a089dba2803a'),
('7d6a1899-242e-487e-b631-86b3be93b6f3','4c5baf50-4a67-4063-9f40-7f5f07874eb1',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_MORE_INFO_REQUESTED_IN_APP_4c5baf','Registration More Info Requested','registration','registration.more_info_requested','in_app','Information required | {{registration_reference}}','Additional information is required to continue the review of registration {{registration_reference}}. Please sign in to respond.','88917e732a73db426a5f3a8a82336701'),
('7eec8b29-a2ba-418d-aff6-7bc0bc57bceb','b25fc8dd-00ec-45be-9b03-22bc58a28460',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMITTED_APPLICANT_IN_APP','Sent to the applicant after a resubmission is accepted by the server. (in_app)','application','application.resubmitted.applicant','in_app','Application Resubmitted - {{application_number}}','Your application {{application_number}} has been resubmitted successfully and is back under review.','1c9f77c647dac25ad11f587b0c14c8a8'),
('7f2e12f9-d10c-4e3d-bb6b-ad7112b6f03b','76acf213-1e74-4132-91a0-f49cd7bc610f',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_DECISION_DISPATCHED_EMAIL','Decision dispatched to applicant (email)','licensing','application.decision_dispatched','email','Decision issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has concluded its assessment and a formal decision has now been issued in respect of the application. The outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the formal decision communication and any accompanying documents, together with any conditions or further steps stated in it.

What happens next
Any requirement, condition or timeframe applying to you is set out in the formal decision. Where a right of review or appeal is available, the decision communication explains how it may be exercised.

Regards,
{{app_name}}','639cad5b7d4cfe88f92a5807ac140385'),
('7f35eeb2-e13f-449a-ba61-91f733cce735','6cdfde28-6684-4f29-8b4c-e9fc241dc948',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_EDIT_REQUESTED_EMAIL_6cdfde','Return Edit Requested (Email)','return','return.edit_requested','email','Return reopened for amendment | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been reopened so that amendments may be made. Its status has changed from {{previous_status}} to {{new_status}}.

{{#edit_reason}}Reason recorded
{{edit_reason}}

{{/edit_reason}}Action required
Please sign in to the Regulatory Portal, make the necessary amendments to the return and resubmit it so that the review may continue.

What happens next
The amended return will be reviewed on receipt and you will be notified of the outcome or of any further requirement.

Regards,
{{app_name}}','4f6c0a07fbc8d9988ce640231261598e'),
('7f6b768a-46d2-4be6-b262-13e9efdd8087','cef39bfa-bd8e-4394-b5c0-fb09421d41ad',3,'medium','["full_name","entity_name","email"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_PRIMARY_USER_CREATED_IN_APP_cef39b','Primary User Created','entity','entity.primary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted primary portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','2008030dc8963a139af7109e3b2cceba'),
('7f92a7b8-8aa7-49e9-b478-36f5a9961026','4fbb2a68-a9c6-4a97-b782-2cdd92b507d5',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_CONFIGURATION_UPDATED_IN_APP','SLA / escalation configuration changed — notifies only team leads mapped to the affected process_type. (in_app)','sla','sla.configuration_updated','in_app','SLA updated: {{process_type}}','SLA for "{{process_type}}" was updated by {{updated_by_email}}. {{change_summary}}','51068755a66bac2c86adba4af4688cb7'),
('7fecbcba-4579-4a31-a495-35dbc2f81eac','8285598a-a094-4265-ade7-91a1079c07e5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMITTED_IN_APP','Notify reviewers and admins when a return is resubmitted after edits. (in_app)','return','return.resubmitted','in_app','Return resubmitted: {{return_unique_id}}','Return {{return_unique_id}} was resubmitted by {{actor_name}} after edits and is ready for review again.','3b3151063a0eea385500cf0823544b04'),
('80e6d102-b572-4d8c-bc5a-1f1325ca96ae','b635160a-9c8f-490f-8ab3-72967fb64c1e',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RESUBMISSION_REQUESTED_EMAIL_b63516','Return Resubmission Requested (Email)','return','return.resubmission_requested','email','Resubmission required | {{unique_id}}','We are writing regarding the regulatory return recorded under reference {{unique_id}}.

Following review, a resubmission of the return is required before it can be accepted by the Authority.

{{#reason}}Matters to be addressed
{{reason}}

{{/reason}}Action required
Please sign in to the Regulatory Portal, address the matters identified and resubmit the return for the period.

What happens next
The resubmitted return will be reviewed on receipt. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','da245eb7e2032a6bbb8e12980b8fb09f'),
('80e981cd-dcc0-40b6-a972-1379f46242ea','6341d290-7a83-427a-8234-fcb38f4a5291',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_EMAIL','A regulator message was sent on a communication thread (email)','communications','correspondence.external_message_sent','email','New message from the regulator','{{reference}} — {{subject}}','14e938f744cf94a74aea556a98baae71'),
('8128f319-0958-4c3f-b61b-710842132370','f5094bd2-4578-4cff-8876-d94fe1c8049e',1,'medium','["application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_IN_APP_f5094b','Application Submitted','application','application.submitted','in_app','Application Submitted','Your application {{application_number}} has been submitted and is now under review.','51653482cd0791d23a983a0dbf366a9d'),
('81812da1-f735-4777-a440-8f8ccadd3acd','0c6b8d60-29b8-4434-8ebe-91694c7e1991',1,'high','[]',NULL,'2026-08-06T10:27:14.083424+00:00','2026-08-06T10:27:14.083424+00:00',NULL,'Complaint information request dispatched (email)','complaint','complaint.rfi_issued','email','Information request on complaint {{complaint_number}}','The regulator has issued an information request on complaint {{complaint_number}} with {{question_count}} question(s). Please sign in to the portal to provide your response and supporting documents. Responses are due {{due_at}}.',NULL),
('81d19078-73ff-4a64-a2d7-971de0f17c7b','b104c3d2-6755-4449-bd81-ff05db698de7',3,'medium','["registration_reference","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_REJECTED_IN_APP_b104c3','Registration Rejected','registration','registration.rejected','in_app','Registration not approved | {{registration_reference}}','Registration {{registration_reference}} has not been approved. Please sign in to review the reasons recorded by the Authority.','624a377f13be782b0ee86d1a26614fa4'),
('822f61d2-03f3-4ad6-a3e2-b04923f15346','ab27c324-11f3-4c01-a2c0-3f73d66366ed',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_REVIEWED_IN_APP','Prudential assessment reviewed. (in_app)','prudential_assessment_reviewed','prudential_assessment_reviewed','in_app','Assessment reviewed: {{entity_name}}','Assessment for {{entity_name}} has been reviewed. Notes: {{review_notes}}','7949de6b69c755b3c4c576427395483c'),
('82360cde-9e08-4c8a-a73d-1f5a29f0a08b','a842ea5e-7117-4743-8b25-330e8c35e6f7',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_FAILED_EMAIL_a842ea','Payment Failed (Email)','payment','payment.failed','email','Payment failed: {{application_number}}','Your payment for {{application_number}} failed. {{comments}} Please try again.','9bd1aa7ab9b8fbe9bbd1d9708749d01f'),
('82962cff-50c3-4785-b406-f58546fb6f2d','e4cafbfc-67f8-44b3-9ba3-5a9a9e9d5580',3,'medium','["return_name","actor_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_SUBMITTED_IN_APP_e4cafb','Return Submitted','compliance','compliance.return_submitted','in_app','Return submitted | {{return_name}}','{{actor_name}} submitted the regulatory return {{return_name}}. The return is now awaiting review by the Authority.','8f77b327a8b6bd794fd992a9312096dc'),
('82f62082-38bb-44e2-9843-5134ce95ba25','16899368-1263-4c3d-bffa-868b901410a9',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_OVERDUE_EMAIL','A conduct action is overdue (email)','conduct_action_overdue','conduct_action_overdue','email','Action overdue: {{title}}','Action {{title}} is overdue since {{due_date}}.','b8151bea82437aa753e981aaf27b9736'),
('83459b67-335d-4d40-9abb-2319cc80f1c2','29e0c75a-515a-4c5c-b1aa-adf2fecd2fe7',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_IN_APP','Examination finding recorded (in_app)','prudential','prudential.examination_finding_recorded','in_app','Examination finding recorded | {{entity_name}}','A {{severity_label}} examination finding has been recorded for {{entity_name}}: {{finding_title}}. Please sign in to review the finding and provide your response.','3d48b6ab739c80dcc031c131a26abb75'),
('83b0f7b0-4d51-49cc-b405-bdad185e2de7','aa3e99d1-baff-4e19-b626-0ebbbfee6914',2,'medium','["application_number","amount","currency"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_REQUIRED_IN_APP_aa3e99','Payment Required','payment','payment.required','in_app','Payment required | {{application_number}}','A payment of {{currency}} {{amount}} is required before application {{application_number}} can be submitted for assessment.','6debb8a2a987b23bb2e670e38767c016'),
('83ecfef2-efdb-4cee-976c-add3b8e48199','730d7381-e508-465f-8ee3-9447f43f0ccc',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RESUBMITTED_APPLICANT_EMAIL','Sent to the applicant after a resubmission is accepted by the server. (email)','application','application.resubmitted.applicant','email','Resubmission received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm that your resubmission of application {{application_number}}, submitted on behalf of {{company_name}} for authorisation as {{license_type}}, was received on {{resubmitted_at}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}{{#current_workflow_step}}
Current assessment stage: {{current_workflow_step}}{{/current_workflow_step}}

The resubmitted application will be reviewed to confirm that the matters previously raised have been addressed. Should any item remain outstanding, a further request will be issued through the Regulatory Portal.

No action is required from you at this time.

What happens next
The Authority will resume its assessment and will notify you of any further requirements, or of the determination, in due course.

Regards,
{{app_name}}','e5df05c9f9e3f02814b82faf7fb96eca'),
('8513dfc1-4cf7-48d8-9026-68161cbbbdbe','db06a601-6de1-4efe-9a70-e1128ca966b1',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_APPROVED_STEP_IN_APP_db06a6','Return Approved at Step','return','return.approved_step','in_app','Return {{return_name}} approved at {{step_name}}','Return {{return_name}} approved at step {{step_name}}.','04e48fd6924c26eead918d46449a3402'),
('851cb337-bafd-4615-9e2f-9584a32e0505','4c854a71-2540-4c93-a6aa-48f1fe8b27a8',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_STRESS_INDICATOR_TRIGGERED_EMAIL','A prudential stress indicator has been triggered. (email)','prudential_stress_indicator_triggered','prudential_stress_indicator_triggered','email','[Prudential] Stress indicator {{label}} triggered for {{entity_name}}','Stress indicator "{{label}}" ({{severity}}) was triggered for {{entity_name}}. Observed value {{observed_value}} vs threshold {{threshold_value}} on metric {{metric_key}}.','71d178e1313e932a08ccd4d142b98df3'),
('8573c5c6-8f02-4d4a-99c0-a31ce78bc050','d9a98c3c-5ce7-42e0-afcc-b46b34ae2000',2,'medium','["registration_reference","reviewer_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_COMMENT_SAVED_EMAIL_d9a98c','Registration Comment Saved (Email)','registration','registration.comment_saved','email','Reviewer remark recorded | {{registration_reference}}','We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

A remark has been recorded on the registration file by {{reviewer_name}} in the course of that review.

Remark
{{comments}}

Action required
Please sign in to the portal to review the remark in full and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','0470ac8744582b4c37cd442e37d25155'),
('85b024fd-10ed-447d-8832-a6066f722708','90b69541-8426-4274-bfdb-3cd007b11516',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_EDIT_REQUESTED_IN_APP_90b695','Return Edit Requested','return','return.edit_requested','in_app','Return reopened for editing | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been reopened for editing. Please sign in to make the required amendments and resubmit.','acc632fe04a30beb6d07955779a1e4ce'),
('85f84167-eb0b-4c46-9e69-9ef38a11d349','caf71d50-5197-406b-982a-f54b207497cc',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_NEAR_DUE_EMAIL','RFI response is due within 48 hours. (email)','application','application.rfi_near_due','email','Reminder: information required | {{application_number}}','We are writing further to the information request issued in connection with application {{application_number}}.

Our records indicate that a response to the outstanding items has not yet been received.

Action required
Please sign in to the Regulatory Portal and provide the requested information and supporting documents against each outstanding item.

Deadline
A response is required by {{due_date}}.

What happens next
Once your response is received, the Authority will continue its assessment. If a response is not received by the date stated, the application may be delayed or determined on the information currently available.

If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','23229d4a971cbb1c883b9921c5b48aab'),
('868ec42a-53a1-4991-90bb-a2b1d118495e','a32f4b0e-a014-40b1-9be0-ca5b53f31559',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_EMAIL_a32f4b','Regulator Comment / Query (Email)','regulator','regulator.comment_added_or_query_raised','email','Query raised | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A query has been raised by the reviewing officer in the course of the assessment.

Query
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the query in full and to provide the clarification or documents requested.

What happens next
Once your response is received, the Authority will continue its assessment of the application.

Regards,
{{app_name}}','1a1941e862d9322d423082cb50e5dcd5'),
('87474f22-14b2-480f-a2d2-d3f1f2a48b94','31d6f0c3-4e33-4f7e-ae1f-3108ab84d2b7',1,'medium','["recipient_name","entity_name","unique_id","assigned_by","portal_link","app_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ASSIGNED_PRE_SUBMISSION_EMAIL_31d6f0','Application Assigned (Pre-Submission)','application','application.assigned_pre_submission','email','Application {{unique_id}} assigned to you for pre-submission review','Hello {{recipient_name}},

The application "{{entity_name}}" ({{unique_id}}) has been assigned to you for pre-submission review by {{assigned_by}}.

Please review the draft and take the necessary action.

Open it here: {{portal_link}}

Regards,
{{app_name}}','c11942daca3d2fa764d9d11f3c22fb5e'),
('878ab255-670c-4d71-a4a8-a76b16183fc1','eb1d5987-a251-437b-bbed-f3eb6c9016dc',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_CORRECTION_REQUIRED_EMAIL','Sent to the applicant when correction is required (email)','registration','registration.correction_required','email','Action required: update registration {{registration_reference}}','Dear {{applicant_name}},

Your registration {{registration_reference}} requires updates.
Remarks: {{reviewer_comments}}

Please update and resubmit your registration here: {{portal_url}}/registration/update/{{registration_id}}','965dda70c16d109038a4e33215c43335'),
('87d96753-4bbe-4324-a655-fa565b7526eb','13ca8200-67d4-4a4b-b4ae-0ebb6b51a815',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_MORE_INFO_REQUESTED_EMAIL_13ca82','Registration More Info Requested (Email)','registration','registration.more_info_requested','email','Information required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

As part of that review, additional information is required before the request can be progressed.

{{#reviewer_comments}}Information required
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal and provide the information and supporting documents requested{{#reviewer_name}}, as set out by {{reviewer_name}}{{/reviewer_name}}.

What happens next
Once your response is received, the Authority will continue its review of your registration request.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','1caef62af61a7cd548bf2db8b4637538'),
('8832022d-c548-4006-80c6-b5357b1f50e1','58e66735-4115-46b1-8b19-d72c0abd4cc4',1,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RECEIVED_EMAIL_58e667','Registration Received (Applicant Email)','registration','registration.received','email','Registration Received: {{registration_reference}}','Hello {{applicant_name}},

We have received your registration ({{registration_reference}}). Our team will review it shortly.','6b64f156ffc0480f116715cd828216be'),
('8872731b-fac1-4f5f-a7c7-89321bbec8f4','688a27fa-fb56-4fb8-aac9-2f35a76e58cb',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_FILED_IN_APP','Licensing appeal lodged (in_app)','license_appeal','license_appeal.filed','in_app','Appeal lodged: {{appeal_reference}}','An appeal has been lodged against refused application {{application_number}}.','6b813a148ecfe10996d76f72e3634192'),
('88dd7c2d-83c0-4d60-88b6-02e5f8e60a2a','e8c014b7-7dcb-4359-9018-4f5d341b5676',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_ACKNOWLEDGED_IN_APP','Licensing appeal acknowledged (in_app)','license_appeal','license_appeal.acknowledged','in_app','Appeal {{appeal_reference}} acknowledged','Your appeal {{appeal_reference}} has been acknowledged and is under review.','3991310faed7315546ec37778ea20859'),
('89923144-bac7-4c34-a753-6207054c7ae2','ef126e3f-0d87-4589-8f82-5e442d21b80b',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_DISPATCH_FAILURE_REPEATED_EMAIL','Repeated dispatch failure for the same event (email)','system','system_health.dispatch_failure_repeated','email','Repeated dispatch failure: {{event_key}}','Event {{event_key}} has failed to dispatch {{failure_count}} times. Latest error: {{error_message}}.','14d40acdcbc28d9186b0983b8d590acc'),
('8a00c676-8524-442f-85b4-11661d0254b1','9e12435f-7576-4844-8a89-66b88c414741',3,'medium','["application_number","step_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SEND_BACK_EMAIL_9e1243','Application Sent Back (Email)','application','application.send_back','email','Application returned for correction | {{application_number}}','We are writing regarding application {{application_number}}, which has been reviewed by the Authority at the {{step_name}} stage.

The application cannot proceed in its current form and has been returned to you so that the matters identified during review may be addressed.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, and resubmit the application together with any revised or additional supporting documents.

What happens next
Once your resubmission is received, the Authority will resume its assessment from the point at which the application was returned.

Regards,
{{app_name}}','434411afc7c99936d42f017f0513d020'),
('8a0b7c6e-a23b-4135-951c-562e4df001c6','eb478351-0748-44e1-9fd3-86230681ac61',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_REMEDIATION_DUE_IN_APP','Remediation action due soon (in_app)','prudential','prudential.remediation_due','in_app','Remediation action due | {{entity_name}}','The remediation action "{{action_title}}" for {{entity_name}} is due by {{due_date}}. Please sign in to record progress or completion.','89bcedf4188b7e5fd0b5b26b885eccc3'),
('8a4121e1-b276-4c1c-b21f-f1b9962eff8f','c38ae0ad-df02-4c96-ac2f-f2dd09f29413',3,'low','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_RENEWAL_APPROVED_IN_APP','License renewal approved (in_app)','license','license.renewal_approved','in_app','Licence renewal approved | {{license_number}}','The renewal of licence {{license_number}} has been approved. The licence is now valid until {{new_valid_until}}.','8d53a0884404586cb1944f599d96938b'),
('8cd00ab7-291e-4977-a383-8c76347c3703','aa3e99d1-baff-4e19-b626-0ebbbfee6914',1,'medium','["application_number","amount","currency"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_REQUIRED_IN_APP_aa3e99','Payment Required','payment','payment.required','in_app','Payment required: {{application_number}}','A payment of {{amount}} {{currency}} is required for {{application_number}}.','3d7dd351f9935c54a0e21649903a9305'),
('8ce94c11-6332-4aba-aff8-6e400f263e1e','bba3d6fb-c816-4dc9-9a3e-94b656fbe823',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ALERT_CLOSED_IN_APP','A conduct alert was closed (in_app)','conduct_alert_closed','conduct_alert_closed','in_app','Alert closed: {{title}}','Alert {{alert_id}} closed. Reason: {{closure_reason}}.','1f27b6abb09fe30e4f6f5d54d49ee4e5'),
('8d6c7a30-ee07-4274-bb08-c1c954b34590','88e7b331-ed3e-4aa7-9dcc-08aa816c2f6d',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ESCALATION_RESOLVED_IN_APP','Prudential escalation resolved. (in_app)','prudential_escalation_resolved','prudential_escalation_resolved','in_app','Escalation resolved: {{entity_name}}','Prudential escalation for {{entity_name}} resolved. Decision: {{decision}}','7ec9e5c275fffb5eceb83aada18a55af'),
('8d7fcbf8-cc5c-49e8-adde-6edef81bcd4b','48f644da-14c3-433c-9538-17471c072727',3,'medium','["license_number","application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_CREATED_IN_APP_48f644','License Issued','license','license.created','in_app','Licence issued | {{license_number}}','Licence {{license_number}} has been issued following approval of application {{application_number}}. Please sign in to review the licence record and its conditions.','8c1c66c0a7e62bb86f14262ab859e304'),
('8deef257-1aa6-4de2-b4b6-ad05fdc2bb9a','1a493177-f3ae-4521-b048-7d70d0269d49',2,'medium','["full_name","email","entity_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_SECONDARY_USER_CREATED_EMAIL_1a4931','Secondary User Created (Email)','entity','entity.secondary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

Your access permits you to work on regulatory filings and correspondence for the entity in accordance with the permissions assigned to you by the entity''s primary user.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

If you were not expecting this notification, please contact the Authority or the primary user of your organisation without delay.

Regards,
{{app_name}}','e7018772a3cd5cc6b809c3adfb7f5a6d'),
('8ea50bfd-ec20-4a05-a80e-5aa4f12c566a','4ee1f445-355a-4431-8bee-72609f3434ce',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_TIER_ADVANCED_EMAIL','Escalation advanced to the next tier (email)','system','escalation.tier_advanced','email','Escalation {{escalation_ref}} now at tier {{current_tier}}','Escalation {{escalation_ref}} advanced to tier {{current_tier}} without acknowledgement. Source: {{source_reference}}.','df95fd1e7a7cef70c487bc6b68033d20'),
('8f35b196-852a-473c-9394-73c8a74c22b2','3519e82a-1f02-4841-8aef-b3df7176365e',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RESUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was resubmitted successfully. (in_app)','return','return.resubmitted.confirmation','in_app','Return resubmitted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) was resubmitted on {{resubmitted_at}} and is now awaiting review.','e3a832c2de87cebfbf06cd82b7fd581c'),
('8f69ca87-f0cf-4834-b541-b5496faf119f','101fb449-0510-4f4b-aecc-747e41021564',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMISSION_REQUESTED_IN_APP_101fb4','Resubmission Requested','application','application.resubmission_requested','in_app','Resubmission Requested: {{application_number}}','Your application {{application_number}} requires revisions. Remarks: {{comments}}','0715f6c0959ebd67d45feee6ab75acf0'),
('8f7f7fb7-04c6-4523-94f6-8eac2042789a','f20a2fe8-3b14-41e0-b4ed-152818740bbf',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_APPROVED_STEP_EMAIL_f20a2f','Registration Forwarded to Next Level (Email)','registration','registration.approved_step','email','Registration {{registration_number}} approved at step {{step_name}}','Dear {{applicant_name}},

Your registration {{registration_number}} has been approved at step "{{step_name}}" by {{actor_name}} and forwarded to the next level.

Remarks: {{comments}}

Portal: {{portal_url}}','4f3927048cb73342196c2a40e4c53033'),
('8fb28f03-34ff-435c-b12a-981c2ee4cd08','f9aec361-c1ed-4c23-a4ef-761148e3c795',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_EMAIL','Examination finding recorded (email)','prudential','prudential.examination_finding_recorded','email','Examination finding: {{entity_name}}','A {{severity_label}} examination finding was recorded for {{entity_name}}: {{finding_title}}.','8e065ab28fc63ec3cc00fcf0725a6b99'),
('90c27fce-6fef-4f03-b6a4-e0314c30b853','6ce75a5c-18ba-468c-be61-c17d3aba8ebd',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RETURNED_FOR_CORRECTION_IN_APP_6ce75a','Application Returned for Correction','application','application.returned_for_correction','in_app','Application {{application_number}} returned for correction','Reviewer requested corrections on application {{application_number}}. Please update and resubmit.','cf121e811374a75b89a4a3ed5e16db78'),
('927015c1-0755-4ad3-9ff4-e126f615cbb4','b635160a-9c8f-490f-8ab3-72967fb64c1e',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RESUBMISSION_REQUESTED_EMAIL_b63516','Return Resubmission Requested (Email)','return','return.resubmission_requested','email','Resubmission required | {{unique_id}}','We are writing regarding the regulatory return recorded under reference {{unique_id}}.

Following review, a resubmission of the return is required before it can be accepted by the Authority.

{{#reason}}Matters to be addressed
{{reason}}

{{/reason}}Action required
Please sign in to the Regulatory Portal, address the matters identified and resubmit the return for the period.

What happens next
The resubmitted return will be reviewed on receipt. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','da245eb7e2032a6bbb8e12980b8fb09f'),
('9293d40a-4ba1-45ee-bb0c-9989b23dbc0f','15050c44-d0b6-41cd-b80a-cbc19226d44a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_OUTCOME_RELEASED_EMAIL','Complaint outcome released (email)','conduct','complaint.outcome_released','email','Outcome for complaint {{complaint_number}}','The outcome for complaint {{complaint_number}} is now available: {{outcome}}.','6bf98498036c4e3827df9f2790e4a99c'),
('9304e0cd-16d9-4222-9c02-247c00985af3','9e12435f-7576-4844-8a89-66b88c414741',2,'medium','["application_number","step_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SEND_BACK_EMAIL_9e1243','Application Sent Back (Email)','application','application.send_back','email','Application returned for correction | {{application_number}}','We are writing regarding application {{application_number}}, which has been reviewed by the Authority at the {{step_name}} stage.

The application cannot proceed in its current form and has been returned to you so that the matters identified during review may be addressed.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, and resubmit the application together with any revised or additional supporting documents.

What happens next
Once your resubmission is received, the Authority will resume its assessment from the point at which the application was returned.

Regards,
{{app_name}}','434411afc7c99936d42f017f0513d020'),
('93bf0d53-55f2-4f05-9886-f44ffe2e0b9d','6d9cbb84-d11d-4e2e-8b64-cc9521d18824',2,'medium','["return_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_IN_APP_6d9cbb','Return Changes Requested','compliance','compliance.return_rejected_or_changes_requested','in_app','Correction required | {{return_name}}','Corrections are required to the regulatory return {{return_name}}. Please sign in, address the matters raised and resubmit the return.','c475ef3e8e1bc425356a798b1a5c331c'),
('941d1353-48c7-4dae-a58d-e37455f2e922','c75afdc1-66bb-4ec3-8544-ca1af7c59e1f',1,'medium','["application_number","step_name","status","comments","recipient_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_APPROVED_STEP_EMAIL_c75afd','Application forwarded to next level (email)','application','application.approved_step','email','Your application {{application_number}} has moved to the next review level','Hello {{recipient_name}},

Your application {{application_number}} has been reviewed at "{{step_name}}" and forwarded to the next review level.

Current status: {{status}}
Remarks from reviewer: {{comments}}

We will notify you of further updates as the review progresses.

Thank you.','d39c3a6bbb594232339557626fc7721f'),
('949bbf23-d73a-4047-90bd-85497426e5d0','8de492d5-e86d-44ea-97fa-57a030ef0401',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_BREACH_WARNING_IN_APP','Prudential warning (in_app)','return','return.breach_warning','in_app','Prudential warning: {{metric_key}}','Return {{return_id}} triggered a warning on {{metric_key}} ({{value}} vs {{threshold_value}}).','d527ff0c45e79d2edfa83e7328451431'),
('95c9e209-5832-420a-a977-8dbe35674d08','101fb449-0510-4f4b-aecc-747e41021564',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RESUBMISSION_REQUESTED_IN_APP_101fb4','Resubmission Requested','application','application.resubmission_requested','in_app','Resubmission required | {{application_number}}','Application {{application_number}} requires resubmission. Please review the matters raised in the Regulatory Portal, correct the application and resubmit it.','d5835a8f4b882bf189d10b5ed63a7290'),
('96550eff-bfbf-487f-ae89-3715ebdcba2d','a6f88ea1-06a7-41fa-9e5a-d61ddeaefcab',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMITTED_REVIEWER_IN_APP','Sent to assigned workflow reviewers / sector regulators when an applicant resubmits. (in_app)','application','application.resubmitted.reviewer','in_app','Application Resubmitted for Review - {{application_number}}','{{applicant_name}} has resubmitted application {{application_number}}. It is awaiting your review at step "{{current_workflow_step}}".','c82ecac3d003566ee3cfb60c05e8aa18'),
('96c6de4a-aea9-453f-8065-b1784e8b14ac','448565ee-27cb-463a-b692-b2366a460253',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_FINAL_REJECTED_IN_APP','Triggered when a registration is finally rejected (in_app)','registration','registration.final_rejected','in_app','Registration not approved | {{registration_reference}}','The Authority has concluded its review of registration {{registration_reference}}. The request has not been approved. Please sign in to review the reasons recorded.','dace7df5d567ebc64e3103c730a227e8'),
('96e39414-9781-474c-a87a-263b748009fd','aed04941-7a1b-4e01-b0ed-3838a0a1976f',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMISSION_REQUESTED_IN_APP_aed049','Return Resubmission Requested','return','return.resubmission_requested','in_app','Resubmission requested for {{return_name}}','Resubmission requested for return {{return_name}}.','0d164b2fc446e61f6415fea81b2edb9f'),
('97ab56bd-094e-4ba1-a8af-646b235871d4','4bddb1d6-c9ce-4e3d-8379-e88d3618de42',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_INVESTIGATION_OPENED_IN_APP','A conduct investigation was opened (in_app)','conduct_investigation_opened','conduct_investigation_opened','in_app','Investigation opened: {{allegation}}','Investigation opened for {{entity_name}}.','4462dacacdcfec01c453f89922ee4c55'),
('9818cf4b-3dff-444d-bb54-6b47735aacd4','073f693f-c609-4b53-830e-362981883095',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_OUTCOME_RELEASED_IN_APP','Complaint outcome released (in_app)','conduct','complaint.outcome_released','in_app','Complaint outcome issued | {{complaint_number}}','The outcome of complaint {{complaint_number}} has been issued: {{outcome}}. Please sign in to review the communication in full.','c70eb2374c889bbff87df7539d04b8c5'),
('981fb74f-d400-4fae-8d85-b2ccbd3e764c','c39a3ec2-ceaf-4421-a3ad-f7bdbb5bb884',1,'medium','["license_number","license_type","entity_name","valid_until","days_until_expiry","app_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRING_SOON_OFFICER_EMAIL_c39a3e','License Expiring (Officer)','license','license.expiring_soon_officer','email','License {{license_number}} expiring in {{days_until_expiry}} days','Dear Officer,

License {{license_number}} ({{license_type}}) for {{entity_name}} is expiring on {{valid_until}} ({{days_until_expiry}} days remaining).

Please coordinate renewal proceedings if applicable.

Regards,
{{app_name}}','d6bb6968ad11a55465ed3f8c2258bff5'),
('9867442a-731c-48eb-bbd3-a4bc0481c1be','3e38203d-0665-4230-944e-33b14d6296e8',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SUBMITTED_APPLICANT_IN_APP','Confirmation email to the applicant after successful application submission. (in_app)','application','application.submitted.applicant','in_app','Application submitted | {{application_number}}','Your {{license_type}} application {{application_number}} was submitted on {{submitted_at}} and is now under review. No action is required at this time.','9e4ee01123c90228044c89a69b103409'),
('98ac3a2d-a293-413b-b6cc-379dc5eb4269','e74f1bd3-33e4-471c-9b11-35a8de56a7e0',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_ASSIGNED_IN_APP','A conduct action was assigned (in_app)','conduct_action_assigned','conduct_action_assigned','in_app','Action assigned: {{title}}','You have been assigned a supervisory action: {{title}} (due {{due_date}}).','ce9b77722c70a3dea1d88761f669c72f'),
('98bc8094-0359-4fde-a289-541b50504bf3','af9de172-2a21-497c-91d3-4e64e3b8595a',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_REJECTED_IN_APP_af9de1','Application Rejected','application','application.rejected','in_app','Determination issued | {{application_number}}','A determination has been issued on application {{application_number}}: the application has not been approved. Please sign in to the Regulatory Portal to review the formal communication.','8bf531a71394497c458444da28b46fd2'),
('98f4af8b-f587-453a-88be-494b5f499176','5d67ec95-76f0-4aa1-85d5-e24218eaad5d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_SEND_BACK_EMAIL_5d67ec','Registration Sent Back (Email)','registration','registration.send_back','email','Registration {{registration_number}} sent back','Dear {{applicant_name}},

Your registration {{registration_number}} has been sent back by {{actor_name}} at step "{{step_name}}".

Remarks:
{{comments}}

Portal: {{portal_url}}','a1cc6675ffbbb41a29f62936fa33892b'),
('99424d13-9697-4263-b142-4bd4b0aef080','d5bcd523-376c-4a1e-97af-34c9c6b98f6f',3,'medium','["application_number","reviewer_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_COMMENT_SAVED_EMAIL_d5bcd5','Application Comment Saved (Email)','application','application.comment_saved','email','Reviewer query recorded | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under review by the Authority.

A remark has been recorded on the application file by {{reviewer_name}} as part of the assessment.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark in full and to provide any clarification requested. Where a formal information request accompanies the remark, the required response and supporting documents should be submitted through the portal.

What happens next
The Authority will continue its assessment once any clarification requested has been received.

Regards,
{{app_name}}','97221a0ba5b26ff6a083ff476faef7ca'),
('99433e50-9df6-48a8-995b-39f7eb794601','f53595b0-7483-446c-9a7a-98824b5786e0',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_SEND_BACK_IN_APP_f53595','Return Sent Back','return','return.send_back','in_app','Return returned for correction | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been returned for correction at the {{workflow_step_name}} stage. Please sign in to review the remarks and resubmit.','9c5a255a8e4bd4f717c77c867981bded'),
('994b703f-a360-42d3-9975-a3c59964048e','48f1754c-91a5-4601-9ce9-e4c4f260206b',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMITTED_REVIEWER_EMAIL','Sent to assigned workflow reviewers / sector regulators when an applicant resubmits. (email)','application','application.resubmitted.reviewer','email','Application Resubmitted for Review - {{application_number}}','Hello {{reviewer_name}},

The applicant has resubmitted an application that requires your review.

Applicant: {{applicant_name}} ({{applicant_email}})
Application Number: {{application_number}}
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Resubmitted At: {{resubmitted_at}}
Current Step: {{current_workflow_step}}
Previous Status: {{previous_status}}

Applicant Comments: {{resubmission_comments}}

Please open the application to continue the review.

Regards,
{{company_name}}','8c87a961291ec05f9d98ad44b706cf19'),
('996e84f2-2ff6-4335-9882-1bba53251858','713f5c7f-ede7-46a3-942f-cf04b1ab7c55',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ACTION_OVERDUE_EMAIL','A prudential remediation action is overdue. (email)','prudential_action_overdue','prudential_action_overdue','email','[Prudential] Overdue action: {{action_title}}','Prudential action "{{action_title}}" for {{entity_name}} is overdue.','99d17f38788e227fd579c6e033c855cf'),
('99a1324e-de8b-4498-bcb7-06d679d64c83','a60edd43-3fd9-4731-ab20-a766c9bd0f81',3,'medium','["full_name","email","entity_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENTITY_PRIMARY_USER_CREATED_EMAIL_a60edd','Primary User Created (Email)','entity','entity.primary_user_created','email','Portal access granted | {{entity_name}}','Dear {{full_name}},

We are writing to confirm that you have been granted primary portal access for {{entity_name}} on the Regulatory Portal. Your account is registered against the email address {{email}}.

As the primary user, you are able to submit and manage regulatory filings for the entity, respond to requests from the Authority and administer access for additional users of your organisation.

Action required
Please sign in to the Regulatory Portal using the email address above. Where a temporary password was issued to you, you will be required to set a new password on first sign-in. Please do not share your credentials with any other person.

What happens next
Once signed in, please review the entity particulars held by the Authority and confirm that the contact details recorded are correct.

If you were not expecting this notification, please contact the Authority without delay.

Regards,
{{app_name}}','8f19e60f9c763088babd0ea7365ffd69'),
('99c2d7e9-9c45-493c-9a1a-1bdd9eab1b66','f53595b0-7483-446c-9a7a-98824b5786e0',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_SEND_BACK_IN_APP_f53595','Return Sent Back','return','return.send_back','in_app','Return returned for correction | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been returned for correction at the {{workflow_step_name}} stage. Please sign in to review the remarks and resubmit.','9c5a255a8e4bd4f717c77c867981bded'),
('99cf450c-3cc8-4100-9840-05835f670a37','3e1663b7-fa98-4454-b029-955cc7faeec8',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_FINAL_REJECTED_EMAIL','Triggered when a registration is finally rejected (email)','registration','registration.final_rejected','email','Registration outcome | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding registration request {{registration_reference}}.

The Authority has concluded its review of the request and the registration has not been approved.

{{#reviewer_comments}}Reasons recorded by the Authority
{{reviewer_comments}}

{{/reviewer_comments}}Action required
No action is required from you in respect of this request. You may submit a fresh registration request once the matters recorded above have been addressed.

What happens next
Where you consider that the outcome should be reconsidered, please contact the Authority quoting reference {{registration_reference}}.

Regards,
{{app_name}}','79c3d5a96907032cb95148729d050bf7'),
('99d72563-4149-4306-a83e-97b956390ef3','0ff14ce0-961a-4f71-91ac-fe2a9ac8843d',1,'medium','["return_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_REVIEWED_EMAIL_0ff14c','Return Reviewed (Email)','compliance','compliance.return_reviewed','email','Return reviewed: {{return_name}}','Your return ({{return_name}}) has been reviewed. Remarks: {{comments}}','1046d406b7c4d8ed89e7433707e6aa2f'),
('9a043281-0fde-44fd-a715-8968f48c676a','34af6307-5419-4037-8f44-05cbb41752ab',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_THEMATIC_REVIEW_CREATED_IN_APP','A thematic review was created (in_app)','conduct_thematic_review_created','conduct_thematic_review_created','in_app','Thematic review created: {{title}}','Thematic review {{title}} created.','1162838f542ef7504fe82e63cbe693d1'),
('9a6993ba-91e6-4d36-b2c1-8586e5925806','d95c25b7-2f2c-4094-a73d-b353536784af',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_BREACH_CRITICAL_IN_APP','Prudential breach (in_app)','return','return.breach_critical','in_app','Prudential threshold breach recorded','A reported indicator ({{metric_key}}) has breached its applicable threshold: reported {{value}} against {{threshold_value}}. Please sign in to review the position; a supervisory communication may follow.','993894cbf87ad3d48f3704415565408a'),
('9aaa3b0f-06bc-4996-a89a-f951a5ec13b2','43985ea7-b5bc-4788-98a5-c88a82688fb8',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_ACTION_TAKEN_IN_APP','Triggered when any workflow action is taken on a registration (in_app)','registration','registration.action_taken','in_app','Registration update | {{registration_reference}}','{{reviewer_name}} recorded the action "{{action_name}}" on registration {{registration_reference}} at the {{step_name}} stage.{{#reviewer_comments}} Remarks: {{reviewer_comments}}{{/reviewer_comments}}','f503b409a41ca0a24d90a46d10adb11f'),
('9adcb174-2225-4bc1-9e06-0f8377e7c206','d3b46eee-6ed1-49a8-ae5b-d34b6f79d901',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_COMMENT_ADDED_EMAIL','Notify the opposite party when a new return comment is added. (email)','return','return.comment_added','email','Remark recorded on return | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}.

A remark has been recorded on the return file by {{actor_name}} in the course of review.

{{#action_comments}}Remark
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review of the return once any clarification requested has been received.

Regards,
{{app_name}}','e8d1a31ef356b79c273c5947efd29f6c'),
('9b06342a-835b-41e2-b5d6-c3e096a66e2c','28841d8e-4b76-4f13-b210-9c2587afea54',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_CORRECTION_REQUIRED_IN_APP','Sent to the applicant when correction is required (in_app)','registration','registration.correction_required','in_app','Correction required for registration {{registration_reference}}','Please update your registration {{registration_reference}}.','8c8a1aa190d17e25f235d7189c9ee36d'),
('9b153523-5ee1-4d14-a118-2eb32eed09f0','0e7a3785-7d6d-4949-8e25-da90127104cb',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_INVESTIGATION_OVERDUE_EMAIL','Complaint investigation past its SLA (email)','conduct','complaint.investigation_overdue','email','Overdue investigation: {{complaint_number}}','The investigation of complaint {{complaint_number}} is overdue (SLA {{sla_due_at}}).','96714f2986313c7404fd92394f68aaae'),
('9b3486f2-a7c3-4fea-8f00-696e5ff5ad3a','a842ea5e-7117-4743-8b25-330e8c35e6f7',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_FAILED_EMAIL_a842ea','Payment Failed (Email)','payment','payment.failed','email','Payment not accepted | {{application_number}}','We are writing regarding the payment recorded against application {{application_number}}.

The payment has not been accepted and the prescribed fee therefore remains outstanding. The application cannot proceed until a valid payment has been received and verified.

{{#comments}}Reason recorded
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, open application {{application_number}} and complete the payment again, or upload valid payment evidence where payment was made outside the portal.

What happens next
Once a valid payment has been received and verified, the application will proceed to assessment. If you believe the payment was made correctly, please contact the Authority quoting application number {{application_number}}.

Regards,
{{app_name}}','4d7ef572d9a01f3312c43417c2e289b2'),
('9b65e09d-0780-435c-84af-7c9d8937ecae','085a113f-3258-4523-908e-ecca48ed090a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_ASSIGNED_IN_APP','Examination team assignment (in_app)','prudential','prudential.examination_assigned','in_app','Examination assigned: {{entity_name}}','You have been assigned to the {{examination_type}} examination of {{entity_name}} starting {{start_date}}.','ced74b443599bd419f5ebdaea50006bd'),
('9b93f834-0ceb-4702-a08c-f4f103f90805','20286196-395a-4f58-89da-5d229c740dab',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_APPROVED_EMAIL','Prudential assessment approved. (email)','prudential_assessment_approved','prudential_assessment_approved','email','[Prudential] Assessment approved for {{entity_name}}','Prudential assessment for {{entity_name}} was approved with overall rating {{overall_rating}}.','f917214fa03890d7905eb76abb769817'),
('9bd1409b-483a-4da6-92bd-0c99793a0467','5d67ec95-76f0-4aa1-85d5-e24218eaad5d',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_SEND_BACK_EMAIL_5d67ec','Registration Sent Back (Email)','registration','registration.send_back','email','Registration returned for further action | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}, which has been returned at the {{step_name}} stage{{#reviewer_name}} by {{reviewer_name}}{{/reviewer_name}}.

{{#reviewer_comments}}Remarks recorded
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal to review the remarks recorded and to take the action indicated.

What happens next
The review of the registration request will continue once the matters identified have been addressed.

Regards,
{{app_name}}','d4e199f77b6329b37a0b393cc78a0583'),
('9beb3d55-af20-4e08-8f96-7a9f35142772','0694756f-368e-4469-81ba-164781fae241',2,'medium','["license_number","new_valid_until"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_RENEWAL_APPROVED_EMAIL_069475','License Renewal Approved','license','license.renewal_approved','email','Licence renewal approved | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has considered your renewal request and the renewal has been approved. The licence is now valid until {{new_valid_until}}.

Action required
Please sign in to the Regulatory Portal to review the updated licence record and to download the renewed certificate once it is available.

What happens next
The conditions attaching to the licence continue to apply. Please continue to meet the applicable reporting obligations and to notify the Authority of any material change to your particulars. A further renewal reminder will be issued in advance of the next renewal date.

Regards,
{{app_name}}','679b207fb3face91a1a160c30efd7c5d'),
('9c0a2cd3-e76a-474f-9f41-fbbf8d9f9987','89b0b722-915c-4e1b-aefe-b13cd24a107e',3,'medium','["license_number","application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_CREATED_EMAIL_89b0b7','License Issued (Email)','license','license.created','email','Licence issued | {{license_number}}','We are writing to confirm that, following approval of application {{application_number}}, licence number {{license_number}} has been issued by the Authority.

Action required
Please sign in to the Regulatory Portal to review the licence record, including its effective date, period of validity and any conditions attaching to it.

What happens next
The licence certificate will be made available in the portal. You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations, and to notify the Authority of any material change to the particulars provided in your application.

Regards,
{{app_name}}','04bfec85271e4ef22658c9002fa229e3'),
('9c17b897-fbfb-4d97-8b4a-49f8c48056fb','b2e4f4d0-c8d6-4090-8373-a072ef32edc7',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RESUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was resubmitted successfully. (email)','return','return.resubmitted.confirmation','email','Resubmitted return received | {{return_unique_id}}','We are writing to confirm that the resubmitted regulatory return {{return_name}}, reference {{return_unique_id}}, was received by the Authority on {{resubmitted_at}}{{#actor_name}} following submission by {{actor_name}}{{/actor_name}}.

The return will be reviewed to confirm that the matters previously raised have been addressed.

Action required
No action is required from you at this time.

What happens next
The Authority will resume its review of the return and will notify you if any further correction or clarification is required.

Regards,
{{app_name}}','e0cb5ec8edb835b7048ad9c0e0eb1e47'),
('9c539d50-c4e4-4001-8d13-ee20682d90f1','6341d290-7a83-427a-8234-fcb38f4a5291',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_EMAIL','A regulator message was sent on a communication thread (email)','communications','correspondence.external_message_sent','email','Correspondence issued | {{reference}}','We are writing to advise that the Authority has issued a communication to you under reference {{reference}}.

Subject: {{subject}}

For reasons of confidentiality, the content of the communication is available securely in the Regulatory Portal rather than in this email.

Action required
Please sign in to the Regulatory Portal and open the correspondence thread bearing reference {{reference}} to read the communication in full and to note any action or deadline stated in it.

What happens next
Where a response is required, it should be submitted through the same correspondence thread so that the Authority''s records remain complete.

Regards,
{{app_name}}','0f82de8649d8e8297c35188ed5b651fd'),
('9c6ef656-bad0-4fad-b673-756cf4214249','89b0b722-915c-4e1b-aefe-b13cd24a107e',2,'medium','["license_number","application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_CREATED_EMAIL_89b0b7','License Issued (Email)','license','license.created','email','Licence issued | {{license_number}}','We are writing to confirm that, following approval of application {{application_number}}, licence number {{license_number}} has been issued by the Authority.

Action required
Please sign in to the Regulatory Portal to review the licence record, including its effective date, period of validity and any conditions attaching to it.

What happens next
The licence certificate will be made available in the portal. You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations, and to notify the Authority of any material change to the particulars provided in your application.

Regards,
{{app_name}}','04bfec85271e4ef22658c9002fa229e3'),
('9c826034-f293-45d6-8981-77405ae40fa1','3a51dfb7-a433-44e9-b159-c1c2488b99b9',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_CREATED_IN_APP','Escalation raised on the shared spine (in_app)','system','escalation.created','in_app','Escalation raised: {{escalation_ref}}','A {{severity}} escalation ({{escalation_type}}) was raised for {{source_reference}}. Acknowledgement due {{acknowledgement_deadline}}.','d62d98c8e2267316437db546e23b2706'),
('9ce97eab-ba22-458c-afab-9325fcb9b3ef','66d1a9c7-06b5-4893-8232-5a2342b60490',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_RESPONSE_RECEIVED_IN_APP','Fired when a licensee response is recorded on an enforcement case. (in_app)','enforcement','enforcement.response_received','in_app','Response received | {{enforcement_case_number}}','Your response in enforcement case {{enforcement_case_number}} has been received and recorded. No action is required at this time.','560116391dc72a39b199e7e381052090'),
('9d676a12-0ba8-4b76-b13e-087f5d6b5e0e','cef39bfa-bd8e-4394-b5c0-fb09421d41ad',2,'medium','["full_name","entity_name","email"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_PRIMARY_USER_CREATED_IN_APP_cef39b','Primary User Created','entity','entity.primary_user_created','in_app','Portal access granted | {{entity_name}}','{{full_name}} has been granted primary portal access for {{entity_name}}. Sign-in details have been issued to {{email}}.','2008030dc8963a139af7109e3b2cceba'),
('9d814e86-7736-4465-b48c-0f5643cdfd9b','c38ae0ad-df02-4c96-ac2f-f2dd09f29413',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWAL_APPROVED_IN_APP','License renewal approved (in_app)','license','license.renewal_approved','in_app','License {{license_number}} renewed','License {{license_number}} renewed until {{new_valid_until}}.','1464383dc89164c160306c09a205c0f7'),
('9dee8265-1145-4ca6-9274-4769f0e03a66','e4cafbfc-67f8-44b3-9ba3-5a9a9e9d5580',1,'medium','["return_name","actor_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_SUBMITTED_IN_APP_e4cafb','Return Submitted','compliance','compliance.return_submitted','in_app','Return submitted: {{return_name}}','Return {{return_name}} was submitted by {{actor_name}}.','66f3732e4b56c1e1934c795af946eb9c'),
('9e014358-9c5b-4c05-ad41-7030eeee522c','a837fd3f-f926-4936-a3a7-3c9cfaf97720',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_REVIEWER_IN_APP','Notification to workflow reviewers when a new application is assigned for review. (in_app)','application','application.submitted.reviewer','in_app','New Application Assigned for Review','New application {{application_number}} from {{applicant_name}} is awaiting review at step "{{current_workflow_step}}".','545ed6d4cc038000639b4f08e32de37a'),
('9e3528ab-1a9c-4f43-8fe2-7f8f92fd235c','880e6273-e5b0-4b9d-aa8f-338825cd4e49',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_CERTIFICATE_ISSUED_EMAIL','Licence certificate issued (email)','licensing','license.certificate_issued','email','Licence certificate available | {{license_number}}','We are writing to advise that the licence certificate for licence number {{license_number}} has been issued and is now available to you.

Action required
Please sign in to the Regulatory Portal to download and retain a copy of the certificate for your records.

What happens next
The certificate confirms the licence number, its effective date and its period of validity. Where the licence is subject to renewal, the Authority will notify you in advance of the applicable renewal date. Please continue to observe the conditions of the licence and the applicable reporting obligations.

Regards,
{{app_name}}','6fbbfbf9aaaec17cd2c7755b08f8bacf'),
('9e8ff9e3-2a91-48a5-b308-425059b1a712','7a997112-ff6c-4fc9-9da9-d9ddad1547d4',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_SCHEDULED_DELIVERED_EMAIL','Scheduled report delivered (email)','reporting','report.scheduled_delivered','email','Report delivered: {{report_name}}','Your scheduled report "{{report_name}}" for {{period}} has been delivered ({{record_count}} rows, {{export_format}}).','30e3bd957d9475900f4d6125fced6cc4'),
('9ea3f609-3b2c-4f84-b404-7276616696b3','17cde4b4-8293-410f-971b-80cc18dfb6d1',1,'medium','["license_number","initiated_by_name","new_valid_until"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWAL_REQUESTED_IN_APP_17cde4','License Renewal Requested (In-App)','license','license.renewal_requested','in_app','Renewal requested for {{license_number}}','{{initiated_by_name}} requested renewal of {{license_number}} until {{new_valid_until}}.','91320c99bba4cf9dd784f5904176aba7'),
('9f3e1248-131a-4823-bf16-c06d23c75395','b36ab030-5f48-4e7b-afd2-0095a0c417d5',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_ACKNOWLEDGED_IN_APP','Complaint acknowledgement to complainant (in_app)','conduct','complaint.acknowledged','in_app','Complaint acknowledged | {{complaint_number}}','Your complaint has been received and registered under reference {{complaint_number}}. No action is required at this time.','5880c0481c585742b3605a8616bbd876'),
('a06e9515-4fbe-4a31-bc88-57e430c673dc','2931afbe-45bd-4318-b1bd-21ad24f6e996',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_VARIED_IN_APP','Licence variation approved (in_app)','licensing','license.varied','in_app','Licence varied: {{license_number}}','Licence {{license_number}} has been varied. {{variation_summary}}','25c6976190a16ccf49e8e590099349bc'),
('a09576dd-a4b7-49c6-a1b9-4462b11927e0','3772a9d5-6def-4be8-9d3b-197bcc7421df',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_CYCLE_ASSESSMENT_OPENED_IN_APP','The cycle scheduler opened a new Fit & Proper reassessment. (in_app)','fp_cycle_assessment_opened','fp_cycle_assessment_opened','in_app','Cycle reassessment opened','A new cycle-based reassessment was opened automatically.','78964f4ebed65d8a02a2a1d2e378c347'),
('a0e515e0-04b8-4813-9bc3-0e8ee5adb9b8','ccd6e8d2-f815-4285-b562-929136bdd3bf',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','NOTIFICATION_TEMPLATE_PUBLISHED_IN_APP','Notification template version published (in_app)','administration','notification_template.published','in_app','Template published: {{template_name}}','Notification template "{{template_name}}" version {{version}} was published by {{actor_name}}.','e5f545ccbbcf5d5289a9796e0f501104'),
('a107eead-1a0d-448c-805c-5d7b3d0aebb7','3beb607c-90a7-430a-bcf3-8534500636fd',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_PQ_INVITATION_IN_APP','Personal questionnaire invitation issued (in_app)','fit_and_proper','fp.pq_invitation','in_app','Fit and proper questionnaire required | {{source_reference}}','A fit and proper questionnaire is required for {{individual_name}} in connection with {{source_reference}}. Please complete it by {{due_date}}.','27a491d4f52b954606f48e9657dd61c6'),
('a1153efd-606f-4c78-acb8-aff0924573cb','f42c76ab-4893-463c-a844-1c3496f1d05f',3,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_RECEIVED_IN_APP_f42c76','Payment Received','payment','payment.received','in_app','Payment received | {{application_number}}','A payment of {{currency}} {{amount}} has been received for application {{application_number}}{{#receipt_number}} under receipt {{receipt_number}}{{/receipt_number}}. Verification by the Authority is pending.','7f9aab587c746a4151c19b837dcba087'),
('a16316e0-576f-46ad-99b8-4eb9378045ac','41bf2e82-8e06-48d0-8b4d-40feeddfbc9c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','FP_CONDITION_REMINDER_IN_APP','A Fit & Proper determination condition is due soon. (in_app)','fp_condition_reminder','fp_condition_reminder','in_app','Fit and proper condition due shortly','A condition arising from a fit and proper determination is due by {{due_date}}. Please sign in to review the requirement and record your evidence of compliance.','9cdecf2c084f55a7082fd14f90fac256'),
('a1826730-6665-4f5b-8748-0367227baab1','f3c3d968-4720-49b0-91f9-5e3beac26e89',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_ASSESSMENT_ASSIGNED_EMAIL','Fit and proper assessment assigned (email)','fit_and_proper','fp.assessment_assigned','email','F&P assessment assigned: {{individual_name}}','You have been assigned the fit and proper assessment for {{individual_name}}.','96065f18fc0a79e4572ba2387b762035'),
('a1b85e45-5124-4650-b729-490fe327444f','fab404e6-8c08-4bc1-9323-d9177b3995c9',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_DECISION_DISPATCHED_IN_APP','Decision dispatched to applicant (in_app)','licensing','application.decision_dispatched','in_app','Decision issued | {{application_number}}','The decision on application {{application_number}} has been issued. Outcome: {{outcome}}. Please sign in to the Regulatory Portal to review the formal decision.','deafe83df34438d2ec11a9f6a62e8d54'),
('a1dbc68b-1dcf-4864-b2a6-a447de4db54e','9fc29a83-0cb3-4382-b70d-d16ce4df0ea6',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RFI_RAISED_EMAIL','A reviewer requested more information on an application. (email)','application','application.rfi_raised','email','Information required | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under assessment by the Authority.

As part of our review, additional information is required before the assessment can continue.{{#item_count}} A total of {{item_count}} item(s) have been raised for your attention.{{/item_count}}

{{#summary}}Summary of the request
{{summary}}

{{/summary}}Action required
Please sign in to the Regulatory Portal, open the information request recorded against application {{application_number}}, and provide a response to each item together with any supporting documents.

{{#due_at}}Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

{{/due_at}}What happens next
Once your response is received it will be reviewed and, where the information provided is sufficient, the assessment of your application will continue.

Regards,
{{app_name}}','a62bd3910cced6b7537e7c45a71ae17b'),
('a1e093d1-ebb2-4552-a3ed-f7a15bffd9bf','a9041f9b-a5ae-4439-8ed5-38d814a33981',2,'medium','["registration_reference","applicant_name","login_url"]',NULL,'2026-08-22T10:00:22.17545+00:00','2026-08-22T10:00:22.17545+00:00','REGISTRATION_APPROVED_IN_APP_a9041f','Registration Approved','registration','registration.approved','in_app','Registration Approved','Your registration {{registration_reference}} has been approved. You can now sign in at {{login_url}}.','56152c35e45b05f0a3818cd5a6b879ff'),
('a2478817-a97a-475e-9798-45f35995d469','f9aec361-c1ed-4c23-a4ef-761148e3c795',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_EMAIL','Examination finding recorded (email)','prudential','prudential.examination_finding_recorded','email','Examination finding recorded | {{entity_name}}','We are writing in connection with the examination undertaken by the Authority in respect of {{entity_name}}.

A finding has been recorded and made available to the entity for response. The finding is titled "{{finding_title}}" and has been assessed as {{severity_label}}.

Action required
Please sign in to the Regulatory Portal to review the finding in full and to provide the entity''s response, including any remedial action taken or proposed and the timeframe for its completion.

What happens next
The Authority will consider the entity''s response and will advise whether further action, including a remediation requirement, is necessary. The supporting examination material is not reproduced in this email and remains available securely in the portal.

Regards,
{{app_name}}','a7442575397e2e9e1436ce299a1d6c12'),
('a2742547-9c9c-4eef-8dac-b49f4bb38397','41bb6a31-af12-4643-bcb2-52ba81e37f69',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_CASE_CLOSED_EMAIL','Fired when an enforcement case is closed. (email)','enforcement','enforcement.case_closed','email','Enforcement case closed | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been closed by the Authority.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case, save for any continuing obligation previously imposed on you and recorded in the Regulatory Portal.

What happens next
The matter and its outcome will remain on the Authority''s records and may inform its ongoing supervision. Please quote enforcement case {{enforcement_case_number}} in any further correspondence concerning this matter.

Regards,
{{app_name}}','184f1219e620d9cc00bf597a73a1e6f6'),
('a2d8e2c4-3938-4c24-8e28-e38ad53cfafd','dcb12637-7ff1-494b-8d6c-f428dfa99d2e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_INTERNAL_PARTICIPANT_ADDED_EMAIL','An internal colleague was added to a thread (email)','communications','correspondence.internal_participant_added','email','You were added to a communication thread','{{actor}} added you to {{reference}} — {{subject}}','a4f1b590271f8350733b498d0228f35c'),
('a347b0dc-065a-4b17-8e7b-d7988ff704e7','3a9300fa-98d4-407a-afa9-dc2588f1963f',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_INVESTIGATION_CLOSED_IN_APP','A conduct investigation was closed (in_app)','conduct_investigation_closed','conduct_investigation_closed','in_app','Investigation closed','Investigation {{investigation_id}} closed. Outcome: {{outcome}}.','e08ea30774c8d794677ab895dcb4b315'),
('a355eaf1-e1c6-428d-a537-7206c4644627','90b69541-8426-4274-bfdb-3cd007b11516',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_EDIT_REQUESTED_IN_APP_90b695','Return Edit Requested','return','return.edit_requested','in_app','Return reopened for editing | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been reopened for editing. Please sign in to make the required amendments and resubmit.','acc632fe04a30beb6d07955779a1e4ce'),
('a3ccd6fc-4241-4d51-a74f-7a92279f0e4b','f79407a9-bf39-4ce9-822e-23787b4c19d0',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_CONFIGURATION_UPDATED_EMAIL','SLA / escalation configuration changed — notifies only team leads mapped to the affected process_type. (email)','sla','sla.configuration_updated','email','SLA updated: {{process_type}}','Hi,

The SLA configuration for "{{process_type}}" was updated by {{updated_by_email}}.

Change: {{change_summary}}

Note: New SLA values apply only to new cases or newly entered workflow stages. In-progress timers are not recalculated.

Open the SLA Manager to review: {{app_url}}/admin/sla-manager','617ede625fc9a4342cd3a962336c2a08'),
('a3e4ec01-35ea-445f-8e12-d5d0022249d7','a92aa157-d9b7-4241-b056-09b933f83fe8',1,'medium','["license_number","license_type","initiated_by_name","new_valid_until","notes"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWAL_REQUESTED_EMAIL_a92aa1','License Renewal Requested','license','license.renewal_requested','email','Renewal requested: License {{license_number}}','A renewal request has been submitted for license {{license_number}} ({{license_type}}) by {{initiated_by_name}}.

New proposed validity: {{new_valid_until}}.

Notes: {{notes}}

Please review in the portal.','1b0b62bce6a8a1119599c5da60dca07f'),
('a3ed29ad-aea3-49b1-9cf8-7351f4e6aa85','9ba79165-2f7c-4357-8fbe-49151870429c',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_COMPLAINANT_UPDATE_EMAIL','Progress update issued to the complainant (email)','conduct','complaint.complainant_update','email','Complaint update | {{complaint_number}}','We are writing to provide an update on complaint reference {{complaint_number}}.

Update
{{update_summary}}

Action required
No action is required from you unless specifically requested above. Where a response is required, please provide it through the Regulatory Portal.

What happens next
The Authority will continue its consideration of the matter and will advise you of any further development or of the outcome in due course. Please quote reference {{complaint_number}} in any communication concerning this matter.

Regards,
{{app_name}}','25c37c8456b500fd550040a93fd83eba'),
('a451e570-c50d-465b-ab35-e3b233379548','48aa58bf-05ca-47a2-a0fc-c453ade94750',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_STRESS_INDICATOR_TRIGGERED_IN_APP','A prudential stress indicator has been triggered. (in_app)','prudential_stress_indicator_triggered','prudential_stress_indicator_triggered','in_app','Stress indicator triggered: {{label}}','Stress indicator "{{label}}" ({{severity}}) triggered for {{entity_name}} at value {{observed_value}} (threshold {{threshold_value}}).','5db5d5473a1e0cab9921f42ed6344f4e'),
('a452def3-cf6f-4758-8501-5cfaeb5a7d72','e387d393-bc21-472d-9491-d7759d5b77d1',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_WAIVED_IN_APP','conduct_action_waived (in_app)','conduct_action_waived','conduct_action_waived','in_app','Action waived: {{title}}','Action {{title}} has been waived. Reason: {{waiver_reason}}.','def4f95c992610a7e4fa1245c9a04f8a'),
('a4eac16f-cd11-4c1e-919a-625afb9f2bb1','848908fe-1112-47e6-a026-d305c3829680',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_IN_APP','conduct_investigation.monitoring_review_due (in_app)','conduct_investigation','conduct_investigation.monitoring_review_due','in_app','Monitoring review due | {{investigation_code}}','A monitoring review under {{investigation_code}} is due by {{due_date}}. Focus areas: {{focus_areas}}. Please sign in to provide the required information.','f00d98b87812586d89845a110ddbae98'),
('a4ed5e25-c9bb-4562-8083-b517c7d3e5b6','c6848fed-b6c4-4103-bc97-dd804565b199',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RFI_RESPONDED_IN_APP','Entity responded to a complaint information request (in_app)','conduct','complaint.rfi_responded','in_app','Response received: complaint {{complaint_number}}','{{entity_name}} responded to the information request on complaint {{complaint_number}}.','d8a873ffd68f1e4c12fb8c3a81ddf5c4'),
('a627d15e-c322-4129-ac99-2ebbac2d77a0','2836167c-0e72-42d3-ba59-c1f85f830a26',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FORM_VERSION_PUBLISHED_EMAIL','Admin-triggered notice that a new form version is available to licensees/PPOC users (email)','form_version','form_version.published','email','Form version update: {{form_name}} (v{{semantic_version}})','Hello,

Version v{{semantic_version}} of the form "{{form_name}}" is now available.{{effective_line}}

Please sign in to review the updated form: {{app_url}}

Regards,
Regulatory Portal','34bed9a42079e0fa8dc6f3cfeef331ac'),
('a629e4b5-987e-417e-9a0c-ed4dd3a826bd','354ab6d8-51d9-4b3e-93a9-50fbd7965edc',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_RETURN_VALIDATION_FAILED_EMAIL','Return validation failed during prudential evaluation. (email)','prudential_return_validation_failed','prudential_return_validation_failed','email','[Prudential] Return validation failed for {{entity_name}}','Return {{return_id}} for {{entity_name}} failed prudential validation with {{error_count}} error(s) and {{warning_count}} warning(s).','896d19fbecfff51ef8e8e174031bf971'),
('a6535bc8-d4c6-419c-abbc-e46a0e62018d','e2ec9fd9-6a85-4eb3-94b2-07f43556eeab',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ESCALATION_CREATED_IN_APP','Prudential escalation created. (in_app)','prudential_escalation_created','prudential_escalation_created','in_app','Escalation raised: {{entity_name}}','A prudential escalation has been raised for {{entity_name}}. Reason: {{reason}}','5daefedd9ae15e8ce791f0b6a268f42e'),
('a6812f43-cc9d-410f-be3a-5173c915ba42','29258641-2055-4bfc-b50f-0df151aaa69b',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_SUSPENDED_IN_APP','License has been suspended (in_app)','license','license.suspended','in_app','License {{license_number}} suspended','Your license {{license_number}} has been suspended. Reason: {{reason}}','949805b0cfe4aa81ea2c9ab6ef1b1984'),
('a6a5ea9e-7dda-48c5-867e-3525d19dcce4','23659bef-689c-4aff-8324-9be3a2456c00',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a registration without changing workflow state. (in_app)','registration','registration.comment_saved','in_app','Reviewer remark | {{registration_reference}}','A reviewer has recorded a remark on registration {{registration_reference}}. Please sign in to review it.','f4d4d77cfe002cd8d152fee7f88ff10e'),
('a6e5a4ab-7840-49d8-abd8-6a455f5bd422','7abc260a-3b3d-4431-820e-71e92ee971ca',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_FILED_EMAIL_7abc26','Complaint Filed (Email)','complaint','complaint.filed','email','We received your complaint {{complaint_number}}','Hello,\n\nWe have received your complaint {{complaint_number}} — "{{subject}}".\nOur team will review it and respond by {{sla_due_at}}.\n\nRegards,\nRegulator','3c1d40364b4309c305a70c61d32be62e'),
('a7a36210-424a-43b7-b7d1-1d8e0b83702f','5740d5e9-3140-497d-af04-4c95b8c8fb55',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_SUBMITTED_IN_APP','Prudential assessment submitted for review. (in_app)','prudential_assessment_submitted','prudential_assessment_submitted','in_app','Assessment submitted: {{entity_name}}','A prudential assessment for {{entity_name}} has been submitted for review.','10c916bdb5bb3cea58f9b41d7811104d'),
('a8a4127c-0e2c-4b08-b06d-c12f6737b0c7','d4b68716-67fc-448c-88f3-e7dbc68c4fc9',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_EMAIL_d4b687','Registration Returned for Correction (Email)','registration','registration.returned_for_correction','email','Action required: Registration {{registration_number}} returned for correction','Dear {{applicant_name}},

Your registration {{registration_number}} has been returned for correction by {{actor_name}} at step "{{step_name}}".

Reviewer remarks:
{{comments}}

Portal: {{portal_url}}/update-registration-form?registration={{registration_id}}','4b9b4c5d7a640d0c050840d81bd77c53'),
('a919bfdd-1d61-428d-83c5-04def3c9b746','f42c76ab-4893-463c-a844-1c3496f1d05f',1,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_RECEIVED_IN_APP_f42c76','Payment Received','payment','payment.received','in_app','Payment received: {{receipt_number}}','Your payment of {{amount}} {{currency}} for {{application_number}} has been received.','2cb6ffaa143c3014c1e5e73aab2e5a3f'),
('a91caf3e-bd6a-4fe1-862b-3e79c6d1f449','e68c25d6-31b9-4484-8359-5b24b69315d1',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRED_EMAIL','License has expired (email)','license','license.expired','email','License {{license_number}} has expired','Hello,

License {{license_number}} ({{license_type}}) expired on {{valid_until}}.

Please contact the regulator or log in to {{app_url}}/licenses/{{license_id}} for next steps.','898e11b3ae47bd87b621554adc3e9bc4'),
('a9346253-0afa-46b8-b1eb-27aa0d8b5e91','6f9a5bed-4c71-43a7-9f55-9dfe3b79f577',2,'medium','["return_name","due_date"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLIANCE_RETURN_DUE_IN_APP_6f9a5b','Return Due Reminder','compliance','compliance.return_due','in_app','Regulatory return due | {{return_name}}','The regulatory return {{return_name}} is due by {{due_date}}. Please complete and submit it through the portal.','67461aabc4ab0730dd0ff6eeeda6d13a'),
('a9370986-2eee-404e-a1c3-2edfd1d2f97a','ff26fef7-0361-42e4-9646-72ce2d1a8f3b',3,'medium','["application_number","step_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SEND_BACK_IN_APP_ff26fe','Application Sent Back','application','application.send_back','in_app','Application returned for correction | {{application_number}}','Application {{application_number}} has been returned to you for correction at the {{step_name}} stage. Please review the reviewer''s remarks in the Regulatory Portal and resubmit.','ad5f64ab7dedcca2459ababf4bfb665f'),
('a9749d4b-445b-48de-9acf-66810d05c28c','d4b68716-67fc-448c-88f3-e7dbc68c4fc9',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_EMAIL_d4b687','Registration Returned for Correction (Email)','registration','registration.returned_for_correction','email','Registration returned for correction | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which has been considered by the Authority at the {{step_name}} stage.

The request has been returned to you so that the matters identified during review may be addressed.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, address each of the matters identified{{#reviewer_name}} raised by {{reviewer_name}}{{/reviewer_name}}, and resubmit the registration request.

What happens next
Once your resubmission is received, the review will resume from the stage at which the request was returned.

{{#portal_url}}Portal access: {{portal_url}}

{{/portal_url}}Regards,
{{app_name}}','dbea78602d02edd61898a45926e8f115'),
('a9a48772-7b9e-4492-ba14-f1d4956e84bc','0c8ce55c-0622-43d5-a0a1-d32f6703c243',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_CLOSED_EMAIL','Fired when a complaint is closed. (email)','complaint','complaint.closed','email','Complaint closed | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has completed its handling of this matter and the complaint has now been closed.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No action is required from you. Please sign in to the Regulatory Portal if you wish to review the record of the matter.

What happens next
The matter will remain on the Authority''s records and may inform its ongoing supervision of the entity concerned. Should you wish to raise a new matter, a fresh complaint may be submitted through the portal.

Regards,
{{app_name}}','ba9cae403ece19c9a9781bc5840eaa78'),
('a9aeba23-209b-49d9-a7d4-cd3a757ff179','9b93e78c-9aa8-4f2c-a000-5eb32cfc425c',1,'medium','["return_name","due_date"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_DUE_EMAIL_9b93e7','Return Due Reminder (Email)','compliance','compliance.return_due','email','Return due: {{return_name}} ({{due_date}})','Your return ({{return_name}}) is due on {{due_date}}. Please file before the deadline.','54f061326bab99f104471193acaf8274'),
('a9d502b1-0854-4e19-8614-3991d1b8bb11','8a072649-4cea-4d47-9624-af4b20218d2a',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWED_IN_APP','License has been renewed (in_app)','license','license.renewed','in_app','License {{license_number}} renewed','Your license {{license_number}} has been renewed. New validity until {{valid_until}}.','eb7bb5c4ab356248aaf2689a2a011c03'),
('aa5948df-56aa-4032-93d0-640abb5443a8','af9de172-2a21-497c-91d3-4e64e3b8595a',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_REJECTED_IN_APP_af9de1','Application Rejected','application','application.rejected','in_app','Application Rejected: {{application_number}}','Your application {{application_number}} was rejected. Remarks: {{comments}}','d803f6ff342963054b9abaa7bcaeedb8'),
('ab01b82e-18d9-406d-a122-9812e8d4d013','5ed62281-e901-4d60-a944-dbe4d9728c82',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RESUBMISSION_REQUESTED_EMAIL_5ed622','Resubmission Requested (Email)','application','application.resubmission_requested','email','Resubmission required | {{application_number}}','We are writing regarding application {{application_number}}, which has been considered by the Authority.

The application cannot be determined in its current form. It has therefore been made available to you again so that the matters identified may be addressed and the application resubmitted.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, revise the application to address each matter identified, attach any further supporting documents required, and resubmit the application.

What happens next
Assessment of the application will resume once a complete resubmission has been received.

Regards,
{{app_name}}','c28e3f48231bf78694d9bca0a54e4505'),
('ab2a5e2c-7bca-40cf-a449-3c43e5aac4be','7a95eeab-bd2d-40d9-bd45-df2e4b3f6a21',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PAYMENT_FAILED_IN_APP_7a95ee','Payment Failed','payment','payment.failed','in_app','Payment not accepted | {{application_number}}','A payment recorded against application {{application_number}} was not accepted. Please sign in to review the reason and to complete the payment.','50dd68a9e5f4b35dc4c81e006b7c4b06'),
('ab7e9d60-a9e5-417c-8757-44bbb917a2f1','72152c69-5b57-4db9-9fa4-baefc15744f8',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_CASE_WITHDRAWN_IN_APP','Fired when an enforcement case is withdrawn. (in_app)','enforcement','enforcement.case_withdrawn','in_app','Case {{enforcement_case_number}} withdrawn','Enforcement case {{enforcement_case_number}} has been withdrawn.','3b7233106683af12450a862fb4d70f83'),
('abb3ec85-866a-4f53-bdf4-db908325792a','45df650b-4317-4e29-871c-3172870f9709',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_TIER_ADVANCED_IN_APP','Escalation advanced to the next tier (in_app)','system','escalation.tier_advanced','in_app','Escalation {{escalation_ref}} now at tier {{current_tier}}','Escalation {{escalation_ref}} advanced to tier {{current_tier}} without acknowledgement. Source: {{source_reference}}.','df95fd1e7a7cef70c487bc6b68033d20'),
('ad5aaa23-228f-441f-9dd7-e861f8756a36','1138d3d7-6138-40cd-9b1d-fdf479e2c98e',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_DETERMINATION_DISPATCHED_IN_APP','Determination dispatched to the individual/entity (in_app)','fit_and_proper','fp.determination_dispatched','in_app','Determination issued: {{individual_name}}','The fit and proper determination for {{individual_name}} has been issued. Outcome: {{outcome}}.','3ab19f3b761bc91d1ff70faa8f8e2eb8'),
('ad658cbb-ddc1-4952-ba75-0643059336e6','b25fc8dd-00ec-45be-9b03-22bc58a28460',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_RESUBMITTED_APPLICANT_IN_APP','Sent to the applicant after a resubmission is accepted by the server. (in_app)','application','application.resubmitted.applicant','in_app','Resubmission received | {{application_number}}','Your resubmission of application {{application_number}} was received on {{resubmitted_at}} and is now under review. No action is required at this time.','1a975560d6ce2aaabd0f9f2055857e61'),
('ad6bc6bf-3a24-40d0-afa6-24324ccec098','56b76918-261f-489b-8ab2-368c7696fa30',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENFORCEMENT_NOTICE_ISSUED_IN_APP','Fired when a formal notice is issued on an enforcement case. (in_app)','enforcement','enforcement.notice_issued','in_app','Notice issued — Case {{enforcement_case_number}}','A formal notice has been issued on enforcement case {{enforcement_case_number}}.','2e13fcbfeaa6160de6295a4ee44a3f26'),
('adcf313c-0ec1-44ef-b2d1-245b20a94220','ff3e2d0b-cff7-4b02-a49d-e43463e5d110',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_OFFICER_ASSIGNED_IN_APP','Licensing officer assigned to an application (in_app)','licensing','application.officer_assigned','in_app','Application {{application_number}} assigned to you','You have been assigned as licensing officer for application {{application_number}} ({{applicant_name}}).','33d863fadf37ebda4e5241d8eb24770b'),
('adf0cca7-2b10-4391-85c8-8ec5f5addf2a','72152c69-5b57-4db9-9fa4-baefc15744f8',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_CASE_WITHDRAWN_IN_APP','Fired when an enforcement case is withdrawn. (in_app)','enforcement','enforcement.case_withdrawn','in_app','Enforcement case withdrawn | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been withdrawn. No further action is required from you in respect of this case.','5762ba3c7f9a8098857f8cb28e305e1c'),
('ae2dea71-0980-45af-829e-de5e6a8798d9','1400f70c-d69f-43d1-a522-654db43f971e',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_SEND_BACK_EMAIL_1400f7','Return Sent Back (Email)','return','return.send_back','email','Return returned for correction | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been returned to you for correction at the {{workflow_step_name}} stage so that the matters identified during review may be addressed.

{{#action_comments}}Matters to be addressed
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, correct the return as indicated, ensure the reported figures reconcile and resubmit the return.

What happens next
Once your resubmission is received, the review will resume from the stage at which the return was returned.

Regards,
{{app_name}}','9b330cf8a9669a4ca1b9d889204da28d'),
('ae402971-9f01-4960-8319-13d19ee178d8','06b45bc2-6f1e-404c-938e-1645117e3316',1,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_STATUS_CHANGED_EMAIL_06b45b','License Status Changed (Email)','license','license.status_changed','email','License {{license_number}} status updated','License {{license_number}} status changed from {{old_status}} to {{new_status}}. Remarks: {{comments}}','585fc2eac2028acdf2093a07b2e3ef14'),
('ae583bad-c75a-4c23-8d7d-14f1341f1abf','77f4bf5e-a610-406c-8028-e3bf2cf9fc00',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RFI_RAISED_EMAIL','Information request raised on a return (email)','prudential','return.rfi_raised','email','Information required | {{return_name}} ({{period}})','We are writing regarding the regulatory return {{return_name}} for the reporting period {{period}}.

As part of its review, the Authority requires additional information before the return can be concluded.

Action required
Please sign in to the Regulatory Portal, open the information request recorded against the return and provide a response to each item together with any supporting analysis or documents.

Deadline
Please provide your response by {{due_date}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its review of the return and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}','4d21eca6d7c21f34c8eaf3b88956ed01'),
('aed9b282-4c7f-4bb1-8061-b5515167d146','3a441633-d8a6-4752-b853-0e98967d4485',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SUPERVISORY_PLAN_CREATED_EMAIL','Supervisory plan created for a licensee (email)','prudential','supervisory_plan.created','email','Supervisory plan created: {{entity_name}}','A supervisory plan has been created for {{entity_name}} for cycle {{cycle}}.','3a2c6d164dec85d39b201c309e913ef5'),
('aee2c7b9-e3e8-40fa-8757-96e8a7eeff54','2426213c-d08c-453f-bf22-669c00bbfd72',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_DECISION_READY_EMAIL','Decision package ready for issue (email)','licensing','application.decision_ready','email','Decision ready: {{application_number}}','The decision package for application {{application_number}} is ready for dispatch.','92d142d0e91c3bc65c526f1f7ecf5761'),
('af773564-d6b1-422c-bd05-56697ca4d587','d8c8398c-9437-46a6-bf02-ada851a0d574',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_FIRST_DELIVERY_SUCCESS_EMAIL','First successful delivery of a new schedule (email)','reporting','report.first_delivery_success','email','Schedule confirmed: {{report_name}}','The schedule for "{{report_name}}" delivered successfully for the first time. Future runs will follow {{schedule_summary}}.','6f643aa1ca686a2dd3de06e01364262d'),
('afb1f061-3993-4ad2-9b00-af9b7ddf89da','b43155e7-1667-4651-898f-9b0a2ca8df68',1,'medium','["entity_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_USER_ACCESS_REVOKED_EMAIL_b43155','Access Revoked (Email)','entity','entity.user_access_revoked','email','Access revoked: {{entity_name}}','Your access to {{entity_name}} has been revoked.','4a92f41b02e3dafa661ae4439ecce1c0'),
('b0093168-e651-4e12-ab9c-9dfabb17a0ce','5662385e-d776-4a84-93e1-7dc7c8368fcf',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_DELIVERY_FAILED_IN_APP','Scheduled report delivery failed (in_app)','reporting','report.delivery_failed','in_app','Report delivery failed: {{report_name}}','Delivery of the scheduled report "{{report_name}}" failed: {{error_message}}. The run will be retried.','e75d437a53dc07ffd05c332a24fc1ea8'),
('b1ba7506-f310-4d52-bdce-5e81d64e17f2','191f933a-3262-4d52-8049-1d49b93ecd17',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_FIRST_DELIVERY_SUCCESS_IN_APP','First successful delivery of a new schedule (in_app)','reporting','report.first_delivery_success','in_app','Schedule confirmed: {{report_name}}','The schedule for "{{report_name}}" delivered successfully for the first time. Future runs will follow {{schedule_summary}}.','6f643aa1ca686a2dd3de06e01364262d'),
('b26b8c65-eb9a-4524-9315-5d4c7e99a199','1860d584-1bd5-42b1-b8d2-57ea20fca161',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RESUBMITTED_EMAIL','Notify reviewers and admins when a return is resubmitted after edits. (email)','return','return.resubmitted','email','Return Resubmitted for Review - {{return_unique_id}}','Return ID: {{return_unique_id}}\nReturn: {{return_name}}\nEntity: {{entity_name}}\nResubmitted by: {{actor_name}} ({{actor_email}})\nPrevious status: {{previous_status}}\nNew status: {{new_status}}\nEdit reason: {{edit_reason}}\nResubmitted at: {{resubmitted_at}}','4a9f6a22c5ed123f3dd8052e7a60a3f9'),
('b2e78616-74d9-402d-84c1-3f651989edd6','6f9a5bed-4c71-43a7-9f55-9dfe3b79f577',1,'medium','["return_name","due_date"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_DUE_IN_APP_6f9a5b','Return Due Reminder','compliance','compliance.return_due','in_app','Compliance return due','Your return {{return_name}} is due on {{due_date}}.','2b396ed534e4a677223bf0820ad6b1d0'),
('b37d8d0f-dcfd-4d3a-9a04-4602b95b01c8','f58cd35c-718b-49c3-aadb-97ffca5bf091',1,'medium','[]',NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00',NULL,'RFI approved and dispatched (in_app)','complaint','complaint.rfi_approved','in_app','RFI approved: {{complaint_number}}','The information request on complaint {{complaint_number}} was approved and dispatched to {{entity_name}}.',NULL),
('b3845259-9b74-47ef-a748-d3afe4c08090','a6538060-def1-4eca-8335-544c2e3ad728',2,'low','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_RESOLVED_EMAIL','Fired when a complaint is marked resolved. (email)','complaint','complaint.resolved','email','Complaint resolved | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the complaint has been recorded as resolved.

{{#note}}Outcome recorded
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the outcome recorded in full. No further action is required from you at this time.

What happens next
Where you consider that material information was not taken into account, you may contact the Authority quoting reference {{complaint_number}}. Please note that the Authority may be limited in the information it can disclose concerning a regulated entity.

Regards,
{{app_name}}','bb65e75a835163c52c53afcd9671c7aa'),
('b394576b-0d65-429e-9a26-b8dc1897dd13','c29ef2d3-f213-49ac-bf99-e356fee3de4f',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RFI_RESPONDED_IN_APP','An applicant submitted responses to an RFI. (in_app)','application','application.rfi_responded','in_app','RFI response submitted','Applicant has responded to the RFI on application {{application_number}}.','442327b1ac35f17b8a2640a99d2aad62'),
('b3d73b5b-4602-41cc-914c-35c897692695','e9b16b31-c711-443b-885b-cf8e94f33e8e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_APPEAL_DECIDED_IN_APP','A Fit & Proper appeal decision was recorded. (in_app)','fp_appeal_decided','fp_appeal_decided','in_app','F&P appeal decided','Decision recorded on your appeal: {{decision}}.','a5b6e2552c0c05d45941a7d9fd72f33b'),
('b3fe7842-1d8e-44c1-9ba7-f364ffa3ea66','073f693f-c609-4b53-830e-362981883095',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_OUTCOME_RELEASED_IN_APP','Complaint outcome released (in_app)','conduct','complaint.outcome_released','in_app','Outcome for complaint {{complaint_number}}','The outcome for complaint {{complaint_number}} is now available: {{outcome}}.','6bf98498036c4e3827df9f2790e4a99c'),
('b48e8662-3c89-4f16-8e93-8da20100db77','6f9a5bed-4c71-43a7-9f55-9dfe3b79f577',3,'medium','["return_name","due_date"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_DUE_IN_APP_6f9a5b','Return Due Reminder','compliance','compliance.return_due','in_app','Regulatory return due | {{return_name}}','The regulatory return {{return_name}} is due by {{due_date}}. Please complete and submit it through the portal.','67461aabc4ab0730dd0ff6eeeda6d13a'),
('b4e12674-0ccb-4b1f-b76a-3fd8ab942777','d509186d-f97f-4de4-a8ea-e8798d87fc1f',3,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_STATUS_CHANGED_IN_APP_d50918','License Status Changed','license','license.status_changed','in_app','Licence status updated | {{license_number}}','The status of licence {{license_number}} has changed from {{old_status}} to {{new_status}}. Please sign in to review the formal communication and any action required.','97276f64334ce4b359fcd7e27b0386d7'),
('b4fbf23c-7db4-40bf-9a94-5877eaf68677','0964751e-9bc8-40b9-b41f-d48a0dc0953b',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_COMMITTEE_READY_IN_APP','Case ready for committee consideration (in_app)','fit_and_proper','fp.committee_ready','in_app','Committee ready: {{individual_name}}','The fit and proper case for {{individual_name}} is ready for committee consideration on {{meeting_date}}.','1cfd87b4d129e413aef759f9814b13f6'),
('b5143784-7ff8-443f-8503-455dca2da6a7','d7fc17cd-42a6-4438-af93-df68281cad10',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SMTP_FAILURE_THRESHOLD_EMAIL','Email delivery failure threshold breached (email)','system','system_health.smtp_failure_threshold','email','Email delivery failures: {{failure_count}} in {{window_label}}','{{failure_count}} email deliveries failed in the last {{window_label}}. Latest error: {{error_message}}.','1a50799b70e9bacff42fae3dfa30b9fd'),
('b51898cd-a6bc-484e-9427-540c73566e50','e75f3412-9ee6-49e2-87b8-f1d23ea948a8',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_RESPONSE_RECEIVED_EMAIL','Fired when a licensee response is recorded on an enforcement case. (email)','enforcement','enforcement.response_received','email','Response received | {{enforcement_case_number}}','We are writing to confirm that your response in connection with enforcement case {{enforcement_case_number}} has been received and recorded by the Authority.

{{#note}}Recorded particulars
{{note}}

{{/note}}Action required
No action is required from you at this time. Should any clarification or further document be required, the Authority will issue a specific request through the Regulatory Portal.

What happens next
The Authority will consider the response and any accompanying material before determining the matter, and will communicate its decision in accordance with its procedures. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','762042476d40ac99cff3d80967da6fb9'),
('b5861316-66d9-42ca-8926-28a46d598b76','b104c3d2-6755-4449-bd81-ff05db698de7',1,'medium','["registration_reference","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_REJECTED_IN_APP_b104c3','Registration Rejected','registration','registration.rejected','in_app','Registration Rejected','Your registration {{registration_reference}} has been rejected. {{comments}}','98cb07a27623d49b3ef958b3bc45d5b2'),
('b5f79e81-8087-43be-bff0-e7bd9b9af267','37d9dfd9-4186-4b51-a8a0-fe593d8b4f31',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RFI_RAISED_IN_APP','Information request raised on a return (in_app)','prudential','return.rfi_raised','in_app','Information requested: {{return_name}}','Additional information has been requested on return {{return_name}} ({{period}}). Response due {{due_date}}.','e6e52051e8a1cd9ada715f15120183ea'),
('b611a6f8-a687-44b3-8245-fb8d46b4b572','ce7e0663-a3ee-4005-a3f1-c8f211e768c4',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_SEND_BACK_IN_APP_ce7e06','Registration Sent Back','registration','registration.send_back','in_app','Registration {{registration_number}} sent back','Registration {{registration_number}} was sent back at step {{step_name}}.','68fa19ee6525c88ccae85278e08887ca'),
('b65268ec-cb88-4f33-86e1-6797f8c1dd37','2a16a060-8f89-48b8-bc88-58553124c853',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_IN_APP','Fired when a complaint is escalated to an enforcement case. (in_app)','complaint','complaint.escalated_to_enforcement','in_app','Complaint referred to enforcement | {{complaint_number}}','Complaint {{complaint_number}} has been referred for enforcement consideration under case {{enforcement_case_number}}. Please sign in for details.','3d99834bae137e93b84a3a5a1a192df9'),
('b6cf931c-ee58-4ef1-832e-7a3cbe97cc53','29df7b32-ac5d-488e-beba-e92ff6aee012',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_HIGH_SEVERITY_COMPLAINT_IN_APP','A high or critical severity complaint was recorded (in_app)','conduct_high_severity_complaint','conduct_high_severity_complaint','in_app','High-severity complaint: {{complaint_number}}','Complaint {{complaint_number}} was classified as {{severity}}.','fb579dc3560ae14ff3868e5e7c2ad228'),
('b75d18f0-e1e2-454e-90cc-54a3a12dbd78','2b15efca-e977-4719-a1f3-3eef4784f405',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_APPEAL_PANEL_ASSIGNED_EMAIL','Licensing appeal panel assigned (email)','license_appeal','license_appeal.panel_assigned','email','Appeal {{appeal_reference}} referred to panel','Your appeal {{appeal_reference}} has been referred to an appeal panel. {{hearing_line}}','80939bb5b3b8e067d9d04b2392d1dc26'),
('b7906083-c803-41db-b6d2-8900ae6a73eb','c6e15337-a1ca-4653-ad6b-1970de50bae7',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_APPROVED_IN_APP_c6e153','Return Fully Approved','return','return.approved','in_app','Return accepted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) has been accepted by the Authority. No further action is required for this reporting period.','9f53f2314f42120bcc10bf1ebef434d4'),
('b7fd6974-c918-4f64-bf5a-1978da610c4b','cf60c0c7-8a2a-43d7-8fd4-a182c30a3b4f',2,'medium','["entity_name","new_role"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENTITY_USER_ROLE_CHANGED_IN_APP_cf60c0','User Role Changed','entity','entity.user_role_changed','in_app','Portal permissions updated | {{entity_name}}','Your portal role for {{entity_name}} has been updated to {{new_role}}. Please sign in to review the actions now available to you.','7646c8bd6cec55ff2918ba345b10b61e'),
('b97eaaed-779e-4fdf-9809-acded048e996','0e5d53ec-ff43-468f-a0ec-a223a7f7d0f6',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_INTERNAL_MESSAGE_POSTED_IN_APP','An internal note was posted on a thread (in_app)','communications','correspondence.internal_message_posted','in_app','Internal note on {{reference}}','{{actor}} posted an internal note on: {{subject}}','92ede2318150d3659520b33c6cced978'),
('b9f7367a-eaad-4755-8601-ecc83a2e49ba','25572a65-6952-4de6-826f-e17ed855b800',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_AI_OVERRIDDEN_EMAIL','Analyst has overridden or escalated an AI assessment recommendation (email)','application','application.ai_overridden','email','AI recommendation {{decision}}','Analyst {{decision}} the AI recommendation on application {{application_reference}}. Justification: {{justification}}','00a3c62aebef4e00238d19796a375c95'),
('ba09d08a-7ad0-4f68-9959-433a42e8a9f4','848908fe-1112-47e6-a026-d305c3829680',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_IN_APP','conduct_investigation.monitoring_review_due (in_app)','conduct_investigation','conduct_investigation.monitoring_review_due','in_app','Monitoring review due | {{investigation_code}}','A monitoring review under {{investigation_code}} is due by {{due_date}}. Focus areas: {{focus_areas}}. Please sign in to provide the required information.','f00d98b87812586d89845a110ddbae98'),
('ba0ee657-6198-43d1-9f01-b2ccb22e1012','9e12435f-7576-4844-8a89-66b88c414741',1,'medium','["application_number","step_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SEND_BACK_EMAIL_9e1243','Application Sent Back (Email)','application','application.send_back','email','Application {{application_number}} was sent back','Application {{application_number}} was sent back from step "{{step_name}}". Remarks: {{comments}}','57b11a7853713ef7485a809c6214ef98'),
('ba227441-2647-4090-9faa-8cbcbe70c532','b0f56cb4-2a21-40bf-9116-a87e1c24c867',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_INVESTIGATION_STARTED_EMAIL','Fired when a complaint enters investigation. (email)','complaint','complaint.investigation_started','email','Complaint under investigation | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

Following its initial assessment, the Authority has commenced an investigation into the matters raised.

Action required
No action is required from you at this time. Should any further information or document be required in order to progress the investigation, we will contact you with a specific request.

What happens next
The investigation will consider the matters raised together with any information obtained from the parties concerned. You will be advised of the outcome once the investigation has been concluded. The Authority may be limited in the detail it can disclose while the matter remains under investigation.

Regards,
{{app_name}}','ba62b7b8e61aebf1d91dc28034365c31'),
('ba229a75-9c9d-4030-9fce-3f4e7cdcdc66','ad274628-aa5b-41fe-836a-77ae2f38b80a',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_REJECTED_EMAIL_ad2746','Return Rejected (Email)','return','return.rejected','email','Return not accepted | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

Following review, the return has not been accepted{{#rejected_at}} as at {{rejected_at}}{{/rejected_at}}. The reporting obligation for the period therefore remains outstanding.

{{#action_comments}}Reasons recorded by the reviewer
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters recorded and file a corrected return for the period.

What happens next
The corrected return will be reviewed on receipt. Where the reporting obligation remains unmet, the consequences provided for under the applicable reporting requirements may apply.

Regards,
{{app_name}}','c2acc9026306dc2dd5e805a9cbd32968'),
('bb8ba247-8070-48d4-b19d-406e2db30b60','5c657f96-c7b1-4a5b-8cf1-6f31481c24c3',1,'medium','["licensee_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSEE_CREATED_IN_APP_5c657f','Licensee Created','licensee','licensee.created','in_app','Licensee Created: {{licensee_name}}','Licensee {{licensee_name}} has been created.','81f9ad64b8b571155aa99185c2f20644'),
('bb908b37-69ac-4fa1-8fb7-1fc9e479950d','0518d1ac-940f-485b-b1e3-8c0b95a2b15a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_MORE_INFO_REQUESTED_IN_APP_0518d1','Application More Info Requested','application','application.more_info_requested','in_app','More info requested on {{application_number}}','Additional information requested by reviewer on application {{application_number}}.','ba5233ba8ec007ec7dfc9af9c2674397'),
('bbc04894-b76e-4349-972c-f096d40fa955','65f86c41-4ea7-4675-8333-875959b8d653',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REPORT_SCHEDULED_DELIVERED_IN_APP','Scheduled report delivered (in_app)','reporting','report.scheduled_delivered','in_app','Report delivered: {{report_name}}','Your scheduled report "{{report_name}}" for {{period}} has been delivered ({{record_count}} rows, {{export_format}}).','30e3bd957d9475900f4d6125fced6cc4'),
('bc435258-a049-4e32-83f3-ad69c8b5f269','15dcb632-d1c4-491d-acdd-b7806c240bdd',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_PRIORITY_CHANGED_EMAIL','Complaint priority or severity changed (email)','conduct','complaint.priority_changed','email','Priority changed: {{complaint_number}}','Complaint {{complaint_number}} priority changed from {{old_priority}} to {{new_priority}} by {{actor_name}}.','3897ab24a9b6642c0c5c8658a1caf7ca'),
('bcb1d575-852f-4f77-b72d-b4036ddcf738','e609b3f9-66b2-48c1-90d6-549c407e408c',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_MONITORING_RULE_TRIGGERED_EMAIL','A monitoring rule fired (email)','conduct_monitoring_rule_triggered','conduct_monitoring_rule_triggered','email','Monitoring rule triggered: {{rule_name}}','Monitoring rule {{rule_name}} triggered for {{entity_name}}.','565d5fc922243fc65fed355b0cf02d97'),
('bcfa6488-99fe-4e3f-a553-ca887f5a8da6','b36ab030-5f48-4e7b-afd2-0095a0c417d5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ACKNOWLEDGED_IN_APP','Complaint acknowledgement to complainant (in_app)','conduct','complaint.acknowledged','in_app','Complaint {{complaint_number}} received','We have received your complaint {{complaint_number}}. It is being assessed and you will be updated as it progresses.','e23e745e3153ecdcefa72094586c2845'),
('bda35204-dc38-4357-b9d1-ee1b9db21eca','0054010a-80cd-43b0-9a47-aec484b639ff',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_PQ_SUBMITTED_EMAIL','Personal questionnaire submitted (email)','fit_and_proper','fp.pq_submitted','email','Questionnaire submitted: {{individual_name}}','The personal questionnaire for {{individual_name}} has been submitted and is ready for assessment.','d847172839471f0bcc176e0b3f5ecec3'),
('bda3c790-e6a7-4a20-b9bb-bde482ac3719','43985ea7-b5bc-4788-98a5-c88a82688fb8',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_ACTION_TAKEN_IN_APP','Triggered when any workflow action is taken on a registration (in_app)','registration','registration.action_taken','in_app','Registration update | {{registration_reference}}','{{reviewer_name}} recorded the action "{{action_name}}" on registration {{registration_reference}} at the {{step_name}} stage.{{#reviewer_comments}} Remarks: {{reviewer_comments}}{{/reviewer_comments}}','f503b409a41ca0a24d90a46d10adb11f'),
('bdab4b47-9360-4150-9ceb-8b412482a54b','784ce4cf-dd12-466c-be45-76839bcd22cd',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ASSIGNED_EMAIL_784ce4','Complaint Assigned (Email)','complaint','complaint.assigned','email','Complaint {{complaint_number}} assigned to you','Complaint {{complaint_number}} — "{{subject}}" has been assigned. SLA due {{sla_due_at}}.','eb16939a9902740d4927a659266d4b43'),
('bdbf261b-45e5-4f6e-a894-674b8289df88','c1383509-f011-4625-828b-d844934e6d82',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00',NULL,'Complaint information request dispatched (in_app)','complaint','complaint.rfi_issued','in_app','Information required | {{complaint_number}}','Additional information is required in respect of complaint {{complaint_number}}{{#question_count}} ({{question_count}} item(s)){{/question_count}}. Please respond by {{due_at}}.','531b29e9b28f068fd5ec2ecb1d54626e'),
('be5c3576-888b-4f29-bbcc-af35c0b069e5','23659bef-689c-4aff-8324-9be3a2456c00',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a registration without changing workflow state. (in_app)','registration','registration.comment_saved','in_app','Reviewer remark | {{registration_reference}}','A reviewer has recorded a remark on registration {{registration_reference}}. Please sign in to review it.','f4d4d77cfe002cd8d152fee7f88ff10e'),
('be84dd6c-b6ca-4bd1-91a1-fd84f985a4fb','40fe5a9c-281d-41e1-a668-520b1d9be5f0',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_IN_APP_40fe5a','Registration Returned for Correction','registration','registration.returned_for_correction','in_app','Registration {{registration_number}} returned','Corrections requested on registration {{registration_number}}.','ac93c989cf23da55ba3626d313f0008c'),
('bed38901-d7b9-4a5d-8432-4f621320e7f4','27fde0ba-4fad-4356-b44f-85870a97b66b',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_NEW_SUBMISSION_IN_APP','Notifies admins of a new registration submission (in_app)','registration','registration.new_submission','in_app','New registration submitted: {{registration_reference}}','A new registration {{registration_reference}} was submitted by {{applicant_name}}.','33684205989cca5fe7f78bd24195ef17'),
('bfd0753c-786a-42ad-938c-9e07e0c2feb1','f07e0536-fa25-47ad-83d6-62c83c66c731',1,'medium','["application_number","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGULATOR_COMMENT_ADDED_OR_QUERY_RAISED_IN_APP_f07e05','Regulator Comment / Query','regulator','regulator.comment_added_or_query_raised','in_app','New regulator comment on {{application_number}}','A regulator added a comment on application {{application_number}}: {{comments}}','7aac910ea3de013da7f8c06271256bf3'),
('c0e27ab9-32e8-4f9f-a6fc-3d07dbe5c808','37d9dfd9-4186-4b51-a8a0-fe593d8b4f31',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_RFI_RAISED_IN_APP','Information request raised on a return (in_app)','prudential','return.rfi_raised','in_app','Information required | {{return_name}}','Additional information is required in respect of the return {{return_name}} for {{period}}. Please respond by {{due_date}}.','233383b5baf18e71e5ed0c8a62223aec'),
('c1167096-8138-49dc-9347-6674c082dcf3','c730790b-df56-4147-899f-a80b388d6fbe',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_CLOSED_IN_APP','Fired when a complaint is closed. (in_app)','complaint','complaint.closed','in_app','Complaint closed | {{complaint_number}}','Complaint {{complaint_number}} has been closed. Please sign in to review the outcome recorded by the Authority.','eb1d23e093498f6bc875e9e628748382'),
('c1498b22-2632-44f7-bb63-10f2f8ddbdb9','4338fa84-b631-4fc5-9ad2-506a34168936',1,'medium','["step_name","entity_name","sla_hours","elapsed_percent"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_WARNING_IN_APP_4338fa','SLA Warning','sla','sla.warning','in_app','SLA warning: {{step_name}}','Step "{{step_name}}" for {{entity_name}} has used {{elapsed_percent}}% of its {{sla_hours}}h SLA.','ee19516d9c69519c4de3d2000daf5e12'),
('c1984957-6a14-4602-911a-2c703acc8926','e287b194-7338-4a62-afef-bb62daab3f7f',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_SMS_PROVIDER_FAILURE_EMAIL','SMS provider unavailable or failing (email)','system','system_health.sms_provider_failure','email','SMS provider failure','SMS delivery is failing ({{failure_count}} failures in {{window_label}}). Latest error: {{error_message}}.','7e2f0b708451e7182b0fa9e18e5dfae6'),
('c1baf08c-4646-451b-b65d-96e2565186c6','8fc74bd5-3ae4-4355-ba6a-f4553cb29a0e',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_RFI_DUE_REMINDER_IN_APP','complaint.rfi_due_reminder (in_app)','complaint','complaint.rfi_due_reminder','in_app','Information request due | {{complaint_number}}','{{outstanding_count}} item(s) remain outstanding on complaint {{complaint_number}}, due by {{due_at}}. Please respond through the portal.','ef7084d0a1eb1e2e3ced41422437e630'),
('c1bf30a0-4919-4d8b-a654-d0ea58ffb146','824105c4-2c52-4eea-bf07-c9bf4c1d2558',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_INVESTIGATION_ASSIGNED_IN_APP','A conduct investigation was assigned (in_app)','conduct_investigation_assigned','conduct_investigation_assigned','in_app','Investigation assigned to you','You have been assigned to investigation {{investigation_id}}.','6c1115014c600c1ef1529107d814e866'),
('c20ed5f0-34de-4463-89a9-7cd5f879f7e3','41bb6a31-af12-4643-bcb2-52ba81e37f69',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_CASE_CLOSED_EMAIL','Fired when an enforcement case is closed. (email)','enforcement','enforcement.case_closed','email','Enforcement case closed | {{enforcement_case_number}}','We are writing to advise that enforcement case {{enforcement_case_number}} has been closed by the Authority.

{{#note}}Basis for closure
{{note}}

{{/note}}Action required
No further action is required from you in respect of this case, save for any continuing obligation previously imposed on you and recorded in the Regulatory Portal.

What happens next
The matter and its outcome will remain on the Authority''s records and may inform its ongoing supervision. Please quote enforcement case {{enforcement_case_number}} in any further correspondence concerning this matter.

Regards,
{{app_name}}','184f1219e620d9cc00bf597a73a1e6f6'),
('c23f619b-c83e-440c-bd20-5c41731f5c83','2f7cf850-986a-41ad-bc39-27fc7afe3304',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ALERT_CREATED_EMAIL','A conduct alert was raised (email)','conduct_alert_created','conduct_alert_created','email','New conduct alert: {{title}}','Conduct alert raised for {{entity_name}}: {{title}}.','1e985d8eab551d8490bd867eee5bc006'),
('c2ab1398-0046-4423-b1c0-0eafdff4a8de','b36ab030-5f48-4e7b-afd2-0095a0c417d5',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_ACKNOWLEDGED_IN_APP','Complaint acknowledgement to complainant (in_app)','conduct','complaint.acknowledged','in_app','Complaint acknowledged | {{complaint_number}}','Your complaint has been received and registered under reference {{complaint_number}}. No action is required at this time.','5880c0481c585742b3605a8616bbd876'),
('c2b9537e-500a-4a9e-b210-f93d808f935c','223b04f0-4667-4eb1-9664-e583fb52f873',2,'medium','["application_number","license_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_FINAL_APPROVED_IN_APP_223b04','Application Final Approved','application','application.final_approved','in_app','Application approved | {{application_number}}','Application {{application_number}} has been approved and licence {{license_number}} has been issued. Please sign in to the Regulatory Portal to review your licence details.','2cd6761302315e7dc8654e83dde7becb'),
('c2c07c9b-d42e-4c89-928c-efa5ce297f3e','40fe5a9c-281d-41e1-a668-520b1d9be5f0',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_IN_APP_40fe5a','Registration Returned for Correction','registration','registration.returned_for_correction','in_app','Registration returned for correction | {{registration_reference}}','Registration {{registration_reference}} has been returned to you for correction at the {{step_name}} stage. Please review the remarks and resubmit.{{#portal_url}} {{portal_url}}{{/portal_url}}','9d7094165d8edeff626bf480ac8b74e4'),
('c316d1fe-c962-42f2-8f20-e2df260c4981','39e21861-81e2-4ddf-be2b-f6d88a07c1c6',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_CREATED_EMAIL','Escalation raised on the shared spine (email)','system','escalation.created','email','Escalation raised: {{escalation_ref}}','A {{severity}} escalation ({{escalation_type}}) was raised for {{source_reference}}. Acknowledgement due {{acknowledgement_deadline}}.','d62d98c8e2267316437db546e23b2706'),
('c36f1add-af37-41db-87d7-5f75439a7068','af9de172-2a21-497c-91d3-4e64e3b8595a',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_REJECTED_IN_APP_af9de1','Application Rejected','application','application.rejected','in_app','Determination issued | {{application_number}}','A determination has been issued on application {{application_number}}: the application has not been approved. Please sign in to the Regulatory Portal to review the formal communication.','8bf531a71394497c458444da28b46fd2'),
('c37e682b-2026-48a8-8e9e-c665cc736f1f','c6e97708-4aa8-4afc-bade-4c858df59061',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_ASSESSMENT_REVIEWED_EMAIL','Prudential assessment reviewed. (email)','prudential_assessment_reviewed','prudential_assessment_reviewed','email','[Prudential] Assessment reviewed for {{entity_name}}','Assessment for {{entity_name}} has been reviewed. Notes: {{review_notes}}','153f92efa2cf9924a3b718ac033bfb70'),
('c3880fef-eb1a-4ddb-885f-074dc6aa9565','730d7381-e508-465f-8ee3-9447f43f0ccc',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RESUBMITTED_APPLICANT_EMAIL','Sent to the applicant after a resubmission is accepted by the server. (email)','application','application.resubmitted.applicant','email','Resubmission received | {{application_number}}','Dear {{applicant_name}},

We are writing to confirm that your resubmission of application {{application_number}}, submitted on behalf of {{company_name}} for authorisation as {{license_type}}, was received on {{resubmitted_at}}.

Application particulars
Sector: {{sector_name}}{{#sub_sector_name}}
Sub-sector: {{sub_sector_name}}{{/sub_sector_name}}{{#category_name}}
Category: {{category_name}}{{/category_name}}{{#current_workflow_step}}
Current assessment stage: {{current_workflow_step}}{{/current_workflow_step}}

The resubmitted application will be reviewed to confirm that the matters previously raised have been addressed. Should any item remain outstanding, a further request will be issued through the Regulatory Portal.

No action is required from you at this time.

What happens next
The Authority will resume its assessment and will notify you of any further requirements, or of the determination, in due course.

Regards,
{{app_name}}','e5df05c9f9e3f02814b82faf7fb96eca'),
('c3bd0083-5bcf-40cb-96ca-6d911a6c7dfe','3bc49f80-ace9-43df-9c51-7c73ad18ae4a',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_BREACH_CRITICAL_EMAIL','Prudential breach (email)','return','return.breach_critical','email','Prudential breach: {{metric_key}}','Return {{return_id}} breached {{metric_key}}. Value: {{value}}, threshold: {{threshold_value}}.','b43495d7f1d5b7ca6d45835e1ed4d940'),
('c3d6dce5-52c4-4569-be6f-15b88e0f51d0','101fb449-0510-4f4b-aecc-747e41021564',2,'medium','["application_number","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RESUBMISSION_REQUESTED_IN_APP_101fb4','Resubmission Requested','application','application.resubmission_requested','in_app','Resubmission required | {{application_number}}','Application {{application_number}} requires resubmission. Please review the matters raised in the Regulatory Portal, correct the application and resubmit it.','d5835a8f4b882bf189d10b5ed63a7290'),
('c42cfd2b-a55c-4413-8b0f-64417e886dad','c4884c8c-259c-4b45-91d7-2311771696ef',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CANCELLED_IN_APP','License has been cancelled (in_app)','license','license.cancelled','in_app','License {{license_number}} cancelled','License {{license_number}} has been cancelled. Reason: {{reason}}','53ab09b858297be104bebabddc77d4a6'),
('c42d9329-825f-4611-8e95-756a91729018','a499e138-a6bd-4502-a022-f0906e925ff3',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','USER_INVITED_EMAIL','A new user was invited (email)','user','user.invited','email','You have been invited to {{app_name}}','Hello {{full_name}},

You have been invited to {{app_name}}.

Click the link below to set your password and sign in:
{{invite_link}}

If you did not expect this email, please ignore it.','4a75a604a7278cc7a4024e3a3e3ea00b'),
('c432e5d8-5144-46af-b3b5-2d99d3b6334d','13ca8200-67d4-4a4b-b4ae-0ebb6b51a815',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_MORE_INFO_REQUESTED_EMAIL_13ca82','Registration More Info Requested (Email)','registration','registration.more_info_requested','email','More information needed for registration {{registration_number}}','Dear {{applicant_name}},

The reviewer of your registration {{registration_number}} has requested additional information at step "{{step_name}}".

Details requested:
{{comments}}

Portal: {{portal_url}}/update-registration-form?registration={{registration_id}}','45ce85213af4b8e579249b119eb2364b'),
('c4378cd4-2e48-4fd0-aaf1-689c8f2789e8','06b45bc2-6f1e-404c-938e-1645117e3316',3,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','LICENSE_STATUS_CHANGED_EMAIL_06b45b','License Status Changed (Email)','license','license.status_changed','email','Regulatory decision concerning licence {{license_number}}','We are writing regarding licence number {{license_number}}.

A regulatory decision concerning the licence has been issued and recorded by the Authority. The status of the licence has changed from {{old_status}} to {{new_status}}.

{{#comments}}Remarks recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal communication in full, together with any requirement, condition or timeframe applying to you as a result of the decision.

What happens next
The obligations arising from the decision, and any right of review or appeal available under the governing legislation, are set out in the formal communication. Please quote licence number {{license_number}} in any correspondence concerning this matter.

Regards,
{{app_name}}','923c2543d11e9b99812fdcddfdc2b395'),
('c5128a06-2136-4f0c-aba9-48f8efdca472','354bdaf3-e08a-473e-8844-c027ff05b6c9',1,'medium','["application_number","license_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_FINAL_APPROVED_EMAIL_354bda','Application Final Approved (Email)','application','application.final_approved','email','Application Approved: {{application_number}} — License {{license_number}}','Your application ({{application_number}}) has been approved. License Number: {{license_number}}.','450cdb8717ea458f4641115b286a32a6'),
('c58c89f5-8d94-45f6-995d-ac8305484357','41bf2e82-8e06-48d0-8b4d-40feeddfbc9c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_CONDITION_REMINDER_IN_APP','A Fit & Proper determination condition is due soon. (in_app)','fp_condition_reminder','fp_condition_reminder','in_app','F&P condition due soon','A condition is due on {{due_date}}.','c67ff0996d48dc0137797115599c6703'),
('c61d8a18-6fba-440c-901a-62f00f84a0bb','6eed056d-c208-406e-b83c-790d8e3b595d',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_REVOKED_IN_APP','License has been revoked (in_app)','license','license.revoked','in_app','License {{license_number}} revoked','License {{license_number}} has been revoked. Reason: {{reason}}','a6da154e42e43b2f63fc2d412b71064d'),
('c699515a-8ec0-4c14-a3fb-4329645b3f39','b67cf3c7-f5e7-4929-86c3-374ae7d92f9d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_APPROVED_STEP_IN_APP_b67cf3','Registration Step Approved','registration','registration.approved_step','in_app','Registration {{registration_number}} approved at {{step_name}}','Registration {{registration_number}} approved at step {{step_name}}.','5d90e248928c649c18b3095140520078'),
('c734b934-cfea-4d4d-9000-423f2a536388','a5d235ed-a152-47ae-9f0e-047640693ee5',1,'medium','["full_name","entity_name","email"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_SECONDARY_USER_CREATED_IN_APP_a5d235','Secondary User Created','entity','entity.secondary_user_created','in_app','New Secondary User Added','A secondary user ({{full_name}}) was added to {{entity_name}}.','e1db01c664d2f3e4acd6b350b43623dc'),
('c77abb6f-5879-4906-a90b-1b62c185e625','d424f4c7-f92f-43a4-bd32-b7b68c84a34a',1,'high','[]',NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00',NULL,'RFI awaiting supervisory approval (in_app)','complaint','complaint.rfi_approval_requested','in_app','RFI approval needed: {{complaint_number}}','An information request on complaint {{complaint_number}} is awaiting your approval. {{question_count}} question(s) drafted by {{drafter_name}}.',NULL),
('c79443bc-b21f-4721-a3a0-7fa18392a74c','15050c44-d0b6-41cd-b80a-cbc19226d44a',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_OUTCOME_RELEASED_EMAIL','Complaint outcome released (email)','conduct','complaint.outcome_released','email','Complaint outcome issued | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the outcome communication in full, together with any explanation of the basis on which the Authority reached its conclusion.

What happens next
Where further steps are available to you, these are set out in the outcome communication. The Authority may be limited in the information it can disclose concerning a regulated entity. Please quote reference {{complaint_number}} in any further communication on this matter.

Regards,
{{app_name}}','ea7fdc88c407725fa5f63df6ef884984'),
('c82d2467-6cbc-4e28-ac33-8626d0f68fff','185a0154-e101-4a17-b596-6cb910145a66',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_INTERNAL_MESSAGE_POSTED_EMAIL','An internal note was posted on a thread (email)','communications','correspondence.internal_message_posted','email','Internal note on {{reference}}','{{actor}} posted an internal note on: {{subject}}','92ede2318150d3659520b33c6cced978'),
('c834cf82-b782-4382-85e1-0c6b97fc143f','c5e7b5b0-7400-4128-a61c-9ab1b87edcb5',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_VARIED_EMAIL','Licence variation approved (email)','licensing','license.varied','email','Licence variation recorded | {{license_number}}','We are writing regarding licence number {{license_number}}.

The Authority has recorded a variation to the licence. The variation takes effect as recorded in the licence record.

Summary of the variation
{{variation_summary}}

Action required
Please sign in to the Regulatory Portal to review the amended licence particulars, the formal communication and any conditions arising from the variation.

What happens next
The licence, as varied, continues in force subject to its conditions. Please ensure that your operations, records and reporting reflect the variation, and contact the Authority if any aspect requires clarification.

Regards,
{{app_name}}','34114bef0fea06049cbbec1fe6109a39'),
('c85e91c8-a3d8-44ca-ac66-f95b2e981d87','2423d3ff-ad98-4178-9beb-082f629fa465',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_SUSPENDED_EMAIL','License has been suspended (email)','license','license.suspended','email','License {{license_number}} suspended','Hello,

License {{license_number}} ({{license_type}}) has been suspended.
Reason: {{reason}}

Please log in to {{app_url}}/licenses/{{license_id}} for details.

If you have questions, contact support.','7f40ccdcc3ef6281467ecc19a0fd8da3'),
('c941359a-c9be-411b-ba03-2ef40f61f22d','6cdfde28-6684-4f29-8b4c-e9fc241dc948',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_EDIT_REQUESTED_EMAIL_6cdfde','Return Edit Requested (Email)','return','return.edit_requested','email','Return reopened for amendment | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}, submitted by {{entity_name}}.

The return has been reopened so that amendments may be made. Its status has changed from {{previous_status}} to {{new_status}}.

{{#edit_reason}}Reason recorded
{{edit_reason}}

{{/edit_reason}}Action required
Please sign in to the Regulatory Portal, make the necessary amendments to the return and resubmit it so that the review may continue.

What happens next
The amended return will be reviewed on receipt and you will be notified of the outcome or of any further requirement.

Regards,
{{app_name}}','4f6c0a07fbc8d9988ce640231261598e'),
('c9b39fad-52f5-4430-888b-f497c4e43269','39a53136-df6b-4de7-869f-44f381f1004b',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_NOTICE_ISSUED_EMAIL','Fired when a formal notice is issued on an enforcement case. (email)','enforcement','enforcement.notice_issued','email','Formal notice issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued a formal notice in connection with enforcement case {{enforcement_case_number}}.

The notice sets out the matters of concern to the Authority, the basis on which it is issued and the action or representations required of you. For reasons of confidentiality, the notice itself is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the notice in full and to comply with the requirements and timeframes stated in it. You are advised to consider whether you wish to obtain independent professional advice.

What happens next
The Authority will consider any response or representations received within the period stated in the notice before determining the matter. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','54412eecb242b094f4d2be51c3e91605'),
('c9d96291-850a-4284-920b-c883824b3213','bdb241d2-e711-4e88-9ce7-5e13ced11fc5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_DECISION_READY_IN_APP','Decision package ready for issue (in_app)','licensing','application.decision_ready','in_app','Decision ready: {{application_number}}','The decision package for application {{application_number}} is ready for dispatch.','92d142d0e91c3bc65c526f1f7ecf5761'),
('ca104ddf-3a23-4244-bee6-6806758541f8','263d19e7-2ac3-43c5-b697-6abc0434994c',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RESUBMISSION_REQUESTED_IN_APP_263d19','Registration Resubmission Requested','registration','registration.resubmission_requested','in_app','Resubmit registration {{registration_number}}','Reviewer requested resubmission of registration {{registration_number}}.','971915a794cfd0df741024e0859bbf42'),
('cab4fd72-7429-45a7-8ef1-19c9776d997c','a5b02246-9787-4c34-9d7b-5fd2f78e2bf6',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_RFI_DUE_REMINDER_EMAIL','complaint.rfi_due_reminder (email)','complaint','complaint.rfi_due_reminder','email','Reminder: information required | {{complaint_number}}','We are writing further to the information request issued in connection with complaint reference {{complaint_number}}.

Our records indicate that {{outstanding_count}} item(s) remain outstanding.

Action required
Please sign in to the Regulatory Portal and provide a response to each outstanding item, together with any supporting documents.

Deadline
A response is required by {{due_at}}.

What happens next
Once your response is received, the Authority will continue its consideration of the matter. Where information remains outstanding, the Authority may proceed on the basis of the information available to it. If you have already responded, please disregard this reminder.

Regards,
{{app_name}}','2d4fdadcd226bccd9117c5765ace96d6'),
('cb277c39-3b47-4988-b6a7-1587926ae7c2','0dde150c-d275-4774-bb1b-46f4c6919281',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_BREACH_DETECTED_EMAIL','Prudential threshold breach detected. (email)','prudential_breach_detected','prudential_breach_detected','email','[Prudential] {{severity}} threshold breach for {{entity_name}}','A {{severity}} prudential breach on metric {{metric_key}} was detected for {{entity_name}} (value {{value}} vs threshold {{threshold_value}}).','aaf8254ed2e1e352d2b8d8b2eb0ca8b0'),
('cb7a22ec-2a0f-435b-a713-bc116169ed8c','c730790b-df56-4147-899f-a80b388d6fbe',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_CLOSED_IN_APP','Fired when a complaint is closed. (in_app)','complaint','complaint.closed','in_app','Complaint closed | {{complaint_number}}','Complaint {{complaint_number}} has been closed. Please sign in to review the outcome recorded by the Authority.','eb1d23e093498f6bc875e9e628748382'),
('cca94713-bb68-4282-821d-0000ef6ac8f3','3dfda524-a271-48af-bb32-b22970ef7ed2',1,'medium','["application_number","action_type"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGULATOR_ACTION_TAKEN_ON_APPLICATION_IN_APP_3dfda5','Regulator Action on Application','regulator','regulator.action_taken_on_application','in_app','Regulator action on {{application_number}}','A regulator took action ({{action_type}}) on application {{application_number}}.','39d6592d2f4ec67eb2725a487e63a667'),
('ccded57d-65e8-40de-9541-db1fa072a188','c1383509-f011-4625-828b-d844934e6d82',1,'high','[]',NULL,'2026-08-06T10:27:14.083424+00:00','2026-08-06T10:27:14.083424+00:00',NULL,'Complaint information request dispatched (in_app)','complaint','complaint.rfi_issued','in_app','Information request on complaint {{complaint_number}}','The regulator has issued an information request on complaint {{complaint_number}} with {{question_count}} question(s). Responses are due {{due_at}}.',NULL),
('ccf92c27-332d-4697-897f-ef209b8511e0','151b1742-2590-4193-998e-c829b27d3d57',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_RESOLVED_EMAIL','Escalation resolved with narrative (email)','system','escalation.resolved','email','Escalation resolved: {{escalation_ref}}','Escalation {{escalation_ref}} was resolved by {{actor_name}}. {{resolution_narrative}}','40a2a77e942d5672cf72898df4469763'),
('cd058499-7da7-4c4b-a3e4-6dde0a7144be','1a493177-f3ae-4521-b048-7d70d0269d49',1,'medium','["full_name","email","entity_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_SECONDARY_USER_CREATED_EMAIL_1a4931','Secondary User Created (Email)','entity','entity.secondary_user_created','email','New Secondary User: {{full_name}}','A secondary user ({{full_name}} <{{email}}>) was added to {{entity_name}}.','2b27683ac56969391c69aaf38729ee75'),
('cd9eb4ab-d9bf-4f76-9277-2c993fd9e846','23659bef-689c-4aff-8324-9be3a2456c00',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a registration without changing workflow state. (in_app)','registration','registration.comment_saved','in_app','Comment added on registration {{registration_reference}}','{{reviewer_name}} added a comment on registration {{registration_reference}}: {{comments}}','a4db24329b58a5409817662592a2435f'),
('cdde8a09-4b77-4131-adf9-e776732da5ee','760406ff-6c45-4235-90c7-3e203d1f8411',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_VALIDATION_FAILED_IN_APP','Return validation failed (in_app)','return','return.validation_failed','in_app','Validation issues found | Return {{return_id}}','The submitted return did not pass validation: {{error_count}} issue(s) require attention. Please sign in to review and correct the entries concerned.','b1e16e23dab3ae9ec1f11c9453103cbe'),
('ce04d9ac-c3de-4622-b4a5-b998df3fcc54','29e0c75a-515a-4c5c-b1aa-adf2fecd2fe7',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_IN_APP','Examination finding recorded (in_app)','prudential','prudential.examination_finding_recorded','in_app','Examination finding: {{entity_name}}','A {{severity_label}} examination finding was recorded for {{entity_name}}: {{finding_title}}.','8e065ab28fc63ec3cc00fcf0725a6b99'),
('cefe69bf-f022-453a-a117-103af5ff8516','3e38203d-0665-4230-944e-33b14d6296e8',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SUBMITTED_APPLICANT_IN_APP','Confirmation email to the applicant after successful application submission. (in_app)','application','application.submitted.applicant','in_app','Application submitted | {{application_number}}','Your {{license_type}} application {{application_number}} was submitted on {{submitted_at}} and is now under review. No action is required at this time.','9e4ee01123c90228044c89a69b103409'),
('cf0586f0-26bf-4309-a2af-81b353a9f73d','f9aec361-c1ed-4c23-a4ef-761148e3c795',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_EMAIL','Examination finding recorded (email)','prudential','prudential.examination_finding_recorded','email','Examination finding recorded | {{entity_name}}','We are writing in connection with the examination undertaken by the Authority in respect of {{entity_name}}.

A finding has been recorded and made available to the entity for response. The finding is titled "{{finding_title}}" and has been assessed as {{severity_label}}.

Action required
Please sign in to the Regulatory Portal to review the finding in full and to provide the entity''s response, including any remedial action taken or proposed and the timeframe for its completion.

What happens next
The Authority will consider the entity''s response and will advise whether further action, including a remediation requirement, is necessary. The supporting examination material is not reproduced in this email and remains available securely in the portal.

Regards,
{{app_name}}','a7442575397e2e9e1436ce299a1d6c12'),
('cfdd4b75-882d-41b6-82ad-f2c6d13ef394','f5094bd2-4578-4cff-8876-d94fe1c8049e',3,'medium','["application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_SUBMITTED_IN_APP_f5094b','Application Submitted','application','application.submitted','in_app','Application submitted | {{application_number}}','Application {{application_number}} has been submitted successfully and is now queued for review. No action is required from you at this time.','092b6ad401aaba4ebfa216aafe47c6bc'),
('cfe16d53-a8da-4f8e-82e6-60d600d5a2c6','3e38203d-0665-4230-944e-33b14d6296e8',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_SUBMITTED_APPLICANT_IN_APP','Confirmation email to the applicant after successful application submission. (in_app)','application','application.submitted.applicant','in_app','Application Submitted Successfully','Your application {{application_number}} has been submitted successfully and is now under review.','3b5a8e81a042431594e91508761d75a2'),
('d0ce89b9-60f6-45d3-bb6c-b15a5156485a','b25fc8dd-00ec-45be-9b03-22bc58a28460',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RESUBMITTED_APPLICANT_IN_APP','Sent to the applicant after a resubmission is accepted by the server. (in_app)','application','application.resubmitted.applicant','in_app','Resubmission received | {{application_number}}','Your resubmission of application {{application_number}} was received on {{resubmitted_at}} and is now under review. No action is required at this time.','1a975560d6ce2aaabd0f9f2055857e61'),
('d0f4d140-feab-4375-8872-496e3da41e1c','1400f70c-d69f-43d1-a522-654db43f971e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SEND_BACK_EMAIL_1400f7','Return Sent Back (Email)','return','return.send_back','email','Return {{return_name}} sent back','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) has been sent back by {{reviewer_name}} at step "{{step_name}}".

Remarks:
{{comments}}

Portal: {{portal_link}}','4990411022d7e24a172fff1ed32521e3'),
('d11ca919-21b3-40ed-8371-b850fdd51ba0','20a6d3ed-a9ca-48be-ba0b-8ebb0f591082',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_EXTERNAL_RESPONSE_RECEIVED_EMAIL','An entity replied on a communication thread (email)','communications','correspondence.external_response_received','email','Response received on {{reference}}','{{actor}} replied on: {{subject}}','c0c37945805d06b346886fe2a7b26cea'),
('d1cd470e-09ea-4054-8598-f72fc275b06d','45b17be6-9486-499e-a403-e8a6fa541735',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RFI_RAISED_EMAIL','Information request issued to the entity (email)','conduct','complaint.rfi_raised','email','Information requested on complaint {{complaint_number}}','Information has been requested from {{entity_name}} on complaint {{complaint_number}}. Response due {{due_date}}.','db7812c11a2360fd962fc4ec67706053'),
('d1fc8ba7-4eb2-4a20-8738-58da4d198dc6','bc91038b-68a5-427f-bf9e-8dd0e4a81252',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_ANALYSIS_COMPLETE_EMAIL','Consolidated prudential analysis has been generated for a return (email)','return','return.analysis_complete','email','Consolidated analysis ready — {{return_name}} ({{period}})','<p>Dear {{user_name}},</p><p>The consolidated prudential analysis for <b>{{return_name}}</b> (period {{period}}) has been generated.</p><p>Health score: <b>{{health_score}}</b><br/>Risk classification: <b>{{risk_level}}</b></p><p>Review it in the supervisor console.</p>','196cf425d0b4d4096c761b2f2384cb95'),
('d21bd904-9478-4fcc-8f89-5540569bac99','1850d5ed-058c-4075-8ebc-440d038834b0',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_RULE_CHANGED_EMAIL','Escalation rule created, updated or deactivated (email)','administration','escalation_rule.changed','email','Escalation rule {{change_type}}: {{rule_name}}','Escalation rule "{{rule_name}}" was {{change_type}} by {{actor_name}}.','55ab734b6a11bd0c96637bbed5c98f2a'),
('d23320a6-15cc-4558-ba35-3e1df22e68d5','76acf213-1e74-4132-91a0-f49cd7bc610f',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_DECISION_DISPATCHED_EMAIL','Decision dispatched to applicant (email)','licensing','application.decision_dispatched','email','Decision issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has concluded its assessment and a formal decision has now been issued in respect of the application. The outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the formal decision communication and any accompanying documents, together with any conditions or further steps stated in it.

What happens next
Any requirement, condition or timeframe applying to you is set out in the formal decision. Where a right of review or appeal is available, the decision communication explains how it may be exercised.

Regards,
{{app_name}}','639cad5b7d4cfe88f92a5807ac140385'),
('d2772a7e-def1-496b-8042-1d904dcdaf9f','708e4d08-4065-4b21-bbba-2c933d369382',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_FINDING_RESOLVED_IN_APP','A Fit & Proper screening finding was resolved (cleared or confirmed adverse). (in_app)','fp_finding_resolved','fp_finding_resolved','in_app','F&P finding resolved','A screening finding was resolved: {{outcome}}.','4b57cd81cea0a329fa5af2e79db0a32e'),
('d2a74506-3447-458c-94fb-2b7ad74ed4f0','097b994d-607c-42a4-ac1b-c2d830a62a24',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_OVERDUE_IN_APP','Return overdue (in_app)','return','return.overdue','in_app','Return overdue','Return {{return_id}} is overdue (due {{due_date}}).','6174b631c6f80ef8b841e8fde3c7c53d'),
('d2ae71a6-7974-4b21-84e3-7db128436a28','8fc74bd5-3ae4-4355-ba6a-f4553cb29a0e',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLAINT_RFI_DUE_REMINDER_IN_APP','complaint.rfi_due_reminder (in_app)','complaint','complaint.rfi_due_reminder','in_app','Information request due | {{complaint_number}}','{{outstanding_count}} item(s) remain outstanding on complaint {{complaint_number}}, due by {{due_at}}. Please respond through the portal.','ef7084d0a1eb1e2e3ced41422437e630'),
('d33be79a-405c-45b3-b0be-a161ed3cdc70','aea72b91-1468-4ba7-a220-e5c7aaf6fc93',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_VALIDATION_FAILED_EMAIL','Return validation failed (email)','return','return.validation_failed','email','Validation issues identified on your return','We are writing regarding a regulatory return submitted through the Regulatory Portal.

Automated validation of the return identified {{error_count}} issue(s) that require attention before the return can be processed further.

Action required
Please sign in to the Regulatory Portal, open the return and review the validation messages recorded against the affected entries. Please correct the entries concerned, confirm that the reported figures reconcile, and resubmit the return.

What happens next
Once the corrected return is submitted, validation will run again and the return will proceed to review where no further issues are identified.

Regards,
{{app_name}}','b776dc7c3dc6e2ba67b09a0e46f5c899'),
('d3433061-b259-4108-929f-00dc871975dc','cef39bfa-bd8e-4394-b5c0-fb09421d41ad',1,'medium','["full_name","entity_name","email"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ENTITY_PRIMARY_USER_CREATED_IN_APP_cef39b','Primary User Created','entity','entity.primary_user_created','in_app','New Primary User Added','A primary user ({{full_name}}) was added to {{entity_name}}.','f223e2df5cb98957d9bc8bb299e088fd'),
('d44df513-aa0e-4214-8a3d-67556ade0709','448565ee-27cb-463a-b692-b2366a460253',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_FINAL_REJECTED_IN_APP','Triggered when a registration is finally rejected (in_app)','registration','registration.final_rejected','in_app','Registration not approved | {{registration_reference}}','The Authority has concluded its review of registration {{registration_reference}}. The request has not been approved. Please sign in to review the reasons recorded.','dace7df5d567ebc64e3103c730a227e8'),
('d4551e9c-7e0a-4002-9371-2c2c81844435','0a353def-f5aa-4e20-98ec-35a18f57dcb1',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_PQ_INVITATION_EMAIL','Personal questionnaire invitation issued (email)','fit_and_proper','fp.pq_invitation','email','Personal questionnaire required: {{individual_name}}','A personal questionnaire has been issued for {{individual_name}} in relation to {{source_reference}}. Please complete it by {{due_date}}.','cdabde7c77cc97ec3a97354448c3e2e9'),
('d4e70074-6aff-4732-8e5b-ab5934c719cc','ec651aa9-99ee-446e-b11a-bf92db5362d9',1,'medium','["return_name","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_EMAIL_ec651a','Return Changes Requested (Email)','compliance','compliance.return_rejected_or_changes_requested','email','Changes requested on {{return_name}}','Changes were requested on your return {{return_name}}. Remarks: {{comments}}','c9e177003df72e5033ea39a434e21d31'),
('d526b13b-aa5f-4552-8505-b539834d27be','6656416b-0fea-40f9-80a7-6b915a0654d7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_STEP_ENTERED_EMAIL','Triggered when a registration enters a new workflow step (email)','registration','registration.step_entered','email','Registration {{registration_reference}} — step {{step_name}}','Registration {{registration_reference}} entered step {{step_name}} of workflow {{workflow_name}} (v{{workflow_version}}).','f7d73e3c5ba29a6e9f02e33aaad8345c'),
('d537ad9f-640c-457e-986f-bcb5f3b4f4b0','98cfcbce-f897-4241-9cf4-a184ac7f1acf',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRED_IN_APP','License has expired (in_app)','license','license.expired','in_app','License {{license_number}} expired','Your license {{license_number}} expired on {{valid_until}}.','10fdc0d46399fbc82523bb0c6919b57d'),
('d56b1a72-f8fe-476b-9269-ce4288138ffe','2cb4d30e-5c8a-4f56-934b-cf6c9c204afb',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_HIGH_SEVERITY_COMPLAINT_EMAIL','A high or critical severity complaint was recorded (email)','conduct_high_severity_complaint','conduct_high_severity_complaint','email','High-severity complaint: {{complaint_number}}','Complaint {{complaint_number}} was classified as {{severity}}.','fb579dc3560ae14ff3868e5e7c2ad228')
ON CONFLICT DO NOTHING;
INSERT INTO public.notification_template_versions ("id","template_id","version","severity","variables","published_by","published_at","created_at","template_code","name","module","event_key","channel","subject","body","content_hash") VALUES
('d5bcd0e8-61df-46f2-8456-378b070d8aeb','2b9311f6-0aba-4558-adca-2584580e12a6',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_NOTIFICATION_QUEUE_BACKLOG_EMAIL','Notification queue backlog above threshold (email)','system','system_health.notification_queue_backlog','email','Notification backlog: {{backlog_count}} pending','{{backlog_count}} notifications are pending delivery (oldest {{oldest_age}}). Investigate the delivery workers.','9a66f2b5e62ddc6137e71c0cedfa85b4'),
('d6304ebc-495d-4706-8516-4f6586931443','3e1663b7-fa98-4454-b029-955cc7faeec8',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_FINAL_REJECTED_EMAIL','Triggered when a registration is finally rejected (email)','registration','registration.final_rejected','email','Your registration {{registration_reference}} was rejected','Dear {{applicant_name}},\n\nYour registration {{registration_reference}} has been rejected.\nReason: {{reviewer_comments}}','8d8d7fe0086fed9d2facf83ddf8cd440'),
('d6571a1f-c627-4462-845b-d9d46082e33b','25fefc7b-2e75-41bf-b9e7-5128ae63e993',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_CANCELLED_EMAIL','conduct_action_cancelled (email)','conduct_action_cancelled','conduct_action_cancelled','email','[Market Conduct] Action cancelled — {{title}}','Hello,

A supervisory action has been cancelled.

Action: {{title}}

Cancellation reason:
{{cancellation_reason}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','f1f131cc2d83340da72da3a0d6f2a6b5'),
('d67fc0c5-032c-4df5-a5a6-b60534d52743','0789f674-b1af-4ad8-b4b3-e036bc4b2cf5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_SCREENING_COMPLETED_EMAIL','Screening run completed with results (email)','fit_and_proper','fp.screening_completed','email','Screening completed: {{individual_name}}','Screening for {{individual_name}} completed with result {{screening_result}} ({{hit_count}} potential matches).','c673042fef653eb82dcde8b9ee6fa637'),
('d6b12134-fc46-4d3a-becc-8d1732dd2e97','d509186d-f97f-4de4-a8ea-e8798d87fc1f',1,'medium','["license_number","old_status","new_status","comments"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_STATUS_CHANGED_IN_APP_d50918','License Status Changed','license','license.status_changed','in_app','License {{license_number}}: status changed','License {{license_number}} status changed from {{old_status}} to {{new_status}}. {{comments}}','7b43b3538e295c3d63d62ec1e572b363'),
('d72a224c-5819-4856-b818-451af7eece46','56b76918-261f-489b-8ab2-368c7696fa30',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_NOTICE_ISSUED_IN_APP','Fired when a formal notice is issued on an enforcement case. (in_app)','enforcement','enforcement.notice_issued','in_app','Enforcement notice issued | {{enforcement_case_number}}','A formal notice has been issued under enforcement case {{enforcement_case_number}}. Please sign in to review the notice and the action required of you.','db807c8b0e3607ce4eea6bd99adb6c17'),
('d748944d-0660-4b27-93ce-ae823b46ff9a','354bdaf3-e08a-473e-8844-c027ff05b6c9',2,'medium','["application_number","license_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_FINAL_APPROVED_EMAIL_354bda','Application Final Approved (Email)','application','application.final_approved','email','Application approved | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application and the application has been approved. Licence number {{license_number}} has been issued in consequence of that decision.

Action required
Please sign in to the Regulatory Portal to review the licence record, the licence certificate once available, and any conditions or ongoing obligations attaching to the licence.

What happens next
You are required to conduct licensed activities in accordance with the terms and conditions of the licence and the applicable regulatory requirements, including any periodic reporting obligations. Any material change to the information provided in your application must be notified to the Authority.

Regards,
{{app_name}}','77e5e0d27a8d47d6d5fe47f1806903f4'),
('d7c298b6-0c10-444c-ac57-50fc8ead192b','0e377272-fdea-4ce1-8f5a-a5aa41916578',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_STEP_ENTERED_IN_APP','Triggered when a registration enters a new workflow step (in_app)','registration','registration.step_entered','in_app','Registration {{registration_reference}} reached step {{step_name}}','Registration {{registration_reference}} is now at step {{step_name}}.','ccf8d8f841a20223e5c598dca965143e'),
('d7c37f26-6549-4319-9bec-dba877bfb0b7','0c6b8d60-29b8-4434-8ebe-91694c7e1991',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00',NULL,'Complaint information request dispatched (email)','complaint','complaint.rfi_issued','email','Information required | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}, which is currently under consideration by the Authority.

In order to progress the matter, the Authority requires further information.{{#question_count}} A total of {{question_count}} item(s) have been raised for response.{{/question_count}}

Action required
Please sign in to the Regulatory Portal, open the information request recorded against complaint {{complaint_number}} and provide a response to each item together with any supporting documents.

Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its consideration of the matter and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}','09781c3fe0ce02e635ec678fec43d9a3'),
('d7c680ae-fa22-49f2-98db-7095fea8a92c','29e0c75a-515a-4c5c-b1aa-adf2fecd2fe7',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PRUDENTIAL_EXAMINATION_FINDING_RECORDED_IN_APP','Examination finding recorded (in_app)','prudential','prudential.examination_finding_recorded','in_app','Examination finding recorded | {{entity_name}}','A {{severity_label}} examination finding has been recorded for {{entity_name}}: {{finding_title}}. Please sign in to review the finding and provide your response.','3d48b6ab739c80dcc031c131a26abb75'),
('d7f762d8-604f-4a5d-8526-5a47cb109b0f','9ba79165-2f7c-4357-8fbe-49151870429c',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_COMPLAINANT_UPDATE_EMAIL','Progress update issued to the complainant (email)','conduct','complaint.complainant_update','email','Complaint update | {{complaint_number}}','We are writing to provide an update on complaint reference {{complaint_number}}.

Update
{{update_summary}}

Action required
No action is required from you unless specifically requested above. Where a response is required, please provide it through the Regulatory Portal.

What happens next
The Authority will continue its consideration of the matter and will advise you of any further development or of the outcome in due course. Please quote reference {{complaint_number}} in any communication concerning this matter.

Regards,
{{app_name}}','25c37c8456b500fd550040a93fd83eba'),
('d8dce886-5ff1-4a51-9cf8-1fd45fd00974','f80de2cb-05ff-4b2b-ae9f-0746162ec8a5',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_COMMENT_ADDED_IN_APP','Notify the opposite party when a new return comment is added. (in_app)','return','return.comment_added','in_app','Remark recorded | {{return_unique_id}}','{{actor_name}} recorded a remark on return {{return_name}} ({{return_unique_id}}). Please sign in to review it.','0a97c46c7f78ebe6d567f02306d17f39'),
('d9d365f5-9e52-4485-ae1c-abda33e7e527','760406ff-6c45-4235-90c7-3e203d1f8411',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_VALIDATION_FAILED_IN_APP','Return validation failed (in_app)','return','return.validation_failed','in_app','Validation issues found | Return {{return_id}}','The submitted return did not pass validation: {{error_count}} issue(s) require attention. Please sign in to review and correct the entries concerned.','b1e16e23dab3ae9ec1f11c9453103cbe'),
('da46b00f-fc8d-4adb-8f50-50d946123852','8d1f5911-ac73-470e-83b7-485f53c118b2',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_WAIVED_EMAIL','conduct_action_waived (email)','conduct_action_waived','conduct_action_waived','email','[Market Conduct] Action waived — {{title}}','Hello,

A supervisory action has been waived.

Action: {{title}}

Waiver reason:
{{waiver_reason}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','b0074dca32fc5a8f2fc27c68a51f2582'),
('dbed0a14-9211-4f32-a3e3-5e35b2c42cf5','23e6ff58-6b01-4416-9cfb-53f2223e6377',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_REMEDIATION_DUE_EMAIL','Remediation action due soon (email)','prudential','prudential.remediation_due','email','Remediation due {{due_date}}: {{entity_name}}','Remediation action "{{action_title}}" for {{entity_name}} is due on {{due_date}}.','1773f0a6b295f81416902c958e120d04'),
('dc5bced2-aaed-4e5d-8174-d277c3b155c3','16e39cfc-1a9b-4d0d-b0ac-7fdae2b99954',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_ACTION_COMPLETED_EMAIL','A conduct action was completed (email)','conduct_action_completed','conduct_action_completed','email','[Market Conduct] Action completed — {{title}}','Hello,

A supervisory action has been marked completed.

Action: {{title}}
Outcome: {{outcome}}

Completion notes:
{{completion_notes}}

Open: {{app_url}}/conduct/actions

Regards,
Market Conduct Supervision','fdfa345cc99272eaa5fc3ce4e663f78f'),
('dd032599-d305-402f-880f-b6941feb97e7','852e4388-339d-4b6f-81cc-e720a76c7a95',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ANALYST_ASSIGNED_EMAIL','Analyst assigned to an application (email)','licensing','application.analyst_assigned','email','Analyst assignment: {{application_number}}','You have been assigned as analyst for application {{application_number}} ({{applicant_name}}).','35fdfaf831f4c70838bb9cde9e126784'),
('dd04de25-a7e4-4d2b-8182-fcc06865331d','5f998e71-f058-4971-8779-359156a9cbcc',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_FINAL_APPROVED_IN_APP','Triggered when a registration is finally approved (in_app)','registration','registration.final_approved','in_app','Registration {{registration_reference}} approved','Registration {{registration_reference}} has been approved.','2a9c5631d2c28c6baacd2043bc4e7ce7'),
('dd3a1441-5def-4daa-8a0f-27030bdef93b','d4b68716-67fc-448c-88f3-e7dbc68c4fc9',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_RETURNED_FOR_CORRECTION_EMAIL_d4b687','Registration Returned for Correction (Email)','registration','registration.returned_for_correction','email','Registration returned for correction | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which has been considered by the Authority at the {{step_name}} stage.

The request has been returned to you so that the matters identified during review may be addressed.

{{#reviewer_comments}}Matters to be addressed
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, address each of the matters identified{{#reviewer_name}} raised by {{reviewer_name}}{{/reviewer_name}}, and resubmit the registration request.

What happens next
Once your resubmission is received, the review will resume from the stage at which the request was returned.

Regards,
{{app_name}}','59ad034f860a228fab5a214861745135'),
('dd5ea643-56da-4c00-b4a4-18eb9d904c54','df646f80-0c21-47a4-b6fd-bfcd5aab51c1',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_EXPIRING_SOON_EMAIL','License expiring soon reminder (email)','license','license.expiring_soon','email','Reminder: License {{license_number}} expires in {{days_until_expiry}} day(s)','Hello,

This is a reminder that license {{license_number}} ({{license_type}}) will expire on {{valid_until}} — {{days_until_expiry}} day(s) from now.

Please log in to {{app_url}}/licenses/{{license_id}} to initiate renewal.

If you have already renewed, you can ignore this message.','524f6beea0290e5117f212584f917d01'),
('dda0108a-caeb-42d7-ae3d-da79dbc9c181','fab404e6-8c08-4bc1-9323-d9177b3995c9',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_DECISION_DISPATCHED_IN_APP','Decision dispatched to applicant (in_app)','licensing','application.decision_dispatched','in_app','Decision issued | {{application_number}}','The decision on application {{application_number}} has been issued. Outcome: {{outcome}}. Please sign in to the Regulatory Portal to review the formal decision.','deafe83df34438d2ec11a9f6a62e8d54'),
('de253865-26b0-4e4d-947f-0f9cd3d9cd50','61e7a82f-b6b7-4ab7-9674-44de732d4f8b',3,'medium','["application_number","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_REJECTED_EMAIL_61e7a8','Application Rejected (Email)','application','application.rejected','email','Determination issued | {{application_number}}','We are writing regarding application {{application_number}}.

The Authority has completed its assessment of the application. Following that assessment, the application has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal to review the formal determination and any accompanying documentation in full.

What happens next
Where the governing legislation provides a right of review or appeal, the formal determination sets out how and within what period such a request may be made. A fresh application may also be submitted where the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','2f72e7e9df156482554c1d1f7f88271f'),
('de70829f-1ad4-46e5-9d4b-24e5cacadf4e','472239a9-4123-4673-98a0-2cb099ad3330',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_SUBMITTED_IN_APP','Notify reviewers and admins when a return is submitted for review. (in_app)','return','return.submitted','in_app','Return submitted for review: {{return_unique_id}}','Return {{return_unique_id}} for {{entity_name}} ({{return_name}} {{return_period}} {{return_year}}) was submitted by {{submitted_by_name}} and is awaiting review.','27831179469d86a56f6134591c482c49'),
('dea5667a-93a7-48df-ac60-1200d4b2a7cc','097b994d-607c-42a4-ac1b-c2d830a62a24',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_OVERDUE_IN_APP','Return overdue (in_app)','return','return.overdue','in_app','Return overdue | {{return_name}}','The return {{return_name}} for {{return_period}} {{return_year}} was due by {{due_date}} and has not been received. Please file it without further delay.','faed15dbfd6ef6e5730e202332c41dd5'),
('df7312a3-bb2e-4e31-b814-b344c2c7b22b','d3c6f613-c177-48f4-9068-2b391b127a74',2,'medium','["application_number","step_name"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_APPROVED_STEP_IN_APP_d3c6f6','Workflow Step Approved','application','application.approved_step','in_app','Assessment progressed | {{application_number}}','Application {{application_number}} has completed the {{step_name}} stage and has progressed to the next stage of assessment. No action is required from you at this time.','a2d001f43a8022fba0b17e2dfc32bff2'),
('dfa0ad88-839e-423d-8e69-fbb7403f7b4f','ae56205f-2248-4f04-9b32-2683961ed1f6',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_ACTION_TAKEN_IN_APP_ae5620','Workflow Action Taken on Registration','registration','registration.workflow_action_taken','in_app','Action on registration {{registration_number}}','{{action_label}} performed on registration {{registration_number}}.','26f98d5535f63d765600d8350363ad2d'),
('dfaa5367-3e9b-4e08-bd9e-f08abe8dd1db','10b4f3ef-c375-40a4-abfe-771e35c32407',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_WORKFLOW_ACTION_TAKEN_IN_APP_10b4f3','Workflow Action Taken on Return','return','return.workflow_action_taken','in_app','Action on return {{return_name}}','{{action_label}} performed on return {{return_name}}.','51eaa1116e450913018088e1b079b3a1'),
('e06f3ecf-22d9-4b34-81c9-e3e9e79099d1','15050c44-d0b6-41cd-b80a-cbc19226d44a',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','COMPLAINT_OUTCOME_RELEASED_EMAIL','Complaint outcome released (email)','conduct','complaint.outcome_released','email','Complaint outcome issued | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}.

The Authority has concluded its consideration of the matters raised and the outcome recorded is: {{outcome}}.

Action required
Please sign in to the Regulatory Portal to review the outcome communication in full, together with any explanation of the basis on which the Authority reached its conclusion.

What happens next
Where further steps are available to you, these are set out in the outcome communication. The Authority may be limited in the information it can disclose concerning a regulated entity. Please quote reference {{complaint_number}} in any further communication on this matter.

Regards,
{{app_name}}','ea7fdc88c407725fa5f63df6ef884984'),
('e13e55cb-0ac8-46dc-b6ec-230b0e088bc9','41ea74f9-9102-462f-9e6b-1ff3c5550ba2',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_GROUP_CONTAGION_ALERT_EMAIL','Group-wide contagion risk alert (email)','prudential','prudential.group_contagion_alert','email','Group contagion alert: {{group_name}}','Contagion risk detected across the {{group_name}} group: {{summary}}. Affected entities: {{affected_entities}}.','9b1e84de12fa8932a0b98b478116edb5'),
('e157bbd7-0b8b-40bd-8827-9fd189ce10df','5e31b4e5-f0b7-40ce-b302-8bd76f6e3648',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_REINSTATED_IN_APP','License has been reinstated (in_app)','license','license.reinstated','in_app','License {{license_number}} reinstated','Your license {{license_number}} has been reinstated and is now active.','8874a883d7f0873b414370dfe4cdb60b'),
('e1d260e5-73bb-48d4-acef-18927e5362d2','8886a944-3c21-436b-be85-069cdd74eb81',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_THEMATIC_REVIEW_CLOSED_IN_APP','A thematic review was closed (in_app)','conduct_thematic_review_closed','conduct_thematic_review_closed','in_app','Thematic review closed: {{title}}','Thematic review {{title}} closed.','d60c35f327dddf61e5bcadf1e2eb2447'),
('e24d567a-192c-4fa8-8512-4eb2319ee83b','016437fa-746b-4d5c-a56b-2bf698f73069',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_DECISION_RECORDED_IN_APP','Fired when a decision is recorded on an enforcement case. (in_app)','enforcement','enforcement.decision_recorded','in_app','Enforcement decision issued | {{enforcement_case_number}}','A decision has been issued in enforcement case {{enforcement_case_number}}. Please sign in to review the decision and any obligation arising from it.','aabdf2b34e84aed94f1189b0dc69f5e0'),
('e331ff29-3b7a-4829-a311-bad6ed3bd649','bc29400f-e6e1-43f2-94f3-3ed60decbe64',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ESCALATED_TO_ENFORCEMENT_EMAIL','Fired when a complaint is escalated to an enforcement case. (email)','complaint','complaint.escalated_to_enforcement','email','Complaint {{complaint_number}} escalated — Case {{enforcement_case_number}}','Dear user,

Complaint {{complaint_number}} has been escalated to enforcement case {{enforcement_case_number}}.

Findings:
{{note}}','86169d76be7b90d2cfd4a29268361b32'),
('e3adc357-a102-4538-b45d-19ef66c60107','58ad541e-c999-4d45-8b7c-b22d99a700fd',3,'medium','["return_reference","reviewer_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_COMMENT_SAVED_EMAIL_58ad54','Return Comment Saved (Email)','return','return.comment_saved','email','Remark recorded on return | {{return_reference}}','We are writing regarding the regulatory return recorded under reference {{return_reference}}.

A remark has been recorded on the return file by {{reviewer_name}} in the course of review.

Remark
{{comments}}

Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','4f8f060ae1b6747a72f3770f0024a82d'),
('e4017140-82b0-4409-8afd-4321eee11269','72152c69-5b57-4db9-9fa4-baefc15744f8',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_CASE_WITHDRAWN_IN_APP','Fired when an enforcement case is withdrawn. (in_app)','enforcement','enforcement.case_withdrawn','in_app','Enforcement case withdrawn | {{enforcement_case_number}}','Enforcement case {{enforcement_case_number}} has been withdrawn. No further action is required from you in respect of this case.','5762ba3c7f9a8098857f8cb28e305e1c'),
('e42a9224-9580-4e9c-8571-eb9660af214e','87e6330c-6175-4d33-8147-e5535a7dbbac',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_SYSTEMIC_FLAG_RAISED_EMAIL','Complaint flagged as systemic (email)','conduct','conduct.systemic_flag_raised','email','Systemic issue flagged: {{entity_name}}','Complaint {{complaint_number}} for {{entity_name}} has been flagged as a systemic issue by {{actor_name}}.','8de0debc2b30e471dbd481992e8b17a0'),
('e44416d8-8110-4986-beb6-431592b3e4b1','b2e4f4d0-c8d6-4090-8373-a072ef32edc7',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RESUBMITTED_CONFIRMATION_EMAIL','Confirm to the submitter that a return was resubmitted successfully. (email)','return','return.resubmitted.confirmation','email','Resubmitted return received | {{return_unique_id}}','We are writing to confirm that the resubmitted regulatory return {{return_name}}, reference {{return_unique_id}}, was received by the Authority on {{resubmitted_at}}{{#actor_name}} following submission by {{actor_name}}{{/actor_name}}.

The return will be reviewed to confirm that the matters previously raised have been addressed.

Action required
No action is required from you at this time.

What happens next
The Authority will resume its review of the return and will notify you if any further correction or clarification is required.

Regards,
{{app_name}}','e0cb5ec8edb835b7048ad9c0e0eb1e47'),
('e4d17f9e-18fa-4cec-916e-8037ece4cf28','8232cf98-2e24-4806-a540-a60116fb54e2',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','FP_CONDITION_OVERDUE_IN_APP','A Fit & Proper determination condition is overdue. (in_app)','fp_condition_overdue','fp_condition_overdue','in_app','Fit and proper condition overdue','A condition arising from a fit and proper determination is overdue by {{days_overdue}} day(s). Please sign in to record compliance or advise the Authority without further delay.','568ced500c01d579892484af2c6c0254'),
('e4f0fdcc-116f-40a9-a0f8-83d68855264f','19bdd5b9-be98-4f8f-bbe3-e0ee6992d3a4',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RFI_RESPONDED_EMAIL','Entity responded to a complaint information request (email)','conduct','complaint.rfi_responded','email','Response received: complaint {{complaint_number}}','{{entity_name}} responded to the information request on complaint {{complaint_number}}.','d8a873ffd68f1e4c12fb8c3a81ddf5c4'),
('e57c1bbc-ff7d-499f-8d80-4fc3a38c65f6','f80de2cb-05ff-4b2b-ae9f-0746162ec8a5',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_COMMENT_ADDED_IN_APP','Notify the opposite party when a new return comment is added. (in_app)','return','return.comment_added','in_app','New comment on return {{return_unique_id}}','A new comment was added to return {{return_unique_id}} by {{actor_name}}.','53ec9753ec681dad3f4000036f83e7eb'),
('e58e83c4-9306-4614-b603-4e3cf19336e8','77ae1483-bc52-4e43-aabb-76411d3ed9d4',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','ESCALATION_OWNERSHIP_ASSIGNED_IN_APP','Escalation ownership taken or assigned (in_app)','system','escalation.ownership_assigned','in_app','Escalation {{escalation_ref}} assigned to you','You now own escalation {{escalation_ref}} ({{escalation_type}}). Resolution due {{resolution_deadline}}.','21524ccb2efdcfcdcbf85664e016ed11'),
('e618e3a0-2cbd-4281-b77f-95e07954bc76','ab094387-ec14-43c3-9afc-6bff5b276280',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_RESUBMITTED_EMAIL','Triggered when a registration is resubmitted (email)','registration','registration.resubmitted','email','Registration {{registration_reference}} resubmitted','Registration {{registration_reference}} was resubmitted by {{applicant_name}} on {{submitted_date}}.','726e33460c491a35ead24528be5335ea'),
('e6199e64-0de1-4f39-b9d9-6bdd2eef88ca','d261d9bd-ffbe-41ac-9131-7d1a6a054b1e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_COMPLAINANT_UPDATE_IN_APP','Progress update issued to the complainant (in_app)','conduct','complaint.complainant_update','in_app','Update on complaint {{complaint_number}}','There is an update on your complaint {{complaint_number}}: {{update_summary}}','8c97d2aabb0407ab3883a089dba2803a'),
('e61c59f8-7e7f-45a0-8efa-210e090bddee','19a261c0-0c27-40ca-a35f-932a8ff89af6',3,'medium','["receipt_number","amount","currency","application_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','PAYMENT_RECEIVED_EMAIL_19a261','Payment Received (Email)','payment','payment.received','email','Payment received | {{application_number}}','We are writing to confirm that a payment of {{currency}} {{amount}} has been received in connection with application {{application_number}}{{#receipt_number}} and recorded under receipt number {{receipt_number}}{{/receipt_number}}.

Please note that receipt of the payment is recorded; verification and reconciliation by the Authority may follow separately. You will be notified once the payment has been verified.

Action required
No action is required from you at this time. Please retain this confirmation and the receipt number for your records.

What happens next
Once the payment is verified, the application will continue through the assessment process and you will be notified of any further requirements.

Regards,
{{app_name}}','010b6710f2f324f8fb2e2c2291cdb680'),
('e6401a56-0c90-488d-b5aa-41f650a756ce','c1383509-f011-4625-828b-d844934e6d82',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00',NULL,'Complaint information request dispatched (in_app)','complaint','complaint.rfi_issued','in_app','Information required | {{complaint_number}}','Additional information is required in respect of complaint {{complaint_number}}{{#question_count}} ({{question_count}} item(s)){{/question_count}}. Please respond by {{due_at}}.','531b29e9b28f068fd5ec2ecb1d54626e'),
('e772badc-3111-4718-9b9e-2b2bb09a3dd9','cea78ff5-2f4b-4e80-a60e-6b772eda7d5e',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_ACKNOWLEDGED_EMAIL','Complaint acknowledgement to complainant (email)','conduct','complaint.acknowledged','email','Complaint {{complaint_number}} received','We have received your complaint {{complaint_number}}. It is being assessed and you will be updated as it progresses.','e23e745e3153ecdcefa72094586c2845'),
('e7bb4268-d745-4e61-84b8-585cded0ab85','13ca8200-67d4-4a4b-b4ae-0ebb6b51a815',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_MORE_INFO_REQUESTED_EMAIL_13ca82','Registration More Info Requested (Email)','registration','registration.more_info_requested','email','Information required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

As part of that review, additional information is required before the request can be progressed.

{{#reviewer_comments}}Information required
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal and provide the information and supporting documents requested{{#reviewer_name}}, as set out by {{reviewer_name}}{{/reviewer_name}}.

What happens next
Once your response is received, the Authority will continue its review of your registration request.

Regards,
{{app_name}}','1300aae83ffd5bf4519a055015859d2a'),
('e7ee345d-934e-4ec6-8445-ae882e68ad27','ed5d3483-fa10-4538-a19c-aed821d9facf',2,'medium','["registration_reference","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_REJECTED_EMAIL_ed5d34','Registration Rejected (Email)','registration','registration.rejected','email','Registration outcome | {{registration_reference}}','We are writing regarding registration request {{registration_reference}}.

The Authority has completed its review of the request. Following that review, the registration request has not been approved.

{{#comments}}Reasons recorded by the Authority
{{comments}}

{{/comments}}Action required
Please sign in to the portal to review the outcome in full. No further action is required in respect of this request unless you wish to submit a fresh request.

What happens next
A new registration request may be submitted once the matters that led to this outcome have been addressed.

Regards,
{{app_name}}','fabed974c5cd05fca5fa6a1b6253f799'),
('e7fca607-3147-44f2-a66f-abfa9809467d','be930629-e802-40a3-a481-adce12198128',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_ESCALATED_TO_SUPERVISOR_IN_APP','Application escalated to supervisor (in_app)','licensing','application.escalated_to_supervisor','in_app','Escalation: {{application_number}}','Application {{application_number}} has been escalated to supervisory review. Reason: {{reason}}.','f68ae9a8295295a5e76ce5249a65f4dc'),
('e85de420-b1c6-41f6-a3a3-774ba7fe67ba','eb1d5987-a251-437b-bbed-f3eb6c9016dc',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_CORRECTION_REQUIRED_EMAIL','Sent to the applicant when correction is required (email)','registration','registration.correction_required','email','Correction required | {{registration_reference}}','Dear {{applicant_name}},

We are writing regarding your registration request {{registration_reference}}.

The request cannot proceed in its current form. It has been made available to you again so that the matters identified during review may be corrected.

{{#reviewer_comments}}Matters to be corrected
{{reviewer_comments}}

{{/reviewer_comments}}Action required
Please sign in to the portal, correct each of the matters identified and resubmit the registration request together with any revised supporting documents.

What happens next
Review of your registration request will resume once a corrected submission has been received.

Regards,
{{app_name}}','248a982167c52a4314fdf52f82388bc0'),
('e8605b3c-3167-4ff0-a37d-51c62a356bdc','030b4d73-247c-4321-9357-7e42ff2b9c2f',1,'medium','["workflow_name","step_name","entity_name","sla_hours","elapsed_percent","remaining_hours","app_url"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SLA_WARNING_EMAIL_030b4d','SLA Warning (Email)','sla','sla.warning','email','Action needed soon: {{step_name}} for {{entity_name}}','Hello,

The approval step "{{step_name}}" in workflow "{{workflow_name}}" has reached {{elapsed_percent}}% of its {{sla_hours}}-hour SLA.

Entity: {{entity_name}}
Due in: {{remaining_hours}} hours

Please take action: {{app_url}}

This is an automated SLA warning.','4e56df6f322ef6eb2395676fed5f1577'),
('e8e2741a-43cb-41e1-b9f4-3e0e2c64b17c','0c6b8d60-29b8-4434-8ebe-91694c7e1991',3,'high','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00',NULL,'Complaint information request dispatched (email)','complaint','complaint.rfi_issued','email','Information required | {{complaint_number}}','We are writing regarding complaint reference {{complaint_number}}, which is currently under consideration by the Authority.

In order to progress the matter, the Authority requires further information.{{#question_count}} A total of {{question_count}} item(s) have been raised for response.{{/question_count}}

Action required
Please sign in to the Regulatory Portal, open the information request recorded against complaint {{complaint_number}} and provide a response to each item together with any supporting documents.

Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

What happens next
Once your response is received, the Authority will continue its consideration of the matter and will advise you of the outcome or of any further requirement.

Regards,
{{app_name}}','09781c3fe0ce02e635ec678fec43d9a3'),
('e8e701fa-8fcf-4fa6-a637-cff19c443259','1baa554f-4494-4d19-9cdc-0b3e40fb8528',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_INTEGRATION_FAILURE_IN_APP','Integration failure threshold breached (in_app)','system','system_health.integration_failure','in_app','Integration failing: {{integration_key}}','Integration {{integration_key}} recorded {{failure_count}} failures in {{window_label}}. Latest error: {{error_message}}.','516ba58dbce660e810da1d93210361d3'),
('e8f00db5-69a3-4c47-870a-c2e1f867d9f5','341e5352-bdb5-4a2a-a1b2-ea63ae4419ac',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_IN_APP','A regulator message was sent on a communication thread (in_app)','communications','correspondence.external_message_sent','in_app','New message from the regulator','{{reference}} — {{subject}}','14e938f744cf94a74aea556a98baae71'),
('e9ae2827-9ab5-458f-b8fe-257239b01b00','097b994d-607c-42a4-ac1b-c2d830a62a24',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_OVERDUE_IN_APP','Return overdue (in_app)','return','return.overdue','in_app','Return overdue | {{return_name}}','The return {{return_name}} for {{return_period}} {{return_year}} was due by {{due_date}} and has not been received. Please file it without further delay.','faed15dbfd6ef6e5730e202332c41dd5'),
('e9d93879-abc5-498e-b96a-4facdba9878d','8bcf5f69-9e8d-47e9-897c-0e56fce7804d',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_ESCALATED_EMAIL_8bcf5f','Return Escalated (Email)','return','return.escalated','email','Return {{return_name}} escalated','Dear {{entity_name}},

Your return "{{return_name}}" ({{period}} {{year}}) was escalated by {{reviewer_name}} at step "{{step_name}}".

Remarks:
{{comments}}

Portal: {{portal_link}}','d95803ca3a626f3292469c3f1b1139d6'),
('ea1c55d8-320b-4993-b079-186ffe00d0a3','12f8ec63-e931-4291-b4be-6ac5949f5e08',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_COMMITTEE_DECISION_EMAIL','Committee decision recorded (email)','fit_and_proper','fp.committee_decision','email','Committee decision: {{individual_name}}','The committee recorded the decision "{{decision}}" for {{individual_name}}.','7fa2502a22c5a391d1039a4eff662f9e'),
('ea566ea0-7174-439a-8f5b-abeba0049bc0','848908fe-1112-47e6-a026-d305c3829680',1,'medium','[]',NULL,'2026-08-23T13:55:44.145854+00:00','2026-08-23T13:55:44.145854+00:00','CONDUCT_INVESTIGATION_MONITORING_REVIEW_DUE_IN_APP','conduct_investigation.monitoring_review_due (in_app)','conduct_investigation','conduct_investigation.monitoring_review_due','in_app','Monitoring review due: {{investigation_code}}','A post-closure monitoring review for investigation {{investigation_code}} is due on {{due_date}}. Focus areas: {{focus_areas}}',NULL),
('ea579b4d-86db-4fd4-bcfe-774ca4baf006','8a376cbd-76fa-43b1-a68a-e7800bdb0be3',1,'high','[]',NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00',NULL,'RFI awaiting supervisory approval (email)','complaint','complaint.rfi_approval_requested','email','Approval needed: information request on complaint {{complaint_number}}','An information request on complaint {{complaint_number}} is awaiting approval. {{question_count}} question(s) were drafted by {{drafter_name}}. Please review, modify if needed, and approve or reject the request.',NULL),
('eab0e3c2-6da5-480d-9274-9ba72f9b4b46','4ca335bf-4dbf-458a-b0c0-babb84c6f893',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_WORKFLOW_COMPLETED_EMAIL','Triggered when a registration workflow completes (email)','registration','registration.workflow_completed','email','Registration workflow completed: {{registration_reference}}','Workflow {{workflow_name}} v{{workflow_version}} for registration {{registration_reference}} completed with status {{status}}.','56845e813efee98ad604c60572826b21'),
('eab1fe5d-c857-4fab-a653-54b1be0c7303','e75f3412-9ee6-49e2-87b8-f1d23ea948a8',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_RESPONSE_RECEIVED_EMAIL','Fired when a licensee response is recorded on an enforcement case. (email)','enforcement','enforcement.response_received','email','Response received | {{enforcement_case_number}}','We are writing to confirm that your response in connection with enforcement case {{enforcement_case_number}} has been received and recorded by the Authority.

{{#note}}Recorded particulars
{{note}}

{{/note}}Action required
No action is required from you at this time. Should any clarification or further document be required, the Authority will issue a specific request through the Regulatory Portal.

What happens next
The Authority will consider the response and any accompanying material before determining the matter, and will communicate its decision in accordance with its procedures. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','762042476d40ac99cff3d80967da6fb9'),
('eb0a4132-71c2-4afb-8c0b-55c9011cac81','8de492d5-e86d-44ea-97fa-57a030ef0401',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_BREACH_WARNING_IN_APP','Prudential warning (in_app)','return','return.breach_warning','in_app','Prudential indicator outside expected range','A reported indicator ({{metric_key}}) is outside the expected range: reported {{value}} against a threshold of {{threshold_value}}. Please sign in to review the position.','d6e20b2a34fefacc59926aa0172cee8e'),
('ec4903fa-ded6-442c-b1f9-d5fc0b3109d3','ec651aa9-99ee-446e-b11a-bf92db5362d9',3,'medium','["return_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_EMAIL_ec651a','Return Changes Requested (Email)','compliance','compliance.return_rejected_or_changes_requested','email','Correction required | {{return_name}}','We are writing regarding the regulatory return {{return_name}} submitted to the Authority.

Following review, the return cannot be accepted in its current form and corrections are required before it can be processed further.

{{#comments}}Matters to be addressed
{{comments}}

{{/comments}}Action required
Please sign in to the Regulatory Portal, address each of the matters identified, ensure that the reported figures are reconciled and resubmit the return with any supporting documents required.

What happens next
The Authority will resume its review once the corrected return has been received. The reporting obligation for the period remains outstanding until a return has been accepted.

Regards,
{{app_name}}','9990cc40c6a5f90a94414da02960f79a'),
('ec6a99f8-00a1-4370-8cab-3edc70c62be3','a9041f9b-a5ae-4439-8ed5-38d814a33981',4,'medium','["registration_reference"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_APPROVED_IN_APP_a9041f','Registration Approved','registration','registration.approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved. You may now sign in to the portal to continue.','0adb1fbecd1531c99a6cb8d1389654f2'),
('ecd41bb3-6496-4126-b53a-d929cfd762f6','f5094bd2-4578-4cff-8876-d94fe1c8049e',2,'medium','["application_number"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SUBMITTED_IN_APP_f5094b','Application Submitted','application','application.submitted','in_app','Application submitted | {{application_number}}','Application {{application_number}} has been submitted successfully and is now queued for review. No action is required from you at this time.','092b6ad401aaba4ebfa216aafe47c6bc'),
('ed5f106b-f736-41bd-be2b-45b2b6bad881','dd2a5f3b-315f-4222-be1f-323f4d0239f5',1,'medium','["license_number","license_type","reason"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_REVOKED_EMAIL_dd2a5f','License Revoked (Detailed)','license','license.revoked','email','License {{license_number}} revoked','License {{license_number}} ({{license_type}}) has been revoked.

Justification: {{reason}}

Effective immediately.','38ebd4e25cbbaa81e93594e3916e82b1'),
('ed6e2100-bee9-40ae-ad2a-5720f4674895','27a0238b-62e6-4b24-823d-f07e59e0018a',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CORRESPONDENCE_AWAITING_RESPONSE_IN_APP','A thread is awaiting a response (in_app)','communications','correspondence.awaiting_response','in_app','Response required | {{reference}}','A response is awaited on correspondence {{reference}} regarding {{subject}}. Please sign in to reply.','41be7135acba7e3af5a683befe8bafb6'),
('ee5b616b-9f38-4c63-97aa-adcac2c35e19','7e9ccae5-dfd4-4c67-991d-cc172a157c37',2,'critical','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','ENFORCEMENT_DECISION_RECORDED_EMAIL','Fired when a decision is recorded on an enforcement case. (email)','enforcement','enforcement.decision_recorded','email','Decision issued | {{enforcement_case_number}}','We are writing to advise that the Authority has issued its decision in connection with enforcement case {{enforcement_case_number}}.

The decision sets out the Authority''s determination, the reasons for it and any sanction, obligation or requirement imposed. For reasons of confidentiality, the decision is not reproduced in this email.

{{#note}}Summary recorded by the Authority
{{note}}

{{/note}}Action required
Please sign in to the Regulatory Portal to review the decision in full and to comply with any requirement and timeframe stated in it.

What happens next
Any right of review or appeal available under the governing legislation, and the period within which it may be exercised, are set out in the decision. Please quote enforcement case {{enforcement_case_number}} in all correspondence concerning this matter.

Regards,
{{app_name}}','2ec3c0b3921701232dc2d97e571f3ecb'),
('ee9ef867-1476-44d6-9119-defe6487fa24','a406b190-7b52-447a-9bff-944765c950a5',1,'low','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','COMPLAINT_RESOLVED_IN_APP','Fired when a complaint is marked resolved. (in_app)','complaint','complaint.resolved','in_app','Complaint {{complaint_number}} resolved','Complaint {{complaint_number}} has been marked resolved. {{note}}','8e939151e697f5e4b4682d1f17d408bc'),
('eefcb7b9-8d19-4a5f-8eea-660ef1de4f51','a4382545-3602-4a03-838f-82c4a755eeb4',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RULE_FIRST_FIRED_IN_APP','Rule fired for the first time after activation (in_app)','administration','rule.first_fired','in_app','Rule "{{rule_name}}" fired for the first time','The {{rule_type}} rule "{{rule_name}}" matched a record for the first time ({{source_reference}}). Review the outcome to confirm the configuration behaves as intended.','0c58903123352ea6f8d8fd91f18b3122'),
('ef679bda-f003-4fb9-98f7-a27c962d104f','72a8ee45-5c7f-4f12-bfae-80161247a8bb',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CORRESPONDENCE_EXTERNAL_RESPONSE_RECEIVED_IN_APP','An entity replied on a communication thread (in_app)','communications','correspondence.external_response_received','in_app','Response received on {{reference}}','{{actor}} replied on: {{subject}}','c0c37945805d06b346886fe2a7b26cea'),
('f01905f5-99fc-428f-8b37-2b914561453b','880e6273-e5b0-4b9d-aa8f-338825cd4e49',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','LICENSE_CERTIFICATE_ISSUED_EMAIL','Licence certificate issued (email)','licensing','license.certificate_issued','email','Licence certificate available | {{license_number}}','We are writing to advise that the licence certificate for licence number {{license_number}} has been issued and is now available to you.

Action required
Please sign in to the Regulatory Portal to download and retain a copy of the certificate for your records.

What happens next
The certificate confirms the licence number, its effective date and its period of validity. Where the licence is subject to renewal, the Authority will notify you in advance of the applicable renewal date. Please continue to observe the conditions of the licence and the applicable reporting obligations.

Regards,
{{app_name}}','6fbbfbf9aaaec17cd2c7755b08f8bacf'),
('f097df12-51c1-4ece-8f7b-cc4f42c8fd41','063fbf24-0021-4f10-bbed-34e1fc962d8a',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_COMMENT_SAVED_IN_APP','Reviewer saved a comment on a compliance return without changing workflow state. (in_app)','return','return.comment_saved','in_app','Comment added on return {{return_reference}}','{{reviewer_name}} added a comment on return {{return_reference}}: {{comments}}','daee4ffcecd41f4b65e1945de83a4449'),
('f1333ae3-1a2e-4bea-bb76-a8262490a7c5','d3b46eee-6ed1-49a8-ae5b-d34b6f79d901',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_COMMENT_ADDED_EMAIL','Notify the opposite party when a new return comment is added. (email)','return','return.comment_added','email','Remark recorded on return | {{return_unique_id}}','We are writing regarding the regulatory return {{return_name}}, reference {{return_unique_id}}.

A remark has been recorded on the return file by {{actor_name}} in the course of review.

{{#action_comments}}Remark
{{action_comments}}

{{/action_comments}}Action required
Please sign in to the Regulatory Portal to review the remark and to provide any clarification requested.

What happens next
The Authority will continue its review of the return once any clarification requested has been received.

Regards,
{{app_name}}','e8d1a31ef356b79c273c5947efd29f6c'),
('f17bfbed-32de-4b2a-b45c-92767c8442dd','ff26fef7-0361-42e4-9646-72ce2d1a8f3b',2,'medium','["application_number","step_name","comments"]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_SEND_BACK_IN_APP_ff26fe','Application Sent Back','application','application.send_back','in_app','Application returned for correction | {{application_number}}','Application {{application_number}} has been returned to you for correction at the {{step_name}} stage. Please review the reviewer''s remarks in the Regulatory Portal and resubmit.','ad5f64ab7dedcca2459ababf4bfb665f'),
('f1ac2eb4-764a-4fa6-8719-ad2357ca4465','9fc29a83-0cb3-4382-b70d-d16ce4df0ea6',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','APPLICATION_RFI_RAISED_EMAIL','A reviewer requested more information on an application. (email)','application','application.rfi_raised','email','Information required | {{application_number}}','We are writing regarding application {{application_number}}, which is currently under assessment by the Authority.

As part of our review, additional information is required before the assessment can continue.{{#item_count}} A total of {{item_count}} item(s) have been raised for your attention.{{/item_count}}

{{#summary}}Summary of the request
{{summary}}

{{/summary}}Action required
Please sign in to the Regulatory Portal, open the information request recorded against application {{application_number}}, and provide a response to each item together with any supporting documents.

{{#due_at}}Deadline
Please provide your response by {{due_at}}. If you are unable to respond by that date, please advise the Authority through the portal, stating the reason.

{{/due_at}}What happens next
Once your response is received it will be reviewed and, where the information provided is sufficient, the assessment of your application will continue.

Regards,
{{app_name}}','a62bd3910cced6b7537e7c45a71ae17b'),
('f2271289-45bf-46e0-a78a-831ba5a24211','5701607c-a39c-4a15-8de7-e226e7bb2cc7',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_EVIDENCE_UPLOADED_IN_APP','Evidence was uploaded (in_app)','conduct_evidence_uploaded','conduct_evidence_uploaded','in_app','Evidence uploaded: {{title}}','Evidence uploaded to {{context}}.','151fb6f6566d6892dee98a344a8223f4'),
('f263a6ba-721e-4908-901b-28a572c906c4','1ddcb543-e714-4bc6-aa0d-fd0109b48d46',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','AI_PROCESSING_FAILED_EMAIL','AI processing failure (email)','reporting','ai.processing_failed','email','AI processing failed: {{job_label}}','AI processing for {{job_label}} failed: {{error_message}}.','b25615a0d74ca7e0cf90a2a1474a9398'),
('f26b8f28-b34e-406d-a334-62c873889421','353097a4-9186-4298-bf80-f7bb31ba7e50',1,'medium','["application_number","amount","currency"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PAYMENT_REQUIRED_EMAIL_353097','Payment Required (Email)','payment','payment.required','email','Payment required: {{application_number}}','A payment of {{amount}} {{currency}} is required for {{application_number}} before submission can proceed.','af0c1eb1766a8978d4670dffc5282fb9'),
('f2acc2ae-b31b-4902-ae9e-9cebfe4643ec','f8655b1c-1d06-4835-bfdb-5c47bef92f50',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','AI_CRITICAL_INSIGHT_IN_APP','Critical AI insight requiring review (in_app)','reporting','ai.critical_insight','in_app','Critical AI insight: {{insight_title}}','A critical AI insight requires supervisory review: {{insight_title}}. {{insight_summary}}','1c54c312b16159d7ff9b69e0387c4c50'),
('f2b5e4c3-ed8a-43fd-b691-4856954b17ce','0694756f-368e-4469-81ba-164781fae241',1,'medium','["license_number","new_valid_until"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_RENEWAL_APPROVED_EMAIL_069475','License Renewal Approved','license','license.renewal_approved','email','License {{license_number}} renewed','Your license {{license_number}} has been renewed.

New validity: {{new_valid_until}}.

A fresh signed certificate is available in the portal.','92eb87a5241592d079e5ed7a4b7bd2c3'),
('f3a5d050-a2a1-4a56-b136-eae5538baed1','4e9aa7da-48c0-472a-8751-cda1ca752dd7',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','WORKFLOW_SLA_ESCALATION_EMAIL','Fired by the SLA escalation sweep when a workflow instance passes its SLA deadline and a new escalation tier becomes due. (email)','workflow','workflow.sla_escalation','email','[SLA Escalation Tier {{tier}}] {{process_type}} overdue by {{overdue_days}} day(s)','<p>An open workflow instance is past its SLA deadline.</p><ul><li><strong>Process:</strong> {{process_type}}</li><li><strong>Tier:</strong> {{tier}}</li><li><strong>Overdue by:</strong> {{overdue_days}} day(s)</li><li><strong>SLA deadline:</strong> {{sla_deadline}}</li></ul>','9c7b11289e7f3e48a2072e9eabc4da51'),
('f4397202-5c32-4e6e-9345-0fdf5df5eda9','04211184-52a8-4d21-bd01-3bc2567107f6',3,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RECEIVED_IN_APP_042111','Registration Received (Applicant)','registration','registration.received','in_app','Registration received | {{registration_reference}}','Your registration request {{registration_reference}} has been received and is awaiting review. No action is required at this time.','490916ada63b50e1b828a0272de94313'),
('f4655017-762a-4c97-b903-eea5b694efa6','341e5352-bdb5-4a2a-a1b2-ea63ae4419ac',2,'high','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','CORRESPONDENCE_EXTERNAL_MESSAGE_SENT_IN_APP','A regulator message was sent on a communication thread (in_app)','communications','correspondence.external_message_sent','in_app','New correspondence | {{reference}}','The Authority has sent you a communication regarding {{subject}} under reference {{reference}}. Please sign in to read it.','f66d25edd9e851dad82439a401f1b196'),
('f47c8700-0791-4e54-8d99-92e0caf75b0a','5f998e71-f058-4971-8779-359156a9cbcc',2,'low','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','REGISTRATION_FINAL_APPROVED_IN_APP','Triggered when a registration is finally approved (in_app)','registration','registration.final_approved','in_app','Registration approved | {{registration_reference}}','Registration {{registration_reference}} has been approved and your portal access is now active. Please sign in to continue.','c90cbd7769146386320395938bbed93d'),
('f48cafaf-07ec-43cb-90d6-ee890ac1d8da','d91ebfd0-d53c-439f-b9f3-d2991e8589b1',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_VALIDATION_PASSED_IN_APP','Return validation passed (in_app)','return','return.validation_passed','in_app','Return validation passed','The submitted return has passed automated validation and is now awaiting review by the Authority. No action is required at this time.','d85ab73c0e130c66b0e15765a2c44146'),
('f4f39627-366c-4b76-a075-3896d8ec6f4e','07ba5074-c721-457e-a176-c798bcaa94ae',1,'high','[]',NULL,'2026-08-06T10:17:12.537164+00:00','2026-08-06T10:17:12.537164+00:00',NULL,'RFI returned for rework (email)','complaint','complaint.rfi_rejected','email','Information request returned for complaint {{complaint_number}}','The information request drafted on complaint {{complaint_number}} was returned for rework. Reason: {{rejection_reason}}',NULL),
('f4f92904-4b8d-4969-9659-3d21f59f2061','c69fa5aa-421d-4650-800d-1a7a383a4441',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_THEMATIC_REVIEW_ASSIGNED_EMAIL','A thematic review was assigned (email)','conduct_thematic_review_assigned','conduct_thematic_review_assigned','email','Thematic review assigned to you','You are the lead officer on thematic review {{title}}.','d0ee43c4f46b623acf5c2773438424e7'),
('f5b1a846-a54a-4e96-8e23-9790aa91a5c3','5b988c5f-01e4-4a16-a0fd-eb1530c4e154',4,'medium','["registration_reference","applicant_name","login_url"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_APPROVED_EMAIL_5b988c','Registration Approved (Email)','registration','registration.approved','email','Registration approved | {{registration_reference}}','Dear {{applicant_name}},

We are pleased to confirm that your registration request {{registration_reference}} has been approved by the Authority.

Your portal account is now active. You may sign in using the email address provided during registration. Where a temporary password was issued to you, you will be required to set a new password when you first sign in.

Action required
Please sign in to the Regulatory Portal to complete your profile and to proceed with the regulatory service you require.

{{#login_url}}Sign in at: {{login_url}}

{{/login_url}}What happens next
From the portal you can submit applications, respond to requests from the Authority, file regulatory returns where applicable and track the progress of each matter under its reference number.

Regards,
{{app_name}}','cc3e27180dfee9d79a6bd20f88c1f07f'),
('f63265ac-520c-4b6e-87e0-b9f0fbbbcd5a','e260e93f-5d33-4d44-8d48-97f985894c79',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RULE_FIRST_FIRED_EMAIL','Rule fired for the first time after activation (email)','administration','rule.first_fired','email','Rule "{{rule_name}}" fired for the first time','The {{rule_type}} rule "{{rule_name}}" matched a record for the first time ({{source_reference}}). Review the outcome to confirm the configuration behaves as intended.','0c58903123352ea6f8d8fd91f18b3122'),
('f6857f8d-9904-4dcc-99fb-aa0702244472','223b04f0-4667-4eb1-9664-e583fb52f873',3,'medium','["application_number","license_number"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','APPLICATION_FINAL_APPROVED_IN_APP_223b04','Application Final Approved','application','application.final_approved','in_app','Application approved | {{application_number}}','Application {{application_number}} has been approved and licence {{license_number}} has been issued. Please sign in to the Regulatory Portal to review your licence details.','2cd6761302315e7dc8654e83dde7becb'),
('f6b526e1-43fa-4663-a230-1efc341ce9bc','971480d7-7d54-4a77-bcc0-fde3ef419723',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_EXAMINATION_NOTICE_ISSUED_EMAIL','Examination notice issued to entity (email)','prudential','prudential.examination_notice_issued','email','Examination notice: {{entity_name}}','An examination notice has been issued to {{entity_name}} for the period commencing {{start_date}}.','160858b7052e8a92d3d821be94d23dc9'),
('f6e38493-d98a-47f0-96d8-33280fb7dd4e','3ce7b2d5-e81b-41f7-96b3-f24925980813',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','FP_COMMITTEE_READY_EMAIL','Case ready for committee consideration (email)','fit_and_proper','fp.committee_ready','email','Committee ready: {{individual_name}}','The fit and proper case for {{individual_name}} is ready for committee consideration on {{meeting_date}}.','1cfd87b4d129e413aef759f9814b13f6'),
('f6ec555c-70df-476d-966b-41ec18170e6f','448565ee-27cb-463a-b692-b2366a460253',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_FINAL_REJECTED_IN_APP','Triggered when a registration is finally rejected (in_app)','registration','registration.final_rejected','in_app','Registration {{registration_reference}} rejected','Registration {{registration_reference}} has been rejected.','95443b6502ea7f76877de48b576e163a'),
('f743ee77-a61f-4cac-be6c-4ba0a08f849b','7151bff2-751b-4ee5-954c-2bb480895885',1,'medium','["registration_reference","applicant_name","applicant_email","sector_name"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_SUBMITTED_EMAIL_7151bf','New Registration (Regulators Email)','registration','registration.submitted','email','New Registration: {{registration_reference}}','A new registration ({{registration_reference}}) was submitted by {{applicant_name}} ({{applicant_email}}). Sector: {{sector_name}}.','058f01f15580582bdcc9d2a3285c73c5'),
('f76e421b-b3d6-4860-866d-d40c70ea1e8c','3519e82a-1f02-4841-8aef-b3df7176365e',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RESUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was resubmitted successfully. (in_app)','return','return.resubmitted.confirmation','in_app','Return resubmitted | {{return_unique_id}}','Return {{return_name}} ({{return_unique_id}}) was resubmitted on {{resubmitted_at}} and is now awaiting review.','e3a832c2de87cebfbf06cd82b7fd581c'),
('f7be633b-6b29-4f85-b842-bd49079c5fc6','5b988c5f-01e4-4a16-a0fd-eb1530c4e154',1,'medium','["registration_reference"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_APPROVED_EMAIL_5b988c','Registration Approved (Email)','registration','registration.approved','email','Registration Approved: {{registration_reference}}','Your registration ({{registration_reference}}) has been approved.','eea278492762f9c1326bfaae50ef48b8'),
('f7c92e98-3117-4d11-af28-10b057f770ea','77f4bf5e-a610-406c-8028-e3bf2cf9fc00',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_RFI_RAISED_EMAIL','Information request raised on a return (email)','prudential','return.rfi_raised','email','Information requested: {{return_name}}','Additional information has been requested on return {{return_name}} ({{period}}). Response due {{due_date}}.','e6e52051e8a1cd9ada715f15120183ea'),
('f8886395-bb29-4ea6-aa3c-20dfc545f6e2','06050f7d-a0d3-4259-8d23-018e79a6f4b1',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_PATTERN_ALERT_IN_APP','Pattern detected across complaints (in_app)','conduct','conduct.pattern_alert','in_app','Complaint pattern alert: {{pattern_label}}','A pattern was detected across {{complaint_count}} complaints ({{pattern_label}}). Review for possible systemic issues.','3e2452734e6c9139c6f6f936f340e4af'),
('fa3b2ef7-db13-472b-9e94-8826c208a3f7','9fc7f21b-3f30-488c-8520-eba46513f013',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','CONDUCT_MONITORING_RULE_TRIGGERED_IN_APP','A monitoring rule fired (in_app)','conduct_monitoring_rule_triggered','conduct_monitoring_rule_triggered','in_app','Monitoring rule triggered: {{rule_name}}','Monitoring rule {{rule_name}} triggered for {{entity_name}}.','565d5fc922243fc65fed355b0cf02d97'),
('fa9cd358-114a-4a1e-9960-0663d8563345','6d9cbb84-d11d-4e2e-8b64-cc9521d18824',3,'medium','["return_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','COMPLIANCE_RETURN_REJECTED_OR_CHANGES_REQUESTED_IN_APP_6d9cbb','Return Changes Requested','compliance','compliance.return_rejected_or_changes_requested','in_app','Correction required | {{return_name}}','Corrections are required to the regulatory return {{return_name}}. Please sign in, address the matters raised and resubmit the return.','c475ef3e8e1bc425356a798b1a5c331c'),
('fae95cc4-dc6b-4fdc-903e-99e3adea9844','aed04941-7a1b-4e01-b0ed-3838a0a1976f',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_RESUBMISSION_REQUESTED_IN_APP_aed049','Return Resubmission Requested','return','return.resubmission_requested','in_app','Resubmission required | {{unique_id}}','Resubmission of return {{unique_id}} is required. Please sign in to review the matters raised and file the corrected return.','949d81fb87132e23f31ee004a5348feb'),
('fb1652d5-c37e-41db-ae97-6a55149a2dcf','58e66735-4115-46b1-8b19-d72c0abd4cc4',3,'medium','["registration_reference","applicant_name"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_RECEIVED_EMAIL_58e667','Registration Received (Applicant Email)','registration','registration.received','email','Registration received | {{registration_reference}}','Dear {{applicant_name}},

We are writing to confirm that your registration request has been received by the Authority and recorded under reference {{registration_reference}}.

Your request will be reviewed to confirm that the particulars and supporting documents provided are complete and consistent with the Authority''s requirements. Should anything further be required, we will contact you with a formal request.

No action is required from you at this time. Please quote {{registration_reference}} in any communication with the Authority concerning this request.

What happens next
Once the review is concluded you will be notified of the outcome, or of any further information required, by email and through the portal.

Regards,
{{app_name}}','e4f97b6617c7088ceee11dd2b93bdcc0'),
('fb21ed99-e2b9-45e8-8d2c-ea3dbd82cac7','82d60578-0a0f-4734-9e68-172f43fbbd14',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','REGISTRATION_PENDING_REVIEW_EMAIL','Triggered when a registration is pending review (email)','registration','registration.pending_review','email','Registration {{registration_reference}} pending your review','Registration {{registration_reference}} from {{applicant_name}} is pending your review at step {{step_name}}.','e33fcaab18ec50312fdbd4590eeeb4aa'),
('fb42d427-606e-49d9-a196-71e3753d95bc','fdbf86fc-3160-4870-9f8a-635af23748f2',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','PRUDENTIAL_BREACH_DETECTED_IN_APP','Prudential threshold breach detected. (in_app)','prudential_breach_detected','prudential_breach_detected','in_app','Threshold breach: {{entity_name}} · {{metric_key}}','{{severity}} breach on {{metric_key}} (value {{value}} vs {{threshold_value}}).','8470869e62b531191e63b99716f5a0ee'),
('fbbcd185-b417-43da-ba58-d885648f5620','48243db2-5f19-4d83-b37a-8b7720089337',3,'medium','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','RETURN_SUBMITTED_CONFIRMATION_IN_APP','Confirm to the submitter that a return was submitted successfully. (in_app)','return','return.submitted.confirmation','in_app','Return submitted | {{return_unique_id}}','Return {{return_name}} for {{return_period}} {{return_year}} was submitted as {{return_unique_id}} and is now awaiting review. No action is required at this time.','25a87d4ea7b124dc96468ccd6617d390'),
('fc144cdc-e675-4d83-992c-783e8a1a151b','559dcb28-95ea-4087-ab0c-d16ad0485073',1,'high','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','RETURN_OVERDUE_EMAIL','Return overdue (email)','return','return.overdue','email','Return overdue','Return {{return_id}} is overdue. Due date: {{due_date}}.','e0a9bfc32d7a53fbcbdca212caf20efc'),
('fc5f3037-fdf3-47f0-b0d5-308c8fd1b32d','06a7cefd-2ff5-4425-b1df-2d06ab0d8a2c',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_DISPATCH_FAILURE_REPEATED_IN_APP','Repeated dispatch failure for the same event (in_app)','system','system_health.dispatch_failure_repeated','in_app','Repeated dispatch failure: {{event_key}}','Event {{event_key}} has failed to dispatch {{failure_count}} times. Latest error: {{error_message}}.','14d40acdcbc28d9186b0983b8d590acc'),
('fc708c2b-03bc-4b6c-b808-e00fc332b0a7','3dfda524-a271-48af-bb32-b22970ef7ed2',3,'medium','["application_number","action_type"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGULATOR_ACTION_TAKEN_ON_APPLICATION_IN_APP_3dfda5','Regulator Action on Application','regulator','regulator.action_taken_on_application','in_app','Assessment update | {{application_number}}','The Authority has recorded the action "{{action_type}}" on application {{application_number}}. Please sign in to the Regulatory Portal for details.','402f5977506f49be3cfbaf0ac30159a6'),
('ff083a73-08a7-4f34-a287-2e916ddb5951','5c5ef5a9-149b-4424-8e42-b94053d8cf77',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','SYSTEM_HEALTH_NOTIFICATION_QUEUE_BACKLOG_IN_APP','Notification queue backlog above threshold (in_app)','system','system_health.notification_queue_backlog','in_app','Notification backlog: {{backlog_count}} pending','{{backlog_count}} notifications are pending delivery (oldest {{oldest_age}}). Investigate the delivery workers.','9a66f2b5e62ddc6137e71c0cedfa85b4'),
('ff08b530-12b3-4d51-adc6-b84caa39d506','730d7381-e508-465f-8ee3-9447f43f0ccc',1,'medium','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','APPLICATION_RESUBMITTED_APPLICANT_EMAIL','Sent to the applicant after a resubmission is accepted by the server. (email)','application','application.resubmitted.applicant','email','Application Resubmitted Successfully - {{application_number}}','Hi {{applicant_name}},

Your application has been resubmitted successfully and is back under review by the regulator.

Application Number: {{application_number}}
License Type: {{license_type}}
Sector: {{sector_name}}
Sub-Sector: {{sub_sector_name}}
Category: {{category_name}}
Resubmitted At: {{resubmitted_at}}
Current Step: {{current_workflow_step}}

We will notify you once the review progresses. You can track the latest status from your dashboard.

Thank you,
{{company_name}}','7f66a0d26226dadc423e74413d100419'),
('ff274746-b55e-4046-ad38-1f50a5f367f7','66d1a9c7-06b5-4893-8232-5a2342b60490',3,'critical','[]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','ENFORCEMENT_RESPONSE_RECEIVED_IN_APP','Fired when a licensee response is recorded on an enforcement case. (in_app)','enforcement','enforcement.response_received','in_app','Response received | {{enforcement_case_number}}','Your response in enforcement case {{enforcement_case_number}} has been received and recorded. No action is required at this time.','560116391dc72a39b199e7e381052090'),
('ff9abd0b-2d2a-4fe9-957c-ab93dacd4d80','c8a51962-eebe-4331-bfb3-f70ebf03540f',1,'critical','[]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','NOTIFICATION_ADMIN_FAILURE_ALERT_EMAIL','Repeated email delivery failures (email)','notification','notification.admin_failure_alert','email','⚠ Email delivery failures detected on {{app_name}}','Multiple email notifications have failed to deliver in the last hour.

Failure count: {{failure_count}}
Latest event: {{latest_event_key}}
Latest error: {{latest_error}}

Review the notification log at {{app_url}}/admin/notification-logs','667006e054c9ddceb0be09008884e81a'),
('ff9dbfa9-7fc2-4ff9-92ac-e21b325e427e','89b0b722-915c-4e1b-aefe-b13cd24a107e',1,'medium','["license_number","application_number"]',NULL,'2026-08-03T08:09:48.697675+00:00','2026-08-03T08:09:48.697675+00:00','LICENSE_CREATED_EMAIL_89b0b7','License Issued (Email)','license','license.created','email','License Issued: {{license_number}}','License {{license_number}} has been issued for application {{application_number}}.','645aaf4db7801dc086a154c92d32784e'),
('ffffc434-e87d-464d-a767-62e0aaf0a8c5','d9a98c3c-5ce7-42e0-afcc-b46b34ae2000',3,'medium','["registration_reference","reviewer_name","comments"]',NULL,'2026-08-24T10:38:21.940999+00:00','2026-08-24T10:38:21.940999+00:00','REGISTRATION_COMMENT_SAVED_EMAIL_d9a98c','Registration Comment Saved (Email)','registration','registration.comment_saved','email','Reviewer remark recorded | {{registration_reference}}','We are writing regarding your registration request {{registration_reference}}, which is currently under review by the Authority.

A remark has been recorded on the registration file by {{reviewer_name}} in the course of that review.

Remark
{{comments}}

Action required
Please sign in to the portal to review the remark in full and to provide any clarification requested.

What happens next
The Authority will continue its review once any clarification requested has been received.

Regards,
{{app_name}}','0470ac8744582b4c37cd442e37d25155'),
('fffff8b3-29fa-4e99-971f-6ca1f9180044','d91ebfd0-d53c-439f-b9f3-d2991e8589b1',2,'medium','[]',NULL,'2026-08-24T10:36:41.533292+00:00','2026-08-24T10:36:41.533292+00:00','RETURN_VALIDATION_PASSED_IN_APP','Return validation passed (in_app)','return','return.validation_passed','in_app','Return validation passed','The submitted return has passed automated validation and is now awaiting review by the Authority. No action is required at this time.','d85ab73c0e130c66b0e15765a2c44146')
ON CONFLICT DO NOTHING;

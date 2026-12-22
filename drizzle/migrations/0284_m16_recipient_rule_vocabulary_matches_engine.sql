-- M16: the rule vocabulary used to validate an event before saving lacked rule types the
-- delivery engine already executes (dispatch-notification-event). Events that use them, such as
-- the correspondence events, could not be saved again, so a newly published template version
-- could never be put into use. The vocabulary now lists every type the engine executes.
CREATE OR REPLACE FUNCTION public.notification_recipient_rule_types()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_array(
    jsonb_build_object('type','applicant','label','Applicant','requires', jsonb_build_array()),
    jsonb_build_object('type','entity_primary_users','label','Entity primary users','requires', jsonb_build_array()),
    jsonb_build_object('type','entity_secondary_users','label','Entity secondary users','requires', jsonb_build_array()),
    jsonb_build_object('type','assigned_officer','label','Assigned officer','requires', jsonb_build_array()),
    jsonb_build_object('type','workflow_step_approvers','label','Workflow step approvers','requires', jsonb_build_array()),
    jsonb_build_object('type','next_step_role','label','Next-step role','requires', jsonb_build_array('role')),
    jsonb_build_object('type','previous_workflow_actors','label','Previous workflow actors','requires', jsonb_build_array()),
    jsonb_build_object('type','supervisor','label','Supervisor','requires', jsonb_build_array()),
    jsonb_build_object('type','role','label','Configured role','requires', jsonb_build_array('role')),
    jsonb_build_object('type','named_user','label','Named user','requires', jsonb_build_array('user_id')),
    jsonb_build_object('type','regulator_team','label','Regulator team','requires', jsonb_build_array('regulator_id')),
    jsonb_build_object('type','direct_email','label','Approved custom email','requires', jsonb_build_array('email')),
    jsonb_build_object('type','sector_regulators','label','Sector regulators','requires', jsonb_build_array()),
    jsonb_build_object('type','payload_user','label','User from event payload','requires', jsonb_build_array('key')),
    jsonb_build_object('type','actor_excluded','label','Exclude acting user','requires', jsonb_build_array()),
    jsonb_build_object('type','sla_process_team_leads','label','SLA process team leads','requires', jsonb_build_array()),
    jsonb_build_object('type','return_sector_regulators','label','Return sector reviewers','requires', jsonb_build_array()),
    jsonb_build_object('type','return_licensee_users','label','Return entity users','requires', jsonb_build_array()),
    jsonb_build_object('type','return_submitter','label','Return submitter','requires', jsonb_build_array()),
    jsonb_build_object('type','return_entity_users','label','Return mapped entity users','requires', jsonb_build_array()),
    jsonb_build_object('type','return_workflow_current_step_approvers','label','Return current step approvers','requires', jsonb_build_array()),
    jsonb_build_object('type','return_workflow_next_step_approvers','label','Return next step approvers','requires', jsonb_build_array()),
    jsonb_build_object('type','return_admins','label','Return administrators','requires', jsonb_build_array()),
    jsonb_build_object('type','return_regulator_admins','label','Return regulator administrators','requires', jsonb_build_array()),
    jsonb_build_object('type','licensee_primary_users','label','Institution primary users','requires', jsonb_build_array()),
    jsonb_build_object('type','licensee_secondary_users','label','Institution secondary users','requires', jsonb_build_array()),
    jsonb_build_object('type','thread_participants','label','Correspondence thread participants','requires', jsonb_build_array()),
    jsonb_build_object('type','thread_assigned_officer','label','Correspondence thread owner','requires', jsonb_build_array()),
    jsonb_build_object('type','complainant','label','Complainant','requires', jsonb_build_array()),
    jsonb_build_object('type','record_assignee','label','Officer assigned to the record','requires', jsonb_build_array()),
    jsonb_build_object('type','regulator_permission_holders','label','Regulator staff holding a permission','requires', jsonb_build_array()),
    jsonb_build_object('type','custom_email','label','Custom email address','requires', jsonb_build_array())
  );
$function$;
-- Rollback for the "pending Primary User after licence issue" change (2026-12-14).
-- Run as one transaction. Redeploy the previous function versions listed in
-- primary-user-required-2026-12-14.md alongside this file.
BEGIN;
DELETE FROM public.notification_event_configs WHERE event_key = 'license.primary_user_required';
DELETE FROM public.notification_templates WHERE event_type = 'license.primary_user_required';
DROP FUNCTION IF EXISTS public.notification_regulator_permission_holders(uuid, text, text);
DROP FUNCTION IF EXISTS public.entity_primary_user_status(uuid);
DROP FUNCTION IF EXISTS public.entity_primary_user_status_internal(uuid);
CREATE OR REPLACE FUNCTION public.notification_source_route(_entity_type text, _entity_id text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _entity_type IS NULL OR coalesce(_entity_id, '') = '' THEN NULL
    WHEN _entity_id !~ '^[A-Za-z0-9._-]+$' THEN NULL
    ELSE (
      SELECT CASE lower(_entity_type)
        WHEN 'application'            THEN '/applications/'   || _entity_id
        WHEN 'applications'           THEN '/applications/'   || _entity_id
        WHEN 'registration'           THEN '/admin/registrations/' || _entity_id
        WHEN 'license'                THEN '/licenses/'       || _entity_id
        WHEN 'licensee'               THEN '/admin/licensees/' || _entity_id
        WHEN 'license_appeal'         THEN '/admin/license-appeals?appeal=' || _entity_id
        WHEN 'return'                 THEN '/returns-mgmt/'   || _entity_id
        WHEN 'return_filed'           THEN '/returns-mgmt/'   || _entity_id
        WHEN 'returns_filed'          THEN '/returns-mgmt/'   || _entity_id
        WHEN 'compliance_return'      THEN '/compliance/'     || _entity_id
        WHEN 'complaint'              THEN '/complaints/'     || _entity_id
        WHEN 'correspondence'         THEN '/correspondence/manager?thread=' || _entity_id
        WHEN 'correspondence_thread'  THEN '/correspondence/manager?thread=' || _entity_id
        WHEN 'escalation'             THEN '/escalations?escalation=' || _entity_id
        WHEN 'fp_individual'          THEN '/fit-and-proper/individuals/' || _entity_id
        WHEN 'fp_assessment'          THEN '/fit-and-proper/assessments/' || _entity_id
        WHEN 'prudential_assessment'  THEN '/prudential/assessments/' || _entity_id
        WHEN 'enforcement_action'     THEN '/enforcement/'    || _entity_id
        WHEN 'inspection'             THEN '/inspections/'    || _entity_id
        WHEN 'payment'                THEN '/payments/'       || _entity_id
        WHEN 'report'                 THEN '/reports/'        || _entity_id
        WHEN 'form_template'          THEN '/admin/forms/'    || _entity_id
        ELSE NULL
      END
    )
  END;
$function$;
COMMIT;

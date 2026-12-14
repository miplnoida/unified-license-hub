-- Pending Primary User after licence issue (plan approved 2026-12-14).
-- 1. One server answer to "does this institution have a current Primary User".
CREATE OR REPLACE FUNCTION public.entity_primary_user_status_internal(_entity_id uuid)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT jsonb_build_object(
           'has_primary', count(*) > 0,
           'primary_count', count(*),
           'checked_at', now())
    FROM (
      SELECT a.user_id
        FROM public.entity_user_access a
       WHERE a.entity_id = _entity_id
         AND a.access_type = 'primary_user'
         AND public.entity_link_current(a.is_active, a.start_date, a.end_date)
      UNION
      SELECT m.user_id
        FROM public.entity_user_memberships m
        JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
       WHERE m.entity_id = _entity_id
         AND r.is_primary_representative
         AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    ) holders;
$fn$;

REVOKE ALL ON FUNCTION public.entity_primary_user_status_internal(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_primary_user_status_internal(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.entity_primary_user_status(_entity_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE
  v_actor uuid := auth.uid();
BEGIN
  -- Unknown and out-of-scope institutions are refused identically.
  IF v_actor IS NULL
     OR _entity_id IS NULL
     OR NOT (public.is_super_admin(v_actor)
             OR (public.is_internal_staff(v_actor)
                 AND public.sec_actor_covers_entity(v_actor, _entity_id)))
     OR NOT EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id) THEN
    RAISE EXCEPTION 'ENTITY_NOT_AVAILABLE: this institution is not available to you'
      USING ERRCODE = '42501';
  END IF;
  RETURN public.entity_primary_user_status_internal(_entity_id);
END;
$fn$;

REVOKE ALL ON FUNCTION public.entity_primary_user_status(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_primary_user_status(uuid) TO authenticated, service_role;

-- 2. Who is told: staff attached to the regulator who hold the permission; when
--    nobody does, that regulator's administrators. Global rights alone (for
--    example a break-glass account not attached to the regulator) never qualify.
CREATE OR REPLACE FUNCTION public.notification_regulator_permission_holders(
  _regulator_id uuid, _module text, _action text)
RETURNS TABLE(user_id uuid, basis text)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  WITH attached AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND public.is_internal_staff(p.id)
       AND (p.regulator_id = _regulator_id
            OR EXISTS (SELECT 1 FROM public.staff_portfolios sp
                        WHERE sp.user_id = p.id AND sp.regulator_id = _regulator_id
                          AND lower(COALESCE(sp.status, '')) = 'active'
                          AND sp.effective_from <= now()
                          AND (sp.effective_to IS NULL OR sp.effective_to > now())))
  ), holders AS (
    SELECT a.id FROM attached a WHERE public.has_permission(a.id, _module, _action)
  ), admins AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND p.regulator_id = _regulator_id
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND p.id IN (SELECT public.notification_recipients_for_role('admin'))
  )
  SELECT h.id, 'permission_holder'::text FROM holders h
  UNION ALL
  SELECT ad.id, 'regulator_admin_fallback'::text FROM admins ad
   WHERE NOT EXISTS (SELECT 1 FROM holders);
$fn$;

REVOKE ALL ON FUNCTION public.notification_regulator_permission_holders(uuid, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notification_regulator_permission_holders(uuid, text, text) TO service_role;

-- 3. The in-app notice opens the institution's Web Users tab.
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
        WHEN 'licensee_web_users'     THEN '/admin/licensees/' || _entity_id || '?tab=web-users'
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

-- 4. Event, wording and channel bindings.
DO $do$
DECLARE
  v_cfg uuid;
  v_tpl uuid;
  v_ch text;
  v_code text;
  v_subject text := 'Primary User required: {{entity_name}}';
  v_inapp text := '{{entity_name}} (licence {{license_number}}) has no Primary User. It cannot use post-licence services, returns or information requests until one is created.';
  v_email text := E'Licence {{license_number}} has been issued to {{entity_name}}, and the institution has no Primary User.\n\nIt cannot use post-licence services, returns or information requests until one is created. Open the institution''s Web Users tab and choose Create Primary User.';
BEGIN
  INSERT INTO public.notification_event_configs
    (event_key, description, title_template, message_template, email_subject_template,
     email_body_template, channels, recipient_rules, notification_type, dedupe_window_seconds,
     is_active, severity, category, action_required, module, fallback_allowed)
  VALUES
    ('license.primary_user_required',
     'A licence was issued and the institution has no current Primary User. Raised once per licence by the trusted server path.',
     v_subject, v_inapp, v_subject, v_email,
     ARRAY['in_app','email'],
     '[{"type":"regulator_permission_holders","module":"user_management","action":"create"}]'::jsonb,
     'warning', 60, true, 'high'::public.notification_severity,
     'action_required'::public.notification_category, true, 'license', false)
  ON CONFLICT (event_key) DO NOTHING
  RETURNING id INTO v_cfg;

  IF v_cfg IS NULL THEN RETURN; END IF;

  FOREACH v_ch IN ARRAY ARRAY['in_app','email'] LOOP
    v_code := 'LICENSE_PRIMARY_USER_REQUIRED_' || upper(v_ch);
    INSERT INTO public.notification_templates
      (name, event_type, channel, subject, body, variables, is_active,
       template_code, module, event_key, severity, status, version, published_version)
    VALUES
      ('license.primary_user_required (' || v_ch || ')', 'license.primary_user_required', v_ch,
       v_subject, CASE WHEN v_ch = 'email' THEN v_email ELSE v_inapp END,
       '["entity_name","license_number"]'::jsonb, true, v_code, 'license',
       'license.primary_user_required', 'high'::public.notification_severity, 'active', 1, 1)
    RETURNING id INTO v_tpl;

    INSERT INTO public.notification_template_versions
      (template_id, version, template_code, name, module, event_key, channel, severity,
       subject, body, variables, published_at)
    VALUES
      (v_tpl, 1, v_code, 'license.primary_user_required (' || v_ch || ')', 'license',
       'license.primary_user_required', v_ch, 'high'::public.notification_severity,
       v_subject, CASE WHEN v_ch = 'email' THEN v_email ELSE v_inapp END,
       '["entity_name","license_number"]'::jsonb, now());

    INSERT INTO public.notification_event_channel_templates
      (event_config_id, channel, template_id, template_version)
    VALUES (v_cfg, v_ch, v_tpl, 1);
  END LOOP;
END
$do$;

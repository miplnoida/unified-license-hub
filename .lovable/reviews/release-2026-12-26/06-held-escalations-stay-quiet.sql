-- Escalations listed in scheduled_notice_holds send nothing, at any tier, until the list entry is decided.
CREATE OR REPLACE FUNCTION public.trg_escalation_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_payload jsonb;
BEGIN
  v_payload := jsonb_build_object(
    'escalation_ref', NEW.escalation_ref,
    'escalation_type', NEW.escalation_type,
    'severity', NEW.severity,
    'current_tier', NEW.current_tier,
    'source_module', NEW.source_module,
    'source_reference', COALESCE(NEW.source_reference, NEW.source_entity_id::text),
    'source_entity_type', NEW.source_entity_type,
    'source_entity_id', NEW.source_entity_id,
    'assigned_user_id', NEW.assigned_user_id,
    'acknowledgement_deadline', NEW.acknowledgement_deadline,
    'resolution_deadline', NEW.resolution_deadline,
    'resolution_narrative', NEW.resolution_narrative
  );

  -- While an old escalation waits for a decision on its notices, later tiers stay quiet too.
  IF TG_OP = 'UPDATE' AND EXISTS (SELECT 1 FROM public.scheduled_notice_holds h
       WHERE h.entity_type = 'escalation' AND h.entity_id = NEW.id AND h.status = 'held') THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' AND current_setting('app.escalation_notice_hold', true) = 'on' THEN
    INSERT INTO public.scheduled_notice_holds(job_key, event_key, entity_type, entity_id, due_at, description, payload)
    VALUES ('complaint-escalation-sweep', 'escalation.created', 'escalation', NEW.id, now(),
            'Escalation of complaint ' || COALESCE(NEW.source_reference, NEW.source_entity_id::text), v_payload)
    ON CONFLICT DO NOTHING;
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    PERFORM public.notification_enqueue_event('escalation.created', 'escalation', NEW.id, v_payload,
      'tier' || COALESCE(NEW.current_tier, 0)::text, NEW.correlation_id);
    IF NEW.assigned_user_id IS NOT NULL THEN
      PERFORM public.notification_enqueue_event('escalation.ownership_assigned', 'escalation', NEW.id, v_payload,
        NEW.assigned_user_id::text, NEW.correlation_id);
    END IF;
    RETURN NEW;
  END IF;

  IF COALESCE(NEW.current_tier, 0) > COALESCE(OLD.current_tier, 0) THEN
    PERFORM public.notification_enqueue_event('escalation.tier_advanced', 'escalation', NEW.id, v_payload,
      'tier' || COALESCE(NEW.current_tier, 0)::text, NEW.correlation_id);
  END IF;

  IF NEW.assigned_user_id IS NOT NULL AND NEW.assigned_user_id IS DISTINCT FROM OLD.assigned_user_id THEN
    PERFORM public.notification_enqueue_event('escalation.ownership_assigned', 'escalation', NEW.id, v_payload,
      NEW.assigned_user_id::text, NEW.correlation_id);
  END IF;

  IF NEW.status::text IN ('resolved','closed') AND OLD.status IS DISTINCT FROM NEW.status THEN
    PERFORM public.notification_enqueue_event('escalation.resolved', 'escalation', NEW.id, v_payload,
      NEW.status::text, NEW.correlation_id);
  END IF;

  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.escalation_notify(_escalation_id uuid, _event_key text, _role text, _tier integer, _title text, _body text, _immediate boolean DEFAULT false, _dedupe_ref uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  e public.escalations;
  v_uid uuid;
  v_email text;
  v_sent integer := 0;
  v_channels text[];
  v_raw jsonb;
  v_ref uuid := coalesce(_dedupe_ref, gen_random_uuid());
BEGIN
  SELECT * INTO e FROM public.escalations WHERE id = _escalation_id;
  IF e.id IS NULL THEN RETURN 0; END IF;
  IF EXISTS (SELECT 1 FROM public.scheduled_notice_holds h
       WHERE h.entity_type = 'escalation' AND h.entity_id = e.id AND h.status = 'held') THEN
    INSERT INTO public.escalation_notification_events
      (escalation_id, tier, event_key, recipient_role, channel, outcome, detail)
    VALUES (e.id, _tier, _event_key, _role, 'in_app', 'no_recipient',
            jsonb_build_object('reason', 'held for a decision on notices that fell due while the job was stopped'));
    RETURN 0;
  END IF;

  v_raw := public.escalation_tier_config(e.rule_id, _tier)->'channels';
  IF v_raw IS NULL OR jsonb_typeof(v_raw) <> 'array' OR jsonb_array_length(v_raw) = 0 THEN
    v_channels := ARRAY['in_app','email']::text[];
  ELSE
    v_channels := ARRAY(SELECT jsonb_array_elements_text(v_raw));
  END IF;

  FOR v_uid, v_email IN
    SELECT DISTINCT p.id, p.email
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role::text = _role
    UNION
    SELECT p.id, p.email FROM public.profiles p
    WHERE e.assigned_user_id IS NOT NULL AND p.id = e.assigned_user_id
  LOOP
    IF 'in_app' = ANY(v_channels) THEN
      INSERT INTO public.notifications
        (user_id, title, message, type, entity_type, entity_id, channel, severity, category,
         module, action_required, event_key, correlation_id, metadata, recipient_role,
         source_reference, source_route, system_required)
      VALUES
        (v_uid, _title, _body, 'alert', 'escalation', e.id::text, 'in_app',
         CASE e.severity WHEN 'critical' THEN 'critical' WHEN 'high' THEN 'high'
                         WHEN 'low' THEN 'low' ELSE 'medium' END::public.notification_severity,
         'action_required'::public.notification_category,
         'escalation_management', true, _event_key, e.correlation_id,
         jsonb_build_object('escalation_ref', e.escalation_ref, 'tier', _tier,
                            'source_module', e.source_module, 'escalation_type', e.escalation_type),
         _role, e.escalation_ref, '/admin/escalations',
         e.severity = 'critical');

      INSERT INTO public.escalation_notification_events
        (escalation_id, tier, event_key, recipient_role, recipient_user_id, channel, outcome)
      VALUES (e.id, _tier, _event_key, _role, v_uid, 'in_app', 'delivered');
    END IF;

    IF 'email' = ANY(v_channels) AND v_email IS NOT NULL AND v_email <> '' THEN
      INSERT INTO public.notification_outbox
        (event_key, entity_type, entity_id, recipient_user_id, recipient_email, channel,
         subject, body, payload, status, correlation_id, action_history_id)
      VALUES
        (_event_key, 'escalation', e.id, v_uid, v_email, 'email',
         _title, _body,
         jsonb_build_object('escalation_ref', e.escalation_ref, 'tier', _tier,
                            'severity', e.severity, 'immediate', _immediate),
         'pending', e.correlation_id, v_ref)
      ON CONFLICT (event_key, entity_id, COALESCE((recipient_user_id)::text, recipient_email),
                   channel, COALESCE((action_history_id)::text, ''::text))
      DO NOTHING;

      INSERT INTO public.escalation_notification_events
        (escalation_id, tier, event_key, recipient_role, recipient_user_id, channel, outcome)
      VALUES (e.id, _tier, _event_key, _role, v_uid, 'email', 'queued');
    END IF;

    v_sent := v_sent + 1;
  END LOOP;

  IF v_sent = 0 THEN
    INSERT INTO public.escalation_notification_events
      (escalation_id, tier, event_key, recipient_role, channel, outcome, detail)
    VALUES (e.id, _tier, _event_key, _role, 'in_app', 'no_recipient',
            jsonb_build_object('reason', 'no user holds role ' || coalesce(_role, '(null)')));
  END IF;

  RETURN v_sent;
END;
$function$
;

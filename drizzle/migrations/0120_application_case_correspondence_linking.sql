-- Application correspondence must use the real application ID, canonical number
-- and that application's institution. Existing threads are not rewritten.

CREATE OR REPLACE FUNCTION public.create_correspondence_thread(_subject text, _summary text, _sender_name text, _sender_org text DEFAULT NULL::text, _sender_email text DEFAULT NULL::text, _channel text DEFAULT 'email'::text, _category text DEFAULT 'General'::text, _priority text DEFAULT NULL::text, _licensee_id uuid DEFAULT NULL::uuid, _tags text[] DEFAULT '{}'::text[], _body text DEFAULT NULL::text, _thread_type text DEFAULT 'general_correspondence'::text, _source_type text DEFAULT NULL::text, _source_id uuid DEFAULT NULL::uuid, _source_reference text DEFAULT NULL::text, _is_entity_facing boolean DEFAULT true, _participants jsonb DEFAULT '[]'::jsonb, _captured_inbound boolean DEFAULT false)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_staff boolean;
  v_licensee uuid := _licensee_id;
  v_rule public.correspondence_routing_rules%ROWTYPE;
  v_priority text := COALESCE(_priority, 'normal');
  v_sla integer := 5;
  v_id uuid;
  v_actor text;
  v_entity_facing boolean := COALESCE(_is_entity_facing, true);
  v_module text;
  v_p jsonb;
  v_route jsonb;
  v_capture boolean := false;
  v_source_type text := _source_type;
  v_source_id uuid := _source_id;
  v_source_reference text := _source_reference;
  v_application public.applications%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  v_staff := public.is_internal_staff(v_user);
  IF NOT v_staff THEN
    v_licensee := public.user_licensee_id(v_user);
    IF v_licensee IS NULL THEN RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501'; END IF;
  END IF;
  IF _thread_type = 'internal_discussion' THEN v_entity_facing := false; END IF;

  IF lower(COALESCE(v_source_type, '')) IN ('application', 'applications', 'registration') THEN
    IF v_source_id IS NULL AND NULLIF(btrim(v_source_reference), '') IS NOT NULL THEN
      IF NOT v_staff THEN RAISE EXCEPTION 'case_not_accessible' USING ERRCODE = '42501'; END IF;
      SELECT a.* INTO v_application
        FROM public.applications a
       WHERE upper(a.application_number) = upper(btrim(v_source_reference));
      IF NOT FOUND THEN RAISE EXCEPTION 'application_not_found' USING ERRCODE = 'P0002'; END IF;
      v_source_id := v_application.id;
    ELSIF v_source_id IS NOT NULL THEN
      SELECT a.* INTO v_application FROM public.applications a WHERE a.id = v_source_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'application_not_found' USING ERRCODE = 'P0002'; END IF;
    END IF;

    IF v_application.id IS NOT NULL THEN
      v_source_type := 'application';
      v_source_id := v_application.id;
      v_source_reference := v_application.application_number;
      v_licensee := v_application.entity_id;
    END IF;
  END IF;

  IF _thread_type NOT IN ('general_correspondence', 'internal_discussion')
     AND v_source_id IS NULL AND v_source_reference IS NULL THEN
    RAISE EXCEPTION 'linked_case_required';
  END IF;
  IF v_source_id IS NOT NULL AND NOT public.correspondence_case_readable(v_source_type, v_source_id, v_user) THEN
    RAISE EXCEPTION 'case_not_accessible' USING ERRCODE = '42501';
  END IF;
  v_actor := public.correspondence_actor_label(v_user);
  -- staff explicitly capturing correspondence received from an external sender
  v_capture := v_staff AND v_entity_facing AND COALESCE(_captured_inbound, false);
  v_module := public.correspondence_module_for(v_source_type, _category, _thread_type);

  -- Routing decision (single source of truth: public.correspondence_route_decide)
  v_route := public.correspondence_route_decide(_category, _channel, _subject, v_priority);
  IF COALESCE((v_route->>'matched')::boolean, false) THEN
    SELECT * INTO v_rule FROM public.correspondence_routing_rules
     WHERE id = (v_route->>'rule_id')::uuid;
    v_sla := COALESCE((v_route->>'sla_days')::int, v_sla);
    IF _priority IS NULL THEN v_priority := COALESCE(v_route->>'priority', v_priority); END IF;
  END IF;

  INSERT INTO public.correspondence_threads (
    subject, summary, sender_name, sender_org, sender_email, channel, category,
    priority, licensee_id, tags, sla_days, sla_hours, due_at, retention_expires_at,
    assigned_unit, assigned_officer, status, created_by,
    thread_type, thread_state, source_type, source_id, source_reference,
    is_entity_facing, last_message_at, module
  ) VALUES (
    _subject, _summary, _sender_name, _sender_org, _sender_email, _channel, _category,
    v_priority, v_licensee, COALESCE(_tags, '{}'), v_sla, v_sla * 24,
    now() + (v_sla || ' days')::interval, now() + interval '7 years',
    v_rule.assign_unit, v_rule.assign_officer,
    CASE WHEN v_rule.id IS NOT NULL THEN 'assigned' ELSE 'received' END,
    v_user,
    COALESCE(_thread_type, 'general_correspondence'), 'open',
    v_source_type, v_source_id, v_source_reference, v_entity_facing, now(), v_module
  ) RETURNING id INTO v_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
  VALUES (v_id, v_user, v_actor, CASE WHEN v_staff THEN 'Staff' ELSE 'Licensee' END,
          'THREAD_CREATED',
          'Type: ' || COALESCE(_thread_type, 'general_correspondence') || ' · Module: ' || v_module || ' · Channel: ' || _channel,
          v_entity_facing);

  IF v_rule.id IS NOT NULL THEN
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (v_id, v_user, 'Routing Engine', 'System', 'THREAD_STATUS_CHANGED',
            'Routed to ' || v_rule.assign_unit || COALESCE(' -> ' || v_rule.assign_officer, '') || ' (rule: ' || v_rule.name || ')', false);
  END IF;

  INSERT INTO public.correspondence_thread_participants (thread_id, user_id, party_type, display_name, party_role, last_read_at, is_internal)
  VALUES (v_id, v_user, CASE WHEN v_staff THEN 'officer' ELSE 'entity' END, v_actor,
          CASE WHEN v_staff THEN 'Officer' ELSE 'Entity' END, now(), v_staff)
  ON CONFLICT (thread_id, user_id) DO NOTHING;

  IF _participants IS NOT NULL THEN
    FOR v_p IN SELECT * FROM jsonb_array_elements(_participants) LOOP
      INSERT INTO public.correspondence_thread_participants (thread_id, user_id, party_type, display_name, party_role, is_internal)
      VALUES (v_id,
              NULLIF(v_p->>'user_id', '')::uuid,
              COALESCE(v_p->>'party_type', 'officer'),
              COALESCE(v_p->>'display_name', 'Participant'),
              v_p->>'party_role',
              COALESCE((v_p->>'is_internal')::boolean,
                       CASE WHEN NULLIF(v_p->>'user_id','') IS NOT NULL
                            THEN public.is_internal_staff((v_p->>'user_id')::uuid) ELSE false END))
      ON CONFLICT (thread_id, user_id) DO NOTHING;
    END LOOP;
  END IF;

  IF _body IS NOT NULL AND length(TRIM(_body)) > 0 THEN
    INSERT INTO public.correspondence_messages (
      thread_id, direction, channel, subject, body, author_id, author_name, author_role,
      message_kind, delivery_status, is_internal_note
    ) VALUES (
      v_id, CASE WHEN v_staff AND NOT v_capture THEN 'outbound' ELSE 'inbound' END, _channel, _subject, _body, v_user,
      COALESCE(_sender_name, v_actor),
      CASE WHEN v_capture THEN 'External sender' WHEN v_staff THEN 'Staff' ELSE 'Licensee' END,
      CASE WHEN NOT v_entity_facing THEN 'internal'
           WHEN v_staff AND NOT v_capture THEN 'external_outbound' ELSE 'external_inbound' END,
      CASE WHEN v_capture THEN 'received' ELSE 'sent' END,
      NOT v_entity_facing
    );
  END IF;

  RETURN v_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_correspondence_thread(text, text, text, text, text, text, text, text, uuid, text[], text, text, text, uuid, text, boolean, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_correspondence_thread(text, text, text, text, text, text, text, text, uuid, text[], text, text, text, uuid, text, boolean, jsonb, boolean) TO authenticated, service_role, app_certification_runner;

CREATE OR REPLACE FUNCTION public.correspondence_thread_link_case(_thread_id uuid, _source_type text, _source_id uuid, _source_reference text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_actor text;
  v_application public.applications%ROWTYPE;
  v_source_reference text := _source_reference;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT public.is_internal_staff(v_user) THEN RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.correspondence_thread_visible(_thread_id, v_user) THEN RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.correspondence_case_readable(_source_type, _source_id, v_user) THEN
    RAISE EXCEPTION 'case_not_accessible' USING ERRCODE = '42501';
  END IF;

  IF lower(COALESCE(_source_type, '')) IN ('application', 'applications', 'registration') THEN
    SELECT a.* INTO v_application FROM public.applications a WHERE a.id = _source_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'application_not_found' USING ERRCODE = 'P0002'; END IF;
    v_source_reference := v_application.application_number;
  END IF;

  v_actor := public.correspondence_actor_label(v_user);

  UPDATE public.correspondence_threads
     SET source_type = _source_type,
         source_id = _source_id,
         source_reference = CASE
           WHEN v_application.id IS NOT NULL THEN v_source_reference
           ELSE COALESCE(v_source_reference, source_reference)
         END,
         licensee_id = CASE
           WHEN v_application.id IS NOT NULL THEN v_application.entity_id
           ELSE licensee_id
         END,
         module = public.correspondence_module_for(_source_type, category, thread_type)
   WHERE id = _thread_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
  VALUES (_thread_id, v_user, v_actor, 'Staff', 'THREAD_STATUS_CHANGED',
          'Linked to ' || _source_type || COALESCE(' ' || v_source_reference, ''), true);
END;
$function$;

REVOKE ALL ON FUNCTION public.correspondence_thread_link_case(uuid, text, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.correspondence_thread_link_case(uuid, text, uuid, text) TO authenticated;

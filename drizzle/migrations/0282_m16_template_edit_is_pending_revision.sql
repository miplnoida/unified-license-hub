CREATE OR REPLACE FUNCTION public.notification_template_save(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  tid uuid := NULLIF(_payload->>'id', '')::uuid;
  before_row jsonb;
  code text := NULLIF(_payload->>'template_code', '');
  chan text := COALESCE(NULLIF(_payload->>'channel',''), 'email');
BEGIN
  PERFORM public.notification_admin_guard('manage_templates');

  IF chan NOT IN ('in_app','email','sms') THEN
    RAISE EXCEPTION 'invalid_channel: %', chan;
  END IF;
  IF COALESCE(_payload->>'name','') = '' THEN RAISE EXCEPTION 'name_required'; END IF;
  IF COALESCE(_payload->>'event_key','') = '' THEN RAISE EXCEPTION 'event_key_required'; END IF;

  IF tid IS NULL THEN
    code := COALESCE(code, upper(regexp_replace(_payload->>'event_key', '[^a-zA-Z0-9]+', '_', 'g'))
              || '_' || upper(chan) || '_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    INSERT INTO public.notification_templates (
      name, template_code, module, event_key, event_type, channel, severity,
      subject, body, variables, status, version, is_active, created_by, updated_by
    ) VALUES (
      _payload->>'name', code,
      COALESCE(NULLIF(_payload->>'module',''), split_part(_payload->>'event_key', '.', 1)),
      _payload->>'event_key', _payload->>'event_key', chan,
      COALESCE(NULLIF(_payload->>'severity','')::notification_severity, 'medium'),
      _payload->>'subject', _payload->>'body',
      COALESCE(_payload->'variables', '[]'::jsonb),
      'draft', 1, false, auth.uid(), auth.uid()
    ) RETURNING id INTO tid;

    PERFORM public.notification_admin_audit('notification_template_created', 'notification_template', tid::text,
      NULL, jsonb_build_object('name', _payload->>'name', 'template_code', code, 'channel', chan));
    RETURN tid;
  END IF;

  SELECT to_jsonb(t) INTO before_row FROM public.notification_templates t WHERE t.id = tid;
  IF before_row IS NULL THEN RAISE EXCEPTION 'template_not_found'; END IF;
  IF before_row->>'status' = 'archived' THEN RAISE EXCEPTION 'template_archived: unarchive before editing'; END IF;

  UPDATE public.notification_templates SET
    name = _payload->>'name',
    module = COALESCE(NULLIF(_payload->>'module',''), split_part(_payload->>'event_key', '.', 1)),
    event_key = _payload->>'event_key',
    event_type = _payload->>'event_key',
    channel = chan,
    severity = COALESCE(NULLIF(_payload->>'severity','')::notification_severity, severity),
    subject = _payload->>'subject',
    body = _payload->>'body',
    variables = COALESCE(_payload->'variables', variables),
    template_code = COALESCE(code, template_code),
    updated_by = auth.uid(),
    updated_at = now()
  WHERE id = tid;

  -- M16: wording saved on a published template is a pending revision. It is numbered one
  -- above the live version until it is published, so the screen can show it as unpublished
  -- and offer Publish. Notices keep using the published snapshot meanwhile.
  UPDATE public.notification_templates t SET version = CASE
      WHEN t.published_version IS NULL THEN t.version
      WHEN EXISTS (
        SELECT 1 FROM public.notification_template_versions v
         WHERE v.template_id = t.id AND v.version = t.published_version
           AND COALESCE(v.subject,'') = COALESCE(t.subject,'')
           AND COALESCE(v.body,'') = COALESCE(t.body,'')
      ) THEN t.published_version
      ELSE t.published_version + 1 END
  WHERE t.id = tid;

  PERFORM public.notification_admin_audit('notification_template_updated', 'notification_template', tid::text,
    before_row, (SELECT to_jsonb(t) FROM public.notification_templates t WHERE t.id = tid));
  RETURN tid;
END;
$function$;

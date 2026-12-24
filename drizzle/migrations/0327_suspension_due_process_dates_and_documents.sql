CREATE OR REPLACE FUNCTION public.license_representation_documents(_license_id uuid, _documents jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_out jsonb; v_n int;
BEGIN
  IF _documents IS NULL OR jsonb_typeof(_documents) = 'null' OR _documents = '[]'::jsonb THEN RETURN '[]'::jsonb; END IF;
  IF jsonb_typeof(_documents) <> 'array' OR jsonb_array_length(_documents) > 10 THEN
    RAISE EXCEPTION 'DOCUMENT_INVALID' USING ERRCODE='22023', DETAIL = 'The attached document could not be read. Attach the file again.';
  END IF;
  SELECT count(*), jsonb_agg(jsonb_build_object('file_upload_id', f.id, 'file_name', f.file_name,
                                                'file_path', f.file_path, 'file_size', f.file_size) ORDER BY f.created_at)
    INTO v_n, v_out
    FROM public.file_uploads f
   WHERE f.id::text IN (SELECT d->>'file_upload_id' FROM jsonb_array_elements(_documents) d)
     AND f.uploaded_by = auth.uid()
     AND f.entity_type = 'license_representation'
     AND f.entity_id = _license_id::text
     AND NOT COALESCE(f.is_quarantined, false);
  IF v_n <> jsonb_array_length(_documents) THEN
    RAISE EXCEPTION 'DOCUMENT_INVALID' USING ERRCODE='22023', DETAIL = 'The attached document was not found for this licence. Attach the file again.';
  END IF;
  RETURN v_out;
END $function$;
REVOKE ALL ON FUNCTION public.license_representation_documents(uuid, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.license_lifecycle_step(_license_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_avail jsonb; v_offer jsonb; req jsonb; f jsonb; fv text; v_gates jsonb;
  v_result jsonb;
  v_governed_actor uuid;
  v_legal text;
  v_step_kind text;
BEGIN
  -- Governed final approval only: server connection, trusted decision context and
  -- a verified approver. Nothing a signed-in or signed-out browser caller can set.
  IF auth.uid() IS NULL
     AND COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted'
     AND COALESCE(
           NULLIF(current_setting('request.jwt.claim.role', true), ''),
           (NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'),
           current_user) = 'service_role' THEN
    v_governed_actor := public.workflow_effect_actor();
    IF v_governed_actor IS NOT NULL THEN
      PERFORM set_config('request.jwt.claim.sub', v_governed_actor::text, true);
    END IF;
  END IF;

  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  -- Authority first: an unauthorised caller is refused before any licence state is read.
  PERFORM public.license_lifecycle_action_require_authority(_action_key);

  -- A planned status change whose date has arrived is applied before the licence state is judged.
  PERFORM public.license_apply_due_status_change(_license_id);

  -- The legal basis given on a decision step is recorded on the open review it decides,
  -- only where none is recorded yet.
  v_legal := NULLIF(btrim(COALESCE(_payload->>'legal_basis','')), '');
  v_step_kind := CASE _action_key
                   WHEN 'SUSPEND' THEN 'suspension'
                   WHEN 'REVOKE' THEN 'revocation'
                   WHEN 'REINSTATE' THEN 'reinstatement'
                   WHEN 'REFUSE_REINSTATEMENT' THEN 'reinstatement'
                   WHEN 'ACCEPT_SURRENDER' THEN 'surrender'
                   WHEN 'REFUSE_SURRENDER' THEN 'surrender'
                   WHEN 'MARK_EXPIRED' THEN 'expiry'
                   ELSE NULL END;
  IF v_legal IS NOT NULL AND v_step_kind IS NOT NULL THEN
    UPDATE public.license_lifecycle_matters m
       SET legal_basis = v_legal, updated_at = now()
     WHERE m.license_id = _license_id
       AND m.status = 'open'
       AND m.matter_kind = v_step_kind
       AND btrim(COALESCE(m.legal_basis, '')) = ''
       AND (COALESCE(_payload->>'matter_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
            OR m.id = (_payload->>'matter_id')::uuid);
  END IF;

  v_avail := public.license_lifecycle_available_actions(_license_id);
  SELECT a INTO v_offer FROM jsonb_array_elements(v_avail) a
   WHERE a->>'key' = _action_key
     AND (_payload->>'matter_id' IS NULL OR a->>'matter_id' IS NULL OR a->>'matter_id' = _payload->>'matter_id')
   LIMIT 1;

  IF v_offer IS NULL AND _action_key NOT IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023',
      DETAIL = 'Action ' || _action_key || ' is not available for this licence in its current state.';
  END IF;

  IF v_offer IS NOT NULL THEN
    req := public.license_action_input_requirements(_license_id, _action_key, v_offer->>'matter_kind');
    FOR f IN SELECT value FROM jsonb_array_elements(req) LOOP
      IF COALESCE((f->>'required')::boolean, false) THEN
        fv := NULLIF(btrim(COALESCE(_payload->>(f->>'key'), '')), '');
        IF fv IS NULL THEN
          RAISE EXCEPTION 'FIELD_REQUIRED' USING ERRCODE='22023',
            DETAIL = (f->>'label') || ' is required for ' || _action_key || '.';
        END IF;
      END IF;
    END LOOP;
  END IF;

  -- F06-06: dates that would remove the company's opportunity to answer, or record a
  -- reinstatement for a day on which the licence is not yet back in force, are refused.
  IF _action_key = 'ISSUE_NOTICE'
     AND NULLIF(btrim(COALESCE(_payload->>'representation_deadline','')), '')::date <= current_date THEN
    RAISE EXCEPTION 'REPRESENTATION_DEADLINE_INVALID' USING ERRCODE='22023',
      DETAIL = 'The representation deadline must be after today, so that the company has time to respond.';
  END IF;
  IF _action_key = 'RECORD_REPRESENTATION'
     AND NULLIF(btrim(COALESCE(_payload->>'received_at','')), '')::date > current_date THEN
    RAISE EXCEPTION 'RECEIVED_DATE_INVALID' USING ERRCODE='22023',
      DETAIL = 'The received date cannot be after today.';
  END IF;
  IF _action_key = 'REINSTATE'
     AND NULLIF(btrim(COALESCE(_payload->>'effective_date','')), '')::date > current_date THEN
    RAISE EXCEPTION 'EFFECTIVE_DATE_INVALID' USING ERRCODE='22023',
      DETAIL = 'A reinstatement takes effect at once, so the effective date cannot be after today.';
  END IF;

  -- Files are taken from the caller's own stored uploads for this licence, never from the request text.
  IF _action_key = 'RECORD_REPRESENTATION' THEN
    _payload := COALESCE(_payload,'{}'::jsonb)
      || jsonb_build_object('documents', public.license_representation_documents(_license_id, _payload->'documents'));
  END IF;

  -- A.15–A.18: outstanding blocking fees / incomplete verification stop
  -- every determinative or renewal-granting step.
  IF _action_key IN ('APPROVE_RENEWAL','APPROVE_VARIATION','DECIDE_SUSPENSION','DECIDE_REVOCATION',
                     'DECIDE_REINSTATEMENT','ACCEPT_SURRENDER') THEN
    v_gates := public.license_lifecycle_gates(_license_id, NULLIF(_payload->>'matter_id','')::uuid);
    IF jsonb_array_length(v_gates) > 0 THEN
      RAISE EXCEPTION 'BLOCKED' USING ERRCODE='22023',
        DETAIL = (SELECT string_agg(b->>'label', '; ') FROM jsonb_array_elements(v_gates) b);
    END IF;
  END IF;

  v_result := public.license_lifecycle_action(_license_id, _action_key, COALESCE(_payload,'{}'::jsonb), _reason);

  -- The approver identity is lent to this step only, never to what follows it.
  IF v_governed_actor IS NOT NULL THEN
    PERFORM set_config('request.jwt.claim.sub', '', true);
  END IF;

  RETURN v_result;
END $function$
;

CREATE OR REPLACE FUNCTION public.license_action_input_requirements(_license_id uuid, _action_key text, _matter_kind text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE cfg jsonb; v_days int; v_out jsonb := '[]'::jsonb;
BEGIN
  cfg := public.license_lifecycle_config_resolve(_license_id, COALESCE(_matter_kind,'renewal'));
  v_days := COALESCE((cfg->>'representation_period_days')::int, 14);

  IF _action_key = 'ISSUE_NOTICE' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','subject','label','Notice subject','type','text','required',true),
      jsonb_build_object('key','body','label','Notice body','type','textarea','required',true),
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, true)),
      jsonb_build_object('key','delivery_channel','label','Delivery channel','type','select','required',true,
        'options', jsonb_build_array('email','post','registered_post','hand_delivery','portal')),
      jsonb_build_object('key','notice_reference','label','Notice reference','type','text','required',false),
      jsonb_build_object('key','correspondence_thread_id','label','Correspondence thread','type','text','required',false),
      jsonb_build_object('key','representation_deadline','label',
        'Representation deadline (server default: ' || v_days || ' days)','type','date','required',false,
        'help','Leave blank to use the configured representation period.')
    );
  ELSIF _action_key = 'RECORD_REPRESENTATION' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','summary','label','Representation summary','type','textarea','required',true),
      jsonb_build_object('key','received_via','label','Received via','type','select','required',true,
        'options', jsonb_build_array('email','post','portal','meeting','other')),
      jsonb_build_object('key','submitter_name','label','Submitted by (name)','type','text','required',true),
      jsonb_build_object('key','received_at','label','Received date','type','date','required',false,
        'help','Late status is derived by the server from the notice deadline.'),
      jsonb_build_object('key','documents','label','Supporting document','type','file','required',false)
    );
  ELSIF _action_key = 'WAIVE_REPRESENTATION_PERIOD' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','waiver_reason','label','Waiver reason','type','textarea','required',true));
  ELSIF _action_key IN ('COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW','COMPLETE_REINSTATEMENT_VERIFICATION') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, false)));
  ELSIF _action_key IN ('SUSPEND','REVOKE','REINSTATE','ACCEPT_SURRENDER','MARK_EXPIRED',
                        'REFUSE_SURRENDER','REFUSE_REINSTATEMENT') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, true)),
      jsonb_build_object('key','effective_date','label','Effective date','type','date','required',true),
      jsonb_build_object('key','artifact_reference','label','Decision artifact reference','type','text','required',false));
  ELSIF _action_key IN ('BEGIN_SUSPENSION','BEGIN_REVOCATION','BEGIN_SURRENDER','BEGIN_REINSTATEMENT','BEGIN_EXPIRY_REVIEW') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','source_kind','label','Source / trigger','type','select','required',true,
        'options', jsonb_build_array('condition_breach','prudential_matter','examination_finding','conduct_matter',
          'enforcement_case','complaint','licensing_review','entity_request','time_based_expiry','manual_referral')),
      jsonb_build_object('key','source_reference','label','Source reference','type','text','required',false),
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea','required',false),
      jsonb_build_object('key','team','label','Owning team','type','text','required',false),
      jsonb_build_object('key','due_at','label','Target completion date','type','date','required',false));
  END IF;

  RETURN v_out;
END $function$
;

CREATE OR REPLACE FUNCTION public.license_adverse_matter_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  can_view boolean;
  v_matters jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
  m record; tl jsonb; n record; rp record; d record; pre jsonb; cfg jsonb;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  can_view := public.is_super_admin(uid)
           OR public.has_permission(uid,'license_management','view')
           OR EXISTS (SELECT 1 FROM public.licenses l WHERE l.id=_license_id AND l.holder_id=uid);
  IF NOT can_view THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  FOR m IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = _license_id
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY (status='open') DESC, opened_at DESC
  LOOP
    cfg := public.license_lifecycle_config_resolve(_license_id, m.matter_kind);
    pre := CASE WHEN m.status='open' THEN public.license_matter_prerequisites(m.id) ELSE '[]'::jsonb END;

    tl := jsonb_build_array(jsonb_build_object(
      'key','matter_opened','label','Matter opened','at', m.opened_at,
      'detail', COALESCE(m.reason, m.title),
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.opened_by),
      'state','done'));

    FOR n IN SELECT * FROM public.license_matter_notices WHERE matter_id=m.id ORDER BY issued_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','notice','label','Notice issued — ' || COALESCE(n.notice_reference,'unreferenced'),
          'at', n.issued_at, 'detail', n.subject,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = n.issued_by), 'state','done',
          'meta', jsonb_build_object('delivery_channel', n.delivery_channel,
                                     'representation_deadline', n.representation_deadline,
                                     'legal_basis', n.legal_basis)),
        jsonb_build_object('key','notice_delivery','label','Delivery evidence',
          'at', n.delivery_confirmed_at, 'detail',
          CASE WHEN n.delivery_confirmed_at IS NOT NULL
               THEN 'Delivery confirmed via ' || COALESCE(n.delivery_channel,'unknown channel')
               ELSE 'Delivery not yet confirmed' END,
          'state', CASE WHEN n.delivery_confirmed_at IS NOT NULL THEN 'done' ELSE 'pending' END,
          'meta', jsonb_build_object('evidence', n.delivery_evidence)),
        jsonb_build_object('key','representation_window','label','Representation period',
          'at', n.representation_deadline,
          'detail', CASE WHEN n.representation_deadline IS NULL THEN 'No representation period configured'
                         WHEN n.representation_deadline > now() THEN 'Open until ' || to_char(n.representation_deadline,'DD Mon YYYY')
                         ELSE 'Closed ' || to_char(n.representation_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN n.representation_deadline IS NULL THEN 'skipped'
                        WHEN n.representation_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    FOR rp IN SELECT * FROM public.license_matter_representations WHERE matter_id=m.id ORDER BY received_at LOOP
      tl := tl || jsonb_build_array(jsonb_build_object(
        'key', CASE WHEN rp.is_waiver THEN 'representation_waived' ELSE 'representation_received' END,
        'label', CASE WHEN rp.is_waiver THEN 'Representation period waived' ELSE 'Representation received' END,
        'at', rp.received_at,
        'detail', COALESCE(rp.summary, rp.waiver_reason),
        'actor', COALESCE(rp.submitter_name, (SELECT full_name FROM public.profiles p WHERE p.id = rp.recorded_by)),
        'state','done',
        'meta', jsonb_build_object('received_via', rp.received_via, 'is_late', rp.is_late,
                                   'documents', rp.documents)));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','evidence_review','label','Evidence review',
      'at', COALESCE(m.metadata->'complete_evidence_review'->>'at',
                     m.metadata->'complete_surrender_review'->>'at',
                     m.metadata->'complete_reinstatement_verification'->>'at'),
      'detail', COALESCE(m.metadata->'complete_evidence_review'->>'note',
                         m.metadata->'complete_surrender_review'->>'note',
                         m.metadata->'complete_reinstatement_verification'->>'note'),
      'state', CASE WHEN m.stage IN ('DECISION_READY','DECIDED','CLOSED') THEN 'done'
                    WHEN m.stage IN ('EVIDENCE_REVIEW','VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW') THEN 'current'
                    ELSE 'pending' END));

    FOR d IN SELECT * FROM public.license_decisions WHERE matter_id=m.id ORDER BY decided_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','decision','label','Decision — ' || d.decision_reference,
          'at', d.decided_at, 'detail', d.rationale,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = d.actor_id), 'state','done',
          'meta', jsonb_build_object('decision', d.decision, 'authority', d.authority,
                                     'from_status', d.from_status, 'to_status', d.to_status,
                                     'legal_basis', d.legal_basis)),
        jsonb_build_object('key','effective','label','Effective date', 'at', d.effective_date,
          'detail', NULL, 'state', CASE WHEN d.effective_date IS NULL THEN 'skipped'
                                       WHEN d.effective_date > current_date THEN 'pending' ELSE 'done' END),
        jsonb_build_object('key','appeal','label','Appeal rights',
          'at', d.appeal_deadline,
          'detail', CASE WHEN NOT d.appealable THEN 'Decision is not appealable'
                         ELSE 'Appealable until ' || to_char(d.appeal_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN NOT d.appealable THEN 'skipped'
                        WHEN d.appeal_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','closure','label','Matter closed', 'at', m.closed_at,
      'detail', CASE WHEN m.closed_at IS NULL THEN 'Matter is open' ELSE m.decision END,
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.closed_by),
      'state', CASE WHEN m.closed_at IS NULL THEN 'pending' ELSE 'done' END));

    v_matters := v_matters || jsonb_build_array(jsonb_build_object(
      'id', m.id, 'matter_reference', m.matter_reference, 'matter_kind', m.matter_kind,
      'title', m.title, 'stage', m.stage, 'status', m.status,
      'source_kind', m.source_kind, 'source_reference', m.source_reference, 'source_id', m.source_id,
      'legal_basis', m.legal_basis, 'reason', m.reason,
      'owner_user_id', m.owner_user_id,
      'owner_name', (SELECT full_name FROM public.profiles p WHERE p.id = m.owner_user_id),
      'team', m.team, 'sla_due_at', m.sla_due_at, 'due_at', m.due_at,
      'sla_state', CASE WHEN m.status <> 'open' THEN 'closed'
                        WHEN m.sla_due_at IS NULL THEN 'none'
                        WHEN m.sla_due_at < now() THEN 'breached'
                        WHEN m.sla_due_at < now() + interval '3 days' THEN 'at_risk'
                        ELSE 'on_track' END,
      'waiting_on', m.waiting_on, 'opened_at', m.opened_at, 'closed_at', m.closed_at,
      'effective_date', m.effective_date, 'related_matter_id', m.related_matter_id,
      'related_matter_reference', (SELECT x.matter_reference FROM public.license_lifecycle_matters x WHERE x.id = m.related_matter_id),
      'blockers', pre,
      'config', cfg,
      'timeline', tl,
      'notices', COALESCE((SELECT jsonb_agg(to_jsonb(n2) ORDER BY n2.issued_at)
                             FROM public.license_matter_notices n2 WHERE n2.matter_id=m.id), '[]'::jsonb),
      'representations', COALESCE((SELECT jsonb_agg(to_jsonb(r2) ORDER BY r2.received_at)
                             FROM public.license_matter_representations r2 WHERE r2.matter_id=m.id), '[]'::jsonb),
      'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d2) ORDER BY d2.decided_at)
                             FROM public.license_decisions d2 WHERE d2.matter_id=m.id), '[]'::jsonb)
    ));
  END LOOP;

  SELECT COALESCE(jsonb_agg(a || jsonb_build_object('input_requirements',
            public.license_action_input_requirements(_license_id, a->>'key', a->>'matter_kind'))), '[]'::jsonb)
    INTO v_actions
    FROM jsonb_array_elements(public.license_lifecycle_available_actions(_license_id)) a;

  RETURN jsonb_build_object(
    'license_id', _license_id,
    'matters', v_matters,
    'actions', v_actions,
    'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d3) ORDER BY d3.decided_at DESC)
                             FROM public.license_decisions d3 WHERE d3.license_id=_license_id), '[]'::jsonb),
    'generated_at', now());
END $function$
;

-- The executor is reached only through license_lifecycle_step, which checks every required field and date.
REVOKE ALL ON FUNCTION public.license_lifecycle_action(uuid, text, jsonb, text) FROM PUBLIC, anon, authenticated;

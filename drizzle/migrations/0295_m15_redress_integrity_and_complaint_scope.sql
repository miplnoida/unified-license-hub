-- M15 T15-03-B (2026-12-23): redress save cannot change status to completed/verified/cancelled,
-- an item cannot be edited through another complaint, audit entries name the redress item,
-- and outcome/redress records are readable only where the complaint itself is.
CREATE OR REPLACE FUNCTION public.complaint_redress_save(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cid uuid := nullif(_payload->>'complaint_id','')::uuid;
        v_id uuid := nullif(_payload->>'id','')::uuid;
        t public.complaint_redress_types; r public.complaint_redress;
        v_exp int := nullif(_payload->>'expected_row_version','')::int;
        v_item_cid uuid; v_status text := nullif(_payload->>'status','');
BEGIN
  -- An existing item always belongs to its own complaint: the complaint is taken from the item,
  -- and a different complaint named by the caller is refused (M15 T15-03-B).
  IF v_id IS NOT NULL THEN
    SELECT complaint_id INTO v_item_cid FROM public.complaint_redress WHERE id=v_id;
    IF v_item_cid IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
    IF v_cid IS NOT NULL AND v_cid <> v_item_cid THEN
      RAISE EXCEPTION 'not_authorized: this redress item does not belong to the complaint named' USING ERRCODE='42501';
    END IF;
    v_cid := v_item_cid;
  END IF;
  IF v_cid IS NULL THEN RAISE EXCEPTION 'complaint_required' USING ERRCODE='22023'; END IF;
  PERFORM public.mc03_guard(v_cid,'edit');

  SELECT * INTO t FROM public.complaint_redress_types
   WHERE id = nullif(_payload->>'redress_type_id','')::uuid AND is_active;
  IF t.id IS NULL THEN RAISE EXCEPTION 'redress_type_required' USING ERRCODE='22023'; END IF;
  IF coalesce(btrim(_payload->>'affected_party_label'),'')='' THEN
    RAISE EXCEPTION 'affected_party_required' USING ERRCODE='22023'; END IF;
  IF coalesce(btrim(_payload->>'action_required'),'')='' THEN
    RAISE EXCEPTION 'action_required_required' USING ERRCODE='22023'; END IF;
  IF t.requires_amount AND coalesce((nullif(_payload->>'amount',''))::numeric,0) <= 0 THEN
    RAISE EXCEPTION 'amount_required' USING ERRCODE='22023'; END IF;
  IF t.requires_due_date AND nullif(_payload->>'due_date','') IS NULL THEN
    RAISE EXCEPTION 'due_date_required' USING ERRCODE='22023'; END IF;

  IF v_id IS NULL THEN
    -- Redress is recorded as part of the outcome review: never before the complaint is ready for
    -- outcome review, and never after that review has been submitted (same rule as the screen).
    IF NOT coalesce((public.complaint_outcome_gate(v_cid)->>'ok')::boolean, false) THEN
      RAISE EXCEPTION 'outcome_review_required' USING ERRCODE='22023',
        HINT='Redress can be recorded only once the complaint is ready for outcome review.';
    END IF;
    IF EXISTS (SELECT 1 FROM public.complaint_outcomes o
                WHERE o.complaint_id=v_cid AND o.is_current AND o.status='SUBMITTED') THEN
      RAISE EXCEPTION 'outcome_locked' USING ERRCODE='22023',
        HINT='The outcome review is already submitted; redress cannot be added to it.';
    END IF;
    INSERT INTO public.complaint_redress(
      complaint_id, allegation_id, party_id, affected_party_label, redress_type_id,
      amount, currency, action_required, responsible_entity, responsible_licensee_id,
      due_date, is_required, rationale, created_by, updated_by,
      outcome_id)
    VALUES (v_cid,
      nullif(_payload->>'allegation_id','')::uuid,
      nullif(_payload->>'party_id','')::uuid,
      btrim(_payload->>'affected_party_label'), t.id,
      nullif(_payload->>'amount','')::numeric,
      coalesce(nullif(btrim(_payload->>'currency'),''), CASE WHEN t.requires_amount THEN public.monetary_base_currency() ELSE NULL END),
      btrim(_payload->>'action_required'),
      nullif(btrim(_payload->>'responsible_entity'),''),
      nullif(_payload->>'responsible_licensee_id','')::uuid,
      nullif(_payload->>'due_date','')::date,
      coalesce((_payload->>'is_required')::boolean,true),
      nullif(btrim(_payload->>'rationale'),''),
      auth.uid(), auth.uid(),
      (SELECT id FROM public.complaint_outcomes WHERE complaint_id=v_cid AND is_current))
    RETURNING id INTO v_id;
  ELSE
    SELECT * INTO r FROM public.complaint_redress WHERE id=v_id FOR UPDATE;
    IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
    IF r.status IN ('VERIFIED','CANCELLED') THEN
      RAISE EXCEPTION 'redress_locked' USING ERRCODE='22023'; END IF;
    IF v_exp IS NOT NULL AND v_exp <> r.row_version THEN
      RAISE EXCEPTION 'stale_state' USING ERRCODE='40001'; END IF;
    -- Saving never completes, verifies or cancels an item: those have their own commands
    -- (completion evidence, an independent verifier, a cancellation reason).
    IF v_status IS NOT NULL AND v_status <> r.status
       AND NOT (v_status IN ('PLANNED','IN_PROGRESS') AND r.status IN ('PLANNED','IN_PROGRESS')) THEN
      RAISE EXCEPTION 'redress_status_not_allowed' USING ERRCODE='22023',
        HINT='Use the complete, verify or cancel action to change the status of a redress item.';
    END IF;
    UPDATE public.complaint_redress SET
      allegation_id = nullif(_payload->>'allegation_id','')::uuid,
      party_id = nullif(_payload->>'party_id','')::uuid,
      affected_party_label = btrim(_payload->>'affected_party_label'),
      redress_type_id = t.id,
      amount = nullif(_payload->>'amount','')::numeric,
      currency = coalesce(nullif(btrim(_payload->>'currency'),''), currency),
      action_required = btrim(_payload->>'action_required'),
      responsible_entity = nullif(btrim(_payload->>'responsible_entity'),''),
      responsible_licensee_id = nullif(_payload->>'responsible_licensee_id','')::uuid,
      due_date = nullif(_payload->>'due_date','')::date,
      is_required = coalesce((_payload->>'is_required')::boolean, is_required),
      rationale = nullif(btrim(_payload->>'rationale'),''),
      status = coalesce(v_status, status),
      row_version = r.row_version+1, updated_by = auth.uid()
    WHERE id=v_id;
  END IF;

  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.saved','complaint',v_cid,
          jsonb_build_object('redress_id',v_id,'redress_item',t.label));
  RETURN v_id;
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_redress_complete(_redress_id uuid, _note text, _evidence_file_id uuid DEFAULT NULL::uuid, _expected_row_version integer DEFAULT NULL::integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.complaint_redress; t public.complaint_redress_types;
BEGIN
  SELECT * INTO r FROM public.complaint_redress WHERE id=_redress_id FOR UPDATE;
  IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
  PERFORM public.mc03_guard(r.complaint_id,'edit');
  IF r.status IN ('VERIFIED','CANCELLED') THEN RAISE EXCEPTION 'redress_locked' USING ERRCODE='22023'; END IF;
  IF _expected_row_version IS NOT NULL AND _expected_row_version <> r.row_version THEN
    RAISE EXCEPTION 'stale_state' USING ERRCODE='40001'; END IF;
  SELECT * INTO t FROM public.complaint_redress_types WHERE id=r.redress_type_id;
  IF coalesce(t.requires_evidence,true) AND _evidence_file_id IS NULL
     AND coalesce(length(btrim(_note)),0) < 10 THEN
    RAISE EXCEPTION 'completion_evidence_required' USING ERRCODE='22023';
  END IF;

  UPDATE public.complaint_redress
     SET status='COMPLETED', completion_note=nullif(btrim(_note),''),
         completion_evidence_file_id=_evidence_file_id,
         completed_by=auth.uid(), completed_at=now(),
         row_version=r.row_version+1, updated_by=auth.uid()
   WHERE id=_redress_id;

  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.completed','complaint',r.complaint_id,
          jsonb_build_object('redress_id',_redress_id,'redress_item',t.label));
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_redress_verify(_redress_id uuid, _note text, _expected_row_version integer DEFAULT NULL::integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.complaint_redress;
BEGIN
  SELECT * INTO r FROM public.complaint_redress WHERE id=_redress_id FOR UPDATE;
  IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
  PERFORM public.mc03_guard(r.complaint_id,'edit');
  IF r.status <> 'COMPLETED' THEN RAISE EXCEPTION 'redress_not_completed' USING ERRCODE='22023'; END IF;
  -- Verification belongs to an officer other than the one who recorded completion (no Super Administrator exception).
  IF r.completed_by IS NOT NULL AND r.completed_by = auth.uid() THEN
    RAISE EXCEPTION 'not_authorized: redress is verified by an officer other than the one who recorded its completion'
      USING ERRCODE='42501'; END IF;
  IF coalesce(length(btrim(_note)),0) < 5 THEN
    RAISE EXCEPTION 'verification_note_required' USING ERRCODE='22023'; END IF;
  IF _expected_row_version IS NOT NULL AND _expected_row_version <> r.row_version THEN
    RAISE EXCEPTION 'stale_state' USING ERRCODE='40001'; END IF;

  UPDATE public.complaint_redress
     SET status='VERIFIED', verification_note=btrim(_note),
         verified_by=auth.uid(), verified_at=now(),
         row_version=r.row_version+1, updated_by=auth.uid()
   WHERE id=_redress_id;

  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.verified','complaint',r.complaint_id,
          jsonb_build_object('redress_id',_redress_id,
            'redress_item',(SELECT label FROM public.complaint_redress_types WHERE id=r.redress_type_id)));
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_redress_cancel(_redress_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.complaint_redress;
BEGIN
  SELECT * INTO r FROM public.complaint_redress WHERE id=_redress_id FOR UPDATE;
  IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
  PERFORM public.mc03_guard(r.complaint_id,'edit');
  -- A verified or already cancelled item is final (same rule as the screen).
  IF r.status IN ('VERIFIED','CANCELLED') THEN RAISE EXCEPTION 'redress_locked' USING ERRCODE='22023'; END IF;
  IF coalesce(length(btrim(_reason)),0) < 5 THEN
    RAISE EXCEPTION 'reason_required' USING ERRCODE='22023'; END IF;
  UPDATE public.complaint_redress
     SET status='CANCELLED', cancelled_reason=btrim(_reason),
         row_version=r.row_version+1, updated_by=auth.uid()
   WHERE id=_redress_id;
  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.cancelled','complaint',r.complaint_id,
          jsonb_build_object('redress_id',_redress_id,'reason',btrim(_reason),
            'redress_item',(SELECT label FROM public.complaint_redress_types WHERE id=r.redress_type_id)));
END; $function$;

-- Outcome, redress, closure-review and reconsideration records follow the complaint they belong to:
-- staff read them only for complaints they can read (regulator and portfolio scope of the complaint).
DROP POLICY IF EXISTS "complaint_redress_follow_complaint_scope" ON public.complaint_redress;
CREATE POLICY "complaint_redress_follow_complaint_scope" ON public.complaint_redress AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = complaint_redress.complaint_id));
DROP POLICY IF EXISTS "complaint_outcomes_follow_complaint_scope" ON public.complaint_outcomes;
CREATE POLICY "complaint_outcomes_follow_complaint_scope" ON public.complaint_outcomes AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = complaint_outcomes.complaint_id));
DROP POLICY IF EXISTS "complaint_closure_reviews_follow_complaint_scope" ON public.complaint_closure_reviews;
CREATE POLICY "complaint_closure_reviews_follow_complaint_scope" ON public.complaint_closure_reviews AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = complaint_closure_reviews.complaint_id));
DROP POLICY IF EXISTS "complaint_reconsiderations_follow_complaint_scope" ON public.complaint_reconsiderations;
CREATE POLICY "complaint_reconsiderations_follow_complaint_scope" ON public.complaint_reconsiderations AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = complaint_reconsiderations.complaint_id));

-- Package v13, items P01-P10 (approved 4 Dec 2026). Each item only narrows access.
-- Rollback notes per item are kept in .lovable/reviews/e4-b2/sql/v13/; no rollback re-opens access silently.

-- ============================ P01 ============================
CREATE OR REPLACE FUNCTION public.manual_escalate_complaint(_complaint_id uuid, _rule_key text, _target_tier text DEFAULT 'supervisor'::text, _severity text DEFAULT 'medium'::text, _notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_case_id uuid;
BEGIN
  IF NOT public.has_complaint_perm(auth.uid(), 'triage')
     AND NOT public.has_complaint_perm(auth.uid(), 'escalate') THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.complaints WHERE id = _complaint_id) THEN
    RAISE EXCEPTION 'complaint_not_found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.complaint_escalation_cases
    (complaint_id, rule_key, rule_label, target_tier, severity, trigger_reason, status)
  VALUES
    (_complaint_id, _rule_key, initcap(replace(_rule_key,'_',' ')), _target_tier, _severity,
     COALESCE(_notes, 'Manual escalation'), 'pending')
  ON CONFLICT (complaint_id, rule_key)
  WHERE status IN ('pending','acknowledged','escalated')
  DO UPDATE SET updated_at = now(), notes = COALESCE(EXCLUDED.trigger_reason, complaint_escalation_cases.notes)
  RETURNING id INTO v_case_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'manual_escalate', 'complaint_escalation_cases', v_case_id::text,
          jsonb_build_object('status', 'pending'),
          jsonb_build_object('complaint_id', _complaint_id, 'rule_key', _rule_key, 'target_tier', _target_tier));

  RETURN v_case_id;
END;
$function$;

-- ============================ P02 ============================
ALTER POLICY legal_referrals_insert ON public.application_legal_referrals
  WITH CHECK (
    referred_by = auth.uid()
    AND status = 'referred'
    AND returned_at IS NULL
    AND (public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'application_management', 'workflow_action')
         OR public.has_permission(auth.uid(), 'application_management', 'edit'))
  );

-- ============================ P03 ============================
CREATE OR REPLACE FUNCTION public.tg_document_groups_owner_review_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  -- Backend jobs (no signed-in person) and staff are not restricted here.
  IF v_uid IS NULL OR public.is_doc_staff(v_uid) THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF COALESCE(NEW.verification_status, 'not_required') NOT IN ('not_required', 'pending')
       OR COALESCE(NEW.acceptance_status, 'not_required') NOT IN ('not_required', 'pending') THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
       AND COALESCE(NEW.verification_status, '') <> 'pending' THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
    IF NEW.acceptance_status IS DISTINCT FROM OLD.acceptance_status
       AND COALESCE(NEW.acceptance_status, '') <> 'pending' THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $fn$;

REVOKE EXECUTE ON FUNCTION public.tg_document_groups_owner_review_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_document_groups_owner_review_fields ON public.document_groups;
CREATE TRIGGER trg_document_groups_owner_review_fields
  BEFORE INSERT OR UPDATE OF verification_status, acceptance_status ON public.document_groups
  FOR EACH ROW EXECUTE FUNCTION public.tg_document_groups_owner_review_fields();

-- ============================ P04 ============================
ALTER POLICY ai_insights_insert ON public.ai_insights
  WITH CHECK (
    (public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(), 'report_management', 'create'))
    AND review_status = 'pending' AND reviewer_id IS NULL AND reviewed_at IS NULL
  );

ALTER POLICY ai_insights_insert_prudential ON public.ai_insights
  WITH CHECK (
    module = 'prudential' AND public.has_permission(auth.uid(), 'prudential_supervision', 'view')
    AND review_status = 'pending' AND reviewer_id IS NULL AND reviewed_at IS NULL
  );

-- ============================ P05 ============================
ALTER POLICY eum_manage ON public.entity_user_memberships
  USING (
    public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
    AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid()))
  )
  WITH CHECK (
    public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
    AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid()))
  );

-- ============================ P06 ============================
CREATE OR REPLACE FUNCTION public.application_rfi_submit_response(p_rfi_item_id uuid, p_response_text text DEFAULT NULL::text, p_file_upload_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_item public.application_rfi_items;
  v_rfi public.application_rfis;
  v_all_done boolean;
  v_response_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT * INTO v_item FROM public.application_rfi_items WHERE id = p_rfi_item_id;
  IF v_item.id IS NULL THEN
    RAISE EXCEPTION 'Information request question not found';
  END IF;

  SELECT * INTO v_rfi FROM public.application_rfis WHERE id = v_item.rfi_id;
  IF v_rfi.id IS NULL THEN
    RAISE EXCEPTION 'Information request not found';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR public.has_permission(v_uid, 'application_management', 'workflow_action')
    OR public.application_can_respond_rfi(v_uid, v_rfi.application_id)
  ) THEN
    RAISE EXCEPTION 'Not authorised to respond to this information request';
  END IF;

  IF v_rfi.status NOT IN ('open', 'responded') THEN
    RAISE EXCEPTION 'This information request is closed to further responses';
  END IF;

  IF v_item.response_status = 'responded'
     OR EXISTS (SELECT 1 FROM public.application_rfi_responses WHERE rfi_item_id = p_rfi_item_id) THEN
    RAISE EXCEPTION 'This question has already been answered';
  END IF;

  IF NULLIF(btrim(coalesce(p_response_text, '')), '') IS NULL
     AND coalesce(array_length(p_file_upload_ids, 1), 0) = 0 THEN
    RAISE EXCEPTION 'Enter a response or attach a document before submitting';
  END IF;

  INSERT INTO public.application_rfi_responses (rfi_item_id, response_text, file_upload_ids, submitted_by)
  VALUES (p_rfi_item_id, NULLIF(btrim(coalesce(p_response_text, '')), ''), coalesce(p_file_upload_ids, '{}'::uuid[]), v_uid)
  RETURNING id INTO v_response_id;

  UPDATE public.application_rfi_items
  SET response_status = 'responded'
  WHERE id = p_rfi_item_id;

  SELECT NOT EXISTS (
    SELECT 1 FROM public.application_rfi_items
    WHERE rfi_id = v_rfi.id AND response_status <> 'responded'
  ) INTO v_all_done;

  IF v_all_done THEN
    UPDATE public.application_rfis SET status = 'responded' WHERE id = v_rfi.id;
    IF v_rfi.approval_step_action_id IS NOT NULL THEN
      UPDATE public.approval_step_actions
      SET resumed_at = now()
      WHERE id = v_rfi.approval_step_action_id AND resumed_at IS NULL;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'response_id', v_response_id,
    'rfi_id', v_rfi.id,
    'application_id', v_rfi.application_id,
    'all_items_done', v_all_done
  );
END;
$function$;

-- ============================ P07 ============================
ALTER POLICY fp_committee_votes_read ON public.fp_committee_votes
  USING (
    public.is_super_admin(auth.uid())
    OR public.has_permission(auth.uid(), 'fit_and_proper', 'view_all_entities')
    OR EXISTS (SELECT 1 FROM public.fp_committee_members m
                WHERE m.committee_id = fp_committee_votes.committee_id
                  AND m.user_id = auth.uid() AND m.is_active)
  );

ALTER POLICY fp_committee_votes_update ON public.fp_committee_votes
  USING (EXISTS (SELECT 1 FROM public.fp_committee_members m
                  WHERE m.id = fp_committee_votes.member_id AND m.user_id = auth.uid() AND m.is_active))
  WITH CHECK (EXISTS (SELECT 1 FROM public.fp_committee_members m
                  WHERE m.id = fp_committee_votes.member_id AND m.user_id = auth.uid() AND m.is_active));

-- ============================ P08 ============================
CREATE OR REPLACE FUNCTION public.can_access_review_entity(_user_id uuid, _entity_type text, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _step uuid;
  _ok boolean;
BEGIN
  IF _user_id IS NULL OR _entity_id IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  IF _entity_type = 'application' THEN
    SELECT true INTO _ok FROM public.applications WHERE id = _entity_id AND applicant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'registration' THEN
    SELECT true INTO _ok FROM public.registrations WHERE id = _entity_id AND user_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'complaint' THEN
    SELECT true INTO _ok FROM public.complaints WHERE id = _entity_id AND complainant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'return' THEN
    SELECT true INTO _ok FROM public.returns_filed r
      WHERE r.id = _entity_id
        AND ((r.created_by = _user_id AND NOT public.has_external_role(_user_id))
             OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                         WHERE (eua.entity_id = r.entity_id AND eua.user_id = _user_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)));
    IF _ok THEN RETURN true; END IF;
  END IF;

  SELECT ctx.step_id INTO _step
    FROM public.current_workflow_step_for(_entity_type, _entity_id) ctx
   LIMIT 1;

  IF _step IS NULL THEN
    RETURN false;
  END IF;

  SELECT true INTO _ok
    FROM public.review_step_permissions rsp
    JOIN public.user_dynamic_roles udr ON udr.role_id = rsp.role_id
   WHERE rsp.step_id = _step
     AND udr.user_id = _user_id
     AND rsp.enabled = true
     AND rsp.can_view = true
   LIMIT 1;

  RETURN COALESCE(_ok, false);
END;
$function$;

-- ============================ P09 ============================
CREATE OR REPLACE FUNCTION public.address_usage_propose(_address_id uuid, _subject_kind text, _subject_id uuid, _usage_type text, _effective_from date DEFAULT CURRENT_DATE, _source_kind text DEFAULT 'MANUAL'::text, _source_id uuid DEFAULT NULL::uuid, _source_detail text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _id uuid;
BEGIN
  _uid := public.address_require('propose');

  IF NOT public.is_super_admin(_uid)
     AND NOT public.address_usage_visible(_uid, _subject_kind, _subject_id) THEN
    RAISE EXCEPTION 'ADDRESS_SUBJECT_OUT_OF_SCOPE: the subject is outside your scope' USING ERRCODE = '42501';
  END IF;

  SELECT id INTO _id FROM public.address_usages
   WHERE address_id = _address_id AND subject_kind = _subject_kind
     AND subject_id = _subject_id AND usage_type = _usage_type
     AND effective_from = _effective_from;
  IF _id IS NOT NULL THEN RETURN _id; END IF;  -- idempotent

  INSERT INTO public.address_usages (address_id, subject_kind, subject_id, usage_type,
                                     effective_from, source_kind, source_id, source_detail, created_by)
  VALUES (_address_id, _subject_kind, _subject_id, _usage_type,
          _effective_from, _source_kind, _source_id, _source_detail, _uid)
  RETURNING id INTO _id;

  PERFORM public.address_audit(_uid, 'address_usage.proposed', 'address_usage', _id, NULL,
    jsonb_build_object('address_id', _address_id, 'subject_kind', _subject_kind,
                       'subject_id', _subject_id, 'usage_type', _usage_type,
                       'effective_from', _effective_from, 'source_kind', _source_kind), NULL);
  RETURN _id;
END $function$;

-- ============================ P10 ============================
CREATE OR REPLACE FUNCTION public.add_correspondence_attachment(_thread_id uuid, _file_name text, _storage_path text, _size_kb integer, _content_type text DEFAULT NULL::text, _message_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_actor text; v_version integer; v_id uuid;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF NOT public.correspondence_thread_visible(_thread_id, v_user) THEN RAISE EXCEPTION 'not_authorized'; END IF;
  IF _message_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.correspondence_messages m WHERE m.id = _message_id AND m.thread_id = _thread_id) THEN
    RAISE EXCEPTION 'message_not_in_thread' USING ERRCODE = '42501';
  END IF;
  v_actor := public.correspondence_actor_label(v_user);
  SELECT COALESCE(MAX(version), 0) + 1 INTO v_version
  FROM public.correspondence_attachments WHERE thread_id = _thread_id AND file_name = _file_name;

  INSERT INTO public.correspondence_attachments (thread_id, message_id, file_name, storage_path, size_kb, content_type, version, uploaded_by, uploaded_by_name)
  VALUES (_thread_id, _message_id, _file_name, _storage_path, COALESCE(_size_kb,0), _content_type, v_version, v_user, v_actor)
  RETURNING id INTO v_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail)
  VALUES (_thread_id, v_user, v_actor, CASE WHEN public.is_internal_staff(v_user) THEN 'Staff' ELSE 'Licensee' END,
          'Attachment uploaded', _file_name || ' (v' || v_version || ')');
  RETURN v_id;
END; $function$;

-- ============================ read-back ============================
DO $readback$
DECLARE v text;
BEGIN
  IF (SELECT prosrc FROM pg_proc WHERE oid = 'public.manual_escalate_complaint(uuid,text,text,text,text)'::regprocedure) LIKE '%view_all%' THEN
    RAISE EXCEPTION 'READBACK P01: view-only path still present'; END IF;
  SELECT with_check INTO v FROM pg_policies WHERE schemaname='public' AND tablename='application_legal_referrals' AND policyname='legal_referrals_insert';
  IF v NOT LIKE '%referred%' OR v NOT LIKE '%returned_at IS NULL%' THEN RAISE EXCEPTION 'READBACK P02: %', v; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname='trg_document_groups_owner_review_fields' AND tgrelid='public.document_groups'::regclass AND tgenabled='O') THEN
    RAISE EXCEPTION 'READBACK P03: trigger missing'; END IF;
  IF has_function_privilege('authenticated', 'public.tg_document_groups_owner_review_fields()', 'EXECUTE')
     OR has_function_privilege('anon', 'public.tg_document_groups_owner_review_fields()', 'EXECUTE') THEN
    RAISE EXCEPTION 'READBACK P03: trigger routine callable by clients'; END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='ai_insights' AND cmd='INSERT' AND permissive='PERMISSIVE'
              AND (with_check NOT LIKE '%review_status = ''pending''%' OR with_check NOT LIKE '%reviewer_id IS NULL%' OR with_check NOT LIKE '%reviewed_at IS NULL%')) THEN
    RAISE EXCEPTION 'READBACK P04: an insert rule does not force pending'; END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='entity_user_memberships' AND policyname='eum_manage'
              AND (qual NOT LIKE '%user_id <> auth.uid()%' OR with_check NOT LIKE '%user_id <> auth.uid()%')) THEN
    RAISE EXCEPTION 'READBACK P05: own-row exclusion missing'; END IF;
  IF (SELECT prosrc FROM pg_proc WHERE oid = 'public.application_rfi_submit_response(uuid,text,uuid[])'::regprocedure) NOT LIKE '%Enter a response or attach a document%' THEN
    RAISE EXCEPTION 'READBACK P06'; END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='fp_committee_votes' AND policyname IN ('fp_committee_votes_read','fp_committee_votes_update')
              AND qual NOT LIKE '%is_active%') THEN
    RAISE EXCEPTION 'READBACK P07: active-member condition missing'; END IF;
  IF (SELECT prosrc FROM pg_proc WHERE oid = 'public.can_access_review_entity(uuid,text,uuid)'::regprocedure) NOT LIKE '%NOT public.has_external_role(_user_id)%' THEN
    RAISE EXCEPTION 'READBACK P08'; END IF;
  IF (SELECT prosrc FROM pg_proc WHERE oid = 'public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)'::regprocedure) NOT LIKE '%ADDRESS_SUBJECT_OUT_OF_SCOPE%' THEN
    RAISE EXCEPTION 'READBACK P09'; END IF;
  IF (SELECT prosrc FROM pg_proc WHERE oid = 'public.add_correspondence_attachment(uuid,text,text,integer,text,uuid)'::regprocedure) NOT LIKE '%message_not_in_thread%' THEN
    RAISE EXCEPTION 'READBACK P10'; END IF;
END $readback$;

-- ============================ self-test (rolled back) ============================
-- P05: clients hold no write right on the membership table, so its write side is read-back only.
-- P08: no filed return exists, so only the unchanged branches are exercised.
-- P09: no account other than a super administrator holds the propose permission, so the scope refusal is read-back only.
DO $selftest$
DECLARE
  v_sa uuid; v_staff uuid; v_view uuid; v_rand uuid := gen_random_uuid();
  v_complaint uuid; v_app uuid := '89603d2b-3c5c-4d87-bc5d-5851f2b2fbfb'; v_applicant uuid;
  v_doc uuid; v_j jsonb; v_id uuid; v_hit boolean; v_cnt int; v_res jsonb;
  v_rfi uuid; v_item uuid;
  v_member uuid := '891e88f1-f73f-47d7-ab37-efdb24962b94';
  v_member_user uuid := 'cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9';
  v_committee uuid := '6b8f5e90-07a7-47e0-bd97-65dfb93f1628';
  v_addr uuid := '293b0e17-548e-4324-a378-75649a8464fe';
  v_subject uuid := '5c1a0001-0000-4000-8000-000000000001';
  v_usage uuid := '738123ee-60a0-428a-87b6-0d310bf31275';
  v_thread_a uuid := '55177892-b138-43d7-b4a9-307b315f1749';
  v_msg_a uuid := 'd5161833-2cf1-4c2f-932f-96926226f51c';
  v_msg_b uuid := '05b97442-b944-47c4-a5ae-492b7621a651';
BEGIN
  SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id) ORDER BY p.id LIMIT 1;
  SELECT p.id INTO v_staff FROM public.profiles p WHERE public.is_internal_staff(p.id) ORDER BY p.id LIMIT 1;
  SELECT p.id INTO v_view FROM public.profiles p
   WHERE public.sec_has_permission(p.id, 'complaint_management', 'view')
     AND NOT public.has_complaint_perm(p.id, 'triage') AND NOT public.has_complaint_perm(p.id, 'escalate')
   ORDER BY p.id LIMIT 1;
  SELECT id INTO v_complaint FROM public.complaints ORDER BY created_at LIMIT 1;
  SELECT applicant_id INTO v_applicant FROM public.applications WHERE id = v_app;
  SELECT id INTO v_doc FROM public.document_groups WHERE verification_status = 'pending' AND acceptance_status = 'pending' ORDER BY id LIMIT 1;

  IF v_sa IS NULL THEN RAISE EXCEPTION 'SELFTEST fixture missing: super administrator'; END IF;
  IF v_staff IS NULL THEN RAISE EXCEPTION 'SELFTEST fixture missing: staff'; END IF;
  IF v_view IS NULL THEN RAISE EXCEPTION 'SELFTEST fixture missing: P01 view-only complaint user'; END IF;
  IF v_complaint IS NULL OR v_applicant IS NULL OR v_doc IS NULL THEN RAISE EXCEPTION 'SELFTEST fixture missing: complaint/application/document'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.address_usages WHERE id = v_usage AND address_id = v_addr AND subject_id = v_subject AND usage_type = 'REGISTERED' AND effective_from = DATE '2026-02-12') THEN
    RAISE EXCEPTION 'SELFTEST fixture missing: P09 address link'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.correspondence_messages WHERE id = v_msg_a AND thread_id = v_thread_a)
     OR NOT EXISTS (SELECT 1 FROM public.correspondence_messages WHERE id = v_msg_b AND thread_id <> v_thread_a) THEN
    RAISE EXCEPTION 'SELFTEST fixture missing: P10 messages'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.fp_committee_members WHERE id = v_member AND user_id = v_member_user AND committee_id = v_committee AND is_active)
     OR public.is_super_admin(v_member_user) OR public.has_permission(v_member_user, 'fit_and_proper', 'view_all_entities') THEN
    RAISE EXCEPTION 'SELFTEST fixture missing: P07 ordinary active committee member'; END IF;

  BEGIN
    -- ---------- P01 ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_view, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_view::text, true);
    v_hit := false;
    BEGIN PERFORM public.manual_escalate_complaint(v_complaint, 'selftest_v13_rule');
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST P01: view-only account could escalate'; END IF;

    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    v_id := public.manual_escalate_complaint(v_complaint, 'selftest_v13_rule');
    IF v_id IS NULL THEN RAISE EXCEPTION 'SELFTEST P01: authorised escalation failed'; END IF;

    -- ---------- P02 (as super administrator, through the access rules) ----------
    SET LOCAL ROLE authenticated;
    v_hit := false;
    BEGIN
      INSERT INTO public.application_legal_referrals (application_id, referral_reason, referred_by, status)
      VALUES (v_app, 'Selftest v13 referral reason', v_sa, 'returned');
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RESET ROLE; RAISE EXCEPTION 'SELFTEST P02: referral created already returned'; END IF;
    INSERT INTO public.application_legal_referrals (application_id, referral_reason, referred_by, status)
    VALUES (v_app, 'Selftest v13 referral reason', v_sa, 'referred');
    RESET ROLE;

    -- ---------- P04 (as super administrator, through the access rules) ----------
    SELECT to_jsonb(t) INTO v_j FROM public.ai_insights t WHERE t.review_status = 'pending' AND t.reviewer_id IS NULL AND t.reviewed_at IS NULL ORDER BY t.id LIMIT 1;
    IF v_j IS NULL THEN RAISE EXCEPTION 'SELFTEST fixture missing: P04 insight'; END IF;
    SET LOCAL ROLE authenticated;
    v_hit := false;
    BEGIN
      INSERT INTO public.ai_insights
      SELECT * FROM jsonb_populate_record(NULL::public.ai_insights,
        v_j || jsonb_build_object('id', gen_random_uuid(), 'review_status', 'accepted', 'reviewer_id', v_sa, 'reviewed_at', now()));
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RESET ROLE; RAISE EXCEPTION 'SELFTEST P04: insight created already accepted'; END IF;
    INSERT INTO public.ai_insights
    SELECT * FROM jsonb_populate_record(NULL::public.ai_insights, v_j || jsonb_build_object('id', gen_random_uuid()));
    RESET ROLE;

    -- ---------- P03 ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_rand, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_rand::text, true);
    v_hit := false;
    BEGIN UPDATE public.document_groups SET verification_status = 'verified' WHERE id = v_doc;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST P03: non-staff set verified'; END IF;
    v_hit := false;
    BEGIN UPDATE public.document_groups SET acceptance_status = 'accepted' WHERE id = v_doc;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST P03: non-staff set accepted'; END IF;
    UPDATE public.document_groups SET verification_status = 'pending', acceptance_status = 'pending' WHERE id = v_doc;

    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_staff, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_staff::text, true);
    UPDATE public.document_groups SET verification_status = 'verified' WHERE id = v_doc;
    GET DIAGNOSTICS v_cnt = ROW_COUNT;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'SELFTEST P03: staff outcome not saved'; END IF;

    -- ---------- P06 ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_sa, 'open', 'selftest v13') RETURNING id INTO v_rfi;
    INSERT INTO public.application_rfi_items (rfi_id, prompt) VALUES (v_rfi, 'selftest v13 question') RETURNING id INTO v_item;
    v_hit := false;
    BEGIN PERFORM public.application_rfi_submit_response(v_item, '   ', '{}'::uuid[]);
    EXCEPTION WHEN raise_exception THEN v_hit := (SQLERRM LIKE 'Enter a response%'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST P06: empty answer accepted'; END IF;
    IF EXISTS (SELECT 1 FROM public.application_rfi_responses WHERE rfi_item_id = v_item) THEN RAISE EXCEPTION 'SELFTEST P06: empty answer stored'; END IF;
    v_res := public.application_rfi_submit_response(v_item, 'Selftest v13 answer');
    IF v_res->>'response_id' IS NULL THEN RAISE EXCEPTION 'SELFTEST P06: real answer refused: %', v_res; END IF;

    -- ---------- P07 (through the access rules) ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_member_user, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_member_user::text, true);
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO v_cnt FROM public.fp_committee_votes WHERE committee_id = v_committee;
    RESET ROLE;
    IF v_cnt = 0 THEN RAISE EXCEPTION 'SELFTEST P07: active member cannot read votes'; END IF;
    UPDATE public.fp_committee_members SET is_active = false WHERE id = v_member;
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO v_cnt FROM public.fp_committee_votes WHERE committee_id = v_committee;
    IF v_cnt <> 0 THEN RESET ROLE; RAISE EXCEPTION 'SELFTEST P07: deactivated member still reads % votes', v_cnt; END IF;
    UPDATE public.fp_committee_votes SET justification = justification WHERE member_id = v_member;
    GET DIAGNOSTICS v_cnt = ROW_COUNT;
    RESET ROLE;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'SELFTEST P07: deactivated member changed % votes', v_cnt; END IF;

    -- ---------- P08 (unchanged branches only) ----------
    IF NOT public.can_access_review_entity(v_applicant, 'application', v_app) THEN RAISE EXCEPTION 'SELFTEST P08: applicant lost own application'; END IF;
    IF public.can_access_review_entity(v_rand, 'return', gen_random_uuid()) THEN RAISE EXCEPTION 'SELFTEST P08: unrelated account allowed'; END IF;

    -- ---------- P09 (allowed case only) ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    IF public.address_usage_propose(v_addr, 'ENTITY', v_subject, 'REGISTERED', DATE '2026-02-12') IS DISTINCT FROM v_usage THEN
      RAISE EXCEPTION 'SELFTEST P09: in-scope proposal failed'; END IF;

    -- ---------- P10 ----------
    v_hit := false;
    BEGIN PERFORM public.add_correspondence_attachment(v_thread_a, 'selftest-v13.txt', 'selftest/v13.txt', 1, 'text/plain', v_msg_b);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM = 'message_not_in_thread'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST P10: attachment tied to a message of another thread'; END IF;
    IF public.add_correspondence_attachment(v_thread_a, 'selftest-v13.txt', 'selftest/v13.txt', 1, 'text/plain', v_msg_a) IS NULL THEN
      RAISE EXCEPTION 'SELFTEST P10: same-thread attachment failed'; END IF;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK' USING ERRCODE = 'ZZ999';
  EXCEPTION WHEN SQLSTATE 'ZZ999' THEN
    NULL;
  END;

  RESET ROLE;
  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
END $selftest$;
-- DEF-E4-24 scoped correction (approved 2 Dec 2026 with conditions). Applies on top of S16.
-- Removes the unrestricted legacy administrator acceptance and the bare institution-link acceptance.
-- File ownership, quarantine, already-linked and trusted public-intake checks are unchanged.
-- Expected body fingerprint after applying: 70e23fe1d6f6745deffa6775ba96bdd3

CREATE OR REPLACE FUNCTION public.finalize_complaint_with_attachments(p_complaint_id uuid, p_file_upload_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true),'')::jsonb->>'role','');
  v_trusted boolean := (v_uid IS NULL AND v_role IN ('service_role',''));
  v_complaint record;
  v_file record;
  v_results jsonb := '[]'::jsonb;
  v_linked int := 0;
  v_failed int := 0;
  v_id uuid;
BEGIN
  IF v_uid IS NULL AND NOT v_trusted THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'AUTH_REQUIRED';
  END IF;

  SELECT id, regulator_id, complainant_id, licensee_id, intake_source, investigator_id, internal_created_by, license_holder_id
    INTO v_complaint
    FROM public.complaints
   WHERE id = p_complaint_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'COMPLAINT_NOT_FOUND';
  END IF;

  -- Trusted server-side public intake may only finalise public complaints.
  IF v_trusted THEN
    IF coalesce(v_complaint.intake_source,'') NOT IN ('public','consumer_portal') THEN
      RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
    END IF;
  -- DEF-E4-24 (owner conditions, 2 Dec 2026). The role value "staff" never existed, and the legacy
  -- "admin" role alone no longer opens any complaint. A signed-in caller is accepted only as:
  --   1. the complainant of this complaint;
  --   2. a Super Administrator;
  --   3. internal staff inside the complaint's regulator scope who also investigate it, captured it,
  --      or may edit it within their complaint scope;
  --   4. an institution user with a current link to an institution that has an open information
  --      request or open representation invitation on this complaint. Belonging to the institution
  --      alone is not enough.
  -- The whole test is null-safe: an undecided result refuses.
  ELSIF NOT COALESCE(
    v_complaint.complainant_id IS NOT DISTINCT FROM v_uid
    OR public.is_super_admin(v_uid)
    OR (public.is_internal_staff(v_uid)
        AND CASE
              WHEN v_complaint.regulator_id IS NOT NULL
                THEN public.sec_actor_covers_regulators(v_uid, ARRAY[v_complaint.regulator_id])
              WHEN v_complaint.license_holder_id IS NOT NULL
                THEN public.sec_actor_covers_entity(v_uid, v_complaint.license_holder_id)
              ELSE v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
            END
        AND (
          (v_complaint.investigator_id IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'view'))
          OR (v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'create'))
          OR public.has_scoped_permission(v_uid, 'complaint_management', 'edit', v_complaint.id,
               v_complaint.license_holder_id,
               (SELECT l.sector_id FROM public.licensees l WHERE l.id = v_complaint.license_holder_id),
               v_complaint.complainant_id)))
    OR (NOT public.is_internal_staff(v_uid) AND EXISTS (
          SELECT 1 FROM public.entity_user_access eua
           WHERE eua.user_id = v_uid
             AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
             AND (EXISTS (SELECT 1 FROM public.complaint_rfis r
                           WHERE r.complaint_id = v_complaint.id AND r.licensee_id = eua.entity_id
                             AND r.status = 'open' AND r.dispatched_at IS NOT NULL AND r.closed_at IS NULL)
               OR EXISTS (SELECT 1 FROM public.complaint_representations cr
                           WHERE cr.complaint_id = v_complaint.id AND cr.licensee_id = eua.entity_id
                             AND cr.status = 'OPEN' AND cr.closed_at IS NULL))))
  , false) THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
  END IF;

  IF p_file_upload_ids IS NULL OR array_length(p_file_upload_ids, 1) IS NULL THEN
    RETURN jsonb_build_object('linked', 0, 'failed', 0, 'results', '[]'::jsonb);
  END IF;

  FOREACH v_id IN ARRAY p_file_upload_ids LOOP
    BEGIN
      SELECT id, uploaded_by, file_name, entity_type, entity_id, is_quarantined
        INTO v_file
        FROM public.file_uploads
       WHERE id = v_id
       FOR UPDATE;

      IF NOT FOUND THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_NOT_FOUND');
        CONTINUE;
      END IF;

      IF NOT v_trusted AND v_file.uploaded_by IS DISTINCT FROM v_uid THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'NOT_FILE_OWNER');
        CONTINUE;
      END IF;

      IF v_file.is_quarantined THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_QUARANTINED');
        CONTINUE;
      END IF;

      IF v_file.entity_type IS NOT NULL AND v_file.entity_type NOT IN ('complaint','general','staging')
         OR (v_file.entity_type = 'complaint' AND v_file.entity_id IS NOT NULL AND v_file.entity_id <> p_complaint_id::text)
      THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_ALREADY_LINKED');
        CONTINUE;
      END IF;

      IF EXISTS (
        SELECT 1 FROM public.complaint_evidence
         WHERE complaint_id = p_complaint_id AND file_upload_id = v_id
      ) THEN
        v_linked := v_linked + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true, 'idempotent', true);
        CONTINUE;
      END IF;

      INSERT INTO public.complaint_evidence (complaint_id, file_upload_id, label, uploaded_by, finalized_at)
      VALUES (p_complaint_id, v_id, v_file.file_name, v_uid, now());

      UPDATE public.file_uploads
         SET entity_type = 'complaint',
             entity_id = p_complaint_id::text,
             updated_at = now()
       WHERE id = v_id;

      v_linked := v_linked + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true);
    EXCEPTION WHEN OTHERS THEN
      v_failed := v_failed + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', SQLERRM);
    END;
  END LOOP;

  RETURN jsonb_build_object('linked', v_linked, 'failed', v_failed, 'results', v_results);
END;
$function$;

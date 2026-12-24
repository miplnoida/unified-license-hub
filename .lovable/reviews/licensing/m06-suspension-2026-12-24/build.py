import pathlib
D=pathlib.Path(__file__).parent
rd=lambda n:(D/f"{n}.before.sql").read_text().rstrip()
def sub(s,a,b):
    assert s.count(a)==1,(s.count(a),a[:80]); return s.replace(a,b)
step=rd("license_lifecycle_step")
step=sub(step,"  -- A.15–A.18: outstanding blocking fees","""  -- F06-06: dates that would remove the company's opportunity to answer, or record a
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

  -- A.15–A.18: outstanding blocking fees""")
req=rd("license_action_input_requirements")
req=sub(req,"""        'help','Late status is derived by the server from the notice deadline.')
    );""","""        'help','Late status is derived by the server from the notice deadline.'),
      jsonb_build_object('key','documents','label','Supporting document','type','file','required',false)
    );""")
case=rd("license_adverse_matter_case")
case=sub(case,"""'at', m.metadata->'complete_evidence_review'->>'at',""","""'at', COALESCE(m.metadata->'complete_evidence_review'->>'at',
                     m.metadata->'complete_surrender_review'->>'at',
                     m.metadata->'complete_reinstatement_verification'->>'at'),""")
case=sub(case,"""CASE WHEN d.effective_date IS NULL THEN 'skipped' ELSE 'done' END),""","""CASE WHEN d.effective_date IS NULL THEN 'skipped'
                                       WHEN d.effective_date > current_date THEN 'pending' ELSE 'done' END),""")
helper="""CREATE OR REPLACE FUNCTION public.license_representation_documents(_license_id uuid, _documents jsonb)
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
"""
out=helper+"\n"+step+"\n\n"+req+"\n\n"+case+"""

-- The executor is reached only through license_lifecycle_step, which checks every required field and date.
REVOKE ALL ON FUNCTION public.license_lifecycle_action(uuid, text, jsonb, text) FROM PUBLIC, anon, authenticated;
"""
(D/"migration.sql").write_text(out); print(len(out.splitlines()))

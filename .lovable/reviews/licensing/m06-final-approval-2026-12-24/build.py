from pathlib import Path
R=lambda n:Path(n+'.before.sql').read_text().rstrip()+"\n"
def sub(s,a,b):
    assert s.count(a)==1,(s.count(a),a[:80]); return s.replace(a,b)
out=["""-- Owner decision 2026-12-24 (07:40 UTC): final approval of post-licence requests is on by
-- default for every service and form. Replaces the QA-B1-only limit of 0324.
DROP TRIGGER IF EXISTS trg_post_license_final_approval_limit ON public.applications;

-- What an approved variation puts on the licence. Tagged answers win; otherwise the request's
-- own answers are used, so any post-licence form can be approved without extra set-up:
--   type      = the service name
--   rationale = the first answered question whose field name says reason/rationale/justification
--   items     = each current_x + proposed_x (or new_x) pair, else every answered question.
CREATE OR REPLACE FUNCTION public.post_license_variation_record(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_in jsonb; v_ans jsonb; v_items jsonb; v_reason text;
BEGIN
  SELECT a.id, a.application_number, s.name AS service_name INTO v_app
    FROM public.applications a
    LEFT JOIN public.services s ON s.id::text = a.data->>'service_id'
   WHERE a.id = _application_id;
  IF v_app.id IS NULL THEN RETURN '{}'::jsonb; END IF;
  v_in := COALESCE(public.post_license_lifecycle_input(_application_id), '{}'::jsonb);

  SELECT COALESCE(jsonb_agg(jsonb_build_object('key', q.key, 'label', q.label, 'value', q.value) ORDER BY q.ro, q.so, q.fo), '[]'::jsonb)
    INTO v_ans
    FROM (
      SELECT f.value->>'fieldName' AS key,
             COALESCE(NULLIF(btrim(f.value->>'label'),''), f.value->>'fieldName') AS label,
             btrim(CASE jsonb_typeof(r.response_data->(f.value->>'fieldName'))
                     WHEN 'array' THEN (SELECT string_agg(e.value #>> '{}', ', ')
                                          FROM jsonb_array_elements(r.response_data->(f.value->>'fieldName')) e
                                         WHERE jsonb_typeof(e.value) IN ('string','number'))
                     WHEN 'object' THEN NULL
                     ELSE r.response_data->>(f.value->>'fieldName') END) AS value,
             r.ro, sec.ordinality AS so, f.ordinality AS fo
        FROM (SELECT DISTINCT ON (x.template_id) x.template_id, x.version_id, x.response_data,
                     row_number() OVER (ORDER BY x.created_at, x.id) AS ro
                FROM public.form_responses x
               WHERE x.entity_type = 'application' AND x.entity_id = _application_id
               ORDER BY x.template_id, x.created_at DESC, x.id) r
        CROSS JOIN LATERAL jsonb_array_elements(COALESCE(public.form_version_sections(r.version_id),'[]'::jsonb)) WITH ORDINALITY sec
        CROSS JOIN LATERAL jsonb_array_elements(COALESCE(sec.value->'fields','[]'::jsonb)) WITH ORDINALITY f
       WHERE COALESCE(f.value->>'type','') NOT IN ('file','paragraph','heading','checkbox','signature','table')
    ) q
   WHERE COALESCE(q.value,'') <> '';

  SELECT a.value->>'value' INTO v_reason FROM jsonb_array_elements(v_ans) WITH ORDINALITY a
   WHERE a.value->>'key' ~* '(reason|rationale|justification)' ORDER BY a.ordinality LIMIT 1;

  SELECT jsonb_agg(jsonb_build_object('field_key', p.value->>'key', 'label', p.value->>'label',
           'current_value', c.value->>'value', 'requested_value', p.value->>'value') ORDER BY p.ordinality)
    INTO v_items
    FROM jsonb_array_elements(v_ans) WITH ORDINALITY p
    JOIN jsonb_array_elements(v_ans) c
      ON c.value->>'key' = 'current_' || regexp_replace(p.value->>'key', '^(proposed|new)_', '')
   WHERE p.value->>'key' ~ '^(proposed|new)_';

  IF v_items IS NULL THEN
    SELECT jsonb_agg(jsonb_build_object('field_key', a.value->>'key', 'label', a.value->>'label',
             'requested_value', a.value->>'value') ORDER BY a.ordinality)
      INTO v_items FROM jsonb_array_elements(v_ans) WITH ORDINALITY a;
  END IF;

  RETURN v_in || jsonb_build_object(
    'variation_type', COALESCE(v_in->>'variation_type',
        (SELECT a.value->>'value' FROM jsonb_array_elements(v_ans) a WHERE a.value->>'key' = 'variation_type' LIMIT 1),
        v_app.service_name, 'Requested change'),
    'variation_rationale', COALESCE(v_in->>'variation_rationale', v_reason,
        'As set out in application ' || COALESCE(v_app.application_number, _application_id::text)),
    'items', COALESCE(v_items, '[]'::jsonb));
END $function$;
REVOKE ALL ON FUNCTION public.post_license_variation_record(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_variation_record(uuid) TO service_role;
"""]
p=R('perform_final_workflow_approval'); i=p.index("  -- Owner decision (21 and 24 Dec 2026)"); j=p.index("  -- ============ F4-B: server"); out.append(p[:i]+p[j:])
e=R('post_license_effect_plan')
e=sub(e,"""  IF v_key IS NULL OR v_map.id IS NULL THEN""","""  -- A service without its own mapping is a renewal, or by default a licence variation, so its
  -- request can be approved without extra set-up. A service that changes an official register
  -- must be bound to that register's effect in post_license_effect_service_bindings; one that
  -- ends the licence is never treated as a variation.
  IF v_map.id IS NULL AND NOT (COALESCE(v_svc.name,'') ~* '(surrender|deregist|cancel|revo)') THEN
    v_key := CASE WHEN lower(COALESCE(v_svc.lifecycle_stage,'')) = 'renewal' THEN 'RENEWAL' ELSE 'PLS_LICENCE_VARIATION' END;
    SELECT * INTO v_map FROM public.post_license_effect_map WHERE service_code = v_key;
  END IF;

  IF v_key IS NULL OR v_map.id IS NULL THEN""")
e=sub(e,"    v_lc_in := public.post_license_lifecycle_input(_application_id);","""    v_lc_in := CASE WHEN v_map.effect_kind = 'LICENCE_VARIATION'
                    THEN public.post_license_variation_record(_application_id)
                    ELSE public.post_license_lifecycle_input(_application_id) END;""")
out.append(e)
a=R('apply_post_license_effect')
i=a.index("  ELSIF v_kind = 'LICENCE_VARIATION' THEN"); j=a.index("  ELSIF v_kind = 'LICENCE_SURRENDER' THEN")
b=sub(a[i:j],"public.post_license_lifecycle_input(","public.post_license_variation_record(")
b=sub(b,"    v_result := v_matter_id;\n","""    -- The approved change itself, shown under Variations on the licence.
    INSERT INTO public.license_variations(license_id, matter_id, application_id, variation_reference,
      variation_type, status, rationale, requested_by, requested_at, decision, decided_by, decided_at,
      effective_date, metadata)
    VALUES (v_lic.id, v_matter_id, _application_id,
      'VAR-' || to_char(now(),'YYYY') || '-' || lpad((
        (SELECT count(*) + 1 FROM public.license_variations
          WHERE requested_at >= date_trunc('year', now())))::text, 5, '0'),
      v_lc_in->>'variation_type', 'approved', v_lc_in->>'variation_rationale', v_app.applicant_id,
      COALESCE(v_app.submitted_at, now()), 'approved', v_actor, now(), current_date,
      jsonb_build_object('source','post_license_application','application_number', v_app.application_number))
    RETURNING id INTO v_variation_id;

    INSERT INTO public.license_variation_items(variation_id, field_key, label, current_value,
      requested_value, approved_value, requires_assessment)
    SELECT v_variation_id, it->>'field_key', it->>'label', it->>'current_value',
           it->>'requested_value', it->>'requested_value', false
      FROM jsonb_array_elements(COALESCE(v_lc_in->'items','[]'::jsonb)) it;

    v_result := v_matter_id;
""")
b=sub(b,"      'matter_status', v_matter.status,","      'variation_id', v_variation_id,\n      'matter_status', v_matter.status,")
a=a[:i]+b+a[j:]
a=sub(a,"  v_matter_id uuid;\n","  v_matter_id uuid;\n  v_variation_id uuid;\n")
out.append(a)
r=R('application_licensing_readiness')
r=sub(r,"""  ELSE
    v_dims := v_dims || jsonb_build_object('gate','fees','state','BUSINESS_CONFIGURATION_REQUIRED',""","""  ELSIF NOT v_is_initial AND (
          SELECT p.r->>'state' = 'OK' AND NOT COALESCE((p.r->>'requires_payment')::boolean, true)
            FROM (SELECT public.post_license_fee_assessment(_application_id) AS r) p) THEN
    -- A post-licence service with no fee set up is free by default.
    v_dims := v_dims || jsonb_build_object('gate','fees','state','NOT_APPLICABLE',
      'reason','No fee is set up for this post-licence service');
  ELSE
    v_dims := v_dims || jsonb_build_object('gate','fees','state','BUSINESS_CONFIGURATION_REQUIRED',""")
out.append(r)
f=R('application_fp_readiness')
f=sub(f,"""  RETURN jsonb_build_object('gate','fit_and_proper','state','BUSINESS_CONFIGURATION_REQUIRED',""","""  -- A post-licence service says itself whether fit & proper applies.
  IF EXISTS (SELECT 1 FROM public.applications a JOIN public.services s ON s.id::text = a.data->>'service_id'
              WHERE a.id = _application_id AND a.request_kind = 'POST_LICENSE'
                AND NOT COALESCE(s.requires_fit_and_proper, false)) THEN
    RETURN jsonb_build_object('gate','fit_and_proper','state','NOT_APPLICABLE',
      'basis','post_license_service','entity_id', v_entity);
  END IF;

  RETURN jsonb_build_object('gate','fit_and_proper','state','BUSINESS_CONFIGURATION_REQUIRED',""")
out.append(f)
out.append("""DROP FUNCTION IF EXISTS public.tg_post_license_final_approval_limit();
DROP FUNCTION IF EXISTS public.post_license_final_approval_limited(text, jsonb);
""")
Path('migration.sql').write_text("\n".join(out))

from pathlib import Path
def sub(s,a,b):
    assert s.count(a)==1,(s.count(a),a[:80]); return s.replace(a,b)
n=sub(Path('payment_nothing_payable.before.sql').read_text(),"""  -- No fee record: only an ordinary (non post-licence, non renewal) application may be
  -- treated as free, and only when the fee engine resolves nothing to pay.
  IF COALESCE(v_app.request_kind, 'INITIAL') = 'POST_LICENSE' THEN RETURN false; END IF;
  v_data := COALESCE(v_app.data, '{}'::jsonb);""","""  -- No fee record: a post-licence request is free when no fee is set up for its service (the
  -- same answer submit_application gives); a renewal always needs its fee set up first.
  v_data := COALESCE(v_app.data, '{}'::jsonb);
  IF COALESCE(v_app.request_kind, 'INITIAL') = 'POST_LICENSE' THEN
    IF NOT EXISTS (SELECT 1 FROM public.services s
                    WHERE s.id::text = v_data->>'service_id'
                      AND lower(COALESCE(s.lifecycle_stage,'')) <> 'renewal') THEN
      RETURN false;
    END IF;
    v_res := public.post_license_fee_assessment(_application_id);
    RETURN COALESCE(v_res->>'state' = 'OK' AND v_res->>'basis' = 'NO_FEE_RESOLVED'
                    AND NOT (v_res->>'requires_payment')::boolean, false);
  END IF;""")
r=sub(Path('application_licensing_readiness.0325.sql').read_text(),"""  ELSIF NOT v_is_initial AND (
          SELECT p.r->>'state' = 'OK' AND NOT COALESCE((p.r->>'requires_payment')::boolean, true)
            FROM (SELECT public.post_license_fee_assessment(_application_id) AS r) p) THEN""","""  ELSIF NOT v_is_initial AND public.payment_nothing_payable(_application_id) THEN""")
e=Path('post_license_effect_plan.0325.sql').read_text()
e=sub(e,"""must be bound to that register's effect in post_license_effect_service_bindings; one that
  -- ends the licence is never treated as a variation.
  IF v_map.id IS NULL AND NOT (COALESCE(v_svc.name,'') ~* '(surrender|deregist|cancel|revo)') THEN""","""must be bound to that register's effect in post_license_effect_service_bindings; until then
  -- it, and any service that ends or suspends the licence, is refused, never a plain variation.
  IF v_map.id IS NULL AND (lower(COALESCE(v_svc.lifecycle_stage,'')) = 'renewal'
     OR NOT (COALESCE(v_svc.name,'') ~* '(surrender|deregist|cancel|revo|terminat|withdraw|clos|cessation|winding|wind.?up|wind.?down|suspen|reinstat|director|shareh|owner|control|address|relocat|\\mname\\M|branch|establishment|auditor|appoint|resign|officer|key person|key function|management|merger|amalgam|restructur|transfer)')) THEN""")
Path('migration2.sql').write_text("-- A post-licence request with no fee can be submitted and approved (one rule for both), and a\n-- service whose name points to a register or to ending the licence is never a default variation.\n"+"\n".join([n,r,e]))

import subprocess,re
def q(s):
    r=subprocess.run(["psql","-X","-At","-v","ON_ERROR_STOP=1","-c",s],capture_output=True,text=True); assert r.returncode==0,r.stderr; return r.stdout.rstrip("\n")
def fdef(n): 
    r=q(f"select pg_get_functiondef(oid)||E'\\x01' from pg_proc where pronamespace='public'::regnamespace and proname='{n}'"); return [x.strip() for x in r.split("\x01") if x.strip()]
out=[];before=[]
M="ARRAY['returns_management']"
def patch(n,*subs,sig=None):
    ds=[d for d in fdef(n) if sig is None or sig in d.split("\n")[0]]; assert len(ds)==1,(n,len(ds)); d=ds[0]; before.append(d+";"); x=d
    for a,b,c in subs:
        assert x.count(a)==c,(n,a[:70],x.count(a)); x=x.replace(a,b)
    out.append(x+";")
V="public.has_permission(auth.uid(),'returns_management','view'))"
def staff(e): return (V,f"public.has_permission(auth.uid(),'returns_management','view')\n              AND public.module_entity_in_scope(auth.uid(), {e}, {M}))",1)
out.append("""-- Returns follow the regulator of the institution. The returns right alone never opened another regulator's returns for
-- approval, but it did for reading, filing, assigning and comparing. Institution users keep their own rules.
""")
patch("can_read_entity_returns",("        public.has_permission(_user_id, 'returns_management', 'view')\n",f"        (public.has_permission(_user_id, 'returns_management', 'view') AND public.module_entity_in_scope(_user_id, _entity_id, {M}))\n",1))
patch("returns_can_view_filing_scope",staff("_entity_id"))
patch("returns_can_file",("AND public.has_permission(auth.uid(), 'returns_management', 'create')",f"AND public.has_permission(auth.uid(), 'returns_management', 'create')\n      AND public.module_entity_in_scope(auth.uid(), _entity_id, {M})",1))
patch("returns_filing_detail",staff("f.entity_id")); patch("returns_metric_series",staff("_entity_id")); patch("returns_entity_calendar",staff("_entity_id")); patch("returns_filing_queue",staff("f.entity_id")); patch("returns_new_return_options",staff("_entity_id"))
R="RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';"
patch("returns_entity_summary",("    PERFORM public.returns_require('view');\n",f"    PERFORM public.returns_require('view');\n    IF NOT public.module_entity_in_scope(auth.uid(), _entity_id, {M}) THEN\n      RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';\n    END IF;\n",1),sig="(_entity_id uuid)")
patch("returns_compare_filing_versions",("  IF va.return_filing_id <> vb",f"  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = va.return_filing_id), {M}) THEN\n    {R}\n  END IF;\n  IF va.return_filing_id <> vb",1))
patch("returns_assign_filing",("  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;\n",f"""  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), {M}) THEN
    {R}
  END IF;
  IF _owner_user_id IS NOT NULL AND NOT (public.is_internal_staff(_owner_user_id)
       AND public.module_entity_in_scope(_owner_user_id, (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), {M})) THEN
    RAISE EXCEPTION 'The chosen officer is not responsible for this institution' USING ERRCODE='42501';
  END IF;
""",1))
patch("returns_rebase_filing_currency",("  IF f.status <> 'DRAFT' THEN",f"  IF NOT public.module_entity_in_scope(v_uid, f.entity_id, ARRAY['returns_management','licensee_management']) THEN\n    {R}\n  END IF;\n  IF f.status <> 'DRAFT' THEN",1))
patch("returns_snapshot_filing_currency",("  IF f.reporting_currency IS NOT NULL THEN",f"  IF auth.uid() IS NOT NULL AND NOT public.can_read_entity_returns(auth.uid(), f.entity_id) THEN\n    {R}\n  END IF;\n  IF f.reporting_currency IS NOT NULL THEN",1))
patch("evaluate_stress_indicators_for_filing",("  SELECT l.sector_id, l.sub_sector_id INTO ent_sector, ent_sub","  IF NOT public.supervision_entity_in_scope(auth.uid(), ent_id, 'PRUDENTIAL') THEN\n    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';\n  END IF;\n\n  SELECT l.sector_id, l.sub_sector_id INTO ent_sector, ent_sub",1))
patch("returns_validate_filing",("AND public.has_permission(v_uid,'returns_management','review'))",f"AND public.has_permission(v_uid,'returns_management','review')\n              AND public.module_entity_in_scope(v_uid, v.entity_id, {M}))",1))
patch("returns_derive_entity_obligations",("  v := public",f"  IF NOT public.module_entity_in_scope(auth.uid(), _entity_id, {M}) THEN\n    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';\n  END IF;\n  v := public",1))
patch("returns_generate_periods",("  RETURN public",f"  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT o.entity_id FROM public.entity_reporting_obligations o WHERE o.id = _obligation_id), {M}) THEN\n    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';\n  END IF;\n  RETURN public",1))
patch("prudential_sector_risk",("    WHERE l.sector_id IS NOT NULL\n","    WHERE l.sector_id IS NOT NULL\n      AND ((SELECT public.case_scope_open(auth.uid())) OR l.id = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['prudential_supervision']))::uuid[]))\n",1))
patch("prudential_sector_risk_distribution",("l.sector_id = s.id\n","l.sector_id = s.id\n       AND ((SELECT public.is_super_admin(auth.uid())) OR ((SELECT public.has_permission(auth.uid(), 'prudential_supervision', 'view'))\n            AND l.id = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['prudential_supervision']))::uuid[])))\n",1))
out.append("REVOKE EXECUTE ON FUNCTION public.returns_obligation_scope(uuid) FROM PUBLIC, anon, authenticated;")
out.append(f"""
-- Older returns: one check for every command that takes a return.
CREATE FUNCTION public.return_filed_require(_return_id uuid) RETURNS void
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
  IF auth.uid() IS NULL THEN
    IF public.is_trusted_service_request() THEN RETURN; END IF;
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.returns_filed r WHERE r.id = _return_id)
     AND NOT public.can_read_return_filed(auth.uid(), _return_id) THEN
    {R}
  END IF;
END $f$;
REVOKE ALL ON FUNCTION public.return_filed_require(uuid) FROM PUBLIC, anon, authenticated;
""")
G="\nBEGIN\n"
for n in ("start_return_workflow","evaluate_return_validations","recompute_return_ratios","resolve_return_workflow","log_validation_run","import_return_form_data","reject_return","legacy_return_review_decision","snapshot_return_revision"):
    d=fdef(n)[0]; before.append(d+";"); i=d.index(G); x=d[:i]+G+"  PERFORM public.return_filed_require(_return_id);\n"+d[i+len(G):]
    if n=="snapshot_return_revision": assert x.count("COALESCE(_actor_id, auth.uid())")==1; x=x.replace("COALESCE(_actor_id, auth.uid())","COALESCE(auth.uid(), _actor_id)")
    out.append(x+";")
patch("decide_return_edit_request",("  SELECT * INTO v_return FROM","  PERFORM public.return_filed_require(v_req.return_id);\n  SELECT * INTO v_return FROM",1))
patch("legacy_return_can_file",("IF public.has_permission(_uid, 'returns_management', 'submit') THEN",f"IF public.has_permission(_uid, 'returns_management', 'submit') AND public.module_entity_in_scope(_uid, COALESCE(_entity_id, _on_behalf), {M}) THEN",1))
patch("can_mutate_return_filed",("IF public.has_permission(_user_id, 'returns_management', 'edit') THEN RETURN true; END IF;",f"IF public.has_permission(_user_id, 'returns_management', 'edit') AND EXISTS (SELECT 1 FROM public.returns_filed x\n       WHERE x.id = _return_id AND public.module_entity_in_scope(_user_id, COALESCE(x.entity_id, x.on_behalf_of_licensee_id), {M})) THEN RETURN true; END IF;",1))
patch("perform_return_workflow_transition",("  v_prev_status := v_ret.workflow_status::text;\n",f"""  IF NOT EXISTS (SELECT 1 FROM public.returns_filed x WHERE x.id = _return_id
                   AND public.module_entity_in_scope(_actor_id, COALESCE(x.entity_id, x.on_behalf_of_licensee_id), {M})) THEN
    RETURN jsonb_build_object('error','This return is outside your regulatory scope','code','FORBIDDEN','http',403);
  END IF;

  v_prev_status := v_ret.workflow_status::text;
""",1))
out.append("""-- This command takes the acting person from its caller, so only the approval service may run it.
REVOKE EXECUTE ON FUNCTION public.perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid) TO service_role;
""")
# compliance returns
C="""EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_entity_in_scope(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id)))"""
patch("can_read_compliance_return",("public.has_permission(_user, 'compliance_management', 'view_all_entities') THEN",f"public.has_permission(_user, 'compliance_management', 'view_all_entities')\n         AND {C} THEN",1),("AND NOT public.has_external_role(_user) THEN true",f"AND NOT public.has_external_role(_user)\n         AND {C} THEN true",1))
patch("can_mutate_compliance_return",("'compliance_management', 'edit') THEN",f"'compliance_management', 'edit')\n         AND {C} THEN",1),("'compliance_management', 'workflow_action') THEN",f"'compliance_management', 'workflow_action')\n         AND {C} THEN",1))
out.append("-- Child records of older returns follow the return, whatever general right the person holds.")
for t in "return_calculated_ratios return_consolidated_analysis return_requests return_edit_requests return_form_data return_validation_run_log return_comments return_documents return_data_revisions return_audit_log return_threshold_breaches".split():
    c="return_id"; n="return_id IS NULL OR " if t=="return_threshold_breaches" else ""
    out.append(f"CREATE POLICY return_follows_institution ON public.{t} AS RESTRICTIVE FOR ALL TO authenticated USING ({n}(SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), {c})) WITH CHECK ({n}(SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), {c}));")
IDS="COALESCE(entity_id, on_behalf_of_licensee_id) = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['returns_management']))::uuid[])"
out.append(f"CREATE POLICY return_follows_institution ON public.returns_filed AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.case_scope_open(auth.uid())) OR created_by = (SELECT auth.uid()) OR {IDS}) WITH CHECK ((SELECT public.case_scope_open(auth.uid())) OR {IDS});")
U="(return_id IS NULL AND (uploaded_by = (SELECT auth.uid()))) OR (SELECT public.is_super_admin(auth.uid())) OR (return_id IS NOT NULL AND public.can_read_return_filed((SELECT auth.uid()), return_id))"
out.append(f"CREATE POLICY return_follows_institution ON public.return_upload_attempts AS RESTRICTIVE FOR ALL TO authenticated USING ({U}) WITH CHECK ({U});")
UI="EXISTS (SELECT 1 FROM public.return_upload_attempts a WHERE a.id = return_upload_imports.upload_id)"
out.append(f"CREATE POLICY return_follows_institution ON public.return_upload_imports AS RESTRICTIVE FOR ALL TO authenticated USING ({UI}) WITH CHECK ({UI});")
out.append("CREATE POLICY return_follows_institution ON public.compliance_returns AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK ((SELECT public.case_scope_open(auth.uid())) OR public.module_entity_in_scope((SELECT auth.uid()), COALESCE(on_behalf_of_licensee_id, public.entity_for_license(license_id)), ARRAY['compliance_management','returns_management']) OR public.license_case_in_scope((SELECT auth.uid()), license_id));")
out.append("CREATE POLICY return_follows_institution_delete ON public.compliance_returns AS RESTRICTIVE FOR DELETE TO authenticated USING (public.can_mutate_compliance_return((SELECT auth.uid()), id));")
pol=q("select qual from pg_policies where policyname='return_uploads_read'")
before.append("-- return_uploads_read was:\n-- "+pol.replace("\n","\n-- "))
out.append("""ALTER POLICY return_uploads_read ON storage.objects USING ((bucket_id = 'return-uploads') AND ((owner = auth.uid()) OR public.is_super_admin(auth.uid())
  OR EXISTS (SELECT 1 FROM public.return_upload_attempts a WHERE a.storage_path = objects.name AND (a.uploaded_by = auth.uid() OR (a.return_id IS NOT NULL AND public.can_read_return_filed(auth.uid(), a.return_id))))
  OR EXISTS (SELECT 1 FROM public.return_documents d WHERE d.file_path = objects.name AND public.can_read_return_filed(auth.uid(), d.return_id))));""")
D="/dev-server/.lovable/reviews/staff-sectors/"
open(D+"31-before.sql","w").write("\n\n".join(before)); open(D+"31-returns-regulator-boundary.sql","w").write("\n\n".join(out)); print(len(out))

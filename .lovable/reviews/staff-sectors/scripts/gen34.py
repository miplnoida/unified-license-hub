exec(open('/tmp/ss/m/gen31.py').read().split('V="public')[0])
out.append("""-- A right on returns counts for staff inside their regulators, and for an institution's user only for the institutions
-- they belong to. Until now the older-returns rules accepted the right alone from an institution user, and treated any
-- member of staff as if they belonged to every institution.
CREATE FUNCTION public.module_right_covers(_user uuid, _entity uuid, _modules text[]) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user) OR (_entity IS NOT NULL AND CASE WHEN public.is_internal_staff(_user)
   THEN public.module_entity_in_scope(_user, _entity, _modules) ELSE public.external_user_belongs_to_entity(_user, _entity) END)) $f$;
REVOKE ALL ON FUNCTION public.module_right_covers(uuid,uuid,text[]) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.module_right_covers(uuid,uuid,text[]) TO authenticated, service_role;
""")
patch("has_portal_capability",("  IF public.is_internal_staff_user(_user_id) OR public.has_role(_user_id, 'super_admin'::app_role) THEN\n    RETURN true;","  IF public.is_super_admin(_user_id) OR public.has_role(_user_id, 'super_admin'::app_role) THEN\n    RETURN true;\n  END IF;\n  -- Staff act for an institution only inside their own regulators.\n  IF public.is_internal_staff_user(_user_id) THEN\n    RETURN _entity_id IS NULL OR public.institution_in_scope(_user_id, _entity_id, 'case');",1))
S="public.module_entity_in_scope("; T="public.module_right_covers("
patch("can_read_return_filed_row",(S,T,2),("  IF _return_id IS NOT NULL AND (\n","  IF _return_id IS NOT NULL AND NOT public.is_internal_staff(_user_id) AND (\n",1))
patch("can_mutate_return_filed",(S,T,1),("IF public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')","IF NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')",1))
patch("can_view_return_filed",("OR public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns'::text)","OR (NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns'::text))",1),("OR public.external_can_access_return_filed(_user_id, r.id, 'can_view_status'::text)","OR (NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_view_status'::text))",1))
patch("import_return_form_data",("OR public.external_can_access_return_filed(auth.uid(), r.id, 'can_submit_returns')","OR (NOT public.is_internal_staff(auth.uid()) AND public.external_can_access_return_filed(auth.uid(), r.id, 'can_submit_returns'))",1))
patch("legacy_return_can_file",("'returns_management', 'submit') AND "+S,"'returns_management', 'submit') AND public.is_internal_staff(_uid) AND "+S,1))
patch("can_read_compliance_return",(S,T,2)); patch("can_mutate_compliance_return",(S,T,2))
patch("returns_rebase_filing_currency",("IF NOT "+S,"IF NOT "+T,1)); patch("returns_assign_filing",("IF NOT "+S+"auth.uid()","IF NOT "+T+"auth.uid()",1))
for n in ("can_view_entity_returns",):
    for d in fdef(n):
        before.append(d+";"); assert d.count(S)==1; out.append(d.replace(S,T)+";")
C="COALESCE(entity_id, on_behalf_of_licensee_id)"
before.append("ALTER POLICY return_follows_institution ON public.returns_filed WITH CHECK ((SELECT public.case_scope_open(auth.uid())) OR COALESCE(entity_id, on_behalf_of_licensee_id) = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['returns_management']))::uuid[]));")
out.append(f"ALTER POLICY return_follows_institution ON public.returns_filed WITH CHECK (public.module_right_covers((SELECT auth.uid()), {C}, ARRAY['returns_management']));")
D="/dev-server/.lovable/reviews/staff-sectors/"
open(D+"34-before.sql","w").write("\n\n".join(before)); open(D+"34-returns-right-covers-institution.sql","w").write("\n\n".join(out)); print(len(out))

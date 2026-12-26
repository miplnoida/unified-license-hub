-- The write guard reads the regulator only on records that have one; monitoring views follow the same boundary.

CREATE OR REPLACE FUNCTION public.supervision_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid:=auth.uid(); r jsonb; p public.supervisory_plan; ok boolean; dom text; ent uuid; mods text[];
BEGIN
 r:=to_jsonb(CASE WHEN TG_OP='INSERT' THEN NEW ELSE OLD END);
 IF u IS NOT NULL AND NOT public.case_scope_open(u) THEN
  IF TG_TABLE_NAME IN ('supervisory_plan_item','supervisory_plan_change','supervisory_plan_assessment') THEN
   SELECT * INTO p FROM public.supervisory_plan WHERE id=(r->>'plan_id')::uuid; r:=to_jsonb(p);
  ELSIF TG_TABLE_NAME='supervisory_intervention' THEN r:=r||jsonb_build_object('entity_ids',CASE WHEN r->>'licensee_id' IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(r->>'licensee_id') END,'created_by',r->>'proposed_by'); END IF;
  dom:=COALESCE(r->>'domain_code','PRUDENTIAL'); ent:=(r->>'entity_id')::uuid;
  IF r ? 'entity_ids' THEN
   -- A new record naming no institution, sector or regulator takes the author's regulator when there is exactly one.
   IF TG_OP='INSERT' AND TG_TABLE_NAME IN ('supervisory_plan','supervisory_attention','supervisory_intervention') THEN
    IF NEW.regulator_id IS NULL AND NEW.sector_id IS NULL AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND upper(dom) NOT IN ('AML_CFT','AML')
       AND cardinality(public.module_staff_regulators(u,public.supervision_modules(dom)))=1 THEN
     NEW.regulator_id:=(public.module_staff_regulators(u,public.supervision_modules(dom)))[1]; r:=r||jsonb_build_object('regulator_id',NEW.regulator_id);
    END IF;
   END IF;
   ok:=public.supervision_record_in_scope(u,ARRAY(SELECT x::uuid FROM jsonb_array_elements_text(COALESCE(NULLIF(r->'entity_ids','null'::jsonb),'[]'::jsonb)) x),(r->>'regulator_id')::uuid,(r->>'sector_id')::uuid,dom)
     OR (r->>'regulator_id' IS NULL AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND u::text IN (r->>'created_by',r->>'lead_officer_id',r->>'owner_id'));
  ELSIF ent IS NULL THEN ok:=true;
  ELSE
   mods:=public.supervision_modules(dom)||CASE WHEN TG_TABLE_NAME='examinations' THEN '{}'::text[] ELSE ARRAY['enforcement_management','returns_management','market_conduct','complaint_management'] END;
   ok:=(r ? 'domain_code' AND upper(dom) IN ('AML_CFT','AML')) OR public.module_entity_in_scope(u,ent,mods) OR public.supervision_entity_in_scope(u,ent,CASE WHEN upper(dom) IN ('AML_CFT','AML') THEN 'PRUDENTIAL' ELSE dom END)
     OR (TG_TABLE_NAME='enforcement_actions' AND (public.module_entity_in_scope(u,ent,ARRAY['enforcement_management']) OR u::text IN (r->>'referred_by',r->>'opened_by',r->>'assigned_to')));
  END IF;
  IF NOT COALESCE(ok,false) THEN RAISE EXCEPTION 'not_authorized: this record is outside your regulator or responsibilities' USING ERRCODE='42501'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_monitoring_scope_admits(_uid uuid, _domain_code text, _entity_id uuid, _regulator_id uuid, _sector_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _fn uuid;
  _m  text;
BEGIN
  -- _regulator_id / _sector_id are retained for signature stability only;
  -- classification is always derived server-side by the canonical contract.
  IF _uid IS NULL OR _entity_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;
  -- Other than AML/CFT, the institution must be inside the person's regulators and responsibilities.
  IF NOT public.supervision_entity_in_scope(_uid, _entity_id, _domain_code) THEN RETURN false; END IF;

  _fn := public.supervisory_domain_regulatory_function(_domain_code);

  FOREACH _m IN ARRAY public.supervisory_domain_modules(_domain_code) LOOP
    IF public.regulatory_scope_allows(
         _uid, _m, 'view', NULL, NULL, NULL, _entity_id, NULL,
         COALESCE(_fn, public.regulatory_function_for_module(_m))) THEN
      RETURN true;
    END IF;
  END LOOP;

  RETURN false;
END $function$;
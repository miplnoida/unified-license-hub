-- Rollback-only regression tests for the owner's staff-sector rules.
BEGIN;
\ir _own_people.sql
DO $$
DECLARE r uuid:=pg_temp.own_regulator('Test regulator'); u uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000103',r,'officer'); f uuid:='0d8d48aa-ab86-40c8-a112-33d609ebaf91'; a uuid:=pg_temp.own_sector('Banking',r); b uuid:=pg_temp.own_sector('Insurance',r); token jsonb; pid uuid; sid uuid; n int;
BEGIN
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,a,ARRAY[f],false,NULL,'2027-01-01','Retain expiry',NULL,token);
 SELECT id INTO pid FROM staff_portfolios WHERE user_id=u AND regulatory_function_id=f AND regulator_id=r AND status='active';
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,b,ARRAY[f],false,NULL,NULL,NULL,NULL,token);
 IF NOT EXISTS(SELECT 1 FROM staff_portfolio_scopes WHERE portfolio_id=pid AND sector_id=a AND ended_at IS NULL) THEN RAISE EXCEPTION 'Adding Insurance lost Banking'; END IF;
 RAISE NOTICE 'PASS additive assignment';
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,a,ARRAY[f],true,NULL,NULL,NULL,NULL,token);
 IF NOT EXISTS(SELECT 1 FROM staff_portfolio_scopes WHERE portfolio_id=pid AND sector_id=a AND effective_to='2027-01-01') THEN RAISE EXCEPTION 'Unchanged sector save removed expiry'; END IF;
 RAISE NOTICE 'PASS retained expiry';
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,a,ARRAY[f],false,NULL,NULL,NULL,NULL,token);
 SELECT count(*) INTO n FROM staff_portfolio_scopes WHERE portfolio_id=pid AND sector_id=a AND ended_at IS NULL;
 IF n<>1 THEN RAISE EXCEPTION 'Duplicate assignment created'; END IF;
 RAISE NOTICE 'PASS duplicate prevention';
 BEGIN
  PERFORM staff_sector_responsibilities_change(u,a,ARRAY[f],false,NULL,NULL,NULL,NULL,token);
  RAISE EXCEPTION 'Stale version accepted';
 EXCEPTION WHEN serialization_failure THEN RAISE NOTICE 'PASS stale version refusal'; END;
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,a,'{}',true,NULL,NULL,NULL,NULL,token);
 IF NOT EXISTS(SELECT 1 FROM staff_portfolio_scopes WHERE portfolio_id=pid AND sector_id=b AND ended_at IS NULL) THEN RAISE EXCEPTION 'Individual removal lost Insurance'; END IF;
 IF NOT EXISTS(SELECT 1 FROM staff_portfolio_scopes WHERE portfolio_id=pid AND sector_id=a AND ended_at IS NOT NULL) THEN RAISE EXCEPTION 'Removed scope history lost'; END IF;
 RAISE NOTICE 'PASS individual removal and history';
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') INTO token FROM staff_portfolios WHERE user_id=u AND regulator_id=r;
 PERFORM staff_sector_responsibilities_change(u,b,'{}',true,NULL,NULL,NULL,NULL,token);
 IF staff_portfolio_allows(u,r,f,a,NULL,NULL) THEN RAISE EXCEPTION 'Last scope grants unrestricted access'; END IF;
 RAISE NOTICE 'PASS last scope fails closed';
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE user_id='00000000-0000-4000-8000-000000000001' AND entity_type='staff_portfolio_scope' AND action='END') THEN RAISE EXCEPTION 'End history not audited'; END IF;
 RAISE NOTICE 'PASS audit';
 IF NOT staff_portfolio_allows(u,r,(SELECT id FROM regulatory_functions WHERE module_key='aml_supervision'),a,NULL,NULL) THEN RAISE EXCEPTION 'Unrelated AML function changed'; END IF;
 RAISE NOTICE 'PASS unrelated AML no-portfolio behaviour';
END $$;
ROLLBACK;

-- Fix 1 of 12: submission and routine checks, run in ONE ROLLED-BACK transaction on an isolated draft database.
-- Personas are set through the request claims that auth.uid() reads; fixtures: .lovable/reviews/returns-prudential/fix-01-fixtures.sql
\set ON_ERROR_STOP on
begin;
create temp table f1(step text, result text) on commit drop;
do $$
declare u_officer uuid; u_view uuid; u_entity uuid; u_pru uuid; r jsonb; t text;
  va_draft uuid := 'f1000000-0000-4000-8000-0000000000a7'; vb_draft uuid := 'f1000000-0000-4000-8000-0000000000b7';
begin
  select id into u_officer from auth.users where email='qa-f1-officer@qa.olras.invalid';
  select id into u_view    from auth.users where email='qa-f1-viewonly@qa.olras.invalid';
  select id into u_entity  from auth.users where email='qa-f1-entity-a@qa.olras.invalid';
  select id into u_pru     from auth.users where email='qa-f1-prudential@qa.olras.invalid';

  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin r := public.returns_submit_filing(vb_draft, true); t := 'NOT REFUSED '||r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('view-only staff submits', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_officer,'role','authenticated')::text, true);
  begin r := public.returns_validate_filing(va_draft); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('staff reviewer validates unsealed version', t);
  begin r := public.returns_submit_filing(vb_draft, true); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('staff with create submits', t);
  insert into f1 select 'version status after staff submit', status from public.return_filing_versions where id = vb_draft;

  perform set_config('request.jwt.claims', json_build_object('sub',u_entity,'role','authenticated')::text, true);
  begin r := public.returns_validate_filing(va_draft); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('institution user validates own unsealed version', t);
  begin r := public.returns_submit_filing(va_draft, true); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('institution user submits own version', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_pru,'role','authenticated')::text, true);
  begin perform public.prudential_assessment_save_draft('f1000000-0000-4000-8000-0000000000c1', '{"conclusion":"Saved through the routine"}'::jsonb);
    select 'saved: '||conclusion into t from public.prudential_assessments where id='f1000000-0000-4000-8000-0000000000c1';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f1 values ('assessment save through routine', t);
end $$;
select * from f1;
rollback;

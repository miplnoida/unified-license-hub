-- Uses the same routines as the "Re-derive obligations" button and the daily job.
with der as materialized (
  select public.returns_derive_entity_obligations_internal('e83deb62-2345-448b-96cb-a9f6c306e6c7', null, null) as r
)
insert into public.audit_logs (action, entity_type, entity_id, metadata)
select 'RETURN_OBLIGATION_PERIODS_GENERATED', 'entity', 'e83deb62-2345-448b-96cb-a9f6c306e6c7',
       jsonb_build_object('derive', der.r - 'obligation_ids',
         'periods', (select jsonb_agg(public.returns_generate_periods_internal((x)::uuid, public.returns_local_today(), null))
                       from jsonb_array_elements_text(der.r->'obligation_ids') x))
from der;

-- Only valid while no complaint carries triage_source = 'manual_retry'; otherwise keep the wider list.
ALTER TABLE public.complaints DROP CONSTRAINT complaints_triage_source_check;
ALTER TABLE public.complaints ADD CONSTRAINT complaints_triage_source_check
  CHECK (triage_source = ANY (ARRAY['manual'::text, 'auto'::text, 'override'::text]));

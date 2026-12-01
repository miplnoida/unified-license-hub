ALTER TABLE public.complaints DROP CONSTRAINT complaints_triage_source_check;
ALTER TABLE public.complaints ADD CONSTRAINT complaints_triage_source_check
  CHECK (triage_source = ANY (ARRAY['manual'::text, 'auto'::text, 'override'::text, 'manual_retry'::text]));

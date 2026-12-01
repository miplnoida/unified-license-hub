# DEF-E3-40 — "Auto-triage" on a complaint always fails

**What happens:** pressing Auto-triage on any complaint shows a raw database error and nothing is saved.
**Cause:** the triage routine records the source as `manual_retry`, but the fixed list on complaints allows only `manual`, `auto`, `override`.
**Proposed change (additive, one fixed list, no data touched):**

```sql
ALTER TABLE public.complaints DROP CONSTRAINT complaints_triage_source_check;
ALTER TABLE public.complaints ADD CONSTRAINT complaints_triage_source_check
  CHECK (triage_source = ANY (ARRAY['manual'::text, 'auto'::text, 'override'::text, 'manual_retry'::text]));
```

**Undo** (only valid while no complaint carries `manual_retry`; otherwise keep the wider list):

```sql
ALTER TABLE public.complaints DROP CONSTRAINT complaints_triage_source_check;
ALTER TABLE public.complaints ADD CONSTRAINT complaints_triage_source_check
  CHECK (triage_source = ANY (ARRAY['manual'::text, 'auto'::text, 'override'::text]));
```

**Not changed:** the triage routine, permissions, access rules, existing complaints.
**Retest:** Auto-triage on QA complaint CMP-2026-000133 (linked to a regulator) as an authorised QA user; unauthorised user refused; zero external emails.
